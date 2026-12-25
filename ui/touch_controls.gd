class_name TouchControls
extends Control
## Multi-touch Brawl-style virtual controls overlay for mobile gameplay.
## Reads custom positions & scales live from SettingsStore.get_touch_placement()
## and redraws ONLY on input or state changes (zero idle CPU cost).

signal action_triggered(action_name: String, pressed: bool)

var game_id: String = "runeslinger"
var bolt_state: String = "LOADED" # Used by Chrono-Siege dynamic FIRE/YANK label
var dash_label: String = "DASH" # Used by Aether-Clock dynamic DASH/DASH+/PHASE label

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
	set_process(false)
	SettingsStore.settings_changed.connect(queue_redraw)
	resized.connect(queue_redraw)

func set_bolt_state(next_state: String) -> void:
	if bolt_state != next_state:
		bolt_state = next_state
		queue_redraw()

func set_dash_label(next_label: String) -> void:
	if dash_label != next_label:
		dash_label = next_label
		queue_redraw()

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

func _placement_pos(control_id: String) -> Vector2:
	var pl := SettingsStore.get_touch_placement(game_id, control_id)
	return Vector2(clampf(float(pl["x_pct"]) * size.x, 42.0, maxf(42.0, size.x - 42.0)), clampf(float(pl["y_pct"]) * size.y, 88.0, maxf(88.0, size.y - 42.0)))

func _placement_scale(control_id: String) -> float:
	var pl := SettingsStore.get_touch_placement(game_id, control_id)
	return clampf(float(pl["scale"]), 0.70, 1.40)

func _get_move_center() -> Vector2:
	return _placement_pos("moveStick")

func _get_move_radius() -> float:
	return STICK_RADIUS * _placement_scale("moveStick")

