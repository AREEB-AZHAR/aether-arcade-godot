class_name VictoryOverlay
extends Control
## Two-Phase Slow-Motion Victory & FLIP Rank-Up Sequence.
## Phase 1 & Phase 2 layout live in res://ui/victory_overlay.tscn; binds via %UniqueName.

signal play_again
signal open_leaderboard(game_id: String)
signal exit_to_menu

var game_id: String = "runeslinger"
var source_realm_id: String = ""
var realm_title: String = ""
var accent_color: Color = Color("#fbbf24")
var elapsed_ms: int = 10000
var subtitle: String = ""
var best_combo: int = 0
var sparks_earned: int = 0
var loop_level: int = 0
var heat_level: int = 0
var is_daily: bool = false
var build_items: Array = []
var _new_relic: Dictionary = {}
var _mastery_res: Dictionary = {}
var _rank_info: Dictionary = {}
var _spark_mult: float = 1.0
var _relic_modal: RelicModal = null
var _result: Dictionary = {}
var _phase2_shown: bool = false

@onready var _banner_layer: CenterContainer = %BannerLayer
@onready var _conquered_tex: TextureRect = %ConqueredTex
@onready var _banner_pill: PanelContainer = %BannerRealmPill
@onready var _banner_lbl: Label = %BannerRealmLabel
@onready var _modal_layer: Control = %ModalLayer
@onready var _modal_card: PanelContainer = %ModalCard
@onready var _realm_pill: PanelContainer = %RealmPill
@onready var _realm_pill_lbl: Label = %RealmPillLabel
@onready var _player_lbl: Label = %PlayerNameLabel
@onready var _title_lbl: Label = %VictoryTitle
@onready var _sub_lbl: Label = %SubtitleLabel
@onready var _time_val: Label = %TimeValueLabel
@onready var _time_note: Label = %TimeNoteLabel
@onready var _rank_val: Label = %RankValueLabel
@onready var _rank_note: Label = %RankNoteLabel
@onready var _surpassed_lbl: Label = %SurpassedLabel
@onready var _standings_list: VBoxContainer = %StandingsList
@onready var _play_again_btn: Button = %PlayAgainButton
@onready var _lb_btn: Button = %LeaderboardButton
@onready var _menu_btn: Button = %MenuButton

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result = LeaderboardService.submit_stage_completion(game_id, elapsed_ms)
	var mastery_gid := source_realm_id if not source_realm_id.is_empty() else game_id
	StoryDirector.unlock_realm_codex(mastery_gid)
	_new_relic = RelicEngine.unlock_for_realm(mastery_gid)
	_spark_mult = EndgameDirector.get_spark_mult()
	if sparks_earned > 0:
		sparks_earned = int(roundf(float(sparks_earned) * _spark_mult))
		SaveStore.add_sparks(sparks_earned)
	var wave_mode_r := LeaderboardService.is_wave_game(game_id)
	_rank_info = CombatJuice.compute_style_rank(wave_mode_r, int(_result.get("wave_reached", elapsed_ms)) if wave_mode_r else elapsed_ms, best_combo, 0)
	if game_id != "gauntlet":
		_mastery_res = SaveStore.record_mastery(mastery_gid, true, str(_rank_info["grade"]), heat_level, loop_level, 0)
	AudioFX.set_music_energy(1.0)
	AudioFX.play("victory_fanfare", 1.0, 0.0, 200)
	CombatJuice.trigger_haptic("victory", true)

	_play_again_btn.text = "↻ RUN IT BACK (R)"
	_play_again_btn.pressed.connect(func() -> void: play_again.emit())
	var btn_parent := _play_again_btn.get_parent()
	if btn_parent != null:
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
		btn_parent.add_child(rel_btn)
		btn_parent.move_child(rel_btn, _play_again_btn.get_index() + 1)
	_lb_btn.pressed.connect(func() -> void: open_leaderboard.emit(game_id))
	_menu_btn.pressed.connect(func() -> void: exit_to_menu.emit())

	_show_phase_1()

func _show_phase_1() -> void:
	_banner_layer.visible = true
	_modal_layer.visible = false
	_banner_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.88), accent_color, 1, 999, 20, 7))
	_banner_lbl.text = realm_title.to_upper()
	_conquered_tex.scale = Vector2(0.68, 0.68)

	var pop := create_tween()
	pop.tween_property(_conquered_tex, "scale", Vector2(1.04, 1.04), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_conquered_tex, "scale", Vector2.ONE, 0.17)

	get_tree().create_timer(0.95, true).timeout.connect(func() -> void:
		if not is_instance_valid(self) or _phase2_shown:
			return
		_show_phase_2()
	)

