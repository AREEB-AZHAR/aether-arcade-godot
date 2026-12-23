class_name StoryHud
extends Control
## Minimalist cinema HUD (Sekiro / Dead Cells / Katana ZERO style):
##  - 1.8s live-world Entry Title Card (hairline rule + title + 3-word goal).
##  - 2.2s non-blocking Boss Intro Strip (boss name + epithet, zero pause).
##  - Ultra-slim top-right counter chip shown ONLY while a phase-1 count is active.

var _accent: Color = AetherTheme.CYAN
var _chip: PanelContainer
var _chip_lbl: Label
var _entry_wrap: CenterContainer
var _entry_title: Label
var _entry_goal: Label
var _entry_rule: ColorRect
var _entry_tw: Tween = null
var _boss_wrap: CenterContainer
var _boss_name_lbl: Label
var _boss_ep_lbl: Label
var _boss_rule_t: ColorRect
var _boss_rule_b: ColorRect
var _boss_tw: Tween = null
var _last_phase: String = ""
var _shown_entry_for: String = ""
var _shown_boss_key: String = ""

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_chip()
	_build_entry_card()
	_build_boss_strip()

func _build_chip() -> void:
	_chip = PanelContainer.new()
	_chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_chip.offset_top = 56
	_chip.offset_right = -14
	_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_chip.visible = false
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 22.0/255.0, 0.72), Color(1, 1, 1, 0.16), 1, 8, 10, 4))
	_chip_lbl = AetherTheme.make_label("", 10, Color("#f1f5f9"), "extrabold", HORIZONTAL_ALIGNMENT_RIGHT)
	_chip.add_child(_chip_lbl)
	add_child(_chip)

func _build_entry_card() -> void:
	_entry_wrap = CenterContainer.new()
	_entry_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_entry_wrap.offset_top = 86
	_entry_wrap.visible = false
	_entry_wrap.modulate = Color(1, 1, 1, 0)
	_entry_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_title = AetherTheme.make_label("", 22, Color("#f8fafc"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_entry_rule = ColorRect.new()
	_entry_rule.custom_minimum_size = Vector2(180, 1.5)
	_entry_rule.color = _accent
	_entry_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_entry_goal = AetherTheme.make_label("", 11, _accent, "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_entry_title)
	vb.add_child(_entry_rule)
	vb.add_child(_entry_goal)
	_entry_wrap.add_child(vb)
	add_child(_entry_wrap)

func _build_boss_strip() -> void:
	_boss_wrap = CenterContainer.new()
	_boss_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_wrap.offset_top = 112
	_boss_wrap.visible = false
	_boss_wrap.modulate = Color(1, 1, 1, 0)
	_boss_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := PanelContainer.new()
	bg.custom_minimum_size = Vector2(440, 0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", AetherTheme.box(Color(4.0/255.0, 5.0/255.0, 12.0/255.0, 0.72), Color.TRANSPARENT, 0, 0, 28, 10))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_rule_t = ColorRect.new(); _boss_rule_t.custom_minimum_size = Vector2(360, 1.0); _boss_rule_t.color = _accent
	_boss_name_lbl = AetherTheme.make_label("", 20, Color("#f8fafc"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_boss_ep_lbl = AetherTheme.make_label("", 11, AetherTheme.TEXT_SEC, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
	_boss_rule_b = ColorRect.new(); _boss_rule_b.custom_minimum_size = Vector2(360, 1.0); _boss_rule_b.color = _accent
	vb.add_child(_boss_rule_t)
	vb.add_child(_boss_name_lbl)
	vb.add_child(_boss_ep_lbl)
	vb.add_child(_boss_rule_b)
	bg.add_child(vb)
	_boss_wrap.add_child(bg)
	add_child(_boss_wrap)

func setup_realm(game_id: String, accent: Color) -> void:
	_accent = accent
	_last_phase = ""
	_shown_entry_for = ""
	_shown_boss_key = ""
	_chip.visible = false
	_entry_rule.color = accent
	_entry_goal.add_theme_color_override("font_color", accent)
	_boss_rule_t.color = Color(accent.r, accent.g, accent.b, 0.75)
	_boss_rule_b.color = Color(accent.r, accent.g, accent.b, 0.75)
	_boss_ep_lbl.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.90))

func trigger_entry(game_id: String, title: String) -> void:
	if _shown_entry_for == game_id:
		return
	_shown_entry_for = game_id
	_entry_title.text = title.to_upper()
	_entry_goal.text = StoryDirector.get_entry_goal(game_id)
	_entry_wrap.visible = true
	if _entry_tw != null: _entry_tw.kill()
	_entry_wrap.modulate = Color(1, 1, 1, 0)
	_entry_tw = create_tween()
	_entry_tw.tween_property(_entry_wrap, "modulate:a", 1.0, 0.25)
	_entry_tw.tween_interval(1.4)
	_entry_tw.tween_property(_entry_wrap, "modulate:a", 0.0, 0.40)
	_entry_tw.tween_callback(func() -> void: _entry_wrap.visible = false)

func trigger_boss(boss_key: String, boss_name: String, epithet: String) -> void:
	if _shown_boss_key == boss_key:
		return
	_shown_boss_key = boss_key
	_boss_name_lbl.text = boss_name.to_upper()
	_boss_ep_lbl.text = epithet
	_boss_wrap.visible = true
	if _boss_tw != null: _boss_tw.kill()
	_boss_wrap.modulate = Color(1, 1, 1, 0)
	_boss_tw = create_tween()
	_boss_tw.tween_property(_boss_wrap, "modulate:a", 1.0, 0.28)
	_boss_tw.tween_interval(1.8)
	_boss_tw.tween_property(_boss_wrap, "modulate:a", 0.0, 0.45)
	_boss_tw.tween_callback(func() -> void: _boss_wrap.visible = false)

func set_objective(text: String, phase_key: String = "", show_chip: bool = true) -> void:
	_chip.visible = show_chip and not text.is_empty()
	if not _chip.visible:
		return
	if _chip_lbl.text != text:
		_chip_lbl.text = text
	if not phase_key.is_empty() and phase_key != _last_phase:
		_last_phase = phase_key

func clear_transmissions() -> void:
	_shown_entry_for = ""
	_shown_boss_key = ""
	if _entry_tw != null: _entry_tw.kill()
	if _boss_tw != null: _boss_tw.kill()
	if _entry_wrap != null: _entry_wrap.visible = false
	if _boss_wrap != null: _boss_wrap.visible = false
