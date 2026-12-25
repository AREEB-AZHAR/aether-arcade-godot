class_name MenuScreen
extends Control
## Compact horizontal Realm Selection screen (v1.6.3) with live CardArtwork previews.
## Static chrome lives in res://ui/menu_screen.tscn; dynamic filter chips & realm cards populate %ChipsRow & %CardsGrid.

signal back_home
signal open_leaderboard
signal open_settings
signal launch_game(game_id: String)
signal launch_gauntlet
signal launch_daily_rift

var _cards_scroll: ScrollContainer = null
var _codex_overlay: CodexModal = null
var _codex_btn: Button = null
var _relic_overlay: RelicModal = null
var _relic_btn: Button = null

@onready var _brand: HBoxContainer = %Brand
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
	var actions := get_node_or_null("TopBar/Actions") as HBoxContainer
	if actions != null:
		_codex_btn = AetherTheme.make_button("★ Stars %d/24" % SaveStore.get_total_mastery_stars(), "glass", "sm")
		_codex_btn.pressed.connect(_open_codex)
		actions.add_child(_codex_btn)
		actions.move_child(_codex_btn, 0)
		var vault_hot := SaveStore.get_heat_level() > 0 or not SaveStore.equipped_relics.is_empty()
		_relic_btn = AetherTheme.make_button(_format_relic_btn(), "primary" if vault_hot else "glass", "sm")
		_relic_btn.pressed.connect(_open_relics)
		actions.add_child(_relic_btn)
		actions.move_child(_relic_btn, 0)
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
	# Hide genre filter chips beside SELECT YOUR REALM (they overflowed mobile width)
	if _chips_row != null:
		_chips_row.visible = false
	var hsp := get_node_or_null("ContentCenter/MainCol/Header/HeaderSpacer") as Control
	if hsp != null:
		hsp.visible = false
	var gw := get_node_or_null("ContentCenter/MainCol/GridWrap") as Container
	if gw != null:
		gw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	if mc != null:
		mc.add_theme_constant_override("separation", 12)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_rebuild_cards()

func _format_relic_btn() -> String:
	var h := SaveStore.get_heat_level()
	if h > 0:
		return "⚡ Vault • 🔥%d" % h
	return "⚡ Vault %d/2" % SaveStore.equipped_relics.size()

func _open_relics() -> void:
	if _relic_overlay != null:
		return
	AudioFX.play("ui_click")
	var rm := RelicModal.new()
	rm.closed.connect(func() -> void:
		_relic_overlay = null
		if _relic_btn != null:
			_relic_btn.text = _format_relic_btn()
	)
	_relic_overlay = rm
	add_child(rm)

func _open_codex() -> void:
	if _codex_overlay != null:
		return
	AudioFX.play("ui_click")
	var cm := CodexModal.new()
	cm.closed.connect(func() -> void:
		_codex_overlay = null
		if _codex_btn != null:
			_codex_btn.text = "★ Stars %d/24" % SaveStore.get_total_mastery_stars()
	)
	_codex_overlay = cm
	add_child(cm)

func _fit_to_viewport() -> void:
	var vp := get_viewport().get_visible_rect().size
	var target_w := maxf(280.0, minf(1080.0, vp.x - 32.0))
	var card_h := clampf(vp.y - 175.0, 212.0, 260.0)
	var cc := get_node_or_null("ContentCenter") as Control
	if cc != null:
		cc.offset_top = 66.0 if vp.y > 500.0 else 56.0
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	if mc != null:
		mc.custom_minimum_size = Vector2(target_w, 0.0)
		mc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var gw := get_node_or_null("ContentCenter/MainCol/GridWrap") as Control
	if gw != null:
		gw.custom_minimum_size = Vector2(target_w, card_h + 18.0)
	if _grid != null:
		_grid.custom_minimum_size = Vector2(target_w, card_h + 18.0)
	if _cards_scroll != null:
		_cards_scroll.custom_minimum_size = Vector2(target_w, card_h + 18.0)

