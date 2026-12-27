class_name SettingsModal
extends Control
## Clean 3-Tab Settings & Controls modal (v1.7.0) backed by editable res://ui/settings_modal.tscn:
##   Tab 0 ("general"):  Player Game ID, Audio, Haptics & Gameplay Assists
##   Tab 1 ("graphics"): Quality, Parallax, Effects, UI Animations, FPS, Screen Shake & UI Scale
##   Tab 2 ("controls"): Touch Controls, Style, Opacity, Custom Touch Layout & Desktop Keybinds

signal closed

var initial_game_id: String = "runeslinger"
var _active_tab: String = "general"
var _active_game: String = "runeslinger"
var _listening_action: String = ""
var _status_lbl: Label

@onready var _modal_card: PanelContainer = %ModalCard
@onready var _close_btn: Button = %CloseButton
@onready var _tab_general: Button = %TabGeneral
@onready var _tab_graphics: Button = %TabGraphics
@onready var _tab_controls: Button = %TabControls
@onready var _scroll: ScrollContainer = %Scroll
@onready var _card_vb: VBoxContainer = %ContentVBox

func _ready() -> void:
	_active_game = initial_game_id
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_close_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
	)
	_tab_general.pressed.connect(func() -> void: _switch_tab("general"))
	_tab_graphics.pressed.connect(func() -> void: _switch_tab("graphics"))
	_tab_controls.pressed.connect(func() -> void: _switch_tab("controls"))
	TouchScroller.attach(_scroll, false)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_rebuild_content()

func _switch_tab(t: String) -> void:
	if _active_tab == t:
		return
	AudioFX.play("ui_click")
	_active_tab = t
	_listening_action = ""
	_scroll.scroll_vertical = 0
	_rebuild_content()

func _fit_to_viewport() -> void:
	var vp := get_viewport().get_visible_rect().size
	var w := clampf(vp.x - 36.0, 320.0, 840.0)
	var h := clampf(vp.y - 36.0, 300.0, 610.0)
	_modal_card.custom_minimum_size = Vector2(w, h)

func _section() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_SECTION, Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.20), 1, 14, 16, 14))
	return p

func _style_tabs() -> void:
	var tmap := {"general": _tab_general, "graphics": _tab_graphics, "controls": _tab_controls}
	for k in tmap.keys():
		var b: Button = tmap[k]
		var on := (str(k) == _active_tab)
		var st := AetherTheme.box(
			Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.24) if on else Color(14.0/255.0, 20.0/255.0, 38.0/255.0, 0.88),
			AetherTheme.GOLD if on else Color(1, 1, 1, 0.14), 2 if on else 1, 12, 12, 8
		)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st)
		b.add_theme_color_override("font_color", AetherTheme.GOLD_BRIGHT if on else AetherTheme.TEXT_SEC)

func _rebuild_content() -> void:
	_style_tabs()
	for c in _card_vb.get_children():
		c.queue_free()

	if _active_tab == "general":
		_build_general_tab()
	elif _active_tab == "graphics":
		_build_graphics_tab()
	else:
		_build_controls_tab()
	_set_touch_pass(_card_vb)

