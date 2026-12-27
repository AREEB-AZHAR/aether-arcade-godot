class_name MenuScreen
extends Control
## AAA Poster-Card Realm Selection screen (v1.6.5) backed by res://ui/menu_screen.tscn.
## Features crisp full-bleed animated cards, de-clustered TopBar, and 1-finger TouchScroller.

signal back_home
signal open_leaderboard
signal open_settings
signal launch_game(game_id: String)
signal launch_gauntlet
signal launch_daily_rift

var _cards_scroll: ScrollContainer = null
var _codex_overlay: CodexModal = null
var _relic_overlay: RelicModal = null
var _sparks_lbl: Label = null

@onready var _brand: HBoxContainer = %Brand
@onready var _loadout_btn: Button = get_node_or_null("%LoadoutButton") as Button
@onready var _stars_btn: Button = get_node_or_null("%StarsButton") as Button
@onready var _lb_btn: Button = %LeaderboardButton
@onready var _st_btn: Button = %SettingsButton
@onready var _home_btn: Button = %HomeButton
@onready var _chips_row: HBoxContainer = %ChipsRow
@onready var _grid: HBoxContainer = %CardsGrid

func _ready() -> void:
	AetherTheme.fill_parent(self)
	_brand.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			AudioFX.play("ui_click")
			back_home.emit()
	)
	if _loadout_btn != null:
		_loadout_btn.pressed.connect(_open_relics)
	if _stars_btn != null:
		_stars_btn.pressed.connect(_open_codex)
	_lb_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		open_leaderboard.emit()
	)
	_st_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		open_settings.emit()
	)
	_home_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		back_home.emit()
	)
	if _chips_row != null:
		_chips_row.visible = false
	# Compact golden Sparks chip on the right of the SELECT REALM header
	var hdr := get_node_or_null("ContentCenter/MainCol/Header") as HBoxContainer
	if hdr != null:
		var sp_pill := PanelContainer.new()
		sp_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sp_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(28.0/255.0, 20.0/255.0, 8.0/255.0, 0.90), AetherTheme.GOLD, 1, 999, 12, 4))
		_sparks_lbl = AetherTheme.make_label("", 11, Color("#fde68a"), "black", HORIZONTAL_ALIGNMENT_CENTER)
		sp_pill.add_child(_sparks_lbl)
		hdr.add_child(sp_pill)
	var gw := get_node_or_null("ContentCenter/MainCol/GridWrap") as Container
	if gw != null:
		gw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	if mc != null:
		mc.add_theme_constant_override("separation", 10)
	_refresh_header_pills()
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_rebuild_cards()

func _refresh_header_pills() -> void:
	if _sparks_lbl != null:
		_sparks_lbl.text = "✦ %d" % SaveStore.sparks
	if _stars_btn != null:
		_stars_btn.text = "★ %d/24" % SaveStore.get_total_mastery_stars()
	if _loadout_btn != null:
		var h := SaveStore.get_heat_level()
		_loadout_btn.text = ("⚡ %d/2 • 🔥%d" % [SaveStore.equipped_relics.size(), h]) if h > 0 else ("⚡ Loadout %d/2" % SaveStore.equipped_relics.size())
		var hot := h > 0 or not SaveStore.equipped_relics.is_empty()
		_loadout_btn.add_theme_stylebox_override("normal", AetherTheme.box(
			Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.18) if hot else AetherTheme.BG_GLASS,
			AetherTheme.GOLD if hot else AetherTheme.BORDER_GLASS, 1, 10, 12, 6
		))

func _open_relics() -> void:
	if _relic_overlay != null:
		return
	AudioFX.play("ui_click")
	var rm := RelicModal.create()
	rm.closed.connect(func() -> void:
		_relic_overlay = null
		_refresh_header_pills()
	)
	_relic_overlay = rm
	add_child(rm)

func _open_codex() -> void:
	if _codex_overlay != null:
		return
	AudioFX.play("ui_click")
	var cm := CodexModal.create()
	cm.closed.connect(func() -> void:
		_codex_overlay = null
		_refresh_header_pills()
	)
	_codex_overlay = cm
	add_child(cm)

func _fit_to_viewport() -> void:
	var vp := get_viewport().get_visible_rect().size
	var target_w := maxf(280.0, minf(1120.0, vp.x - 28.0))
	var card_h := clampf(vp.y - 150.0, 220.0, 286.0)
	var cc := get_node_or_null("ContentCenter") as Control
	if cc != null:
		cc.offset_top = 60.0 if vp.y > 480.0 else 52.0
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	if mc != null:
		mc.custom_minimum_size = Vector2(target_w, 0.0)
		mc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var gw := get_node_or_null("ContentCenter/MainCol/GridWrap") as Control
	if gw != null:
		gw.custom_minimum_size = Vector2(target_w, card_h + 16.0)
	if _grid != null:
		_grid.custom_minimum_size = Vector2(target_w, card_h + 16.0)
	if _cards_scroll != null:
		_cards_scroll.custom_minimum_size = Vector2(target_w, card_h + 16.0)