func _rebuild_cards() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var target_w := maxf(280.0, minf(1080.0, vp.x - 32.0))
	var card_h := clampf(vp.y - 175.0, 212.0, 260.0)
	var sc := ScrollContainer.new()
	_cards_scroll = sc
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14
	sc.follow_focus = false
	sc.clip_contents = true
	sc.custom_minimum_size = Vector2(target_w, card_h + 18.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	# Gauntlet Mode & Seeded Daily Rift featured as full cards at the front of the deck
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
	_fit_to_viewport()

func _set_touch_pass(node: Node) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	for ch in node.get_children():
		_set_touch_pass(ch)

func _make_card(g: Dictionary, is_gauntlet: bool = false, card_h: float = 250.0) -> Control:
	var gid: String = str(g["id"])
	var accent: Color = g["accent_color"]
	var rec := SaveStore.get_record(gid)
	var wins := int(rec.get("wins", 0))
	var plays := int(rec.get("plays", 0))
	var badge := ""
	if is_gauntlet:
		var best_txt := str(rec.get("best_score_label", ""))
		badge = ("BEST %s" % best_txt) if (wins > 0 and not best_txt.is_empty()) else "6 REALMS"
	elif LeaderboardService.is_wave_game(gid):
		var snap := LeaderboardService.fetch_leaderboard(gid, 1)
		badge = ("WAVE %d" % int((snap["my_entry"] as Dictionary).get("best_wave", 1))) if snap["my_entry"] != null else "WAVE MODE"
	else:
		badge = ("★ %d Win%s" % [wins, "s" if wins > 1 else ""]) if wins > 0 else (("%d Run%s" % [plays, "s" if plays > 1 else ""]) if plays > 0 else "NEW")

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(236, card_h)
	var border_col := AetherTheme.GOLD if is_gauntlet else AetherTheme.BORDER_SUBTLE
	var bg_col := Color(20.0/255.0, 14.0/255.0, 34.0/255.0, 0.94) if is_gauntlet else AetherTheme.BG_CARD
	var sb_normal := AetherTheme.box(bg_col, border_col, 2 if is_gauntlet else 1, 16, 0, 0, 0.55, 22)
	var sb_hover := AetherTheme.box(bg_col, accent, 2 if is_gauntlet else 1, 16, 0, 0, 0.65, 26)
	sb_hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.25)
	card.add_theme_stylebox_override("panel", sb_normal)
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_hover))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_normal))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)

	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(234, clampf(card_h * 0.43, 88.0, 108.0))
	art_wrap.clip_contents = true
	var art_bg := ColorRect.new()
	art_bg.color = Color("#060912")
	art_wrap.add_child(art_bg)
	AetherTheme.fill_parent(art_bg)

	var art := CardArtwork.new()
	art.game_id = gid
	art_wrap.add_child(art)
	AetherTheme.fill_parent(art)

	var genre_pill := PanelContainer.new()
	genre_pill.position = Vector2(8, 8)
	genre_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), accent, 1, 999, 8, 3))
	genre_pill.add_child(AetherTheme.make_label(str(g["genre"]).to_upper(), 9, Color("#f8fafc"), "extrabold"))
	art_wrap.add_child(genre_pill)

	var rec_pill := PanelContainer.new()
	rec_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rec_pill.offset_right = -8
	rec_pill.offset_top = 8
	rec_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rec_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), AetherTheme.BORDER_GLASS, 1, 999, 8, 3))
	rec_pill.add_child(AetherTheme.make_label(badge, 9, Color("#fde68a"), "extrabold"))
	art_wrap.add_child(rec_pill)

	if not is_gauntlet:
		var m_stars := SaveStore.get_mastery_count(gid)
		var m_heat := int(SaveStore.get_mastery(gid).get("best_heat", 0))
		var star_txt := SaveStore.format_stars(gid) + (("  🔥H%d" % m_heat) if m_heat > 0 else "")
		var star_pill := PanelContainer.new()
		star_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		star_pill.offset_left = 8
		star_pill.offset_bottom = -6
		star_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
		star_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.86), AetherTheme.GOLD if m_stars >= 3 else Color(1, 1, 1, 0.16), 1, 999, 8, 2))
		star_pill.add_child(AetherTheme.make_label(star_txt, 10, AetherTheme.GOLD if m_stars > 0 else AetherTheme.TEXT_MUTED, "black"))
		art_wrap.add_child(star_pill)
	col.add_child(art_wrap)

	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.08)
	sep.custom_minimum_size = Vector2(0, 1)
	col.add_child(sep)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_left", 14)
	body_pad.add_theme_constant_override("margin_right", 14)
	body_pad.add_theme_constant_override("margin_top", 12)
	body_pad.add_theme_constant_override("margin_bottom", 12)
	col.add_child(body_pad)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body_pad.add_child(body)

	var title := AetherTheme.make_label(str(g["title"]).to_upper(), 14, AetherTheme.CREAM, "cinzel_black")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(title)

	var desc := AetherTheme.make_label(str(g["description"]), 12, AetherTheme.TEXT_SEC, "regular")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(desc)

	var play_btn := AetherTheme.make_button("✦  ENTER GAUNTLET" if is_gauntlet else "▶  PLAY", "primary" if is_gauntlet else "accent", "play", accent)
	if is_gauntlet:
		play_btn.pressed.connect(func() -> void: launch_gauntlet.emit())
	else:
		play_btn.pressed.connect(func() -> void: launch_game.emit(gid))
	body.add_child(play_btn)

	return card

