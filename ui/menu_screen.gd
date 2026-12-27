class_name MenuScreen
extends Control
## Premium 4-Tab AAA Game Hub (v1.7.0) backed by editable res://ui/menu_screen.tscn:
##   Tab 1 ("play"):       Full-bleed animated Hero Spotlight + big ▶ PLAY CTA + 1-finger Realm Strip
##   Tab 2 ("loadout"):    2 Visual Relic Slots + large 2-col Relic & Boon Pool cards
##   Tab 3 ("challenges"): Shattered Realms Gauntlet + Daily Rift (2×) + Stackable Heat Dial (0..6)
##   Tab 4 ("ranks"):      Global Top-50 Leaderboards + 24 Mastery Stars

signal back_home
signal open_leaderboard
signal open_settings
signal launch_game(game_id: String)
signal launch_gauntlet
signal launch_daily_rift

var active_tab: String = "play"
var _selected_game_id: String = "runeslinger"
var _loadout_sub: String = "relics" # relics | boons
var _ranks_sub: String = "leaderboard" # leaderboard | mastery
var _lb_game_id: String = "runeslinger"
var _hero_art: CardArtwork = null

# Keep alias for QA & TouchScroller introspection
var _cards_scroll: ScrollContainer = null

@onready var _brand: HBoxContainer = %Brand
@onready var _player_pill: PanelContainer = %PlayerPill
@onready var _player_lbl: Label = %PlayerLabel
@onready var _sparks_lbl: Label = %SparksLabel
@onready var _st_btn: Button = %SettingsButton
@onready var _home_btn: Button = %HomeButton

@onready var _tab_play: VBoxContainer = %TabPlay
@onready var _tab_loadout: VBoxContainer = %TabLoadout
@onready var _tab_challenges: VBoxContainer = %TabChallenges
@onready var _tab_ranks: VBoxContainer = %TabRanks

# Play tab
@onready var _hero_stage: PanelContainer = %HeroStage
@onready var _hero_art_host: Control = %HeroArtHost
@onready var _hero_badges: HBoxContainer = %HeroBadges
@onready var _hero_title: Label = %HeroTitle
@onready var _hero_tagline: Label = %HeroTagline
@onready var _hero_relics_row: HBoxContainer = %HeroRelicsRow
@onready var _hero_play_btn: Button = %HeroPlayButton
@onready var _realm_scroll: ScrollContainer = %RealmStripScroll
@onready var _realm_row: HBoxContainer = %RealmStripRow

# Loadout tab
@onready var _loadout_slots: HBoxContainer = %LoadoutSlotsRow
@onready var _sub_relics_btn: Button = %SubRelicsBtn
@onready var _sub_boons_btn: Button = %SubBoonsBtn
@onready var _loadout_scroll: ScrollContainer = %LoadoutScroll
@onready var _loadout_grid: GridContainer = %LoadoutGrid

# Challenges tab
@onready var _featured_row: HBoxContainer = %FeaturedRow
@onready var _heat_title: Label = %HeatTitle
@onready var _heat_reset_btn: Button = %HeatResetBtn
@onready var _heat_grid: GridContainer = %HeatGrid

# Ranks tab
@onready var _sub_lb_btn: Button = %SubLbBtn
@onready var _sub_stars_btn: Button = %SubStarsBtn
@onready var _ranks_refresh_btn: Button = %RanksRefreshBtn
@onready var _lb_realm_scroll: ScrollContainer = %LbRealmScroll
@onready var _lb_realm_row: HBoxContainer = %LbRealmRow
@onready var _ranks_scroll: ScrollContainer = %RanksScroll
@onready var _ranks_list: VBoxContainer = %RanksList

# Bottom Nav
@onready var _nav_play: Button = %NavPlay
@onready var _nav_loadout: Button = %NavLoadout
@onready var _nav_challenges: Button = %NavChallenges
@onready var _nav_ranks: Button = %NavRanks

