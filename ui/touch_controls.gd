class_name TouchControls
extends Control
## Multi-touch Brawl-style virtual controls overlay for mobile gameplay.
## Switches live between Joystick and 4-Way D-Pad via SettingsStore.mobile_control_style.

signal action_triggered(action_name: String, pressed: bool)

var game_id: String = "runeslinger"
var bolt_state: String = "LOADED" # Used by Chrono-Siege dynamic FIRE/YANK label

var _move_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_knob: Vector2 = Vector2.ZERO

var _aim_touch_id: int = -1
var _aim_origin: Vector2 = Vector2.ZERO
var _aim_knob: Vector2 = Vector2.ZERO
var _aim_dragging: bool = false

var _btn_touches: Dictionary = {} # touch_id -> action_name
var _btn_pressed: Dictionary = {} # action_name -> bool

const STICK_RADIUS: float = 54.0
const AIM_DRAG_THRESHOLD: float = 20.0

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func reset_inputs() -> void:
	_move_touch_id = -1
	_move_knob = Vector2.ZERO
	_aim_touch_id = -1
	_aim_knob = Vector2.ZERO
	_aim_dragging = false
	for tid in _btn_touches.keys():
		var act: String = str(_btn_touches[tid])
		_btn_pressed[act] = false
		action_triggered.emit(act, false)
	_btn_touches.clear()
	_btn_pressed.clear()
	SettingsStore.touch_move = Vector2.ZERO
	SettingsStore.touch_aiming = false
	SettingsStore.touch_shoot_held = false
	queue_redraw()

func _get_move_center() -> Vector2:
	var h := size.y
	return Vector2(clampf(size.x * 0.13, 88.0, 140.0), clampf(h * 0.66, 200.0, h - 108.0))

func _get_action_buttons() -> Array[Dictionary]:
	var rx := size.x - clampf(size.x * 0.10, 82.0, 120.0)
	var by := clampf(size.y * 0.72, 220.0, size.y - 88.0)
	match game_id:
		"aether-clock":
			return [
				{"id": "shoot", "label": "SHOOT", "pos": Vector2(rx, by), "r": 42.0, "color": Color("#fbbf24"), "primary": true},
				{"id": "jump", "label": "JUMP", "pos": Vector2(rx - 96.0, by + 18.0), "r": 36.0, "color": Color("#34d399"), "primary": false},
				{"id": "dash", "label": "DASH", "pos": Vector2(rx - 76.0, by - 76.0), "r": 31.0, "color": Color("#38bdf8"), "primary": false},
				{"id": "slash", "label": "SLASH", "pos": Vector2(rx - 156.0, by - 36.0), "r": 29.0, "color": Color("#c084fc"), "primary": false},
				{"id": "rewind", "label": "R", "pos": Vector2(rx - 12.0, by - 108.0), "r": 20.0, "color": Color("#fb7185"), "primary": false},
			]
		"chrono-siege":
			var is_pinned := bolt_state == "PINNED"
			var fire_lbl := "YANK!" if is_pinned else "FIRE"
			var fire_col := Color("#fbbf24") if is_pinned else Color("#34d399")
			return [
				{"id": "shoot", "label": fire_lbl, "pos": Vector2(rx, by), "r": 42.0, "color": fire_col, "primary": true},
				{"id": "roll", "label": "ROLL", "pos": Vector2(rx - 86.0, by - 68.0), "r": 31.0, "color": Color("#10b981"), "primary": false},
				{"id": "recall", "label": "RECALL", "pos": Vector2(rx - 104.0, by + 18.0), "r": 30.0, "color": Color("#fbbf24"), "primary": false},
				{"id": "trap", "label": "TRAP", "pos": Vector2(rx - 166.0, by - 26.0), "r": 26.0, "color": Color("#2dd4bf"), "primary": false},
			]
		_: # runeslinger
			return [
				{"id": "shoot", "label": "CAST", "pos": Vector2(rx, by), "r": 44.0, "color": Color("#38bdf8"), "primary": true},
				{"id": "dash", "label": "DASH", "pos": Vector2(rx - 94.0, by - 48.0), "r": 34.0, "color": Color("#34d399"), "primary": false},
			]