func _input(event: InputEvent) -> void:
	if not _phase2_shown and (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_show_phase_2()

func _show_phase_2() -> void:
	if _phase2_shown:
		return
	_phase2_shown = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var ft := create_tween()
	ft.tween_property(_banner_layer, "modulate:a", 0.0, 0.30)
	ft.tween_callback(func() -> void: _banner_layer.visible = false)

	_modal_layer.visible = true
	_modal_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent_color, 1, 22, 28, 24, 0.85, 34))
	_realm_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(accent_color.r, accent_color.g, accent_color.b, 0.12), accent_color, 1, 999, 12, 4))
	_realm_pill_lbl.text = "✦  %s" % realm_title.to_upper()
	_realm_pill_lbl.add_theme_color_override("font_color", accent_color)
	_player_lbl.text = str(_result.get("player_name", "Wanderer"))
	_title_lbl.add_theme_color_override("font_color", accent_color)
	var wave_mode := LeaderboardService.is_wave_game(game_id)
	var rank_info := _rank_info if not _rank_info.is_empty() else CombatJuice.compute_style_rank(wave_mode, int(_result.get("wave_reached", elapsed_ms)) if wave_mode else elapsed_ms, best_combo, 0)
	_sub_lbl.visible = true
	var mastery_gid := source_realm_id if not source_realm_id.is_empty() else game_id
	var ep := StoryDirector.get_epilogue(mastery_gid)
	var mult_note := (" (×%.1f)" % _spark_mult) if _spark_mult > 1.05 else ""
	var sp_txt := ("  •  +%d ✦ SPARKS%s" % [sparks_earned, mult_note]) if sparks_earned > 0 else ""
	var heat_txt := ("  •  ☄ DAILY RIFT" if is_daily else (("  •  🔥 HEAT %d" % heat_level) if heat_level > 0 else ""))
	var lp_txt := ("  •  ☠ LOOP %d CLEAR!" % loop_level) if loop_level > 0 else ""
	var star_txt := ""
	if game_id != "gauntlet":
		var ne := int(_mastery_res.get("newly_earned", 0))
		star_txt = "  •  " + SaveStore.format_stars(mastery_gid) + ((" (+%d NEW!)" % ne) if ne > 0 else "")
	var rl_txt := ("\n✦ NEW RELIC UNLOCKED: %s %s!" % [str(_new_relic["icon"]), str(_new_relic["name"]).to_upper()]) if not _new_relic.is_empty() else ""
	var b_names: Array[String] = []
	for bi in build_items.slice(0, 6):
		b_names.append(str(bi.get("label", "")))
	var b_line := ("\nBuild: " + " · ".join(b_names)) if not b_names.is_empty() else ""
	var sub_core := ("RANK %s • %s%s%s%s%s" % [str(rank_info["grade"]), str(rank_info["note"]), sp_txt, heat_txt, lp_txt, star_txt])
	var full_sub := sub_core if subtitle.is_empty() else ("%s  —  %s" % [sub_core, subtitle])
	_sub_lbl.text = (full_sub + ("  •  " + ep if not ep.is_empty() else "") + rl_txt + b_line)
	if wave_mode:
		_time_val.text = LeaderboardService.format_wave(int(_result.get("wave_reached", elapsed_ms)))
		if bool(_result.get("is_new_best", false)):
			_time_note.text = "★ NEW BEST WAVE"
			_time_note.add_theme_color_override("font_color", AetherTheme.GOLD)
		else:
			_time_note.text = "Best: %s" % LeaderboardService.format_wave(int(_result.get("best_wave", elapsed_ms)))
			_time_note.add_theme_color_override("font_color", AetherTheme.TEXT_MUTED)
	else:
		_time_val.text = LeaderboardService.format_duration_ms(elapsed_ms)
		if bool(_result.get("is_new_best", false)):
			_time_note.text = "★ NEW PERSONAL BEST"
			_time_note.add_theme_color_override("font_color", AetherTheme.GOLD)
		else:
			_time_note.text = "Best: %s" % LeaderboardService.format_duration_ms(int(_result.get("best_time_ms", elapsed_ms)))
			_time_note.add_theme_color_override("font_color", AetherTheme.TEXT_MUTED)

	_rank_val.text = "#%d of %d" % [int(_result.get("new_rank", 1)), int(_result.get("total_players", 1))]
	var gained := int(_result.get("ranks_gained", 0))
	if gained > 0:
		_rank_note.text = "▲ Climbed +%d Rank%s!" % [gained, "s" if gained > 1 else ""]
		_rank_note.add_theme_color_override("font_color", AetherTheme.EMERALD)
	else:
		_rank_note.text = "Global Ranking" if str(_result.get("source", "local")) == "cloud" else "Local Record"
		_rank_note.add_theme_color_override("font_color", AetherTheme.TEXT_MUTED)

	var surpassed: Array = _result.get("surpassed_names", [])
	_surpassed_lbl.visible = not surpassed.is_empty()
	if not surpassed.is_empty():
		_surpassed_lbl.text = "Surpassed: %s" % ", ".join(surpassed.slice(0, 3))

	for c in _standings_list.get_children():
		c.queue_free()
	var after_slice: Array = _result.get("after_slice", [])
	var uid := str(_result.get("uid", ""))
	for row in after_slice:
		var is_me := bool(row.get("is_current_user", false)) or str(row.get("uid", "")) == uid
		var rp2 := PanelContainer.new()
		var rsb := AetherTheme.box(Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.16) if is_me else Color(18.0/255.0, 26.0/255.0, 46.0/255.0, 0.5), AetherTheme.GOLD if is_me else Color(1, 1, 1, 0.06), 1, 9, 12, 6)
		rp2.add_theme_stylebox_override("panel", rsb)
		var rl := HBoxContainer.new()
		rl.add_theme_constant_override("separation", 10)
		var rk := AetherTheme.make_label(LeaderboardService.format_rank_badge(int(row["rank"])), 12, Color.WHITE, "black")
		rk.custom_minimum_size = Vector2(40, 0)
		rl.add_child(rk)
		var nl := AetherTheme.make_label(str(row["player_name"]) + ("  (YOU)" if is_me else ""), 12, AetherTheme.GOLD_BRIGHT if is_me else Color.WHITE, "bold")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rl.add_child(nl)
		rl.add_child(AetherTheme.make_label(LeaderboardService.format_score(game_id, row), 12, accent_color, "black", HORIZONTAL_ALIGNMENT_RIGHT))
		rp2.add_child(rl)
		if is_me and gained > 0:
			rp2.modulate = Color(1.0, 1.0, 1.0, 0.25)
			var tw := create_tween()
			tw.tween_property(rp2, "modulate", Color.WHITE, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_standings_list.add_child(rp2)