func _ready() -> void:
	AetherTheme.fill_parent(self)
	_cards_scroll = _realm_scroll
	var last_id := str(SaveStore.last_game_id)
	if not last_id.is_empty() and not GameRegistry.find_game_by_id(last_id).is_empty():
		_selected_game_id = last_id
	_lb_game_id = _selected_game_id

	_brand.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			AudioFX.play("ui_click")
			back_home.emit()
	)
	_st_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		open_settings.emit()
	)
	_home_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		back_home.emit()
	)
	_hero_play_btn.pressed.connect(func() -> void:
		AudioFX.play("overdrive_pop", 1.05)
		launch_game.emit(_selected_game_id)
	)

	# Bottom tab wiring
	_nav_play.pressed.connect(func() -> void: switch_tab("play"))
	_nav_loadout.pressed.connect(func() -> void: switch_tab("loadout"))
	_nav_challenges.pressed.connect(func() -> void: switch_tab("challenges"))
	_nav_ranks.pressed.connect(func() -> void: switch_tab("ranks"))

	# Sub-tab wiring
	_sub_relics_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_loadout_sub = "relics"
		_loadout_scroll.scroll_vertical = 0
		_refresh_loadout_tab()
	)
	_sub_boons_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_loadout_sub = "boons"
		_loadout_scroll.scroll_vertical = 0
		_refresh_loadout_tab()
	)
	_heat_reset_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		for hm in EndgameDirector.HEAT_MODS:
			if SaveStore.is_heat_on(str(hm["id"])):
				SaveStore.toggle_heat(str(hm["id"]))
		_refresh_challenges_tab()
		_refresh_top_status()
	)
	_sub_lb_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_ranks_sub = "leaderboard"
		_ranks_scroll.scroll_vertical = 0
		LeaderboardService.refresh_leaderboard_cloud(_lb_game_id)
		_refresh_ranks_tab()
	)
	_sub_stars_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_ranks_sub = "mastery"
		_ranks_scroll.scroll_vertical = 0
		_refresh_ranks_tab()
	)
	_ranks_refresh_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		LeaderboardService.refresh_leaderboard_cloud(_lb_game_id)
		_refresh_ranks_tab()
	)

	# Attach 1-finger inertial TouchScrollers everywhere!
	TouchScroller.attach(_realm_scroll, true)
	TouchScroller.attach(_loadout_scroll, false)
	TouchScroller.attach(_lb_realm_scroll, true)
	TouchScroller.attach(_ranks_scroll, false)

	LeaderboardService.leaderboard_updated.connect(_on_lb_updated)
	SettingsStore.settings_changed.connect(_refresh_top_status)
	get_viewport().size_changed.connect(_on_viewport_resized)

	_refresh_top_status()
	_rebuild_realm_strip()
	_refresh_hero_spotlight()
	_on_viewport_resized()
	switch_tab(active_tab, true)

func switch_tab(tab_name: String, silent: bool = false) -> void:
	if not silent and active_tab != tab_name:
		AudioFX.play("ui_click")
	active_tab = tab_name
	_tab_play.visible = (tab_name == "play")
	_tab_loadout.visible = (tab_name == "loadout")
	_tab_challenges.visible = (tab_name == "challenges")
	_tab_ranks.visible = (tab_name == "ranks")

	var nav_map := {
		"play": _nav_play,
		"loadout": _nav_loadout,
		"challenges": _nav_challenges,
		"ranks": _nav_ranks,
	}
	for k in nav_map.keys():
		var btn: Button = nav_map[k]
		var on := (str(k) == tab_name)
		var st := AetherTheme.box(
			Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.24) if on else Color(12.0/255.0, 17.0/255.0, 34.0/255.0, 0.80),
			AetherTheme.GOLD if on else Color(1, 1, 1, 0.12),
			2 if on else 1, 12, 12, 8
		)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", st)
		btn.add_theme_stylebox_override("pressed", st)
		btn.add_theme_color_override("font_color", AetherTheme.GOLD_BRIGHT if on else AetherTheme.TEXT_SEC)

	_refresh_top_status()
	match tab_name:
		"play":
			_refresh_hero_spotlight()
			_rebuild_realm_strip()
		"loadout":
			_refresh_loadout_tab()
		"challenges":
			_refresh_challenges_tab()
		"ranks":
			LeaderboardService.refresh_leaderboard_cloud(_lb_game_id)
			_refresh_ranks_tab()

func open_ranks_for(gid: String) -> void:
	_lb_game_id = gid
	_ranks_sub = "leaderboard"
	switch_tab("ranks", true)

func _on_viewport_resized() -> void:
	var vp := get_viewport().get_visible_rect().size
	_loadout_grid.columns = 1 if vp.x < 700.0 else 2
	_heat_grid.columns = 2 if vp.x < 880.0 else 4
	_realm_scroll.custom_minimum_size.y = 96.0 if vp.y < 580.0 else 110.0
	_hero_title.add_theme_font_size_override("font_size", 26 if vp.x < 820.0 else 34)
	_hero_play_btn.custom_minimum_size = Vector2(178.0 if vp.x < 820.0 else 224.0, 54.0 if vp.y < 580.0 else 62.0)

func _refresh_top_status() -> void:
	var pname := SettingsStore.player_name
	_player_pill.visible = not pname.is_empty()
	_player_lbl.text = "● " + pname
	_sparks_lbl.text = "✦ %d" % SaveStore.sparks
	var h := SaveStore.get_heat_level()
	_nav_loadout.text = "⚡ LOADOUT (%d/2)" % SaveStore.equipped_relics.size()
	_nav_challenges.text = ("🔥 CHALLENGES (H%d)" % h) if h > 0 else "🔥 CHALLENGES"
	_nav_ranks.text = "🏆 RANKS (★%d)" % SaveStore.get_total_mastery_stars()