func _build_general_tab() -> void:
	# Player Game ID
	var s_name := _section()
	var nvb := VBoxContainer.new()
	nvb.add_theme_constant_override("separation", 8)
	nvb.add_child(AetherTheme.make_label("Player Game ID", 16, Color.WHITE, "bold"))
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", 10)
	var ninput := LineEdit.new()
	ninput.text = SettingsStore.player_name
	ninput.placeholder_text = "Enter Game ID (2–20 chars)"
	ninput.max_length = 20
	ninput.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ninput.custom_minimum_size = Vector2(0, 44)
	ninput.add_theme_font_size_override("font_size", 15)
	ninput.add_theme_stylebox_override("normal", AetherTheme.box(Color("#080c18"), AetherTheme.BORDER_GLASS, 1, 10, 12, 8))
	ninput.add_theme_stylebox_override("focus", AetherTheme.box(Color("#080c18"), AetherTheme.GOLD, 2, 10, 12, 8))
	nrow.add_child(ninput)
	var save_btn := AetherTheme.make_button("SAVE", "primary", "sm")
	save_btn.custom_minimum_size = Vector2(96, 44)
	nrow.add_child(save_btn)
	_status_lbl = AetherTheme.make_label("", 13, AetherTheme.EMERALD, "bold")
	nrow.add_child(_status_lbl)
	save_btn.pressed.connect(func() -> void:
		var clean := SettingsStore.sanitize_player_name(ninput.text)
		if clean.length() < 2:
			_status_lbl.text = "Min 2 chars"
			_status_lbl.add_theme_color_override("font_color", AetherTheme.CRIMSON)
		else:
			SettingsStore.set_player_name(clean)
			LeaderboardService.sync_player_name(clean)
			_status_lbl.text = "Saved!"
			_status_lbl.add_theme_color_override("font_color", AetherTheme.EMERALD)
	)
	nvb.add_child(nrow)
	s_name.add_child(nvb)
	_card_vb.add_child(s_name)

	_add_toggle("Music", "Realm soundtracks & boss crossfades", SettingsStore.music_enabled, func(v: bool) -> void: SettingsStore.set_music_enabled(v))
	_add_toggle("Sound Effects (SFX)", "Combat hits, parries, blasts & chimes", SettingsStore.sfx_enabled, func(v: bool) -> void:
		SettingsStore.set_sfx_enabled(v)
		if v:
			AudioFX.play("ui_click")
	)
	_add_toggle("Haptic Feedback", "Phone vibration on hits, crits & dashes", SettingsStore.haptics_enabled, func(v: bool) -> void:
		SettingsStore.set_haptics_enabled(v)
		if v:
			CombatJuice.trigger_haptic("test", true)
	)
	_add_toggle("Show Enemy Range", "Display guard aggro circles & sight cones", SettingsStore.show_enemy_range, func(v: bool) -> void: SettingsStore.set_show_enemy_range(v))
	_add_toggle("Show FPS Counter", "Display live frame rate in-game", SettingsStore.show_fps_counter, func(v: bool) -> void: SettingsStore.set_show_fps_counter(v))

func _build_graphics_tab() -> void:
	_add_chip_section("Graphics Quality", "Rendering tier for smooth 60 FPS", [
		["auto", "Auto"], ["low", "Low"], ["balanced", "Balanced"], ["high", "High"],
	], SettingsStore.graphics_quality, func(val: String) -> void:
		SettingsStore.set_graphics_quality(val)
		_rebuild_content()
	)
	_add_chip_section("Background Parallax", "Layered sky & world motion", [
		["full", "Full"], ["reduced", "Reduced"], ["static", "Static"],
	], SettingsStore.parallax_motion, func(val: String) -> void:
		SettingsStore.set_parallax_motion(val)
		_rebuild_content()
	)
	_add_chip_section("Combat Particles", "Spell bursts, sparks & shockwaves", [
		["full", "Full"], ["reduced", "Reduced"], ["minimal", "Minimal"],
	], SettingsStore.effects_level, func(val: String) -> void:
		SettingsStore.set_effects_level(val)
		_rebuild_content()
	)
	_add_chip_section("UI Animations", "Hub gears & card transitions", [
		["full", "Full"], ["reduced", "Reduced"], ["off", "Off"],
	], SettingsStore.ui_animations, func(val: String) -> void:
		SettingsStore.set_ui_animations(val)
		_rebuild_content()
	)
	_add_chip_section("Target Frame Rate", "Cap FPS on mobile to save battery", [
		["auto", "Auto"], ["30", "30 FPS"], ["60", "60 FPS"],
	], SettingsStore.target_fps, func(val: String) -> void:
		SettingsStore.set_target_fps(val)
		_rebuild_content()
	)
	_add_toggle("Screen Shake & Hit Flash", "Camera trauma shake & impact flashes", SettingsStore.screen_shake, func(v: bool) -> void: SettingsStore.set_screen_shake(v))
	_add_chip_section("UI Zoom", "Auto fits every screen without clipping", [
		["auto", "Auto"], ["100", "100%"], ["120", "112%"], ["135", "120%"],
	], SettingsStore.ui_scale_mode, func(val: String) -> void:
		SettingsStore.set_ui_scale_mode(val)
		call_deferred("_fit_to_viewport")
		_rebuild_content()
	)

