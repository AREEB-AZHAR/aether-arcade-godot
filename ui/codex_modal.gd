class_name CodexModal
extends Control
## Indie "Chrono-Archive" Story Codex overlay showing The Shattered Meridian lore
## and X/8 Meridian Shard dossiers unlocked as players conquer realms.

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
	card.custom_minimum_size = Vector2(minf(680.0, maxf(360.0, vp.x - 40.0)), 0)
	card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, AetherTheme.GOLD, 1, 20, 24, 20, 0.88, 32))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)

	# Header
	var hdr := HBoxContainer.new()
	var title_vb := VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 2)
	title_vb.add_child(AetherTheme.make_label("CHRONO-ARCHIVE CODEX", 20, AetherTheme.GOLD, "cinzel_black"))
	var unlocked := StoryDirector.get_unlocked_count()
	title_vb.add_child(AetherTheme.make_label("MERIDIAN SHARDS RECOVERED:  %d / 8" % unlocked, 11, AetherTheme.CYAN, "extrabold"))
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

	# Overarching chronicle box
	var intro_box := PanelContainer.new()
	intro_box.add_theme_stylebox_override("panel", AetherTheme.box(Color(14.0/255.0, 20.0/255.0, 38.0/255.0, 0.90), Color(0.98, 0.75, 0.14, 0.35), 1, 12, 14, 10))
	var il := AetherTheme.make_label(StoryDirector.OVERARCHING_LORE, 12, Color("#e2e8f0"), "semibold")
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_box.add_child(il)
	root_vb.add_child(intro_box)

	# Scrollable realm dossiers
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(632.0, maxf(312.0, vp.x - 88.0)), clampf(vp.y - 250.0, 180.0, 420.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	scroll.follow_focus = false
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	list.mouse_filter = Control.MOUSE_FILTER_PASS

	for g in GameRegistry.GAMES:
		var gid := str(g["id"])
		var accent: Color = g["accent_color"]
		var st := StoryDirector.get_story(gid)
		var is_open := SaveStore.is_codex_unlocked(gid)
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_stylebox_override("panel", AetherTheme.box(
			Color(16.0/255.0, 24.0/255.0, 44.0/255.0, 0.85) if is_open else Color(10.0/255.0, 14.0/255.0, 24.0/255.0, 0.70),
			Color(accent.r, accent.g, accent.b, 0.55) if is_open else Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.16),
			1, 12, 14, 10
		))
		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 3)
		rvb.mouse_filter = Control.MOUSE_FILTER_PASS
		var rtop := HBoxContainer.new()
		rtop.mouse_filter = Control.MOUSE_FILTER_PASS
		var badge_txt := ("★ %s" % str(st.get("shard", ""))) if is_open else "🔒 SHARD LOCKED"
		rtop.add_child(AetherTheme.make_label(str(st.get("act", "")), 10, accent if is_open else AetherTheme.TEXT_MUTED, "extrabold"))
		var rsp := Control.new()
		rsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rsp.mouse_filter = Control.MOUSE_FILTER_PASS
		rtop.add_child(rsp)
		rtop.add_child(AetherTheme.make_label(badge_txt.to_upper(), 9, AetherTheme.GOLD if is_open else AetherTheme.TEXT_MUTED, "black"))
		rvb.add_child(rtop)
		rvb.add_child(AetherTheme.make_label("%s  —  %s" % [str(g["title"]), str(g["hero_name"])], 13, Color.WHITE if is_open else AetherTheme.TEXT_SEC, "bold"))
		var body_txt := str(st.get("codex", "")) if is_open else "Clear this realm (or reach Wave 3+ in Echo Arenas) to unseal its Archive record."
		var bl := AetherTheme.make_label(body_txt, 11, Color("#cbd5e1") if is_open else AetherTheme.TEXT_MUTED, "regular")
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rvb.add_child(bl)
		row.add_child(rvb)
		list.add_child(row)

	scroll.add_child(list)
	root_vb.add_child(scroll)
	card.add_child(root_vb)
	cc.add_child(card)
	add_child(cc)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()