func _short_title(raw: String) -> String:
	var parts := raw.split(":")
	return parts[0].strip_edges().to_upper()

# ---------------------------------------------------------------------------
# TAB 1: PLAY (Hero Spotlight + 1-Finger Realm Strip)
# ---------------------------------------------------------------------------
func _refresh_hero_spotlight() -> void:
	var g := GameRegistry.find_game_by_id(_selected_game_id)
	if g.is_empty():
		g = GameRegistry.GAMES[0]
		_selected_game_id = str(g["id"])
	var gid := str(g["id"])
	var accent: Color = g["accent_color"]

	# Swap live animated artwork full-bleed
	for ch in _hero_art_host.get_children():
		ch.queue_free()
	var art_bg := ColorRect.new()
	art_bg.color = Color("#060912")
	AetherTheme.fill_parent(art_bg)
	_hero_art_host.add_child(art_bg)
	_hero_art = CardArtwork.new()
	_hero_art.game_id = gid
	AetherTheme.fill_parent(_hero_art)
	_hero_art_host.add_child(_hero_art)

	# Accent hero stage frame & massive PLAY CTA
	_hero_stage.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 14.0/255.0, 28.0/255.0, 0.96), accent, 2, 20, 0, 0, 0.65, 26))
	var cta_n := AetherTheme.box(accent, Color(1, 1, 1, 0.72), 2, 16, 26, 14, 0.48, 22)
	cta_n.shadow_color = Color(accent.r, accent.g, accent.b, 0.50)
	var cta_h := AetherTheme.box(accent.lightened(0.14), Color.WHITE, 2, 16, 26, 14, 0.62, 28)
	cta_h.shadow_color = Color(accent.r, accent.g, accent.b, 0.68)
	var cta_p := AetherTheme.box(accent.darkened(0.15), Color.WHITE, 2, 16, 26, 14)
	_hero_play_btn.add_theme_stylebox_override("normal", cta_n)
	_hero_play_btn.add_theme_stylebox_override("hover", cta_h)
	_hero_play_btn.add_theme_stylebox_override("pressed", cta_p)
	_hero_play_btn.text = "▶  PLAY REALM"

	# Badges (Genre + Personal Best + Mastery Stars + Active Heat)
	for ch in _hero_badges.get_children():
		ch.queue_free()
	_hero_badges.add_child(_make_pill(str(g["genre"]).to_upper(), accent, Color(10.0/255.0, 14.0/255.0, 28.0/255.0, 0.88), Color.WHITE))
	var rec := SaveStore.get_record(gid)
	var best_txt := str(rec.get("best_score_label", ""))
	if LeaderboardService.is_wave_game(gid):
		var snap := LeaderboardService.fetch_leaderboard(gid, 1)
		if snap["my_entry"] != null:
			best_txt = "BEST WAVE %d" % int((snap["my_entry"] as Dictionary).get("best_wave", 1))
		else:
			best_txt = "WAVE ARENA"
	elif best_txt.is_empty():
		best_txt = "UNCONQUERED"
	else:
		best_txt = "BEST " + best_txt
	_hero_badges.add_child(_make_pill(best_txt, AetherTheme.GOLD, Color(14.0/255.0, 12.0/255.0, 24.0/255.0, 0.88), AetherTheme.GOLD_BRIGHT))
	var m_stars := SaveStore.get_mastery_count(gid)
	var m_heat := int(SaveStore.get_mastery(gid).get("best_heat", 0))
	var star_txt := SaveStore.format_stars(gid) + (("  🔥H%d" % m_heat) if m_heat > 0 else "")
	_hero_badges.add_child(_make_pill(star_txt, AetherTheme.GOLD if m_stars >= 3 else AetherTheme.BORDER_GLASS, Color(10.0/255.0, 14.0/255.0, 28.0/255.0, 0.88), AetherTheme.GOLD if m_stars > 0 else AetherTheme.TEXT_SEC))

	_hero_title.text = str(g["title"]).to_upper()
	_hero_tagline.text = StoryDirector.get_briefing(gid)

	# Equipped Relics & Active Heat preview chips (tap to jump to Loadout/Challenges)
	for ch in _hero_relics_row.get_children():
		ch.queue_free()
	if SaveStore.equipped_relics.is_empty():
		var hint_btn := AetherTheme.make_button("⚡ Equip Relics in Loadout", "chip", "sm")
		hint_btn.pressed.connect(func() -> void: switch_tab("loadout"))
		_hero_relics_row.add_child(hint_btn)
	else:
		for rid in SaveStore.equipped_relics:
			var r := RelicEngine.find_relic(rid)
			if not r.is_empty():
				var rcol := Color(str(r["col"]))
				_hero_relics_row.add_child(_make_pill("%s %s" % [str(r["icon"]), str(r["name"])], rcol, Color(rcol.r * 0.16, rcol.g * 0.16, rcol.b * 0.22, 0.90), Color.WHITE))
	var cur_h := SaveStore.get_heat_level()
	if cur_h > 0:
		_hero_relics_row.add_child(_make_pill("🔥 HEAT %d (%.2f× ✦)" % [cur_h, 1.0 + float(cur_h) * 0.35], Color("#f97316"), Color(0.24, 0.08, 0.04, 0.90), Color("#fed7aa")))

