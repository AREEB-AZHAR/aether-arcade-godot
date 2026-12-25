class_name BoonDraftModal
extends ColorRect
## Fast 1-tap / [1][2][3] Boon Draft overlay shared across realms.
## Highlights Synergy Duo-completers with a golden banner so players feel the
## thrill of assembling broken builds inside every 60-90s run.

signal boon_picked(boon_id: String)

var _choices: Array[Dictionary] = []
var _title_lbl: Label
var _sub_lbl: Label
var _row: HBoxContainer

func _ready() -> void:
	color = Color(5.0 / 255.0, 6.0 / 255.0, 16.0 / 255.0, 0.80)
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var cc := CenterContainer.new()
	AetherTheme.fill_parent(cc)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	_title_lbl = AetherTheme.make_label("FORGE YOUR BUILD", 20, Color("#fde047"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_lbl = AetherTheme.make_label("Pick 1 Boon • Pair matching tags for a Duo Evolution", 11, AetherTheme.TEXT_SEC, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	vb.add_child(_title_lbl)
	vb.add_child(_sub_lbl)
	vb.add_child(_row)
	cc.add_child(vb)
	add_child(cc)

func open_draft(choices: Array[Dictionary], header: String = "CHOOSE A BOON", sub: String = "Pair matching tags for a Duo Evolution!") -> void:
	_choices = choices
	_title_lbl.text = header
	_sub_lbl.text = sub
	for c in _row.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var cw := clampf((vp.x - 96.0) / 3.0, 150.0, 212.0)
	for i in range(choices.size()):
		var b: Dictionary = choices[i]
		var col := Color(str(b.get("col", "#38bdf8")))
		var duo_txt := str(b.get("completes_evo", ""))
		var has_duo := not duo_txt.is_empty()
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(cw, 164)
		card.add_theme_stylebox_override("panel", AetherTheme.box(
			Color(16.0 / 255.0, 12.0 / 255.0, 30.0 / 255.0, 0.96),
			AetherTheme.GOLD if has_duo else col,
			2, 14, 12, 10, 0.80, 20
		))
		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 6)

		var tag_txt := str(b.get("tag", "BOON"))
		var st_n := int(b.get("stack_next", 0))
		if st_n > 1:
			tag_txt += "  LV.%d" % st_n
		cvb.add_child(AetherTheme.make_label(tag_txt, 9, col, "black", HORIZONTAL_ALIGNMENT_CENTER))
		cvb.add_child(AetherTheme.make_label(str(b.get("name", "")), 14, Color.WHITE, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
		if has_duo:
			var dp := PanelContainer.new()
			dp.add_theme_stylebox_override("panel", AetherTheme.box(Color(0.98, 0.75, 0.14, 0.22), AetherTheme.GOLD, 1, 8, 6, 2))
			dp.add_child(AetherTheme.make_label(duo_txt, 9, Color("#fde047"), "black", HORIZONTAL_ALIGNMENT_CENTER))
			cvb.add_child(dp)
		var dl := AetherTheme.make_label(str(b.get("desc", "")), 10, AetherTheme.TEXT_SEC, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cvb.add_child(dl)
		var btn := AetherTheme.make_button("[%d] PICK" % (i + 1), "primary" if has_duo else "accent", "sm", AetherTheme.GOLD if has_duo else col)
		btn.focus_mode = Control.FOCUS_NONE
		var bid := str(b["id"])
		btn.pressed.connect(func() -> void: _select_id(bid))
		cvb.add_child(btn)
		card.add_child(cvb)
		_row.add_child(card)
	visible = true

func handle_key(keycode: int) -> bool:
	if not visible:
		return false
	var idx := -1
	if keycode == KEY_1: idx = 0
	elif keycode == KEY_2: idx = 1
	elif keycode == KEY_3: idx = 2
	if idx >= 0 and idx < _choices.size():
		_select_id(str(_choices[idx]["id"]))
		return true
	return false

func _select_id(bid: String) -> void:
	visible = false
	AudioFX.play("overdrive_pop", 1.12, -1.5)
	CombatJuice.trigger_haptic("tap")
	boon_picked.emit(bid)
