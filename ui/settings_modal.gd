class_name SettingsModal
extends Control
## Unified Settings & Controls modal.
## Outer modal, pinned header, and ScrollContainer live in res://ui/settings_modal.tscn;
## dynamic option sections & keybind rows populate %ContentVBox.

signal closed

var initial_game_id: String = "runeslinger"
var _active_game: String = "runeslinger"
var _listening_action: String = ""
var _status_lbl: Label

@onready var _close_btn: Button = %CloseButton
@onready var _card_vb: VBoxContainer = %ContentVBox

func _ready() -> void:
	_active_game = initial_game_id
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_close_btn.pressed.connect(func() -> void:
		closed.emit()
		queue_free()
	)
	_card_vb.add_theme_constant_override("separation", 10)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_rebuild_content()

func _fit_to_viewport() -> void:
	var vp := get_viewport().get_visible_rect().size
	var card := get_node_or_null("ModalCenter/ModalCard") as PanelContainer
	var scroll := get_node_or_null("ModalCenter/ModalCard/CardRoot/Scroll") as ScrollContainer
	if card != null:
		card.custom_minimum_size.x = minf(640.0, maxf(360.0, vp.x - 40.0))
	if scroll != null:
		scroll.custom_minimum_size = Vector2(minf(588.0, maxf(308.0, vp.x - 92.0)), clampf(vp.y - 165.0, 210.0, 500.0))
		scroll.scroll_deadzone = 14
		scroll.follow_focus = false
		var sm := scroll.get_node_or_null("ScrollMargin") as Control
		if sm != null:
			sm.mouse_filter = Control.MOUSE_FILTER_PASS
	if _card_vb != null:
		_card_vb.mouse_filter = Control.MOUSE_FILTER_PASS

func _section() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_SECTION, Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.16), 1, 14, 14, 12))
	return p