func _rebuild_realm_strip() -> void:
	for ch in _realm_row.get_children():
		ch.queue_free()
	for g in GameRegistry.GAMES:
		var gid := str(g["id"])
		var accent: Color = g["accent_color"]
		var selected := (gid == _selected_game_id)

		var tile := Button.new()
		tile.custom_minimum_size = Vector2(174.0, 94.0)
		tile.focus_mode = Control.FOCUS_NONE
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb := AetherTheme.box(
			Color(18.0/255.0, 24.0/255.0, 44.0/255.0, 0.98) if selected else Color(10.0/255.0, 14.0/255.0, 28.0/255.0, 0.92),
			AetherTheme.GOLD if selected else Color(accent.r, accent.g, accent.b, 0.38),
			3 if selected else 1, 14, 0, 0, 0.55 if selected else 0.30, 18 if selected else 10
		)
		if selected:
			sb.shadow_color = Color(AetherTheme.GOLD.r, AetherTheme.GOLD.g, AetherTheme.GOLD.b, 0.42)
		tile.add_theme_stylebox_override("normal", sb)
		tile.add_theme_stylebox_override("hover", AetherTheme.box(Color(22.0/255.0, 30.0/255.0, 54.0/255.0, 0.98), accent, 2, 14, 0, 0))
		tile.add_theme_stylebox_override("pressed", sb)
		tile.clip_contents = true

		# Live mini artwork backdrop
		var art := CardArtwork.new()
		art.game_id = gid
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		AetherTheme.fill_parent(art)
		tile.add_child(art)

		var scrim := ColorRect.new()
		scrim.color = Color(0.02, 0.03, 0.08, 0.42 if selected else 0.62)
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		AetherTheme.fill_parent(scrim)
		tile.add_child(scrim)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		AetherTheme.fill_parent(pad)
		pad.add_theme_constant_override("margin_left", 10)
		pad.add_theme_constant_override("margin_right", 10)
		pad.add_theme_constant_override("margin_top", 8)
		pad.add_theme_constant_override("margin_bottom", 8)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_END
		vb.add_theme_constant_override("separation", 2)
		var st_l := AetherTheme.make_label(SaveStore.format_stars(gid), 12, AetherTheme.GOLD if SaveStore.get_mastery_count(gid) > 0 else Color(1, 1, 1, 0.45), "black")
		st_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(st_l)
		var nm_l := AetherTheme.make_label(_short_title(str(g["title"])), 14, AetherTheme.GOLD_BRIGHT if selected else Color.WHITE, "cinzel_black")
		nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nm_l)
		pad.add_child(vb)
		tile.add_child(pad)

		var cap_id := gid
		tile.pressed.connect(func() -> void:
			if _selected_game_id != cap_id:
				AudioFX.play("ui_click")
				_selected_game_id = cap_id
				_refresh_hero_spotlight()
				_rebuild_realm_strip()
		)
		_realm_row.add_child(tile)

