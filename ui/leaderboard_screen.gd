class_name LeaderboardScreen
extends Control
## Global Realm Leaderboards screen.
## Layout & chrome live in res://ui/leaderboard_screen.tscn; dynamic tabs & rows populate %TabsRow and %RowsBox.

signal back_home
signal open_menu
signal open_settings

var active_game: String = "runeslinger"

@onready var _realms_btn: Button = %RealmsButton
@onready var _settings_btn: Button = %SettingsButton
@onready var _home_btn: Button = %HomeButton
@onready var _edit_btn: Button = %EditNameButton
@onready var _refresh_btn: Button = %RefreshButton
@onready var _tabs_row: HBoxContainer = %TabsRow
@onready var _summary_name: Label = %SummaryName
@onready var _summary_rank: Label = %SummaryRank
@onready var _summary_best: Label = %SummaryBest
@onready var _summary_wins: Label = %SummaryWins
@onready var _table_title: Label = %TableTitle
@onready var _source_badge: Label = %SourceBadge
@onready var _rows_box: VBoxContainer = %RowsBox

func _ready() -> void:
	AetherTheme.fill_parent(self)
	_realms_btn.pressed.connect(func() -> void: open_menu.emit())
	_settings_btn.pressed.connect(func() -> void: open_settings.emit())
	_home_btn.pressed.connect(func() -> void: back_home.emit())
	_edit_btn.pressed.connect(func() -> void: open_settings.emit())
	_refresh_btn.pressed.connect(func() -> void:
		LeaderboardService.refresh_leaderboard_cloud(active_game)
		_refresh()
	)
	LeaderboardService.leaderboard_updated.connect(_on_leaderboard_updated)
	var rows_scroll := _rows_box.get_parent() as ScrollContainer
	if rows_scroll != null:
		TouchScroller.attach(rows_scroll, false)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	LeaderboardService.refresh_leaderboard_cloud(active_game)
	_refresh()

func _on_leaderboard_updated(gid: String) -> void:
	if gid == active_game and is_inside_tree():
		_refresh()

func _fit_to_viewport() -> void:
	var vp := get_viewport().get_visible_rect().size
	var mc := get_node_or_null("ContentCenter/MainCol") as VBoxContainer
	var tc := get_node_or_null("ContentCenter/MainCol/TableCard") as PanelContainer
	if mc != null:
		mc.custom_minimum_size.x = maxf(280.0, minf(960.0, vp.x - 32.0))
	if tc != null:
		tc.custom_minimum_size.y = clampf(vp.y - 255.0, 180.0, 380.0)