func _rebuild_content() -> void:
	for c in _card_vb.get_children():
		c.queue_free()

	# Player Game ID
	var s_name := _section()
	var nvb := VBoxContainer.new()
	nvb.add_theme_constant_override("separation", 4)
	nvb.add_child(AetherTheme.make_label("Player Game ID", 13, Color.WHITE, "bold"))
	nvb.add_child(AetherTheme.make_label("Displayed on the global Realm Leaderboards", 11, AetherTheme.TEXT_MUTED, "regular"))
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", 8)
	var ninput := LineEdit.new()
	ninput.text = SettingsStore.player_name
	ninput.placeholder_text = "Enter Game ID (2–20 chars)"
	ninput.max_length = 20
	ninput.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ninput.custom_minimum_size = Vector2(0, 38)
	ninput.add_theme_stylebox_override("normal", AetherTheme.box(Color("#080c18"), AetherTheme.BORDER_GLASS, 1, 9, 10, 6))
	ninput.add_theme_stylebox_override("focus", AetherTheme.box(Color("#080c18"), AetherTheme.GOLD, 1, 9, 10, 6))
	nrow.add_child(ninput)
	var save_btn := AetherTheme.make_button("Save Name", "primary", "sm")
	nrow.add_child(save_btn)
	_status_lbl = AetherTheme.make_label("", 11, AetherTheme.EMERALD, "bold")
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

	_add_chip_section("Graphics Quality", "Overall rendering preset for smooth gameplay", [
		["auto", "Auto"], ["low", "Performance"], ["balanced", "Balanced"], ["high", "High"],
	], SettingsStore.graphics_quality, func(val: String) -> void:
		SettingsStore.set_graphics_quality(val)
		_rebuild_content()
	)
	_add_chip_section("Background Parallax Motion", "Control layered sky & world background parallax", [
		["full", "Full"], ["reduced", "Reduced"], ["static", "Static"],
	], SettingsStore.parallax_motion, func(val: String) -> void:
		SettingsStore.set_parallax_motion(val)
		_rebuild_content()
	)
	_add_chip_section("Particle & Combat Effects", "Scale spell bursts, rings & combat particles", [
		["full", "Full"], ["reduced", "Reduced"], ["minimal", "Minimal"],
	], SettingsStore.effects_level, func(val: String) -> void:
		SettingsStore.set_effects_level(val)
		_rebuild_content()
	)
	_add_chip_section("Ambient & UI Animations", "Control rotating gears, motes & background motion", [
		["full", "Full"], ["reduced", "Reduced"], ["off", "Off"],
	], SettingsStore.ui_animations, func(val: String) -> void:
		SettingsStore.set_ui_animations(val)
		_rebuild_content()
	)
	_add_chip_section("Target Frame Rate", "Cap FPS on mobile to save battery & reduce heat", [
		["auto", "Auto"], ["30", "30 FPS"], ["60", "60 FPS"],
	], SettingsStore.target_fps, func(val: String) -> void:
		SettingsStore.set_target_fps(val)
		_rebuild_content()
	)
	_add_toggle("Screen Shake & Hit Flash", "Camera trauma shake and damage/crit screen flashes", SettingsStore.screen_shake, func(v: bool) -> void: SettingsStore.set_screen_shake(v))
	_add_chip_section("UI Scale", "Increase text & button size for phones", [
		["auto", "Auto"], ["100", "100%"], ["120", "120%"], ["135", "135%"],
	], SettingsStore.ui_scale_mode, func(val: String) -> void:
		SettingsStore.set_ui_scale_mode(val)
		call_deferred("_fit_to_viewport")
		_rebuild_content()
	)
	_add_chip_section("On-Screen Touch Controls", "Show virtual controls during gameplay", [
		["auto", "Auto"], ["on", "Always On"], ["off", "Off"],
	], SettingsStore.touch_controls_mode, func(val: String) -> void:
		SettingsStore.set_touch_controls_mode(val)
		_rebuild_content()
	)
	_add_chip_section("Mobile Movement Controls", "Choose virtual thumbstick or classic D-Pad", [
		["joystick", "Joystick"], ["dpad", "D-Pad"],
	], SettingsStore.mobile_control_style, func(val: String) -> void:
		SettingsStore.set_mobile_control_style(val)
		_rebuild_content()
	)
	_add_toggle("Show Enemy Detection Range", "Display aggro range circles & guard sight cones", SettingsStore.show_enemy_range, func(v: bool) -> void: SettingsStore.set_show_enemy_range(v))
	_add_toggle("Mobile Aim Assist", "Auto-lock onto visible enemies and magnetize aim", SettingsStore.aim_assist, func(v: bool) -> void: SettingsStore.set_aim_assist(v))
	_add_toggle("Music", "Looping atmospheric realm soundtracks", SettingsStore.music_enabled, func(v: bool) -> void: SettingsStore.set_music_enabled(v))
	_add_toggle("Sound Effects (SFX)", "Layered combat, parry, explosion & XP audio", SettingsStore.sfx_enabled, func(v: bool) -> void:
		SettingsStore.set_sfx_enabled(v)
		if v:
			AudioFX.play("ui_click")
	)
	_add_toggle("Haptic Feedback", "Phone vibration on hits, crits, parries & dashes", SettingsStore.haptics_enabled, func(v: bool) -> void:
		SettingsStore.set_haptics_enabled(v)
		if v:
			CombatJuice.trigger_haptic("test", true)
	)
	_add_toggle("Show FPS Counter", "Display live frame rate in the bottom-right corner", SettingsStore.show_fps_counter, func(v: bool) -> void: SettingsStore.set_show_fps_counter(v))

	var names := {"runeslinger": "Runeslinger", "aether-clock": "Aether-Clock", "chrono-siege": "Chrono-Siege", "sky-forge": "Sky-Forge", "abyssal-vault": "Abyssal", "cinder-rail": "Cinder-Rail", "rift-blade": "Rift-Blade", "astral-survivor": "Astral"}

	# Mobile / Touch Layout Customization Section
	if SettingsStore.is_mobile_platform() or SettingsStore.touch_controls_mode == "on":
		var op_key := str(int(roundf(SettingsStore.touch_opacity * 100.0)))
		if not ["50", "75", "86", "100"].has(op_key):
			op_key = "86"
		_add_chip_section("Touch Controls Opacity", "Adjust transparency of on-screen buttons", [
			["50", "50%"], ["75", "75%"], ["86", "86%"], ["100", "100%"],
		], op_key, func(val: String) -> void:
			SettingsStore.set_touch_opacity(float(int(val)) / 100.0)
			_rebuild_content()
		)

		var s_tl := _section()
		var tlvb := VBoxContainer.new()
		tlvb.add_theme_constant_override("separation", 8)
		var tlhdr := HBoxContainer.new()
		tlhdr.add_theme_constant_override("separation", 6)
		tlhdr.add_child(AetherTheme.make_label("Custom Touch Layout", 13, Color.WHITE, "bold"))
		var tlsp := Control.new()
		tlsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tlhdr.add_child(tlsp)
		for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor"]:
			var tb := AetherTheme.make_button(names[gid], "chip_active" if _active_game == gid else "chip", "sm")
			var gc: String = gid
			tb.pressed.connect(func() -> void:
				_active_game = gc
				_rebuild_content()
			)
			tlhdr.add_child(tb)
		tlvb.add_child(tlhdr)
		tlvb.add_child(AetherTheme.make_label("Drag & resize the virtual stick and action buttons for each realm.", 11, AetherTheme.TEXT_MUTED, "regular"))
		var tlfoot := HBoxContainer.new()
		tlfoot.add_theme_constant_override("separation", 8)
		var edit_btn := AetherTheme.make_button("Customize %s Layout" % names[_active_game], "primary", "sm")
		edit_btn.pressed.connect(_open_touch_layout_editor)
		tlfoot.add_child(edit_btn)
		var rst_tl_btn := AetherTheme.make_button("Reset Layout", "glass", "sm")
		rst_tl_btn.pressed.connect(func() -> void:
			SettingsStore.reset_touch_layout(_active_game)
		)
		tlfoot.add_child(rst_tl_btn)
		tlvb.add_child(tlfoot)
		s_tl.add_child(tlvb)
		_card_vb.add_child(s_tl)

	# Hide Keyboard Keybinds on mobile devices (Android/iOS)
	if not SettingsStore.is_mobile_platform():
		var s_kb := _section()
		var kvb := VBoxContainer.new()
		kvb.add_theme_constant_override("separation", 10)
		var khdr := HBoxContainer.new()
		khdr.add_child(AetherTheme.make_label("Keyboard Keybinds", 13, Color.WHITE, "bold"))
		var ksp := Control.new()
		ksp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		khdr.add_child(ksp)
		for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor"]:
			var tb := AetherTheme.make_button(names[gid], "chip_active" if _active_game == gid else "chip", "sm")
			var gc: String = gid
			tb.pressed.connect(func() -> void:
				_active_game = gc
				_listening_action = ""
				_rebuild_content()
			)
			khdr.add_child(tb)
		kvb.add_child(khdr)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		var defs: Array = SettingsStore.GAME_KEYBIND_DEFS.get(_active_game, [])
		for d in defs:
			var act: String = str(d["action"])
			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 14.0/255.0, 26.0/255.0, 0.7), Color(1, 1, 1, 0.08), 1, 10, 10, 6))
			var h := HBoxContainer.new()
			h.add_child(AetherTheme.make_label(str(d["label"]), 11, AetherTheme.TEXT_SEC, "semibold"))
			var rsp := Control.new()
			rsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(rsp)
			var is_l := _listening_action == act
			var k_label := "Press key..." if is_l else SettingsStore.format_key_label(SettingsStore.get_keybind(_active_game, act))
			var kbtn := AetherTheme.make_button(k_label, "accent" if is_l else "glass", "sm", AetherTheme.CYAN)
			kbtn.custom_minimum_size = Vector2(74, 0)
			kbtn.pressed.connect(func() -> void:
				_listening_action = act
				_rebuild_content()
			)
			h.add_child(kbtn)
			row.add_child(h)
			grid.add_child(row)
		kvb.add_child(grid)

		var kfoot := HBoxContainer.new()
		kfoot.add_child(AetherTheme.make_label("Click any key badge to rebind (Esc cancels)", 11, AetherTheme.TEXT_MUTED, "regular"))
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
	_set_touch_pass(_card_vb)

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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(AetherTheme.make_label(title, 13, Color.WHITE, "bold"))
	lv.add_child(AetherTheme.make_label(sub, 11, AetherTheme.TEXT_MUTED, "regular"))
	row.add_child(lv)
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 6)
	cr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for opt in options:
		var val: String = str(opt[0])
		var lbl: String = str(opt[1])
		var b := AetherTheme.make_button(lbl, "chip_active" if current == val else "chip", "sm")
		b.pressed.connect(func() -> void: on_pick.call(val))
		cr.add_child(b)
	row.add_child(cr)
	sec.add_child(row)
	_card_vb.add_child(sec)

func _add_toggle(title: String, sub: String, initial: bool, on_toggle: Callable) -> void:
	var sec := _section()
	var row := HBoxContainer.new()
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(AetherTheme.make_label(title, 13, Color.WHITE, "bold"))
	lv.add_child(AetherTheme.make_label(sub, 11, AetherTheme.TEXT_MUTED, "regular"))
	row.add_child(lv)
	var cb := CheckButton.new()
	cb.button_pressed = initial
	cb.focus_mode = Control.FOCUS_NONE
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