# ---------------------------------------------------------------------------
# TAB 2: LOADOUT (2 Visual Relic Slots + Big Relics & Boon Pool Cards)
# ---------------------------------------------------------------------------
func _refresh_loadout_tab() -> void:
	_sub_relics_btn.text = "⚡ RELICS (%d/2)" % SaveStore.equipped_relics.size()
	_sub_boons_btn.text = "✦ BOONS (%d/4)" % SaveStore.get_unlocked_boon_count()
	_style_sub_tab(_sub_relics_btn, _loadout_sub == "relics")
	_style_sub_tab(_sub_boons_btn, _loadout_sub == "boons")

	# 2 Big Visual Equipped Slots
	for ch in _loadout_slots.get_children():
		ch.queue_free()
	for si in range(2):
		var has_r := si < SaveStore.equipped_relics.size()
		var r := RelicEngine.find_relic(SaveStore.equipped_relics[si]) if has_r else {}
		var col := Color(str(r.get("col", "#475569"))) if has_r else Color("#475569")
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_stylebox_override("panel", AetherTheme.box(
			Color(col.r * 0.18, col.g * 0.18, col.b * 0.24, 0.92) if has_r else Color(10.0/255.0, 14.0/255.0, 26.0/255.0, 0.80),
			AetherTheme.GOLD if has_r else Color(1, 1, 1, 0.16), 2 if has_r else 1, 12, 14, 8
		))
		var txt := ("SLOT %d:  %s %s" % [si + 1, str(r["icon"]), str(r["name"]).to_upper()]) if has_r else ("SLOT %d:  EMPTY — TAP RELIC BELOW" % (si + 1))
		slot.add_child(AetherTheme.make_label(txt, 14, AetherTheme.GOLD_BRIGHT if has_r else AetherTheme.TEXT_MUTED, "extrabold"))
		_loadout_slots.add_child(slot)

	for ch in _loadout_grid.get_children():
		ch.queue_free()

	if _loadout_sub == "relics":
		for r in RelicEngine.RELICS:
			var rid := str(r["id"])
			var col := Color(str(r["col"]))
			var unlocked := SaveStore.is_relic_unlocked(rid)
			var equipped := SaveStore.has_equipped_relic(rid)
			var cost := int(r["cost"])

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			var bg := Color(col.r * 0.18, col.g * 0.16, col.b * 0.22, 0.95) if equipped else (Color(13.0/255.0, 18.0/255.0, 34.0/255.0, 0.94) if unlocked else Color(9.0/255.0, 12.0/255.0, 22.0/255.0, 0.86))
			card.add_theme_stylebox_override("panel", AetherTheme.box(bg, AetherTheme.GOLD if equipped else (col if unlocked else Color(1, 1, 1, 0.14)), 2 if equipped else 1, 16, 16, 14))

			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_theme_constant_override("separation", 14)

			var ic := PanelContainer.new()
			ic.custom_minimum_size = Vector2(54, 54)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.add_theme_stylebox_override("panel", AetherTheme.box(Color(col.r, col.g, col.b, 0.20 if unlocked else 0.08), AetherTheme.GOLD if equipped else col, 2, 14, 0, 0))
			var il := AetherTheme.make_label(str(r["icon"]) if unlocked else "🔒", 24, col.lightened(0.2) if unlocked else AetherTheme.TEXT_MUTED, "black", HORIZONTAL_ALIGNMENT_CENTER)
			il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ic.add_child(il)
			row.add_child(ic)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info.add_theme_constant_override("separation", 4)
			info.add_child(AetherTheme.make_label(str(r["name"]).to_upper(), 16, AetherTheme.GOLD_BRIGHT if equipped else (Color.WHITE if unlocked else AetherTheme.TEXT_MUTED), "cinzel_black"))
			var dl := AetherTheme.make_label(str(r["desc"]), 13, AetherTheme.TEXT_SEC if unlocked else AetherTheme.TEXT_MUTED, "semibold")
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(dl)
			row.add_child(info)

			if unlocked:
				var btn := AetherTheme.make_button("✓ EQUIPPED" if equipped else "EQUIP", "primary" if equipped else "accent", "sm", col)
				btn.custom_minimum_size = Vector2(116, 46)
				btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				btn.mouse_filter = Control.MOUSE_FILTER_PASS
				var cap_id := rid
				btn.pressed.connect(func() -> void:
					AudioFX.play("overdrive_pop" if not SaveStore.has_equipped_relic(cap_id) else "ui_click", 1.1)
					SaveStore.toggle_equip_relic(cap_id)
					_refresh_loadout_tab()
					_refresh_top_status()
				)
				row.add_child(btn)
			else:
				var can_buy := SaveStore.sparks >= cost
				var btn := AetherTheme.make_button("✦ %d" % cost, "primary" if can_buy else "glass", "sm")
				btn.custom_minimum_size = Vector2(110, 46)
				btn.disabled = not can_buy
				btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				btn.mouse_filter = Control.MOUSE_FILTER_PASS
				var cap_id := rid
				var cap_cost := cost
				btn.pressed.connect(func() -> void:
					if SaveStore.buy_relic_with_sparks(cap_id, cap_cost):
						AudioFX.play("level_up", 1.15)
						CombatJuice.trigger_haptic("victory", true)
						_refresh_loadout_tab()
						_refresh_top_status()
				)
				row.add_child(btn)

			card.add_child(row)
			_loadout_grid.add_child(card)
	else:
		for b in BoonEngine.BOONS:
			if not bool(b.get("expansion", false)):
				continue
			var bid := str(b["id"])
			var col := Color(str(b["col"]))
			var unlocked := SaveStore.is_boon_unlocked(bid)
			var cost := int(b.get("cost", 150))
			var evo: Dictionary = BoonEngine.EVOLUTIONS.get(str(b["evo"]), {})

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.mouse_filter = Control.MOUSE_FILTER_PASS
			card.add_theme_stylebox_override("panel", AetherTheme.box(Color(col.r * 0.14, col.g * 0.14, col.b * 0.20, 0.94), col if unlocked else Color(1, 1, 1, 0.16), 2 if unlocked else 1, 16, 16, 14))
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_theme_constant_override("separation", 14)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info.add_theme_constant_override("separation", 4)
			info.add_child(AetherTheme.make_label("%s  %s" % [str(evo.get("icon", "✦")), str(b["name"]).to_upper()], 17, Color.WHITE, "cinzel_black"))
			var dl := AetherTheme.make_label(str(b["desc"]), 13, AetherTheme.TEXT_SEC, "semibold")
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(dl)
			if not evo.is_empty():
				info.add_child(AetherTheme.make_label("★ Duo Evolution: %s" % str(evo["name"]), 13, AetherTheme.GOLD_BRIGHT, "extrabold"))
			row.add_child(info)

			if unlocked:
				var ok := AetherTheme.make_label("✓ ACTIVE", 14, AetherTheme.EMERALD, "black", HORIZONTAL_ALIGNMENT_CENTER)
				ok.custom_minimum_size = Vector2(106, 0)
				ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(ok)
			else:
				var can_buy := SaveStore.sparks >= cost
				var btn := AetherTheme.make_button("✦ %d" % cost, "primary" if can_buy else "glass", "sm")
				btn.custom_minimum_size = Vector2(110, 46)
				btn.disabled = not can_buy
				btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				btn.mouse_filter = Control.MOUSE_FILTER_PASS
				var cap_id := bid
				var cap_c := cost
				btn.pressed.connect(func() -> void:
					if SaveStore.buy_boon_with_sparks(cap_id, cap_c):
						AudioFX.play("level_up", 1.18)
						CombatJuice.trigger_haptic("victory", true)
						_refresh_loadout_tab()
						_refresh_top_status()
				)
				row.add_child(btn)

			card.add_child(row)
			_loadout_grid.add_child(card)