func _make_daily_card(card_h: float = 250.0) -> Control:
	var di := EndgameDirector.get_today_daily()
	var rid := str(di["realm_id"])
	var rmeta := GameRegistry.find_game_by_id(rid)
	var accent := Color("#c084fc")
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(236, card_h)
	var bg_col := Color(22.0/255.0, 10.0/255.0, 38.0/255.0, 0.95)
	var sb_normal := AetherTheme.box(bg_col, accent, 2, 16, 0, 0, 0.60, 24)
	var sb_hover := AetherTheme.box(bg_col, Color("#f472b6"), 2, 16, 0, 0, 0.72, 28)
	card.add_theme_stylebox_override("panel", sb_normal)
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_hover))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_normal))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)

	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(234, clampf(card_h * 0.43, 88.0, 108.0))
	art_wrap.clip_contents = true
	var art_bg := ColorRect.new()
	art_bg.color = Color("#0c0618")
	art_wrap.add_child(art_bg)
	AetherTheme.fill_parent(art_bg)
	var art := CardArtwork.new()
	art.game_id = rid
	art_wrap.add_child(art)
	AetherTheme.fill_parent(art)

	var gpill := PanelContainer.new()
	gpill.position = Vector2(8, 8)
	gpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 6.0/255.0, 28.0/255.0, 0.88), accent, 1, 999, 8, 3))
	gpill.add_child(AetherTheme.make_label("☄ DAILY RIFT", 9, Color("#f5d0fe"), "black"))
	art_wrap.add_child(gpill)

	var dpill := PanelContainer.new()
	dpill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dpill.offset_right = -8
	dpill.offset_top = 8
	dpill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 6.0/255.0, 28.0/255.0, 0.88), AetherTheme.GOLD, 1, 999, 8, 3))
	dpill.add_child(AetherTheme.make_label("2× ✦ • " + str(di["date_key"]).substr(5), 9, Color("#fde047"), "black"))
	art_wrap.add_child(dpill)
	col.add_child(art_wrap)

	var sep := ColorRect.new()
	sep.color = Color(0.75, 0.52, 0.99, 0.25)
	sep.custom_minimum_size = Vector2(0, 1)
	col.add_child(sep)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_left", 14)
	body_pad.add_theme_constant_override("margin_right", 14)
	body_pad.add_theme_constant_override("margin_top", 12)
	body_pad.add_theme_constant_override("margin_bottom", 12)
	col.add_child(body_pad)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body_pad.add_child(body)

	var rshort := str(rmeta.get("title", rid)).split(":")[0].to_upper()
	var title := AetherTheme.make_label("DAILY: " + rshort, 14, Color("#f5d0fe"), "cinzel_black")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(title)

	var desc := AetherTheme.make_label(str(di["banner"]) + "\nShared UTC seed & daily board.", 11, AetherTheme.TEXT_SEC, "semibold")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(desc)

	var play_btn := AetherTheme.make_button("☄  ENTER DAILY RIFT", "accent", "play", accent)
	play_btn.pressed.connect(func() -> void: launch_daily_rift.emit())
	body.add_child(play_btn)
	return card
