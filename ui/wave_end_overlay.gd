class_name WaveEndOverlay
extends Control
## Dedicated End Screen for standalone Wave-Survival games (Rift-Blade & Astral Survivor).
## Replaces the Victory "CONQUERED!" banner with a crisp Fallen / Run Ended summary card
## showing Wave Reached, Level, Kills, Run Stat, Best Wave Record, and Wave Standings.

signal play_again
signal open_leaderboard(game_id: String)
signal exit_to_menu

var game_id: String = "rift-blade"
var source_realm_id: String = ""
var realm_title: String = ""
var accent_color: Color = Color("#ec4899")
var wave_reached: int = 1
var subtitle: String = ""
var run_stats: Dictionary = {}
var is_defeat_run: bool = false
var sparks_earned: int = 0
var heat_level: int = 0
var is_daily: bool = false
var near_miss: String = ""
var build_items: Array = []
var _new_relic: Dictionary = {}
var _mastery_res: Dictionary = {}
var _rank_info: Dictionary = {}
var _spark_mult: float = 1.0
var _relic_modal: RelicModal = null

var _result: Dictionary = {}
var _banner: CenterContainer
var _modal_layer: Control

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var mastery_gid := source_realm_id if not source_realm_id.is_empty() else game_id
	_rank_info = CombatJuice.compute_style_rank(true, maxi(1, wave_reached), int(run_stats.get("best_combo", 0)), int(run_stats.get("parries", 0)))
	if not is_defeat_run:
		_result = LeaderboardService.submit_stage_completion(game_id, maxi(1, wave_reached))
		if wave_reached >= 3:
			StoryDirector.unlock_realm_codex(mastery_gid)
		if wave_reached >= 4:
			_new_relic = RelicEngine.unlock_for_realm(mastery_gid)
		_mastery_res = SaveStore.record_mastery(mastery_gid, wave_reached >= 4, str(_rank_info["grade"]), heat_level, 0, wave_reached)
	else:
		_result = {}
	_spark_mult = EndgameDirector.get_spark_mult()
	if sparks_earned > 0:
		sparks_earned = int(roundf(float(sparks_earned) * _spark_mult))
		SaveStore.add_sparks(sparks_earned)
	if near_miss.is_empty():
		near_miss = RelicEngine.get_next_unlock_hint()
	AudioFX.set_music_energy(1.0)
	AudioFX.play("victory_fanfare" if bool(_result.get("is_new_best", false)) else "portal_open", 1.0, -1.5, 200)
	CombatJuice.trigger_haptic("overdrive", true)

	var is_new_best := bool(_result.get("is_new_best", false))
	var dim := ColorRect.new()
	dim.color = Color(5.0 / 255.0, 4.0 / 255.0, 12.0 / 255.0, 0.78)
	AetherTheme.fill_parent(dim)
	add_child(dim)

	# Ultra-snappy 0.42s beat before sliding into the Run Summary
	_banner = CenterContainer.new()
	AetherTheme.fill_parent(_banner)
	var bvb := VBoxContainer.new()
	bvb.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_theme_constant_override("separation", 6)
	var headline := "★ NEW RECORD! ★" if is_new_best else ("SO CLOSE!" if not near_miss.is_empty() else "RUN ENDED")
	var hcol := AetherTheme.GOLD if is_new_best else Color("#fb7185")
	bvb.add_child(AetherTheme.make_label(headline, 40, hcol, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	var sub_b := near_miss if not near_miss.is_empty() else ("WAVE %d REACHED" % maxi(1, wave_reached))
	bvb.add_child(AetherTheme.make_label(sub_b, 16, Color.WHITE, "extrabold", HORIZONTAL_ALIGNMENT_CENTER))
	_banner.add_child(bvb)
	add_child(_banner)

	_modal_layer = Control.new()
	_modal_layer.visible = false
	AetherTheme.fill_parent(_modal_layer)
	_build_modal(is_new_best)
	add_child(_modal_layer)

	var pop := create_tween()
	_banner.scale = Vector2(0.86, 0.86)
	_banner.pivot_offset = get_viewport_rect().size * 0.5
	pop.tween_property(_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(0.42, true).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		_banner.visible = false
		_modal_layer.visible = true
		_modal_layer.modulate = Color(1, 1, 1, 0)
		var mt := create_tween()
		mt.tween_property(_modal_layer, "modulate:a", 1.0, 0.18)
	)

func _build_modal(is_new_best: bool) -> void:
	var cc := CenterContainer.new()
	AetherTheme.fill_parent(cc)
	var border_col := AetherTheme.GOLD if is_new_best else Color("#fb7185")
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, border_col, 2, 22, 26, 20, 0.88, 30))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)

	# Realm pill
	var pill_c := CenterContainer.new()
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(accent_color.r, accent_color.g, accent_color.b, 0.14), accent_color, 1, 999, 14, 4))
	pill.add_child(AetherTheme.make_label("✦  %s" % realm_title.to_upper(), 10, accent_color, "black", HORIZONTAL_ALIGNMENT_CENTER))
	pill_c.add_child(pill)
	vb.add_child(pill_c)

	# Title + Near-Miss Hook + Style Rank badge (S / A / B / C) + Mastery Stars
	var rank_info := _rank_info if not _rank_info.is_empty() else CombatJuice.compute_style_rank(true, maxi(1, wave_reached), int(run_stats.get("best_combo", 0)), int(run_stats.get("parries", 0)))
	var title_txt := "★ NEW BEST WAVE!" if is_new_best else ("DOWNED — STILL PAID OUT" if is_defeat_run else "RUN SUMMARY")
	vb.add_child(AetherTheme.make_label(title_txt, 22, AetherTheme.GOLD if is_new_best else Color("#fb7185"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	var rrow := HBoxContainer.new()
	rrow.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_theme_constant_override("separation", 8)
	var rpill := PanelContainer.new()
	var rcol: Color = rank_info["col"]
	rpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(rcol.r, rcol.g, rcol.b, 0.16), rcol, 2, 12, 12, 4))
	rpill.add_child(AetherTheme.make_label("RANK %s • %s" % [str(rank_info["grade"]), str(rank_info["note"])], 11, rcol, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	rrow.add_child(rpill)
	if sparks_earned > 0:
		var m_note := (" (×%.1f)" % _spark_mult) if _spark_mult > 1.05 else ""
		var spill := PanelContainer.new()
		spill.add_theme_stylebox_override("panel", AetherTheme.box(Color(0.98, 0.75, 0.14, 0.16), AetherTheme.GOLD, 1, 12, 12, 4))
		spill.add_child(AetherTheme.make_label("+%d ✦%s (Total %d)" % [sparks_earned, m_note, SaveStore.sparks], 11, Color("#fde68a"), "black", HORIZONTAL_ALIGNMENT_CENTER))
		rrow.add_child(spill)
	if is_daily or heat_level > 0:
		var hpill := PanelContainer.new()
		var hcol := Color("#c084fc") if is_daily else Color("#f97316")
		hpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(hcol.r, hcol.g, hcol.b, 0.18), hcol, 1, 12, 10, 4))
		hpill.add_child(AetherTheme.make_label("☄ DAILY" if is_daily else ("🔥 HEAT %d" % heat_level), 10, hcol, "black", HORIZONTAL_ALIGNMENT_CENTER))
		rrow.add_child(hpill)
	if not is_defeat_run:
		var mastery_gid := source_realm_id if not source_realm_id.is_empty() else game_id
		var ne := int(_mastery_res.get("newly_earned", 0))
		var mpill := PanelContainer.new()
		mpill.add_theme_stylebox_override("panel", AetherTheme.box(Color(0.98, 0.75, 0.14, 0.16), AetherTheme.GOLD, 1, 12, 10, 4))
		mpill.add_child(AetherTheme.make_label(SaveStore.format_stars(mastery_gid) + ((" +%d!" % ne) if ne > 0 else ""), 11, AetherTheme.GOLD, "black", HORIZONTAL_ALIGNMENT_CENTER))
		rrow.add_child(mpill)
	vb.add_child(rrow)
	if not _new_relic.is_empty():
		var nr_p := PanelContainer.new()
		nr_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(0.98, 0.75, 0.14, 0.22), AetherTheme.GOLD, 2, 12, 14, 6))
		nr_p.add_child(AetherTheme.make_label("✦ NEW CROSS-REALM RELIC UNLOCKED: %s %s!" % [str(_new_relic["icon"]), str(_new_relic["name"]).to_upper()], 11, Color("#fde047"), "black", HORIZONTAL_ALIGNMENT_CENTER))
		vb.add_child(nr_p)
	if not near_miss.is_empty():
		var nm_lbl := AetherTheme.make_label("⚡ " + near_miss, 12, Color("#fde047"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
		nm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nm_lbl)
	elif not subtitle.is_empty():
		var sl := AetherTheme.make_label(subtitle, 11, AetherTheme.TEXT_SEC, "semibold", HORIZONTAL_ALIGNMENT_CENTER)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sl)

	# Forged Build Strip (Boons + Duo Evolutions)
	if not build_items.is_empty():
		var brow_b := HBoxContainer.new()
		brow_b.alignment = BoxContainer.ALIGNMENT_CENTER
		brow_b.add_theme_constant_override("separation", 6)
		for bi in build_items.slice(0, 6):
			var bcol := Color(str(bi.get("col", "#38bdf8")))
			var is_evo := bool(bi.get("evo", false))
			var bp := PanelContainer.new()
			bp.add_theme_stylebox_override("panel", AetherTheme.box(Color(bcol.r, bcol.g, bcol.b, 0.24 if is_evo else 0.12), AetherTheme.GOLD if is_evo else bcol, 2 if is_evo else 1, 8, 8, 3))
			bp.add_child(AetherTheme.make_label(str(bi.get("label", "")), 9, Color("#fde047") if is_evo else Color.WHITE, "black", HORIZONTAL_ALIGNMENT_CENTER))
			brow_b.add_child(bp)
		vb.add_child(brow_b)

	# 4-stat telemetry cards
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 8)
	if is_defeat_run:
		var secs_d := maxi(0, int(roundf(float(run_stats.get("elapsed_sec", 0.0)))))
		stats_row.add_child(_make_stat_box("PROGRESS", str(run_stats.get("progress", "0/3")), "Objectives", accent_color))
		stats_row.add_child(_make_stat_box("SLAIN", str(int(run_stats.get("kills", 0))), "Enemies", Color("#fb7185")))
		stats_row.add_child(_make_stat_box("COMBO", "%dx" % int(run_stats.get("best_combo", 0)), "Overdrive: %d" % int(run_stats.get("overdrives", 0)), Color("#fde047")))
		stats_row.add_child(_make_stat_box("TIME", "%02d:%02d" % [int(floor(float(secs_d) / 60.0)), secs_d % 60], "Run Clock", Color("#38bdf8")))
	else:
		var best_w := int(_result.get("best_wave", wave_reached))
		stats_row.add_child(_make_stat_box("WAVE", "Wave %d" % maxi(1, wave_reached), "★ RECORD!" if is_new_best else ("Best: Wave %d" % best_w), AetherTheme.GOLD if is_new_best else accent_color))
		stats_row.add_child(_make_stat_box("LEVEL", "Lv. %d" % int(run_stats.get("level", 1)), "Builds", Color("#38bdf8")))
		stats_row.add_child(_make_stat_box("SLAIN", str(int(run_stats.get("kills", 0))), "Combo %dx" % int(run_stats.get("best_combo", 0)), Color("#fb7185")))
		if run_stats.has("parries"):
			stats_row.add_child(_make_stat_box("PARRIES", str(int(run_stats.get("parries", 0))), "Resets: %d" % int(run_stats.get("resets", 0)), Color("#fde047")))
		else:
			var secs := maxi(0, int(roundf(float(run_stats.get("elapsed_sec", 0.0)))))
			stats_row.add_child(_make_stat_box("SURVIVED", "%02d:%02d" % [int(floor(float(secs) / 60.0)), secs % 60], "%d Blades" % int(run_stats.get("blades", 2)), Color("#34d399")))
	vb.add_child(stats_row)

	# Rank line & standings (only on leaderboard-eligible wave runs)
	if not is_defeat_run:
		var rank_txt := "RANK #%d of %d" % [int(_result.get("new_rank", 1)), int(_result.get("total_players", 1))]
		var gained := int(_result.get("ranks_gained", 0))
		var rank_col := AetherTheme.EMERALD if gained > 0 else AetherTheme.TEXT_SEC
		var rank_suffix := ("  •  ▲ +%d Rank%s!" % [gained, "s" if gained > 1 else ""]) if gained > 0 else ""
		vb.add_child(AetherTheme.make_label(rank_txt + rank_suffix, 12, rank_col, "extrabold", HORIZONTAL_ALIGNMENT_CENTER))

		var st_list := VBoxContainer.new()
		st_list.add_theme_constant_override("separation", 4)
		var after_slice: Array = _result.get("after_slice", [])
		var uid := str(_result.get("uid", ""))
		for row in after_slice:
			var is_me := bool(row.get("is_current_user", false)) or str(row.get("uid", "")) == uid
			var rp := PanelContainer.new()
			rp.add_theme_stylebox_override("panel", AetherTheme.box(Color(251.0 / 255.0, 191.0 / 255.0, 36.0 / 255.0, 0.16) if is_me else Color(18.0 / 255.0, 26.0 / 255.0, 46.0 / 255.0, 0.55), AetherTheme.GOLD if is_me else Color(1, 1, 1, 0.06), 1, 9, 12, 5))
			var rl := HBoxContainer.new()
			rl.add_theme_constant_override("separation", 8)
			var rk := AetherTheme.make_label(LeaderboardService.format_rank_badge(int(row["rank"])), 11, Color.WHITE, "black")
			rk.custom_minimum_size = Vector2(38, 0)
			rl.add_child(rk)
			var nl := AetherTheme.make_label(str(row["player_name"]) + ("  (YOU)" if is_me else ""), 11, AetherTheme.GOLD_BRIGHT if is_me else Color.WHITE, "bold")
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rl.add_child(nl)
			rl.add_child(AetherTheme.make_label(LeaderboardService.format_score(game_id, row), 11, accent_color, "black", HORIZONTAL_ALIGNMENT_RIGHT))
			rp.add_child(rl)
			st_list.add_child(rp)
		vb.add_child(st_list)

	# Action buttons
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 10)
	var retry_btn := AetherTheme.make_button("↻ RUN IT BACK (R)", "primary", "md")
	retry_btn.pressed.connect(func() -> void: play_again.emit())
	var rel_btn := AetherTheme.make_button(("⚡ Vault • 🔥%d" % SaveStore.get_heat_level()) if SaveStore.get_heat_level() > 0 else "⚡ Vault", "glass", "md")
	rel_btn.pressed.connect(func() -> void:
		if _relic_modal != null: return
		AudioFX.play("ui_click")
		var rm := RelicModal.create()
		rm.closed.connect(func() -> void:
			_relic_modal = null
			rel_btn.text = ("⚡ Vault • 🔥%d" % SaveStore.get_heat_level()) if SaveStore.get_heat_level() > 0 else "⚡ Vault"
		)
		_relic_modal = rm
		add_child(rm)
	)
	var lb_btn := AetherTheme.make_button("🏆 Leaderboard", "glass", "md")
	lb_btn.pressed.connect(func() -> void: open_leaderboard.emit(game_id))
	var menu_btn := AetherTheme.make_button("← Menu", "glass", "md")
	menu_btn.pressed.connect(func() -> void: exit_to_menu.emit())
	brow.add_child(retry_btn)
	brow.add_child(rel_btn)
	brow.add_child(lb_btn)
	brow.add_child(menu_btn)
	vb.add_child(brow)

	card.add_child(vb)
	cc.add_child(card)
	_modal_layer.add_child(cc)

func _make_stat_box(title: String, val: String, note: String, col: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", AetherTheme.box(Color(15.0 / 255.0, 22.0 / 255.0, 42.0 / 255.0, 0.85), Color(col.r, col.g, col.b, 0.40), 1, 12, 10, 8))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.add_child(AetherTheme.make_label(title, 9, AetherTheme.TEXT_MUTED, "extrabold", HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(AetherTheme.make_label(val, 16, col, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(AetherTheme.make_label(note, 9, AetherTheme.TEXT_SEC, "semibold", HORIZONTAL_ALIGNMENT_CENTER))
	pc.add_child(vb)
	return pc
