class_name MenuScreen
extends Control
## Compact horizontal Realm Selection screen (v1.6.3) with live CardArtwork previews.
## Static chrome lives in res://ui/menu_screen.tscn; dynamic filter chips & realm cards populate %ChipsRow & %CardsGrid.

signal back_home
signal open_leaderboard
signal open_settings
signal launch_game(game_id: String)
signal launch_gauntlet

var _active_genre: String = "ALL"
var _cards_scroll: ScrollContainer = null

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
			back_home.emit()
	)
	_lb_btn.pressed.connect(func() -> void: open_leaderboard.emit())
	_st_btn.pressed.connect(func() -> void: open_settings.emit())
	_home_btn.pressed.connect(func() -> void: back_home.emit())
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_mount_gauntlet_banner()
	_rebuild_chips()
	_rebuild_cards()

func _mount_gauntlet_banner() -> void:
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	if mc == null or mc.get_node_or_null("GauntletBanner") != null:
		return
	var banner := PanelContainer.new()
	banner.name = "GauntletBanner"
	banner.add_theme_stylebox_override("panel", AetherTheme.box(Color(16.0/255.0, 12.0/255.0, 32.0/255.0, 0.92), AetherTheme.GOLD, 1, 14, 16, 10, 0.65, 22))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 2)
	lv.add_child(AetherTheme.make_label("✦ SHATTERED REALMS GAUNTLET (ALL 6 REALMS)", 13, AetherTheme.GOLD, "cinzel_black"))
	var rec := SaveStore.get_record("gauntlet")
	var wins := int(rec.get("wins", 0))
	var best_txt := str(rec.get("best_display", ""))
	var sub_txt := "Clear all 6 realms in one unbroken run via Boss Rift Portals • Dedicated Leaderboard"
	if wins > 0 and not best_txt.is_empty():
		sub_txt = "Best Run: %s (%d Win%s) • Clear all 6 realms back-to-back via Boss Rift Portals" % [best_txt, wins, "s" if wins > 1 else ""]
	lv.add_child(AetherTheme.make_label(sub_txt, 11, AetherTheme.TEXT_SEC, "regular"))
	row.add_child(lv)
	var gbtn := AetherTheme.make_button("▶ ENTER GAUNTLET", "primary", "sm")
	gbtn.pressed.connect(func() -> void: launch_gauntlet.emit())
	row.add_child(gbtn)
	banner.add_child(row)
	mc.add_child(banner)
	mc.move_child(banner, 1)

func _fit_to_viewport() -> void:
	var vp := get_viewport().get_visible_rect().size
	var target_w := minf(920.0, maxf(540.0, vp.x - 40.0))
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	if mc != null:
		mc.custom_minimum_size.x = target_w
	if _cards_scroll != null:
		_cards_scroll.custom_minimum_size = Vector2(target_w, 268.0)

func _rebuild_chips() -> void:
	for c in _chips_row.get_children():
		c.queue_free()
	for genre in GameRegistry.get_genres():
		var label := "All Realms" if genre == "ALL" else genre
		var btn := AetherTheme.make_button(label, "chip_active" if _active_genre == genre else "chip", "sm")
		var g_copy := genre
		btn.pressed.connect(func() -> void:
			_active_genre = g_copy
			_rebuild_chips()
			_rebuild_cards()
		)
		_chips_row.add_child(btn)

func _rebuild_cards() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var target_w := minf(920.0, maxf(540.0, vp.x - 40.0))
	var sc := ScrollContainer.new()
	_cards_scroll = sc
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14
	sc.follow_focus = false
	sc.custom_minimum_size = Vector2(target_w, 268.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for g in GameRegistry.GAMES:
		if _active_genre != "ALL" and str(g["genre"]) != _active_genre:
			continue
		var card := _make_card(g)
		_set_touch_pass(card)
		row.add_child(card)
	sc.add_child(row)
	_grid.add_child(sc)

func _set_touch_pass(node: Node) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
			ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	for ch in node.get_children():
		_set_touch_pass(ch)

func _make_card(g: Dictionary) -> Control:
	var gid: String = str(g["id"])
	var accent: Color = g["accent_color"]
	var rec := SaveStore.get_record(gid)
	var wins := int(rec.get("wins", 0))
	var plays := int(rec.get("plays", 0))
	var badge := ("★ %d Win%s" % [wins, "s" if wins > 1 else ""]) if wins > 0 else (("%d Run%s" % [plays, "s" if plays > 1 else ""]) if plays > 0 else "NEW")

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(236, 250)
	var sb_normal := AetherTheme.box(AetherTheme.BG_CARD, AetherTheme.BORDER_SUBTLE, 1, 16, 0, 0, 0.55, 22)
	var sb_hover := AetherTheme.box(AetherTheme.BG_CARD, accent, 1, 16, 0, 0, 0.65, 26)
	sb_hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.25)
	card.add_theme_stylebox_override("panel", sb_normal)
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_hover))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", sb_normal))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)

	var art_wrap := Control.new()
	art_wrap.custom_minimum_size = Vector2(234, 108)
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

	var play_btn := AetherTheme.make_button("▶  PLAY", "accent", "play", accent)
	play_btn.pressed.connect(func() -> void: launch_game.emit(gid))
	body.add_child(play_btn)

	return card