# ---------------------------------------------------------------------------
# TAB 3: CHALLENGES (Gauntlet Banner + Daily Rift Banner + Stackable Heat Dial)
# ---------------------------------------------------------------------------
func _refresh_challenges_tab() -> void:
	for ch in _featured_row.get_children():
		ch.queue_free()

	# Banner 1: Shattered Realms Gauntlet
	var g_rec := SaveStore.get_record("gauntlet")
	var g_best := str(g_rec.get("best_score_label", ""))
	var g_card := _make_challenge_banner(
		"runeslinger", AetherTheme.GOLD, "✦ 6-REALM MARATHON",
		"SHATTERED REALMS GAUNTLET",
		"Conquer all 6 Boss Realms back-to-back in a single continuous run.",
		("BEST TIME: " + g_best) if not g_best.is_empty() else "6 PORTALS • 1 CONTINUOUS CLOCK",
		"✦  PLAY GAUNTLET", true, func() -> void: launch_gauntlet.emit()
	)
	_featured_row.add_child(g_card)

	# Banner 2: Seeded UTC Daily Rift
	var di := EndgameDirector.get_today_daily()
	var rid := str(di["realm_id"])
	var rmeta := GameRegistry.find_game_by_id(rid)
	var d_card := _make_challenge_banner(
		rid, Color("#c084fc"), "☄ DAILY RIFT • 2× ✦ SPARKS",
		_short_title(str(rmeta.get("title", rid))),
		str(di["banner"]),
		"DATE: %s  •  DEDICATED LEADERBOARD" % str(di["date_key"]),
		"☄  ENTER DAILY RIFT", false, func() -> void: launch_daily_rift.emit()
	)
	_featured_row.add_child(d_card)

	# Heat Dial Section
	var lvl := SaveStore.get_heat_level()
	var mult := 1.0 + float(lvl) * 0.35
	_heat_title.text = "🔥 HEAT DIAL  •  %d / 6  (%.2f× ✦ SPARKS)" % [lvl, mult]
	_heat_reset_btn.visible = lvl > 0

	for ch in _heat_grid.get_children():
		ch.queue_free()
	for hm in EndgameDirector.HEAT_MODS:
		var hid := str(hm["id"])
		var col := Color(str(hm["col"]))
		var active := SaveStore.is_heat_on(hid)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 68)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var st := AetherTheme.box(
			Color(col.r * 0.24, col.g * 0.14, col.b * 0.16, 0.96) if active else Color(11.0/255.0, 15.0/255.0, 28.0/255.0, 0.90),
			col if active else Color(1, 1, 1, 0.16), 2 if active else 1, 14, 12, 8
		)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", AetherTheme.box(Color(col.r * 0.28, col.g * 0.18, col.b * 0.20, 0.98), col, 2, 14, 12, 8))
		btn.add_theme_stylebox_override("pressed", st)
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 2)
		var t1 := AetherTheme.make_label("%s %s (+%d)" % [str(hm["icon"]), str(hm["name"]).to_upper(), int(hm["heat"])], 14, AetherTheme.GOLD_BRIGHT if active else Color.WHITE, "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
		t1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(t1)
		var t2 := AetherTheme.make_label("🔥 ACTIVE" if active else str(hm["desc"]), 11, col.lightened(0.25) if active else AetherTheme.TEXT_MUTED, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
		t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(t2)
		btn.add_child(vb)
		var cap_h := hid
		btn.pressed.connect(func() -> void:
			AudioFX.play("overdrive_pop" if not SaveStore.is_heat_on(cap_h) else "ui_click", 1.05)
			SaveStore.toggle_heat(cap_h)
			_refresh_challenges_tab()
			_refresh_top_status()
		)
		_heat_grid.add_child(btn)

func _make_challenge_banner(art_gid: String, accent: Color, kicker: String, title_txt: String, sub_txt: String, foot_txt: String, cta_txt: String, is_gold: bool, on_go: Callable) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	card.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 14.0/255.0, 28.0/255.0, 0.96), accent, 2, 18, 0, 0, 0.55, 22))

	var art := CardArtwork.new()
	art.game_id = art_gid
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AetherTheme.fill_parent(art)
	card.add_child(art)

	var scrim := ColorRect.new()
	scrim.color = Color(0.03, 0.03, 0.08, 0.68)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AetherTheme.fill_parent(scrim)
	card.add_child(scrim)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 16)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.add_child(_make_pill(kicker, accent, Color(10.0/255.0, 10.0/255.0, 24.0/255.0, 0.90), accent.lightened(0.25)))
	var tl := AetherTheme.make_label(title_txt, 24, AetherTheme.CREAM, "cinzel_black")
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(tl)
	var sl := AetherTheme.make_label(sub_txt, 14, AetherTheme.TEXT_MAIN, "semibold")
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sl)
	vb.add_child(AetherTheme.make_label(foot_txt, 12, AetherTheme.GOLD_BRIGHT, "extrabold"))
	var btn := AetherTheme.make_button(cta_txt, "primary" if is_gold else "accent", "play", accent)
	btn.pressed.connect(on_go)
	vb.add_child(btn)
	pad.add_child(vb)
	card.add_child(pad)
	return card