func _build_controls_tab() -> void:
	_add_chip_section("On-Screen Touch Controls", "Virtual stick & action buttons in combat", [
		["auto", "Auto"], ["on", "Always On"], ["off", "Off"],
	], SettingsStore.touch_controls_mode, func(val: String) -> void:
		SettingsStore.set_touch_controls_mode(val)
		_rebuild_content()
	)
	_add_chip_section("Movement Stick Style", "Floating thumbstick or 4-way D-Pad", [
		["joystick", "Joystick"], ["dpad", "D-Pad"],
	], SettingsStore.mobile_control_style, func(val: String) -> void:
		SettingsStore.set_mobile_control_style(val)
		_rebuild_content()
	)
	_add_toggle("Mobile Aim Assist", "Auto-lock visible enemies when tapping Shoot", SettingsStore.aim_assist, func(v: bool) -> void: SettingsStore.set_aim_assist(v))

	var names := {"runeslinger": "Runeslinger", "aether-clock": "Aether-Clock", "chrono-siege": "Chrono-Siege", "sky-forge": "Sky-Forge", "abyssal-vault": "Abyssal", "cinder-rail": "Cinder-Rail", "rift-blade": "Rift-Blade", "astral-survivor": "Astral"}

	if SettingsStore.is_mobile_platform() or SettingsStore.touch_controls_mode == "on":
		var op_key := str(int(roundf(SettingsStore.touch_opacity * 100.0)))
		if not ["50", "75", "86", "100"].has(op_key):
			op_key = "86"
		_add_chip_section("Touch Opacity", "Visibility of virtual controls", [
			["50", "50%"], ["75", "75%"], ["86", "86%"], ["100", "100%"],
		], op_key, func(val: String) -> void:
			SettingsStore.set_touch_opacity(float(int(val)) / 100.0)
			_rebuild_content()
		)

		var s_tl := _section()
		var tlvb := VBoxContainer.new()
		tlvb.add_theme_constant_override("separation", 10)
		tlvb.add_child(AetherTheme.make_label("Custom Touch Layout", 16, Color.WHITE, "bold"))
		# HFlowContainer wraps cleanly so 8 realm chips NEVER overflow right!
		var tlflow := HFlowContainer.new()
		tlflow.add_theme_constant_override("h_separation", 8)
		tlflow.add_theme_constant_override("v_separation", 8)
		for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor"]:
			var tb := AetherTheme.make_button(names[gid], "chip_active" if _active_game == gid else "chip", "sm")
			var gc: String = gid
			tb.pressed.connect(func() -> void:
				_active_game = gc
				_rebuild_content()
			)
			tlflow.add_child(tb)
		tlvb.add_child(tlflow)
		var tlfoot := HBoxContainer.new()
		tlfoot.add_theme_constant_override("separation", 10)
		var edit_btn := AetherTheme.make_button("Customize %s Layout" % names[_active_game], "primary", "sm")
		edit_btn.pressed.connect(_open_touch_layout_editor)
		tlfoot.add_child(edit_btn)
		var rst_tl_btn := AetherTheme.make_button("Reset", "glass", "sm")
		rst_tl_btn.pressed.connect(func() -> void:
			SettingsStore.reset_touch_layout(_active_game)
		)
		tlfoot.add_child(rst_tl_btn)
		tlvb.add_child(tlfoot)
		s_tl.add_child(tlvb)
		_card_vb.add_child(s_tl)

	if not SettingsStore.is_mobile_platform():
		var s_kb := _section()
		var kvb := VBoxContainer.new()
		kvb.add_theme_constant_override("separation", 10)
		kvb.add_child(AetherTheme.make_label("Keyboard Keybinds", 16, Color.WHITE, "bold"))
		var kflow := HFlowContainer.new()
		kflow.add_theme_constant_override("h_separation", 8)
		kflow.add_theme_constant_override("v_separation", 8)
		for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor"]:
			var tb := AetherTheme.make_button(names[gid], "chip_active" if _active_game == gid else "chip", "sm")
			var gc: String = gid
			tb.pressed.connect(func() -> void:
				_active_game = gc
				_listening_action = ""
				_rebuild_content()
			)
			kflow.add_child(tb)
		kvb.add_child(kflow)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		var defs: Array = SettingsStore.GAME_KEYBIND_DEFS.get(_active_game, [])
		for d in defs:
			var act: String = str(d["action"])
			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 14.0/255.0, 26.0/255.0, 0.78), Color(1, 1, 1, 0.10), 1, 10, 12, 8))
			var h := HBoxContainer.new()
			h.add_child(AetherTheme.make_label(str(d["label"]), 13, AetherTheme.TEXT_MAIN, "semibold"))
			var rsp := Control.new()
			rsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(rsp)
			var is_l := _listening_action == act
			var k_label := "Press key..." if is_l else SettingsStore.format_key_label(SettingsStore.get_keybind(_active_game, act))
			var kbtn := AetherTheme.make_button(k_label, "accent" if is_l else "glass", "sm", AetherTheme.CYAN)
			kbtn.custom_minimum_size = Vector2(88, 38)
			kbtn.pressed.connect(func() -> void:
				_listening_action = act
				_rebuild_content()
			)
			h.add_child(kbtn)
			row.add_child(h)
			grid.add_child(row)
		kvb.add_child(grid)

		var kfoot := HBoxContainer.new()
		kfoot.add_child(AetherTheme.make_label("Click any key to rebind (Esc cancels)", 12, AetherTheme.TEXT_MUTED, "regular"))
		var fsp := Control.new()
		fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kfoot.add_child(fsp)
		var rst_btn := AetherTheme.make_button("Reset %s Keys" % names[_active_game], "glass", "sm")
		rst_btn.pressed.connect(func() -> void:
			SettingsStore.reset_keybinds(_active_game)
			_listening_action = ""
			_rebuild_content()
		)
		kfoot.add_child(rst_btn)
		kvb.add_child(kfoot)
		s_kb.add_child(kvb)
		_card_vb.add_child(s_kb)