func _get_dpad_dir(pos: Vector2, center: Vector2) -> Vector2:
	var d := pos - center
	if d.length() < 14.0:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if absf(d.x) > 16.0:
		v.x = signf(d.x)
	if absf(d.y) > 16.0:
		v.y = signf(d.y)
	return v.normalized() if v.length() > 1.0 else v

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var p := te.position
		if te.pressed:
			# 1. Check right action buttons first
			var btns := _get_action_buttons()
			for b in btns:
				var bp: Vector2 = b["pos"]
				var br: float = float(b["r"])
				if p.distance_to(bp) <= br + 16.0:
					var act: String = str(b["id"])
					if act == "shoot":
						_aim_touch_id = te.index
						_aim_origin = bp
						_aim_knob = Vector2.ZERO
						_aim_dragging = false
						SettingsStore.touch_shoot_held = true
						SettingsStore.touch_aiming = false
						action_triggered.emit("shoot", true)
					else:
						_btn_touches[te.index] = act
						_btn_pressed[act] = true
						action_triggered.emit(act, true)
					get_viewport().set_input_as_handled()
					queue_redraw()
					return
			# 2. Check left movement zone (don't steal top-left vitals or bottom-left radar)
			var mc := _get_move_center()
			if _move_touch_id == -1 and p.x < size.x * 0.42 and p.y > 90.0 and p.y < size.y - 24.0:
				_move_touch_id = te.index
				if SettingsStore.mobile_control_style == "dpad":
					_move_origin = mc
					SettingsStore.touch_move = _get_dpad_dir(p, mc)
				else:
					_move_origin = mc if p.distance_to(mc) <= STICK_RADIUS + 46.0 else p
					var d := p - _move_origin
					if d.length() > STICK_RADIUS:
						d = d.normalized() * STICK_RADIUS
					_move_knob = d
					SettingsStore.touch_move = Vector2.ZERO if d.length() < 8.0 else d / STICK_RADIUS
				get_viewport().set_input_as_handled()
				queue_redraw()
		else:
			if te.index == _move_touch_id:
				_move_touch_id = -1
				_move_knob = Vector2.ZERO
				SettingsStore.touch_move = Vector2.ZERO
				queue_redraw()
			elif te.index == _aim_touch_id:
				_aim_touch_id = -1
				_aim_knob = Vector2.ZERO
				_aim_dragging = false
				SettingsStore.touch_shoot_held = false
				SettingsStore.touch_aiming = false
				action_triggered.emit("shoot", false)
				queue_redraw()
			elif _btn_touches.has(te.index):
				var act: String = str(_btn_touches[te.index])
				_btn_touches.erase(te.index)
				_btn_pressed[act] = false
				action_triggered.emit(act, false)
				queue_redraw()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _move_touch_id:
			if SettingsStore.mobile_control_style == "dpad":
				SettingsStore.touch_move = _get_dpad_dir(de.position, _move_origin)
			else:
				var d := de.position - _move_origin
				if d.length() > STICK_RADIUS:
					d = d.normalized() * STICK_RADIUS
				_move_knob = d
				SettingsStore.touch_move = Vector2.ZERO if d.length() < 8.0 else d / STICK_RADIUS
			queue_redraw()
		elif de.index == _aim_touch_id:
			var d := de.position - _aim_origin
			if d.length() > STICK_RADIUS:
				d = d.normalized() * STICK_RADIUS
			_aim_knob = d
			if d.length() >= AIM_DRAG_THRESHOLD:
				_aim_dragging = true
				SettingsStore.touch_aim = d.normalized()
				SettingsStore.touch_aiming = true
			queue_redraw()

func _process(_delta: float) -> void:
	if not visible:
		return
	queue_redraw()

