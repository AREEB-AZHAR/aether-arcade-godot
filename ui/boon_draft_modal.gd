class_name BoonDraftModal
extends ColorRect
## AAA Tarot-style 1-tap / [1][2][3] Boon Draft overlay backed by res://ui/boon_draft_modal.tscn.
## Large readable typography (14px-18px), big 56px emblem medallions & glowing Duo ribbons.

signal boon_picked(boon_id: String)

const SCENE_PATH: String = "res://ui/boon_draft_modal.tscn"
const TAG_ICONS := {
	"STORM": "⚡",
	"EMBER": "🔥",
	"PHANTOM": "💫",
	"BLOOD": "🩸",
	"FROST": "❄",
	"VOID": "🌀",
}

var _choices: Array[Dictionary] = []

@onready var _badge_lbl: Label = get_node_or_null("%BadgeLabel") as Label
@onready var _title_lbl: Label = get_node_or_null("%TitleLabel") as Label
@onready var _sub_lbl: Label = get_node_or_null("%SubLabel") as Label
@onready var _row: HBoxContainer = get_node_or_null("%CardsRow") as HBoxContainer
@onready var _hint_lbl: Label = get_node_or_null("%HintLabel") as Label

static func create() -> BoonDraftModal:
	var ps := load(SCENE_PATH) as PackedScene
	if ps != null:
		return ps.instantiate() as BoonDraftModal
	return BoonDraftModal.new()

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if _row == null:
		_build_fallback_nodes()
	if _hint_lbl != null:
		_hint_lbl.visible = not SettingsStore.is_mobile_platform()

