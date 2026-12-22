class_name StoryHud
extends Control
## Diegetic minimal HUD for Aether Arcade's "Shattered Meridian" story & objectives:
##  - Top-left compact Objective Tracker pill (auto-updates, pulses gold on phase advance).
##  - Bottom-center non-blocking Radio/Chronicle Transmission strip (auto-fades in 3.8s).

var _accent: Color = AetherTheme.CYAN
var _obj_pill: PanelContainer
var _obj_act_lbl: Label
var _obj_text_lbl: Label
var _last_obj_key: String = ""

var _tx_wrap: CenterContainer
var _tx_card: PanelContainer
var _tx_emblem: Label
var _tx_speaker: Label
var _tx_line: Label
var _tx_tween: Tween = null
var _tx_queue: Array[Dictionary] = []
var _tx_showing: bool = false

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_objective_pill()
	_build_transmission_bar()
	StoryDirector.transmission_triggered.connect(_on_transmission)

func setup_realm(game_id: String, accent: Color) -> void:
	_accent = accent
	var st := StoryDirector.get_story(game_id)
	_obj_act_lbl.text = str(st.get("act", "MISSION")).to_upper()
	_obj_act_lbl.add_theme_color_override("font_color", accent)
	_obj_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 22.0/255.0, 0.78), Color(accent.r, accent.g, accent.b, 0.55), 1, 10, 12, 5))
	_last_obj_key = ""

func _build_objective_pill() -> void:
	_obj_pill = PanelContainer.new()
	_obj_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_obj_pill.offset_top = 56
	_obj_pill.offset_right = -14
	_obj_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_obj_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 22.0/255.0, 0.78), Color(0.22, 0.74, 0.97, 0.55), 1, 10, 12, 5))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_act_lbl = AetherTheme.make_label("ACT I", 9, _accent, "extrabold", HORIZONTAL_ALIGNMENT_RIGHT)
	_obj_text_lbl = AetherTheme.make_label("◆ OBJECTIVE", 11, Color("#f8fafc"), "black", HORIZONTAL_ALIGNMENT_RIGHT)
	vb.add_child(_obj_act_lbl)
	vb.add_child(_obj_text_lbl)
	_obj_pill.add_child(vb)
	add_child(_obj_pill)

func _build_transmission_bar() -> void:
	_tx_wrap = CenterContainer.new()
	_tx_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_tx_wrap.offset_top = -94
	_tx_wrap.offset_bottom = -18
	_tx_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tx_wrap.visible = false
	_tx_wrap.modulate = Color(1, 1, 1, 0)

	_tx_card = PanelContainer.new()
	_tx_card.custom_minimum_size = Vector2(460, 0)
	_tx_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tx_card.add_theme_stylebox_override("panel", AetherTheme.box(Color(8.0/255.0, 12.0/255.0, 26.0/255.0, 0.90), AetherTheme.GOLD, 1, 14, 14, 9, 0.65, 18))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var crest := PanelContainer.new()
	crest.custom_minimum_size = Vector2(36, 36)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.add_theme_stylebox_override("panel", AetherTheme.box(Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.16), AetherTheme.GOLD, 1, 999, 0, 0))
	_tx_emblem = AetherTheme.make_label("V", 16, AetherTheme.GOLD, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_tx_emblem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest.add_child(_tx_emblem)
	row.add_child(crest)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tx_speaker = AetherTheme.make_label("VAELEN • TRANSMISSION", 9, AetherTheme.GOLD, "extrabold")
	_tx_line = AetherTheme.make_label("", 12, Color("#f1f5f9"), "semibold")
	_tx_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tx_line.custom_minimum_size = Vector2(360, 0)
	col.add_child(_tx_speaker)
	col.add_child(_tx_line)
	row.add_child(col)

	_tx_card.add_child(row)
	_tx_wrap.add_child(_tx_card)
	add_child(_tx_wrap)

func set_objective(text: String, phase_key: String = "", show_pill: bool = true) -> void:
	_obj_pill.visible = show_pill
	if not show_pill:
		return
	var next_txt := "◆ " + text
	if _obj_text_lbl.text != next_txt:
		_obj_text_lbl.text = next_txt
	if not phase_key.is_empty() and phase_key != _last_obj_key:
		var was_empty := _last_obj_key.is_empty()
		_last_obj_key = phase_key
		if not was_empty:
			_obj_pill.pivot_offset = _obj_pill.size * 0.5
			var tw := create_tween()
			tw.tween_property(_obj_pill, "scale", Vector2(1.08, 1.08), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_obj_pill, "scale", Vector2.ONE, 0.22)

func _on_transmission(speaker: String, emblem: String, text: String, accent: Color) -> void:
	_tx_queue.append({"speaker": speaker, "emblem": emblem, "text": text, "accent": accent})
	if not _tx_showing:
		_play_next_transmission()

func _play_next_transmission() -> void:
	if _tx_queue.is_empty():
		_tx_showing = false
		return
	_tx_showing = true
	var item: Dictionary = _tx_queue.pop_front()
	var ac: Color = item["accent"]
	_tx_emblem.text = str(item["emblem"])
	_tx_emblem.add_theme_color_override("font_color", ac)
	_tx_speaker.text = "%s  •  CHRONO-LINK" % str(item["speaker"]).to_upper()
	_tx_speaker.add_theme_color_override("font_color", ac)
	_tx_line.text = str(item["text"])
	_tx_card.add_theme_stylebox_override("panel", AetherTheme.box(Color(8.0/255.0, 12.0/255.0, 26.0/255.0, 0.90), Color(ac.r, ac.g, ac.b, 0.78), 1, 14, 14, 9, 0.65, 18))
	_tx_wrap.visible = true
	if _tx_tween != null:
		_tx_tween.kill()
	_tx_wrap.modulate = Color(1, 1, 1, 0)
	_tx_tween = create_tween()
	_tx_tween.tween_property(_tx_wrap, "modulate:a", 1.0, 0.24)
	_tx_tween.tween_interval(3.4)
	_tx_tween.tween_property(_tx_wrap, "modulate:a", 0.0, 0.35)
	_tx_tween.tween_callback(func() -> void:
		_tx_wrap.visible = false
		_play_next_transmission()
	)

func clear_transmissions() -> void:
	_tx_queue.clear()
	_tx_showing = false
	if _tx_tween != null:
		_tx_tween.kill()
	if _tx_wrap != null:
		_tx_wrap.visible = false

func _exit_tree() -> void:
	if StoryDirector != null and StoryDirector.transmission_triggered.is_connected(_on_transmission):
		StoryDirector.transmission_triggered.disconnect(_on_transmission)