func _draw() -> void:
	var op := clampf(SettingsStore.touch_opacity, 0.35, 1.0)
	var mc := _move_origin if (_move_touch_id != -1 and SettingsStore.mobile_control_style == "joystick") else _get_move_center()

	# Left movement control
	if SettingsStore.mobile_control_style == "dpad":
		_draw_dpad(mc, op)
	else:
		draw_circle(mc, STICK_RADIUS, Color(10.0/255.0, 15.0/255.0, 28.0/255.0, 0.42 * op))
		draw_arc(mc, STICK_RADIUS, 0.0, TAU, 32, Color(148.0/255.0, 163.0/255.0, 184.0/255.0, (0.72 if _move_touch_id != -1 else 0.38) * op), 2.5)
		var kpos := mc + _move_knob
		draw_circle(kpos, 24.0, Color(56.0/255.0, 189.0/255.0, 248.0/255.0, (0.52 if _move_touch_id != -1 else 0.28) * op))
		draw_arc(kpos, 24.0, 0.0, TAU, 24, Color(224.0/255.0, 242.0/255.0, 254.0/255.0, 0.78 * op), 2.0)

	# Right action buttons
	var btns := _get_action_buttons()
	for b in btns:
		var act: String = str(b["id"])
		var bp: Vector2 = b["pos"]
		var br: float = float(b["r"])
		var col: Color = b["color"]
		var is_prim: bool = bool(b["primary"])
		var active := (_aim_touch_id != -1) if is_prim else bool(_btn_pressed.get(act, false))
		var draw_pos := (bp + _aim_knob * 0.45) if (is_prim and _aim_dragging) else bp

		draw_circle(bp, br, Color(col.r * 0.18, col.g * 0.18, col.b * 0.18, (0.68 if active else 0.46) * op))
		draw_arc(bp, br, 0.0, TAU, 28, Color(col.r, col.g, col.b, (0.98 if active else 0.62) * op), 3.0 if is_prim else 2.2)
		if is_prim and _aim_dragging:
			draw_circle(draw_pos, 16.0, Color(col.r, col.g, col.b, 0.62 * op))
		var lbl: String = str(b["label"])
		var fsize := 13 if is_prim else (11 if lbl.length() <= 4 else 10)
		var tw := SpriteAtlas.font_inter_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		draw_string(SpriteAtlas.font_inter_black, draw_pos + Vector2(-tw * 0.5, fsize * 0.35), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 1, 1, (1.0 if active else 0.90) * op))

func _draw_dpad(c: Vector2, op: float) -> void:
	var mv := SettingsStore.touch_move
	var dirs := [
		{"v": Vector2(0, -1), "o": Vector2(0, -34), "lbl": "▲", "on": mv.y < -0.3},
		{"v": Vector2(0, 1),  "o": Vector2(0, 34),  "lbl": "▼", "on": mv.y > 0.3},
		{"v": Vector2(-1, 0), "o": Vector2(-34, 0), "lbl": "◀", "on": mv.x < -0.3},
		{"v": Vector2(1, 0),  "o": Vector2(34, 0),  "lbl": "▶", "on": mv.x > 0.3},
	]
	draw_circle(c, 58.0, Color(10.0/255.0, 15.0/255.0, 28.0/255.0, 0.36 * op))
	for d in dirs:
		var p: Vector2 = c + d["o"]
		var on: bool = bool(d["on"])
		var bg := Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.52 * op) if on else Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.65 * op)
		var bd := Color(186.0/255.0, 230.0/255.0, 253.0/255.0, 0.9 * op) if on else Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.45 * op)
		draw_circle(p, 22.0, bg)
		draw_arc(p, 22.0, 0.0, TAU, 20, bd, 2.0)
		var lbl: String = str(d["lbl"])
		var tw := SpriteAtlas.font_inter_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(SpriteAtlas.font_inter_black, p + Vector2(-tw * 0.5, 5.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.92 * op))