func _set_touch_pass(node: Node) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	for ch in node.get_children():
		_set_touch_pass(ch)

func _open_touch_layout_editor() -> void:
	var ed := TouchLayoutEditor.new()
	ed.game_id = _active_game
	add_child(ed)

func _add_chip_section(title: String, sub: String, options: Array, current: String, on_pick: Callable) -> void:
	var sec := _section()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 2)
	lv.add_child(AetherTheme.make_label(title, 15, Color.WHITE, "bold"))
	lv.add_child(AetherTheme.make_label(sub, 12, AetherTheme.TEXT_MUTED, "regular"))
	hdr.add_child(lv)
	var cr := HFlowContainer.new()
	cr.add_theme_constant_override("h_separation", 8)
	cr.add_theme_constant_override("v_separation", 6)
	cr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for opt in options:
		var val: String = str(opt[0])
		var lbl: String = str(opt[1])
		var b := AetherTheme.make_button(lbl, "chip_active" if current == val else "chip", "sm")
		b.pressed.connect(func() -> void: on_pick.call(val))
		cr.add_child(b)
	hdr.add_child(cr)
	vb.add_child(hdr)
	sec.add_child(vb)
	_card_vb.add_child(sec)

func _add_toggle(title: String, sub: String, initial: bool, on_toggle: Callable) -> void:
	var sec := _section()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 2)
	lv.add_child(AetherTheme.make_label(title, 15, Color.WHITE, "bold"))
	lv.add_child(AetherTheme.make_label(sub, 12, AetherTheme.TEXT_MUTED, "regular"))
	row.add_child(lv)
	var cb := CheckButton.new()
	cb.button_pressed = initial
	cb.focus_mode = Control.FOCUS_NONE
	cb.custom_minimum_size = Vector2(64, 42)
	cb.toggled.connect(func(pressed: bool) -> void: on_toggle.call(pressed))
	row.add_child(cb)
	sec.add_child(row)
	_card_vb.add_child(sec)

func _input(event: InputEvent) -> void:
	if _listening_action.is_empty():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
			queue_free()
		return
	if event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			_listening_action = ""
		else:
			var ks := SettingsStore.keycode_to_key_string(event.keycode)
			if not ks.is_empty():
				SettingsStore.set_keybind(_active_game, _listening_action, ks)
			_listening_action = ""
		_rebuild_content()