func _rebuild_cards() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var target_w := maxf(280.0, minf(1120.0, vp.x - 28.0))
	var card_h := clampf(vp.y - 150.0, 220.0, 286.0)
	var sc := ScrollContainer.new()
	_cards_scroll = sc
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.clip_contents = true
	sc.custom_minimum_size = Vector2(target_w, card_h + 16.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_PASS

	var gcard := _make_card(GameRegistry.GAUNTLET_META, true, card_h)
	_set_touch_pass(gcard)
	row.add_child(gcard)
	var dcard := _make_daily_card(card_h)
	_set_touch_pass(dcard)
	row.add_child(dcard)
	for g in GameRegistry.GAMES:
		var card := _make_card(g, false, card_h)
		_set_touch_pass(card)
		row.add_child(card)
	sc.add_child(row)
	_grid.add_child(sc)
	TouchScroller.attach(sc, true)
	_fit_to_viewport()

func _set_touch_pass(node: Node) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	for ch in node.get_children():
		_set_touch_pass(ch)

func _short_title(raw: String) -> String:
	var parts := raw.split(":")
	return parts[0].strip_edges().to_upper()

func _make_card(g: Dictionary, is_gauntlet: bool = false, card_h: float = 260.0) -> Control:
	var gid: String = str(g["id"])
	var accent: Color = g["accent_color"]
	var rec := SaveStore.get_record(gid)
	var wins := int(rec.get("wins", 0))
	var best_txt := str(rec.get("best_score_label", ""))
	var badge := ""
	if is_gauntlet:
		badge = best_txt if (wins > 0 and not best_txt.is_empty()) else "6 REALMS"
	elif LeaderboardService.is_wave_game(gid):
		var snap := LeaderboardService.fetch_leaderboard(gid, 1)
		badge = ("WAVE %d" % int((snap["my_entry"] as Dictionary).get("best_wave", 1))) if snap["my_entry"] != null else "WAVE"
	else:
		badge = best_txt if (wins > 0 and not best_txt.is_empty()) else "NEW"

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(214, card_h)
	var border_col := AetherTheme.GOLD if is_gauntlet else Color(accent.r, accent.g, accent.b, 0.35)
	var bg_col := Color(20.0/255.0, 14.0/255.0, 34.0/255.0, 0.96) if is_gauntlet else Color(11.0/255.0, 15.0/255.0, 30.0/255.0, 0.96)
	var sb_normal := AetherTheme.box(bg_col, border_col, 2 if is_gauntlet else 1, 16, 0, 0, 0.62, 22)
	var sb_hover := AetherTheme.box(bg_col.lightened(0.06), accent, 2, 16, 0, 0, 0.72, 28)
	sb_hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.34)
	card.add_theme_stylebox_override("panel", sb_normal)
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_hover))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_normal))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)

	# Full-bleed poster artwork (58% height)
	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(212, clampf(card_h * 0.56, 118.0, 162.0))
	art_wrap.clip_contents = true
	var art_bg := ColorRect.new()
	art_bg.color = Color("#060912")
	art_wrap.add_child(art_bg)
	AetherTheme.fill_parent(art_bg)

	var art := CardArtwork.new()
	art.game_id = gid
	art_wrap.add_child(art)
	AetherTheme.fill_parent(art)

	# Subtle dark bottom scrim over artwork edge for crisp poster contrast
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	scrim.offset_top = -34.0
	scrim.color = Color(bg_col.r, bg_col.g, bg_col.b, 0.68)
	art_wrap.add_child(scrim)

	var genre_pill := PanelContainer.new()
	genre_pill.position = Vector2(8, 8)
	genre_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), accent, 1, 999, 8, 2))
	genre_pill.add_child(AetherTheme.make_label(str(g["genre"]).to_upper(), 8, Color("#f8fafc"), "black"))
	art_wrap.add_child(genre_pill)

	var rec_pill := PanelContainer.new()
	rec_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rec_pill.offset_right = -8
	rec_pill.offset_top = 8
	rec_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rec_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), AetherTheme.BORDER_GLASS, 1, 999, 8, 2))
	rec_pill.add_child(AetherTheme.make_label(badge, 8, Color("#fde68a"), "black"))
	art_wrap.add_child(rec_pill)
	col.add_child(art_wrap)

	var sep := ColorRect.new()
	sep.color = Color(accent.r, accent.g, accent.b, 0.35)
	sep.custom_minimum_size = Vector2(0, 2)
	col.add_child(sep)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_left", 12)
	body_pad.add_theme_constant_override("margin_right", 12)
	body_pad.add_theme_constant_override("margin_top", 10)
	body_pad.add_theme_constant_override("margin_bottom", 10)
	col.add_child(body_pad)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body_pad.add_child(body)

	# Clean poster title (no long colon walls)
	var title := AetherTheme.make_label(_short_title(str(g["title"])), 14, AetherTheme.CREAM, "cinzel_black")
	body.add_child(title)

	# Single sleek metadata row (stars + best heat, or gauntlet tag)
	var meta_txt := "6-REALM MARATHON" if is_gauntlet else SaveStore.format_stars(gid)
	var meta_col := AetherTheme.GOLD if is_gauntlet else AetherTheme.TEXT_MUTED
	if not is_gauntlet:
		var m_stars := SaveStore.get_mastery_count(gid)
		var m_heat := int(SaveStore.get_mastery(gid).get("best_heat", 0))
		if m_heat > 0:
			meta_txt += "   🔥H%d" % m_heat
		meta_col = AetherTheme.GOLD if m_stars > 0 else AetherTheme.TEXT_MUTED
	var meta_lbl := AetherTheme.make_label(meta_txt, 10, meta_col, "black")
	meta_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(meta_lbl)

	var play_btn := AetherTheme.make_button("✦ GAUNTLET" if is_gauntlet else "▶ PLAY", "primary" if is_gauntlet else "accent", "play", accent)
	if is_gauntlet:
		play_btn.pressed.connect(func() -> void: launch_gauntlet.emit())
	else:
		play_btn.pressed.connect(func() -> void: launch_game.emit(gid))
	body.add_child(play_btn)

	return card