func _refresh() -> void:
	for c in _tabs_row.get_children():
		c.queue_free()
	var sc_tabs := ScrollContainer.new()
	sc_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_tabs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc_tabs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc_tabs.scroll_deadzone = 12
	sc_tabs.custom_minimum_size = Vector2(maxf(260.0, minf(920.0, get_viewport().get_visible_rect().size.x - 48.0)), 40.0)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	var short_titles := {"runeslinger": "Runeslinger", "aether-clock": "Aether-Clock", "chrono-siege": "Chrono-Siege", "sky-forge": "Sky-Forge", "abyssal-vault": "Abyssal Vault", "cinder-rail": "Cinder-Rail", "rift-blade": "Rift-Blade", "astral-survivor": "Astral Survivor", "gauntlet": "★ Gauntlet (All 6)", "daily-rift": "☄ Daily Rift"}
	for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor", "gauntlet", "daily-rift"]:
		var btn := AetherTheme.make_button(short_titles[gid], "chip_active" if active_game == gid else "chip", "sm")
		var gc: String = gid
		btn.pressed.connect(func() -> void:
			active_game = gc
			LeaderboardService.refresh_leaderboard_cloud(active_game)
			_refresh()
		)
		trow.add_child(btn)
	sc_tabs.add_child(trow)
	_tabs_row.add_child(sc_tabs)
	TouchScroller.attach(sc_tabs, true)

	var wave_mode := LeaderboardService.is_wave_game(active_game)
	var meta := GameRegistry.find_game_by_id(active_game)
	var accent: Color = meta.get("accent_color", AetherTheme.CYAN)
	var snap := LeaderboardService.fetch_leaderboard(active_game, 50)
	_summary_name.text = SettingsStore.player_name if not SettingsStore.player_name.is_empty() else "Wanderer"
	var mr := int(snap["my_rank"])
	var tot := int(snap["total_players"])
	_summary_rank.text = ("#%d of %d" % [mr, tot]) if mr > 0 else "Unranked"
	_summary_best.add_theme_color_override("font_color", accent)
	if snap["my_entry"] != null:
		var me: Dictionary = snap["my_entry"]
		_summary_best.text = LeaderboardService.format_score(active_game, me)
		_summary_wins.text = str(int(me["runs_completed"]))
	else:
		_summary_best.text = "—"
		_summary_wins.text = "0"

	if active_game == "daily-rift":
		var di := EndgameDirector.get_today_daily()
		var rmeta := GameRegistry.find_game_by_id(str(di["realm_id"]))
		_table_title.text = "☄ DAILY RIFT (%s) • %s — %s" % [str(di["date_key"]), str(rmeta.get("title", "")).split(":")[0].to_upper(), str(di["banner"])]
	else:
		_table_title.text = "%s — TOP 50" % str(meta.get("title", "")).to_upper()
	_table_title.add_theme_color_override("font_color", accent)
	_source_badge.text = "Global Cloud Standings • Live" if str(snap["source"]) == "cloud" else "Local Standings (Syncing...)" if LeaderboardService.is_firebase_configured() else "Showing local standings"

	for c in _rows_box.get_children():
		c.queue_free()

	var entries: Array = snap["entries"]
	if entries.is_empty():
		var empty := VBoxContainer.new()
		empty.alignment = BoxContainer.ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(0, 220)
		empty.add_theme_constant_override("separation", 8)
		empty.add_child(AetherTheme.make_label("🏆", 36, AetherTheme.GOLD, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		empty.add_child(AetherTheme.make_label("No Victories Recorded Yet", 16, AetherTheme.CREAM, "extrabold", HORIZONTAL_ALIGNMENT_CENTER))
		empty.add_child(AetherTheme.make_label("Conquer %s to claim the #1 spot!" % str(meta.get("title", "")), 12, AetherTheme.TEXT_MUTED, "regular", HORIZONTAL_ALIGNMENT_CENTER))
		var cw := CenterContainer.new()
		var cbtn := AetherTheme.make_button("▶ Choose Realm", "primary", "sm")
		cbtn.pressed.connect(func() -> void: open_menu.emit())
		cw.add_child(cbtn)
		empty.add_child(cw)
		_rows_box.add_child(empty)
		return

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	var h1 := AetherTheme.make_label("RANK", 10, AetherTheme.TEXT_MUTED, "extrabold")
	h1.custom_minimum_size = Vector2(72, 0)
	var h2 := AetherTheme.make_label("GAME ID", 10, AetherTheme.TEXT_MUTED, "extrabold")
	h2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h3 := AetherTheme.make_label("BEST WAVE" if wave_mode else "BEST TIME", 10, AetherTheme.TEXT_MUTED, "extrabold", HORIZONTAL_ALIGNMENT_RIGHT)
	h3.custom_minimum_size = Vector2(120, 0)
	var h4 := AetherTheme.make_label("WINS", 10, AetherTheme.TEXT_MUTED, "extrabold", HORIZONTAL_ALIGNMENT_RIGHT)
	h4.custom_minimum_size = Vector2(68, 0)
	hdr.add_child(h1); hdr.add_child(h2); hdr.add_child(h3); hdr.add_child(h4)
	_rows_box.add_child(hdr)

	for e in entries:
		var is_me := bool(e.get("is_current_user", false))
		var row_panel := PanelContainer.new()
		var rsb := AetherTheme.box(Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.16) if is_me else Color(18.0/255.0, 26.0/255.0, 46.0/255.0, 0.55), AetherTheme.GOLD if is_me else Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.12), 1, 10, 14, 9)
		if is_me:
			rsb.border_width_left = 3
		row_panel.add_theme_stylebox_override("panel", rsb)

		var rl := HBoxContainer.new()
		rl.add_theme_constant_override("separation", 12)
		var r_lbl := AetherTheme.make_label(LeaderboardService.format_rank_badge(int(e["rank"])), 14, Color.WHITE, "black")
		r_lbl.custom_minimum_size = Vector2(72, 0)
		rl.add_child(r_lbl)

		var n_box := HBoxContainer.new()
		n_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_box.add_theme_constant_override("separation", 8)
		n_box.add_child(AetherTheme.make_label(str(e["player_name"]), 13, Color.WHITE, "bold"))
		if is_me:
			var you_p := PanelContainer.new()
			you_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.22), AetherTheme.GOLD, 1, 999, 7, 1))
			you_p.add_child(AetherTheme.make_label("YOU", 9, AetherTheme.GOLD_BRIGHT, "black"))
			n_box.add_child(you_p)
		rl.add_child(n_box)

		var t_lbl := AetherTheme.make_label(LeaderboardService.format_score(active_game, e), 13, accent, "black", HORIZONTAL_ALIGNMENT_RIGHT)
		t_lbl.custom_minimum_size = Vector2(120, 0)
		rl.add_child(t_lbl)

		var w_lbl := AetherTheme.make_label(str(int(e["runs_completed"])), 13, AetherTheme.TEXT_SEC, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
		w_lbl.custom_minimum_size = Vector2(68, 0)
		rl.add_child(w_lbl)

		row_panel.add_child(rl)
		_rows_box.add_child(row_panel)