func _build_fallback_nodes() -> void:
	color = Color(5.0 / 255.0, 6.0 / 255.0, 16.0 / 255.0, 0.88)
	var cc := CenterContainer.new()
	AetherTheme.fill_parent(cc)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	_title_lbl = AetherTheme.make_label("CHOOSE YOUR BLESSING", 28, AetherTheme.CREAM, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_lbl = AetherTheme.make_label("Tap a card • Pair matching tags to evolve", 14, AetherTheme.TEXT_SEC, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 16)
	vb.add_child(_title_lbl)
	vb.add_child(_sub_lbl)
	vb.add_child(_row)
	cc.add_child(vb)
	add_child(cc)

func open_draft(choices: Array[Dictionary], header: String = "CHOOSE A BOON", sub: String = "Pair matching tags to evolve") -> void:
	_choices = choices
	if _badge_lbl != null:
		_badge_lbl.text = "✦ " + header.to_upper()
	if _title_lbl != null:
		_title_lbl.text = "CHOOSE YOUR BLESSING"
	if _sub_lbl != null:
		_sub_lbl.text = sub if sub.length() <= 54 else "Pair matching tags for a Golden Duo Evolution"
	for c in _row.get_children():
		c.queue_free()

	var vp := get_viewport().get_visible_rect().size
	var cw := clampf((vp.x - 84.0) / 3.0, 176.0, 276.0)
	var ch := clampf(vp.y * 0.50, 224.0, 296.0)

	for i in range(choices.size()):
		var b: Dictionary = choices[i]
		var col := Color(str(b.get("col", "#38bdf8")))
		var duo_txt := str(b.get("completes_evo", ""))
		var has_duo := not duo_txt.is_empty()
		var accent := AetherTheme.GOLD if has_duo else col
		var tag_raw := str(b.get("tag", "BOON"))
		var icon := str(TAG_ICONS.get(tag_raw, "✦"))
		var st_n := int(b.get("stack_next", 0))

		var card := Button.new()
		card.custom_minimum_size = Vector2(cw, ch)
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var bg_norm := Color(20.0/255.0, 15.0/255.0, 38.0/255.0, 0.97) if has_duo else Color(11.0/255.0, 15.0/255.0, 32.0/255.0, 0.97)
		var bg_hov := Color(30.0/255.0, 24.0/255.0, 52.0/255.0, 0.99) if has_duo else Color(18.0/255.0, 25.0/255.0, 50.0/255.0, 0.99)
		var sb_n := AetherTheme.box(bg_norm, accent, 2, 18, 0, 0, 0.72, 26)
		sb_n.shadow_color = Color(accent.r, accent.g, accent.b, 0.38 if has_duo else 0.20)
		var sb_h := AetherTheme.box(bg_hov, accent.lightened(0.2), 3, 18, 0, 0, 0.85, 32)
		sb_h.shadow_color = Color(accent.r, accent.g, accent.b, 0.55)
		var sb_p := AetherTheme.box(bg_norm.darkened(0.15), AetherTheme.GOLD_BRIGHT, 3, 18, 0, 0)
		card.add_theme_stylebox_override("normal", sb_n)
		card.add_theme_stylebox_override("hover", sb_h)
		card.add_theme_stylebox_override("pressed", sb_p)

		var root := VBoxContainer.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_theme_constant_override("separation", 0)
		card.add_child(root)

		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(0, 5)
		bar.color = accent
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)

		var pad := MarginContainer.new()
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 16)
		pad.add_theme_constant_override("margin_right", 16)
		pad.add_theme_constant_override("margin_top", 14)
		pad.add_theme_constant_override("margin_bottom", 14)
		root.add_child(pad)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_theme_constant_override("separation", 8)
		pad.add_child(cvb)

		var med_wrap := CenterContainer.new()
		med_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var med := PanelContainer.new()
		med.custom_minimum_size = Vector2(56, 56)
		med.mouse_filter = Control.MOUSE_FILTER_IGNORE
		med.add_theme_stylebox_override("panel", AetherTheme.box(Color(accent.r, accent.g, accent.b, 0.22), accent, 2, 999, 0, 0))
		var ic_l := AetherTheme.make_label(icon, 26, accent.lightened(0.25), "black", HORIZONTAL_ALIGNMENT_CENTER)
		ic_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ic_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		med.add_child(ic_l)
		med_wrap.add_child(med)
		cvb.add_child(med_wrap)

		var tag_txt := "%s%s" % [tag_raw, ("  LV.%d" % st_n) if st_n > 1 else ""]
		var tag_l := AetherTheme.make_label(tag_txt, 12, col, "black", HORIZONTAL_ALIGNMENT_CENTER)
		tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(tag_l)

		var name_l := AetherTheme.make_label(str(b.get("name", "")).to_upper(), 18, Color.WHITE, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(name_l)

		if has_duo:
			var dp := PanelContainer.new()
			dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dp.add_theme_stylebox_override("panel", AetherTheme.box(Color(0.98, 0.75, 0.14, 0.26), AetherTheme.GOLD, 2, 999, 10, 4))
			var dpl := AetherTheme.make_label(duo_txt, 12, Color("#fef08a"), "black", HORIZONTAL_ALIGNMENT_CENTER)
			dpl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dp.add_child(dpl)
			cvb.add_child(dp)

		var dl := AetherTheme.make_label(str(b.get("desc", "")), 13, AetherTheme.TEXT_MAIN, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(dl)

		var k_txt := "TAP TO PICK" if SettingsStore.is_mobile_platform() else ("[%d] SELECT" % (i + 1))
		var kl := AetherTheme.make_label(k_txt, 12, accent.lightened(0.15), "black", HORIZONTAL_ALIGNMENT_CENTER)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(kl)

		var bid := str(b["id"])
		card.pressed.connect(func() -> void: _select_id(bid))
		_row.add_child(card)

		if SettingsStore.allow_ui_animations():
			card.modulate.a = 0.0
			card.pivot_offset = Vector2(cw * 0.5, ch * 0.5)
			card.scale = Vector2(0.88, 0.88)
			var tw := create_tween().set_parallel(true)
			tw.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(float(i) * 0.05)
			tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_delay(float(i) * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