func _make_daily_card(card_h: float = 260.0) -> Control:
	var di := EndgameDirector.get_today_daily()
	var rid := str(di["realm_id"])
	var rmeta := GameRegistry.find_game_by_id(rid)
	var accent := Color("#c084fc")
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(214, card_h)
	var bg_col := Color(22.0/255.0, 10.0/255.0, 38.0/255.0, 0.96)
	var sb_normal := AetherTheme.box(bg_col, accent, 2, 16, 0, 0, 0.65, 24)
	var sb_hover := AetherTheme.box(bg_col.lightened(0.08), Color("#f472b6"), 2, 16, 0, 0, 0.78, 28)
	card.add_theme_stylebox_override("panel", sb_normal)
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_hover))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_normal))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)

	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(212, clampf(card_h * 0.56, 118.0, 162.0))
	art_wrap.clip_contents = true
	var art_bg := ColorRect.new()
	art_bg.color = Color("#0c0618")
	art_wrap.add_child(art_bg)
	AetherTheme.fill_parent(art_bg)
	var art := CardArtwork.new()
	art.game_id = rid
	art_wrap.add_child(art)
	AetherTheme.fill_parent(art)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	scrim.offset_top = -34.0
	scrim.color = Color(bg_col.r, bg_col.g, bg_col.b, 0.68)
	art_wrap.add_child(scrim)

	var gpill := PanelContainer.new()
	gpill.position = Vector2(8, 8)
	gpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 6.0/255.0, 28.0/255.0, 0.88), accent, 1, 999, 8, 2))
	gpill.add_child(AetherTheme.make_label("☄ DAILY RIFT", 8, Color("#f5d0fe"), "black"))
	art_wrap.add_child(gpill)

	var dpill := PanelContainer.new()
	dpill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dpill.offset_right = -8
	dpill.offset_top = 8
	dpill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 6.0/255.0, 28.0/255.0, 0.88), AetherTheme.GOLD, 1, 999, 8, 2))
	dpill.add_child(AetherTheme.make_label("2× ✦", 8, Color("#fde047"), "black"))
	art_wrap.add_child(dpill)
	col.add_child(art_wrap)

	var sep := ColorRect.new()
	sep.color = Color(0.75, 0.52, 0.99, 0.45)
	sep.custom_minimum_size = Vector2(0, 2)
	col.add_child(sep)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_left", 12)
	body_pad.add_theme_constant_override("margin_right", 12)
	body_pad.add_theme_constant_override("margin_top", 10)
	body_pad.add_theme_constant_override("margin_bottom", 10)
	col.add_child(body_pad)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body_pad.add_child(body)

	body.add_child(AetherTheme.make_label(_short_title(str(rmeta.get("title", rid))), 14, Color("#f5d0fe"), "cinzel_black"))
	var mut_l := AetherTheme.make_label(str(di["banner"]), 10, Color("#fde68a"), "extrabold")
	mut_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mut_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(mut_l)

	var play_btn := AetherTheme.make_button("☄ ENTER RIFT", "accent", "play", accent)
	play_btn.pressed.connect(func() -> void: launch_daily_rift.emit())
	body.add_child(play_btn)
	return card
