class_name TouchLayoutEditor
extends Control
## Interactive full-screen touch layout customizer for mobile devices.
## Drag any control to reposition it; tap to select and resize (70% - 140%).

signal closed

var game_id: String = "runeslinger"
var _working: Dictionary = {} # control_id -> {x_pct, y_pct, scale}
var _defs: Array[Dictionary] = []
var _selected_id: String = "moveStick"
var _dragging_id: String = ""
var _drag_touch_id: int = -1
var _drag_offset: Vector2 = Vector2.ZERO

var _sel_lbl: Label
var _scale_lbl: Label

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_working()
	_build_toolbar()
	resized.connect(queue_redraw)
	queue_redraw()

func _load_working() -> void:
	_defs.clear()
	_working.clear()
	var raw_defs: Array = SettingsStore.GAME_TOUCH_DEFS.get(game_id, [])
	for d in raw_defs:
		var cid: String = str(d["id"])
		if cid == "minimap":
			continue
		_defs.append(d)
		_working[cid] = SettingsStore.get_touch_placement(game_id, cid)
	if not _defs.is_empty():
		_selected_id = str(_defs[0]["id"])

func _build_toolbar() -> void:
	var top := MarginContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", 12)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	add_child(top)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(center)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.94), AetherTheme.GOLD, 1, 14, 14, 10))
	center.add_child(bar)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	bar.add_child(vb)

	var r1 := HBoxContainer.new()
	r1.alignment = BoxContainer.ALIGNMENT_CENTER
	r1.add_theme_constant_override("separation", 10)
	var gnames := {"runeslinger": "Runeslinger", "aether-clock": "Aether-Clock", "chrono-siege": "Chrono-Siege", "sky-forge": "Sky-Forge", "abyssal-vault": "Abyssal Vault", "cinder-rail": "Cinder-Rail", "rift-blade": "Rift-Blade", "astral-survivor": "Astral Survivor"}
	r1.add_child(AetherTheme.make_label("CUSTOMIZE TOUCH LAYOUT — %s" % str(gnames.get(game_id, game_id)).to_upper(), 12, AetherTheme.GOLD, "extrabold"))
	vb.add_child(r1)

	var r2 := HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_CENTER
	r2.add_theme_constant_override("separation", 8)

	_sel_lbl = AetherTheme.make_label("Selected: Move Stick", 11, AetherTheme.TEXT_SEC, "bold")
	r2.add_child(_sel_lbl)

	var minus_btn := AetherTheme.make_button("−", "glass", "sm")
	minus_btn.custom_minimum_size = Vector2(36, 30)
	minus_btn.pressed.connect(func() -> void: _adjust_scale(-0.10))
	r2.add_child(minus_btn)

	_scale_lbl = AetherTheme.make_label("100%", 11, AetherTheme.CYAN, "black")
	_scale_lbl.custom_minimum_size = Vector2(44, 0)
	_scale_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r2.add_child(_scale_lbl)

	var plus_btn := AetherTheme.make_button("+", "glass", "sm")
	plus_btn.custom_minimum_size = Vector2(36, 30)
	plus_btn.pressed.connect(func() -> void: _adjust_scale(0.10))
	r2.add_child(plus_btn)

	var rst_btn := AetherTheme.make_button("Reset", "glass", "sm")
	rst_btn.pressed.connect(func() -> void:
		SettingsStore.reset_touch_layout(game_id)
		_load_working()
		_refresh_labels()
		queue_redraw()
	)
	r2.add_child(rst_btn)

	var save_btn := AetherTheme.make_button("Save & Close", "primary", "sm")
	save_btn.pressed.connect(func() -> void:
		SettingsStore.set_touch_layout(game_id, _working)
		closed.emit()
		queue_free()
	)
	r2.add_child(save_btn)

	vb.add_child(r2)
	_refresh_labels()

func _adjust_scale(delta_s: float) -> void:
	if not _working.has(_selected_id):
		return
	var entry: Dictionary = _working[_selected_id]
	entry["scale"] = clampf(snappedf(float(entry["scale"]) + delta_s, 0.05), 0.70, 1.40)
	_working[_selected_id] = entry
	_refresh_labels()
	queue_redraw()

func _refresh_labels() -> void:
	if _sel_lbl == null or _scale_lbl == null:
		return
	var lbl := _selected_id
	for d in _defs:
		if str(d["id"]) == _selected_id:
			lbl = str(d["label"])
			break
	_sel_lbl.text = lbl
	var sc := float(_working.get(_selected_id, {}).get("scale", 1.0))
	_scale_lbl.text = "%d%%" % int(roundf(sc * 100.0))

