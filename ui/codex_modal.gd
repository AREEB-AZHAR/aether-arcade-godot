class_name CodexModal
extends Control
## Clean Cartridge Records modal — shows personal bests, clears, and 1-line
## arcade premise for all 8 realms (zero prose filler / lore homework).

signal closed

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(4.0/255.0, 7.0/255.0, 16.0/255.0, 0.88)
	AetherTheme.fill_parent(dim)
	add_child(dim)

	var vp := get_viewport().get_visible_rect().size
	var cc := CenterContainer.new()
	AetherTheme.fill_parent(cc)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(660.0, maxf(360.0, vp.x - 40.0)), 0)
	card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, Color(1, 1, 1, 0.22), 1, 18, 22, 18, 0.88, 28))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)

	var hdr := HBoxContainer.new()
	var title_vb := VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.add_child(AetherTheme.make_label("MASTERY & RECORDS", 20, AetherTheme.CREAM, "cinzel_black"))
	title_vb.add_child(AetherTheme.make_label("★ %d / 24 MASTERY STARS  •  %d / 8 REALMS CLEARED" % [SaveStore.get_total_mastery_stars(), StoryDirector.get_unlocked_count()], 11, AetherTheme.GOLD, "extrabold"))
	hdr.add_child(title_vb)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)
	var close_btn := AetherTheme.make_button("✕ CLOSE", "glass", "sm")
	close_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
	)
	hdr.add_child(close_btn)
	root_vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(616.0, maxf(316.0, vp.x - 84.0)), clampf(vp.y - 200.0, 200.0, 440.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	scroll.follow_focus = false
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	list.mouse_filter = Control.MOUSE_FILTER_PASS

	for g in GameRegistry.GAMES:
		var gid := str(g["id"])
		var accent: Color = g["accent_color"]
		var rec := SaveStore.get_record(gid)
		var best := str(rec.get("best_score_label", "—"))
		var cleared := SaveStore.is_codex_unlocked(gid)
		var m_stars := SaveStore.get_mastery_count(gid)
		var m_heat := int(SaveStore.get_mastery(gid).get("best_heat", 0))
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_stylebox_override("panel", AetherTheme.box(
			Color(15.0/255.0, 21.0/255.0, 38.0/255.0, 0.86),
			AetherTheme.GOLD if m_stars >= 3 else (Color(accent.r, accent.g, accent.b, 0.45) if cleared else Color(1, 1, 1, 0.08)),
			2 if m_stars >= 3 else 1, 10, 14, 9
		))
		var rh := HBoxContainer.new()
		rh.mouse_filter = Control.MOUSE_FILTER_PASS
		var rvb := VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.add_theme_constant_override("separation", 2)
		rvb.mouse_filter = Control.MOUSE_FILTER_PASS
		rvb.add_child(AetherTheme.make_label(str(g["title"]), 13, Color.WHITE, "bold"))
		rvb.add_child(AetherTheme.make_label(StoryDirector.get_briefing(gid), 11, AetherTheme.TEXT_MUTED, "regular"))
		rh.add_child(rvb)
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 2)
		svb.custom_minimum_size = Vector2(118, 0)
		var star_line := SaveStore.format_stars(gid) + (("  🔥H%d" % m_heat) if m_heat > 0 else "")
		svb.add_child(AetherTheme.make_label(star_line, 12, AetherTheme.GOLD if m_stars > 0 else AetherTheme.TEXT_MUTED, "black", HORIZONTAL_ALIGNMENT_RIGHT))
		svb.add_child(AetherTheme.make_label(best, 12, accent if cleared else AetherTheme.TEXT_SEC, "cinzel_black", HORIZONTAL_ALIGNMENT_RIGHT))
		rh.add_child(svb)
		row.add_child(rh)
		list.add_child(row)

	scroll.add_child(list)
	root_vb.add_child(scroll)
	root_vb.add_child(AetherTheme.make_label("★ Clear (Wave 4+)   •   ★★ S-Rank   •   ★★★ Heat 2+ / Loop 1+ / Wave 8+", 10, AetherTheme.TEXT_MUTED, "semibold", HORIZONTAL_ALIGNMENT_CENTER))
	card.add_child(root_vb)
	cc.add_child(card)
	add_child(cc)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()