# ---------------------------------------------------------------------------
# TAB 4: RANKS (Global Top-50 Leaderboards + 24 Mastery Stars)
# ---------------------------------------------------------------------------
func _on_lb_updated(gid: String) -> void:
	if is_inside_tree() and active_tab == "ranks" and _ranks_sub == "leaderboard" and gid == _lb_game_id:
		_refresh_ranks_tab()

func _refresh_ranks_tab() -> void:
	_sub_stars_btn.text = "★ MASTERY (%d/24)" % SaveStore.get_total_mastery_stars()
	_style_sub_tab(_sub_lb_btn, _ranks_sub == "leaderboard")
	_style_sub_tab(_sub_stars_btn, _ranks_sub == "mastery")
	_lb_realm_scroll.visible = (_ranks_sub == "leaderboard")
	_ranks_refresh_btn.visible = (_ranks_sub == "leaderboard")

	for ch in _ranks_list.get_children():
		ch.queue_free()

	if _ranks_sub == "mastery":
		for g in GameRegistry.GAMES:
			var gid := str(g["id"])
			var accent: Color = g["accent_color"]
			var rec := SaveStore.get_record(gid)
			var best := str(rec.get("best_score_label", "—"))
			var m_stars := SaveStore.get_mastery_count(gid)
			var m_heat := int(SaveStore.get_mastery(gid).get("best_heat", 0))

			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_theme_stylebox_override("panel", AetherTheme.box(
				Color(14.0/255.0, 20.0/255.0, 36.0/255.0, 0.92),
				AetherTheme.GOLD if m_stars >= 3 else Color(accent.r, accent.g, accent.b, 0.40),
				2 if m_stars >= 3 else 1, 14, 18, 12
			))
			var h := HBoxContainer.new()
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_theme_constant_override("separation", 12)
			var lv := VBoxContainer.new()
			lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lv.add_theme_constant_override("separation", 2)
			lv.add_child(AetherTheme.make_label(str(g["title"]).to_upper(), 16, Color.WHITE, "cinzel_black"))
			lv.add_child(AetherTheme.make_label(StoryDirector.get_briefing(gid), 13, AetherTheme.TEXT_MUTED, "regular"))
			h.add_child(lv)
			var rv := VBoxContainer.new()
			rv.alignment = BoxContainer.ALIGNMENT_CENTER
			var st_txt := SaveStore.format_stars(gid) + (("  🔥H%d" % m_heat) if m_heat > 0 else "")
			rv.add_child(AetherTheme.make_label(st_txt, 16, AetherTheme.GOLD if m_stars > 0 else AetherTheme.TEXT_MUTED, "black", HORIZONTAL_ALIGNMENT_RIGHT))
			rv.add_child(AetherTheme.make_label(best, 14, accent, "extrabold", HORIZONTAL_ALIGNMENT_RIGHT))
			h.add_child(rv)
			row.add_child(h)
			_ranks_list.add_child(row)
		return

	# Realm tabs strip for Leaderboards
	for ch in _lb_realm_row.get_children():
		ch.queue_free()
	var short_titles := {
		"runeslinger": "Runeslinger", "aether-clock": "Aether-Clock", "chrono-siege": "Chrono-Siege",
		"sky-forge": "Sky-Forge", "abyssal-vault": "Abyssal", "cinder-rail": "Cinder-Rail",
		"rift-blade": "Rift-Blade", "astral-survivor": "Astral", "gauntlet": "★ Gauntlet", "daily-rift": "☄ Daily Rift",
	}
	for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor", "gauntlet", "daily-rift"]:
		var btn := AetherTheme.make_button(short_titles[gid], "chip_active" if _lb_game_id == gid else "chip", "sm")
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		var cap_g: String = gid
		btn.pressed.connect(func() -> void:
			AudioFX.play("ui_click")
			_lb_game_id = cap_g
			LeaderboardService.refresh_leaderboard_cloud(_lb_game_id)
			_refresh_ranks_tab()
		)
		_lb_realm_row.add_child(btn)

	var snap := LeaderboardService.fetch_leaderboard(_lb_game_id, 50)
	var entries: Array = snap["entries"]
	var meta := GameRegistry.find_game_by_id(_lb_game_id)
	var accent: Color = meta.get("accent_color", AetherTheme.GOLD)
	var my_rank := int(snap["my_rank"])
	var tot := int(snap["total_players"])
	var summary := PanelContainer.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	summary.add_theme_stylebox_override("panel", AetherTheme.box(Color(16.0/255.0, 22.0/255.0, 42.0/255.0, 0.92), accent, 1, 12, 16, 10))
	var sum_txt := "YOUR RANK: %s   •   %s" % [("#%d / %d" % [my_rank, tot]) if my_rank > 0 else "UNRANKED", "Global Cloud Live" if str(snap["source"]) == "cloud" else "Local Standings"]
	summary.add_child(AetherTheme.make_label(sum_txt, 14, AetherTheme.CREAM, "extrabold"))
	_ranks_list.add_child(summary)

	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var rank := i + 1
		var is_me := bool(e.get("is_current_user", false))
		var rcard := PanelContainer.new()
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcard.mouse_filter = Control.MOUSE_FILTER_PASS
		var rbg := Color(accent.r * 0.22, accent.g * 0.20, accent.b * 0.28, 0.94) if is_me else Color(11.0/255.0, 16.0/255.0, 30.0/255.0, 0.88)
		rcard.add_theme_stylebox_override("panel", AetherTheme.box(rbg, AetherTheme.GOLD if is_me else Color(1, 1, 1, 0.08), 2 if is_me else 1, 12, 16, 10))
		var rh := HBoxContainer.new()
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_theme_constant_override("separation", 14)
		var rcol := AetherTheme.GOLD if rank == 1 else (Color("#e2e8f0") if rank == 2 else (Color("#f59e0b") if rank == 3 else AetherTheme.TEXT_MUTED))
		var r_lbl := AetherTheme.make_label("#%d" % rank, 16, rcol, "black")
		r_lbl.custom_minimum_size = Vector2(46, 0)
		rh.add_child(r_lbl)
		var n_lbl := AetherTheme.make_label(str(e.get("player_name", "Player")) + ("  (YOU)" if is_me else ""), 15, AetherTheme.GOLD_BRIGHT if is_me else Color.WHITE, "extrabold" if is_me else "semibold")
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(n_lbl)
		rh.add_child(AetherTheme.make_label(LeaderboardService.format_score(_lb_game_id, e), 16, accent if is_me else AetherTheme.CREAM, "cinzel_black", HORIZONTAL_ALIGNMENT_RIGHT))
		rcard.add_child(rh)
		_ranks_list.add_child(rcard)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _make_pill(text: String, border_col: Color, bg_col: Color, text_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", AetherTheme.box(bg_col, border_col, 1, 999, 12, 5))
	var l := AetherTheme.make_label(text, 13, text_col, "extrabold")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p

func _style_sub_tab(btn: Button, active: bool) -> void:
	var st := AetherTheme.box(
		Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.22) if active else Color(14.0/255.0, 20.0/255.0, 38.0/255.0, 0.88),
		AetherTheme.GOLD if active else Color(1, 1, 1, 0.16), 2 if active else 1, 12, 16, 8
	)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_color_override("font_color", AetherTheme.GOLD_BRIGHT if active else AetherTheme.TEXT_SEC)