func _get_action_buttons() -> Array[Dictionary]:
	match game_id:
		"aether-clock":
			return [
				{"id": "shoot", "label": "SHOOT", "pos": _placement_pos("aimStick"), "r": 42.0 * _placement_scale("aimStick"), "color": Color("#fbbf24"), "primary": true},
				{"id": "jump", "label": "JUMP", "pos": _placement_pos("jump"), "r": 35.0 * _placement_scale("jump"), "color": Color("#34d399"), "primary": false},
				{"id": "dash", "label": dash_label, "pos": _placement_pos("dash"), "r": 32.0 * _placement_scale("dash"), "color": Color("#c084fc") if dash_label == "PHASE" else Color("#38bdf8"), "primary": false},
				{"id": "slash", "label": "SLASH", "pos": _placement_pos("slash"), "r": 30.0 * _placement_scale("slash"), "color": Color("#c084fc"), "primary": false},
				{"id": "rewind", "label": "R", "pos": _placement_pos("rewind"), "r": 22.0 * _placement_scale("rewind"), "color": Color("#fb7185"), "primary": false},
			]
		"chrono-siege":
			var is_pinned := bolt_state == "PINNED"
			var fire_lbl := "YANK!" if is_pinned else "FIRE"
			var fire_col := Color("#fbbf24") if is_pinned else Color("#34d399")
			return [
				{"id": "shoot", "label": fire_lbl, "pos": _placement_pos("aimStick"), "r": 42.0 * _placement_scale("aimStick"), "color": fire_col, "primary": true},
				{"id": "roll", "label": "ROLL", "pos": _placement_pos("roll"), "r": 31.0 * _placement_scale("roll"), "color": Color("#10b981"), "primary": false},
				{"id": "recall", "label": "RECALL", "pos": _placement_pos("yank"), "r": 31.0 * _placement_scale("yank"), "color": Color("#fbbf24"), "primary": false},
				{"id": "trap", "label": "TRAP", "pos": _placement_pos("trap"), "r": 27.0 * _placement_scale("trap"), "color": Color("#2dd4bf"), "primary": false},
			]
		"sky-forge":
			return [
				{"id": "shoot", "label": "FIRE", "pos": _placement_pos("aimStick"), "r": 43.0 * _placement_scale("aimStick"), "color": Color("#f43f5e"), "primary": true},
				{"id": "boost", "label": "BOOST", "pos": _placement_pos("boost"), "r": 33.0 * _placement_scale("boost"), "color": Color("#38bdf8"), "primary": false},
				{"id": "nova", "label": "NOVA", "pos": _placement_pos("nova"), "r": 33.0 * _placement_scale("nova"), "color": Color("#c084fc"), "primary": false},
			]
		"abyssal-vault":
			return [
				{"id": "shoot", "label": "FIRE", "pos": _placement_pos("aimStick"), "r": 43.0 * _placement_scale("aimStick"), "color": Color("#14b8a6"), "primary": true},
				{"id": "jet", "label": "JET", "pos": _placement_pos("jet"), "r": 33.0 * _placement_scale("jet"), "color": Color("#38bdf8"), "primary": false},
				{"id": "sonar", "label": "SONAR", "pos": _placement_pos("sonar"), "r": 33.0 * _placement_scale("sonar"), "color": Color("#a855f7"), "primary": false},
			]
		"cinder-rail":
			return [
				{"id": "shoot", "label": "FIRE", "pos": _placement_pos("aimStick"), "r": 43.0 * _placement_scale("aimStick"), "color": Color("#f97316"), "primary": true},
				{"id": "charge", "label": "DASH", "pos": _placement_pos("charge"), "r": 33.0 * _placement_scale("charge"), "color": Color("#fbbf24"), "primary": false},
				{"id": "quake", "label": "QUAKE", "pos": _placement_pos("quake"), "r": 33.0 * _placement_scale("quake"), "color": Color("#ef4444"), "primary": false},
			]
		"rift-blade":
			return [
				{"id": "shoot", "label": "SLASH", "pos": _placement_pos("aimStick"), "r": 45.0 * _placement_scale("aimStick"), "color": Color("#ec4899"), "primary": true},
				{"id": "parry", "label": "PARRY", "pos": _placement_pos("parry"), "r": 36.0 * _placement_scale("parry"), "color": Color("#fbbf24"), "primary": false},
				{"id": "step", "label": "STEP", "pos": _placement_pos("step"), "r": 31.0 * _placement_scale("step"), "color": Color("#a855f7"), "primary": false},
			]
		"astral-survivor":
			return [
				{"id": "dash", "label": "DASH", "pos": _placement_pos("dash"), "r": 44.0 * _placement_scale("dash"), "color": Color("#eab308"), "primary": false},
			]
		_: # runeslinger
			return [
				{"id": "shoot", "label": "CAST", "pos": _placement_pos("aimStick"), "r": 43.0 * _placement_scale("aimStick"), "color": Color("#38bdf8"), "primary": true},
				{"id": "dash", "label": "DASH", "pos": _placement_pos("dash"), "r": 34.0 * _placement_scale("dash"), "color": Color("#34d399"), "primary": false},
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
						CombatJuice.trigger_haptic("tap")
						action_triggered.emit(act, true)
					get_viewport().set_input_as_handled()
					queue_redraw()
					return
			# 2. Check left movement zone (don't steal top-left vitals)
			var mc := _get_move_center()
			var mr := _get_move_radius()
			if _move_touch_id == -1 and (p.distance_to(mc) <= mr + 56.0 or (p.x < size.x * 0.42 and p.y > 90.0 and p.y < size.y - 24.0)):
				_move_touch_id = te.index
				if SettingsStore.mobile_control_style == "dpad":
					_move_origin = mc
					SettingsStore.touch_move = _get_dpad_dir(p, mc)
				else:
					_move_origin = mc if p.distance_to(mc) <= mr + 46.0 else p
					var d := p - _move_origin
					if d.length() > mr:
						d = d.normalized() * mr
					_move_knob = d
					SettingsStore.touch_move = Vector2.ZERO if d.length() < 8.0 else d / mr
				get_viewport().set_input_as_handled()
				queue_redraw()
		else:
			if te.index == _move_touch_id:
				_move_touch_id = -1
				_move_knob = Vector2.ZERO
				SettingsStore.touch_move = Vector2.ZERO
				get_viewport().set_input_as_handled()
				queue_redraw()
			elif te.index == _aim_touch_id:
				_aim_touch_id = -1
				_aim_knob = Vector2.ZERO
				_aim_dragging = false
				SettingsStore.touch_shoot_held = false
				SettingsStore.touch_aiming = false
				action_triggered.emit("shoot", false)
				get_viewport().set_input_as_handled()
				queue_redraw()
			elif _btn_touches.has(te.index):
				var act: String = str(_btn_touches[te.index])
				_btn_touches.erase(te.index)
				_btn_pressed[act] = false
				action_triggered.emit(act, false)
				get_viewport().set_input_as_handled()
				queue_redraw()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _move_touch_id:
			var mr := _get_move_radius()
			if SettingsStore.mobile_control_style == "dpad":
				SettingsStore.touch_move = _get_dpad_dir(de.position, _move_origin)
			else:
				var d := de.position - _move_origin
				if d.length() > mr:
					d = d.normalized() * mr
				_move_knob = d
				SettingsStore.touch_move = Vector2.ZERO if d.length() < 8.0 else d / mr
			get_viewport().set_input_as_handled()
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
			get_viewport().set_input_as_handled()
			queue_redraw()

func _draw() -> void:
	var op := clampf(SettingsStore.touch_opacity, 0.35, 1.0)
	var mc := _move_origin if (_move_touch_id != -1 and SettingsStore.mobile_control_style == "joystick") else _get_move_center()
	var mr := _get_move_radius()
	var ms := _placement_scale("moveStick")

	# Left movement control
	if SettingsStore.mobile_control_style == "dpad":
		_draw_dpad(mc, op, ms)
	else:
		draw_circle(mc, mr, Color(10.0/255.0, 15.0/255.0, 28.0/255.0, 0.42 * op))
		draw_arc(mc, mr, 0.0, TAU, 32, Color(148.0/255.0, 163.0/255.0, 184.0/255.0, (0.72 if _move_touch_id != -1 else 0.38) * op), 2.5)
		var kpos := mc + _move_knob
		var kr := 24.0 * ms
		draw_circle(kpos, kr, Color(56.0/255.0, 189.0/255.0, 248.0/255.0, (0.52 if _move_touch_id != -1 else 0.28) * op))
		draw_arc(kpos, kr, 0.0, TAU, 24, Color(224.0/255.0, 242.0/255.0, 254.0/255.0, 0.78 * op), 2.0)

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

func _draw_dpad(c: Vector2, op: float, sc: float) -> void:
	var mv := SettingsStore.touch_move
	var off := 34.0 * sc
	var btn_r := 22.0 * sc
	var dirs := [
		{"o": Vector2(0, -off), "lbl": "▲", "on": mv.y < -0.3},
		{"o": Vector2(0, off),  "lbl": "▼", "on": mv.y > 0.3},
		{"o": Vector2(-off, 0), "lbl": "◀", "on": mv.x < -0.3},
		{"o": Vector2(off, 0),  "lbl": "▶", "on": mv.x > 0.3},
	]
	draw_circle(c, 58.0 * sc, Color(10.0/255.0, 15.0/255.0, 28.0/255.0, 0.36 * op))
	for d in dirs:
		var p: Vector2 = c + d["o"]
		var on: bool = bool(d["on"])
		var bg := Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.52 * op) if on else Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.65 * op)
		var bd := Color(186.0/255.0, 230.0/255.0, 253.0/255.0, 0.9 * op) if on else Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.45 * op)
		draw_circle(p, btn_r, bg)
		draw_arc(p, btn_r, 0.0, TAU, 20, bd, 2.0)
		var lbl: String = str(d["lbl"])
		var tw := SpriteAtlas.font_inter_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(SpriteAtlas.font_inter_black, p + Vector2(-tw * 0.5, 5.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.92 * op))