func _base_radius(cid: String) -> float:
	match cid:
		"moveStick": return 54.0
		"aimStick": return 43.0
		"jump", "dash", "boost", "nova", "jet", "sonar", "charge", "quake", "parry", "step": return 34.0
		"yank", "roll", "slash": return 31.0
		"trap": return 27.0
		"rewind": return 22.0
		_: return 32.0

func _control_color(cid: String) -> Color:
	match cid:
		"moveStick": return Color("#38bdf8")
		"aimStick": return Color("#fbbf24")
		"jump", "roll": return Color("#34d399")
		"dash", "boost", "jet": return Color("#38bdf8")
		"slash", "nova", "sonar": return Color("#c084fc")
		"charge": return Color("#fbbf24")
		"quake": return Color("#f97316")
		"parry": return Color("#fbbf24")
		"step": return Color("#a855f7")
		"yank": return Color("#fbbf24")
		"trap": return Color("#2dd4bf")
		"rewind": return Color("#fb7185")
		_: return Color("#cbd5e1")

func _control_pos(cid: String) -> Vector2:
	var e: Dictionary = _working.get(cid, {"x_pct": 0.5, "y_pct": 0.7})
	return Vector2(float(e["x_pct"]) * size.x, float(e["y_pct"]) * size.y)

func _control_radius(cid: String) -> float:
	var sc := float(_working.get(cid, {}).get("scale", 1.0))
	return _base_radius(cid) * sc

func _hit_test(pos: Vector2) -> String:
	var best_id := ""
	var best_d := 1e9
	for d in _defs:
		var cid: String = str(d["id"])
		var p := _control_pos(cid)
		var r := _control_radius(cid) + 14.0
		var dist := pos.distance_to(p)
		if dist <= r and dist < best_d:
			best_d = dist
			best_id = cid
	return best_id

func _move_dragged(pos: Vector2) -> void:
	if _dragging_id.is_empty() or size.x < 10.0 or size.y < 10.0:
		return
	var target := pos + _drag_offset
	var entry: Dictionary = _working[_dragging_id]
	entry["x_pct"] = clampf(target.x / size.x, 0.06, 0.94)
	entry["y_pct"] = clampf(target.y / size.y, 0.22, 0.92)
	_working[_dragging_id] = entry
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed and _drag_touch_id == -1:
			var hit := _hit_test(te.position)
			if not hit.is_empty():
				_selected_id = hit
				_dragging_id = hit
				_drag_touch_id = te.index
				_drag_offset = _control_pos(hit) - te.position
				_refresh_labels()
				queue_redraw()
				accept_event()
		elif not te.pressed and te.index == _drag_touch_id:
			_drag_touch_id = -1
			_dragging_id = ""
			accept_event()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _drag_touch_id and not _dragging_id.is_empty():
			_move_dragged(de.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _hit_test(mb.position)
				if not hit.is_empty():
					_selected_id = hit
					_dragging_id = hit
					_drag_offset = _control_pos(hit) - mb.position
					_refresh_labels()
					queue_redraw()
					accept_event()
			else:
				_dragging_id = ""
				accept_event()
	elif event is InputEventMouseMotion:
		if not _dragging_id.is_empty() and _drag_touch_id == -1:
			_move_dragged((event as InputEventMouseMotion).position)
			accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(5.0/255.0, 8.0/255.0, 18.0/255.0, 0.88))

	# Subtle placement grid
	var gc := Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.08)
	var gx := 0.0
	while gx < size.x:
		draw_line(Vector2(gx, 0.0), Vector2(gx, size.y), gc, 1.0)
		gx += 64.0
	var gy := 0.0
	while gy < size.y:
		draw_line(Vector2(0.0, gy), Vector2(size.x, gy), gc, 1.0)
		gy += 64.0

	var op := clampf(SettingsStore.touch_opacity, 0.35, 1.0)
	for d in _defs:
		var cid: String = str(d["id"])
		var lbl: String = str(d["label"]).to_upper()
		var p := _control_pos(cid)
		var r := _control_radius(cid)
		var col := _control_color(cid)
		var sel := cid == _selected_id

		draw_circle(p, r, Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.62 * op))
		draw_arc(p, r, 0.0, TAU, 32, Color(col.r, col.g, col.b, (0.98 if sel else 0.72) * op), 3.0 if sel else 2.2)
		if sel:
			draw_arc(p, r + 6.0, 0.0, TAU, 36, Color(0.98, 0.75, 0.14, 0.92), 2.0)

		var fsize := clampi(int(roundf(11.0 * float(_working[cid]["scale"]))), 9, 15)
		var tw := SpriteAtlas.font_inter_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		draw_string(SpriteAtlas.font_inter_black, p + Vector2(-tw * 0.5, fsize * 0.35), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
