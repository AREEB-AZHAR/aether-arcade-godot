extends Node2D
## Rift-Blade: Neon Ronin — 2.5D Horizontal Street-Fighter / Beat-'Em-Up Wave Survival.
## Enemies march onto the neon shrine street lane from BOTH the left & right sides.
## Features 3-hit katana combo ending in Blink-Slash (kills reset cooldown!),
## timed Parry (reflects energy waves & staggers telegraphed strikes), Shadow-Step,
## Y-sorted depth rendering, off-screen pincer alerts, and an XP 3-card Relic upgrade system.
## Leaderboard ranks by Highest Wave Reached.

signal victory_triggered(score_val: int, subtitle: String)
signal exit_requested

var auto_start: bool = false

const ARENA_W: float = 2400.0
const HALF_W: float = ARENA_W * 0.5
const LANE_TOP: float = -35.0
const LANE_BOTTOM: float = 250.0
const CAM_CENTER_Y: float = 55.0

var _cam := AetherCamera.new(720.0)
var _fx := ParticleSystem.new()
var _orbs := CombatJuice.MagneticOrbPool.new()
var _combo := CombatJuice.ComboTracker.new()
var _pulse := CombatJuice.ScreenPulse.new()
var _boons := BoonEngine.new()
var _relics := RelicEngine.new()
var _events := RunEvents.new()
var _last_stand := CombatJuice.LastStand.new()

var _player: Dictionary = {}
var _enemies: Array[Dictionary] = []
var _gems: Array[Dictionary] = []
var _waves_proj: Array[Dictionary] = []
var _slash_trails: Array[Dictionary] = []
var _flash_arcs: Array[Dictionary] = []
var _chain_arcs: Array[Dictionary] = []
var _petals: Array[Dictionary] = []
var _rain: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _impact_flash_t: float = 0.0
var _impact_flash_col: Color = Color("#ec4899")
var _sparks: int = 0
var _boon_modal: BoonDraftModal

var _started: bool = false
var _over: bool = false
var _leveling: bool = false
var _shell_paused: bool = false
var _hitstop_timer: float = 0.0
var _step_buf: float = 0.0
var _parry_buf: float = 0.0
var _run_elapsed: float = 0.0
var _now_sec: float = 0.0
var _last_wall_msec: int = 0

var _wave: int = 1
var _best_wave_cleared: int = 0
var _wave_spawn_left: int = 0
var _wave_spawn_cd: float = 0.0
var _spawn_side_toggle: int = 1
var _kills: int = 0
var _parries: int = 0
var _blink_resets: int = 0

# Combo & XP Progression Stats
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _slash_held: bool = false
var _slash_from_mouse: bool = false
var _level: int = 1
var _xp: float = 0.0
var _xp_next: float = 36.0
var _dmg_mult: float = 1.0
var _reach_bonus: float = 0.0
var _lane_tol: float = 48.0
var _blink_reach: float = 225.0
var _echo_wave_lvl: int = 0
var _move_mult: float = 1.0
var _magnet_r: float = 165.0
var _parry_window_bonus: float = 0.0
var _crit_mult_bonus: float = 0.0
var _active_relics: Array[Dictionary] = []

const RELIC_POOL: Array[Dictionary] = [
	{"id": "edge", "title": "Void Edge", "desc": "+25% Slash DMG & Wider Lane Arc", "col": "#ec4899"},
	{"id": "blink", "title": "Phantom Blink", "desc": "+70px Blink Reach & +25% Crit DMG", "col": "#38bdf8"},
	{"id": "echo", "title": "Echo Wave", "desc": "Combo Finisher Fires Piercing Wave", "col": "#a855f7"},
	{"id": "gale", "title": "Gale Footwork", "desc": "+14% Speed & +45px XP Magnet", "col": "#34d399"},
	{"id": "ward", "title": "Spirit Ward", "desc": "+25 Max HP & Full Heal", "col": "#fb7185"},
	{"id": "tempest", "title": "Tempest Parry", "desc": "+0.14s Parry Window & +35% Deflect", "col": "#fde047"},
]

var _bg_canvas: _BgDraw
var _world_node: Node2D
var _world_draw: _WorldDraw
var _hd_draw: _HDDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _modal_root: ColorRect
var _modal_card: PanelContainer
var _modal_title: Label
var _modal_sub: Label
var _modal_cta: Button
var _relic_root: ColorRect
var _relic_row: HBoxContainer
var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _slash_bar: ProgressBar
var _parry_bar: ProgressBar
var _wave_lbl: Label
var _sub_hud_lbl: Label

func _ready() -> void:
	_seed_petals()
	_setup_layers()
	_build_hud()
	_seed_world()
	if auto_start:
		_started = true
	else:
		_show_intro_modal()

func _seed_petals() -> void:
	_petals.clear()
	for _i in range(38):
		_petals.append({
			"x": randf_range(-HALF_W, HALF_W),
			"y": randf_range(LANE_TOP - 280.0, LANE_BOTTOM + 40.0),
			"vx": randf_range(-52.0, -20.0),
			"vy": randf_range(16.0, 42.0),
			"s": randf_range(3.0, 5.8),
			"ph": randf() * TAU,
		})
	_rain.clear()
	for _r in range(74):
		_rain.append({
			"x": randf_range(-HALF_W, HALF_W),
			"y": randf_range(LANE_TOP - 360.0, LANE_BOTTOM + 40.0),
			"spd": randf_range(580.0, 860.0),
			"len": randf_range(18.0, 34.0),
			"a": randf_range(0.08, 0.22),
		})

func _setup_layers() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -5
	add_child(bg_layer)
	_bg_canvas = _BgDraw.new(self)
	bg_layer.add_child(_bg_canvas)
	AetherTheme.fill_parent(_bg_canvas)

	_world_node = Node2D.new()
	add_child(_world_node)
	_world_draw = _WorldDraw.new(self)
	_world_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_draw.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_world_node.add_child(_world_draw)
	_hd_draw = _HDDraw.new(self)
	_hd_draw.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_world_node.add_child(_hd_draw)

	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)
	_overlay_draw = _OverlayDraw.new(self)
	_hud_layer.add_child(_overlay_draw)
	AetherTheme.fill_parent(_overlay_draw)

func _seed_world() -> void:
	_enemies.clear(); _gems.clear(); _waves_proj.clear(); _slash_trails.clear(); _flash_arcs.clear(); _chain_arcs.clear(); _ripples.clear()
	_fx.clear(); _orbs.clear(); _combo.reset(); _pulse.clear(); _boons.reset(); _relics.reset(); _events.reset_full(); _last_stand.reset()
	_impact_flash_t = 0.0; _sparks = 0
	if _boon_modal != null:
		_boon_modal.visible = false
	_over = false; _leveling = false; _hitstop_timer = 0.0
	_slash_held = false; _slash_from_mouse = false
	_run_elapsed = 0.0; _last_wall_msec = 0
	_wave = 1; _best_wave_cleared = 0
	_kills = 0; _parries = 0; _blink_resets = 0
	_spawn_side_toggle = 1

	_combo_step = 0; _combo_reset_timer = 0.0
	_level = 1; _xp = 0.0; _xp_next = 36.0
	_dmg_mult = 1.0; _reach_bonus = 0.0; _lane_tol = 48.0
	_blink_reach = 225.0; _echo_wave_lvl = 0
	_move_mult = 1.0; _magnet_r = 165.0
	_parry_window_bonus = 0.0; _crit_mult_bonus = 0.0
	if _relic_root != null:
		_relic_root.visible = false

	_player = {
		"x": 0.0, "y": (LANE_TOP + LANE_BOTTOM) * 0.5,
		"prev_x": 0.0, "prev_y": (LANE_TOP + LANE_BOTTOM) * 0.5,
		"vx": 0.0, "vy": 0.0, "facing": 1.0,
		"hp": 110.0, "max_hp": 110.0,
		"slash_cd": 0.0, "slash_buffer": 0.0, "atk_anim": 0.0, "atk_dur": 0.20, "lunge": 0.0,
		"parry_timer": 0.0, "parry_cd": 0.0,
		"step_timer": 0.0, "step_cd": 0.0,
		"invuln": 0.0, "hit_flash": 0.0,
		"anim_t": 0.0,
	}
	_cam.snap_to(0.0, CAM_CENTER_Y)
	_begin_wave(1)
	_update_hud()

func _begin_wave(w: int) -> void:
	_wave = w
	_wave_spawn_left = 5 + w * 2
	_wave_spawn_cd = 0.35
	var msg := ("WAVE %d — SHOGUN KUROGANE!" if w % 4 == 0 else "WAVE %d • BOTH SIDES!") % w
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 72.0, msg, Color("#ec4899") if w % 4 == 0 else Color("#fde68a"), 1.35)
	if w % 4 == 0:
		_spawn_enemy("shogun")
		_wave_spawn_left = maxi(3, int(floor(float(w) / 2.0)) + 2)

func _spawn_enemy(forced_type: String = "") -> void:
	var vs := get_viewport().get_visible_rect().size
	var half_vw := (vs.x * 0.5) / maxf(0.5, _cam.compute_scale(vs))
	var side := _spawn_side_toggle
	_spawn_side_toggle = -_spawn_side_toggle
	var desired_x := _cam.x + float(side) * (half_vw + 82.0)
	if desired_x < -HALF_W + 24.0:
		desired_x = _cam.x + (half_vw + 82.0)
	elif desired_x > HALF_W - 24.0:
		desired_x = _cam.x - (half_vw + 82.0)
	var sx := clampf(desired_x, -HALF_W + 30.0, HALF_W - 30.0)
	var sy := randf_range(LANE_TOP + 22.0, LANE_BOTTOM - 16.0)
	var etype := forced_type
	if etype.is_empty():
		etype = "slicer" if (_wave >= 2 and randf() < 0.36) else "ashigaru"
	var scale_hp := (1.0 + float(_wave - 1) * 0.16) * EndgameDirector.get_enemy_hp_mult(etype == "shogun")
	var spd_m := EndgameDirector.get_enemy_spd_mult()
	var start_facing := -1.0 if sx > float(_player["x"]) else 1.0
	var flank := -1.0 if sx < float(_player["x"]) else 1.0
	match etype:
		"shogun":
			_enemies.append({
				"type": "shogun", "x": sx, "y": sy, "r": 46.0,
				"hp": roundf(320.0 * scale_hp), "max_hp": roundf(320.0 * scale_hp),
				"posture": 4.0, "max_posture": 4.0,
				"spd": 168.0 * spd_m, "state": "APPROACH", "timer": 0.85, "windup_max": 0.62, "phase_beat": 0, "recover_t": 0.0,
				"atk_dir": start_facing, "atk_anim": 0.0, "atk_dur": 0.26, "lunge": 0.0, "stun": 0.0, "hit_flash": 0.0,
				"facing": start_facing, "flank_side": flank, "prowl_ph": randf() * TAU, "backstep_t": 0.0,
				"xp": 46.0, "anim_t": randf() * 10.0,
			})
		"slicer":
			_enemies.append({
				"type": "slicer", "x": sx, "y": sy, "r": 25.0,
				"hp": roundf(54.0 * scale_hp), "max_hp": roundf(54.0 * scale_hp),
				"posture": 2.0, "max_posture": 2.0,
				"spd": 152.0 * spd_m, "state": "APPROACH", "timer": randf_range(0.75, 1.35), "windup_max": 0.56, "recover_t": 0.0,
				"atk_dir": start_facing, "atk_anim": 0.0, "atk_dur": 0.25, "lunge": 0.0, "stun": 0.0, "hit_flash": 0.0,
				"facing": start_facing, "flank_side": flank, "prowl_ph": randf() * TAU, "backstep_t": 0.0,
				"xp": 14.0, "anim_t": randf() * 10.0,
			})
		_:
			_enemies.append({
				"type": "ashigaru", "x": sx, "y": sy, "r": 25.0,
				"hp": roundf(46.0 * scale_hp), "max_hp": roundf(46.0 * scale_hp),
				"posture": 2.0, "max_posture": 2.0,
				"spd": 182.0 * spd_m, "state": "APPROACH", "timer": randf_range(0.55, 1.05), "windup_max": 0.52, "recover_t": 0.0,
				"atk_dir": start_facing, "atk_anim": 0.0, "atk_dur": 0.25, "lunge": 0.0, "stun": 0.0, "hit_flash": 0.0,
				"facing": start_facing, "flank_side": flank, "prowl_ph": randf() * TAU, "backstep_t": 0.0,
				"xp": 10.0, "anim_t": randf() * 10.0,
			})
	if etype != "shogun" and (_wave >= 2 or EndgameDirector.get_elite_bonus() > 0.0) and not _enemies.is_empty():
		EnemyAI.roll_elite(_enemies.back(), clampf(0.14 + float(maxi(0, _wave - 2)) * 0.05, 0.14, 0.36))

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true
	if not auto_start and _boon_modal != null:
		_open_boon_draft("OPENING BLESSING", "Forge your opening synergy — pair matching tags to evolve!")

func _open_boon_draft(header: String, sub: String) -> void:
	_leveling = true
	_slash_held = false
	_boon_modal.open_draft(_boons.roll_choices(3), header, sub)

func _on_boon_picked(bid: String) -> void:
	var res := _boons.pick(bid)
	_leveling = false
	if res.is_empty():
		return
	var b: Dictionary = res["boon"]
	if bid == "vampiric_edge":
		_player["max_hp"] = maxf(65.0, roundf(float(_player["max_hp"]) * 0.85))
		_player["hp"] = minf(float(_player["hp"]), float(_player["max_hp"]))
	var evo: Dictionary = res["evolved"]
	if not evo.is_empty():
		_impact_flash_t = 0.28
		_impact_flash_col = Color(str(evo["col"]))
		_cam.add_shake(13.0)
		AudioFX.play("level_up", 1.15, 1.5)
		CombatJuice.trigger_haptic("victory", true)
		_fx.spawn_ring(float(_player["x"]), float(_player["y"]) - 28.0, 190.0, Color(str(evo["col"])), 0.48, 5.5)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 92.0, "%s DUO: %s!" % [str(evo["icon"]), str(evo["name"])], Color("#fde047"), 1.45)
	else:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 72.0, "✦ %s" % str(b["name"]).to_upper(), Color(str(b["col"])), 1.2)

func set_shell_paused(p: bool) -> void:
	_shell_paused = p
	if p:
		_slash_held = false

func is_gameplay_active() -> bool:
	return _started and not _over and not _leveling and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if action_name == "shoot":
		_slash_held = pressed and is_gameplay_active()
		_slash_from_mouse = false
		if pressed and is_gameplay_active():
			_player["slash_buffer"] = 0.16
		return
	if not is_gameplay_active() or not pressed:
		return
	match action_name:
		"parry":
			_trigger_parry()
		"step":
			_trigger_shadow_step()

func _auto_face_nearest() -> void:
	if not SettingsStore.aim_assist:
		return
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), _enemies, 320.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		if absf(dv.x) > 0.15:
			_player["facing"] = 1.0 if dv.x >= 0.0 else -1.0

func _trigger_shadow_step() -> void:
	if float(_player["step_cd"]) > 0.0:
		_step_buf = 0.14
		return
	_step_buf = 0.0
	var mv := SettingsStore.get_move_vector("rift-blade")
	var dir_x := mv.x if absf(mv.x) > 0.15 else float(_player["facing"])
	var dir_y := mv.y * 0.65
	var dir := Vector2(dir_x, dir_y).normalized()
	_player["vx"] = dir.x * 740.0
	_player["vy"] = dir.y * 440.0
	_player["step_timer"] = 0.18
	_player["step_cd"] = 0.78
	_player["invuln"] = maxf(float(_player["invuln"]), 0.26)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#a855f7"), 10, 175.0)
	_boons.trigger_dash_nova(Vector2(float(_player["x"]), float(_player["y"]) - 20.0), _enemies, _waves_proj, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, true, true)
	)
	var p1 := Vector2(float(_player["x"]), float(_player["y"]))
	_relics.on_dash(p1, p1 + Vector2(dir.x * 165.0, dir.y * 60.0), _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, true, true)
	)
	CombatJuice.trigger_haptic("dash")

func _trigger_parry() -> void:
	if float(_player["parry_cd"]) > 0.0:
		_parry_buf = 0.14
		return
	_parry_buf = 0.0
	_player["parry_timer"] = 0.30 + _parry_window_bonus
	_player["parry_cd"] = 0.58
	AudioFX.play("slash_swing", 1.35, -3.0)
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]) - 28.0, 58.0, Color("#fde047"), 0.26, 3.0)
	CombatJuice.trigger_haptic("light")

func _execute_combo_slash() -> void:
	var px := float(_player["x"])
	var py := float(_player["y"])
	# Smart facing right at slash time so moving/kiting NEVER overwrites attack direction!
	if _slash_from_mouse and not SettingsStore.should_show_touch_controls():
		var vs := get_viewport().get_visible_rect().size
		var mw := _cam.screen_to_world(get_viewport().get_mouse_position(), vs)
		if absf(mw.x - px) > 16.0:
			_player["facing"] = 1.0 if mw.x >= px else -1.0
	else:
		_auto_face_nearest()
	var face := float(_player["facing"])
	var is_finisher := _combo_step >= 2
	_combo_step = 0 if is_finisher else (_combo_step + 1)
	_combo_reset_timer = 0.78
	var atk_d := 0.24 if is_finisher else 0.18
	_player["atk_anim"] = atk_d
	_player["atk_dur"] = atk_d
	_player["lunge"] = 10.5 if is_finisher else 6.0
	_player["slash_buffer"] = 0.0

	var reach := (108.0 if not is_finisher else _blink_reach) + _reach_bonus
	var mv_now := SettingsStore.get_move_vector("rift-blade")
	var step_dist := _blink_reach if is_finisher else (14.0 if absf(mv_now.x) > 0.12 else 28.0)
	if is_finisher and mv_now.x * face < -0.4:
		step_dist = 42.0
	var nx := clampf(px + face * step_dist, -HALF_W + 30.0, HALF_W - 30.0)
	if is_finisher:
		_player["x"] = nx
		_player["prev_x"] = nx
		_player["invuln"] = maxf(float(_player["invuln"]), 0.24)
		_player["slash_cd"] = 0.44
	else:
		_player["x"] = nx
		_player["slash_cd"] = 0.18

	var arc_col := Color("#38bdf8") if _combo_step == 1 else (Color("#a855f7") if _combo_step == 2 else Color("#ec4899"))
	_slash_trails.append({
		"x1": px, "y1": py - 28.0,
		"x2": px + face * (reach if not is_finisher else maxf(105.0, absf(nx - px))), "y2": py - 28.0,
		"life": 0.22 if is_finisher else 0.14, "max_life": 0.22 if is_finisher else 0.14,
		"col": arc_col, "w": 22.0 if is_finisher else 12.0,
	})
	_flash_arcs.append({
		"x": nx + face * 36.0, "y": py - 30.0,
		"a": 0.0 if face >= 0.0 else PI,
		"life": 0.18 if is_finisher else 0.13, "max": 0.18 if is_finisher else 0.13,
		"s": 1.18 if is_finisher else 0.85, "outer": arc_col, "mid": Color("#fde68a"),
	})

	# Echo Wave relic, Echo Volley boon, or Overdrive fires piercing crescent wave!
	var is_echo_boon := _boons.next_attack_is_echo()
	if (is_finisher and _echo_wave_lvl > 0) or is_echo_boon or _combo.is_overdrive():
		var w_dmg := roundf((58.0 + float(maxi(0, _echo_wave_lvl - 1)) * 28.0) * _dmg_mult * (1.28 if is_echo_boon else 1.0))
		_waves_proj.append({
			"x": nx + face * 24.0, "y": py,
			"vx": face * (600.0 + float(_echo_wave_lvl) * 55.0), "vy": 0.0,
			"r": 18.0, "friendly": true, "pierce": true,
			"dmg": w_dmg, "life": 1.35,
		})
	if is_finisher:
		_relics.on_ability(Vector2(nx, py), _enemies, _fx)
		_boons.trigger_dash_nova(Vector2(nx, py - 20.0), _enemies, _waves_proj, _fx, func(te: Dictionary, td: float) -> void:
			_damage_enemy(te, td, true, true)
		)

	var killed := 0
	var hit_any := false
	AudioFX.play("slash_swing", 1.25 if is_finisher else randf_range(0.95, 1.12), -2.5, 60)
	var hp_ratio := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	for e in _enemies.duplicate():
		var dx := (float(e["x"]) - px) * face
		var dy := absf(float(e["y"]) - py)
		if dx >= -32.0 and dx <= reach + float(e["r"]) and dy <= _lane_tol + float(e["r"]) * 0.4:
			hit_any = true
			var broken := float(e["stun"]) > 0.0
			var base_dmg := 38.0 if not is_finisher else 72.0
			if broken:
				base_dmg = 128.0 * (1.0 + _crit_mult_bonus)
			elif is_finisher:
				base_dmg *= (1.0 + _crit_mult_bonus * 0.5)
				_crack_posture(e, 1.0)
			var t_ratio := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
			var ev := _boons.eval_damage(base_dmg * _dmg_mult * _combo.get_damage_mult(), hp_ratio, t_ratio, broken or is_finisher, _last_stand.active)
			var dmg := float(ev["dmg"]); var crit := bool(ev["crit"])
			e["x"] = clampf(float(e["x"]) + face * (22.0 if not is_finisher else 48.0), -HALF_W + 30.0, HALF_W - 30.0)
			var segs := _boons.trigger_chain_arc(Vector2(float(e["x"]), float(e["y"]) - 28.0), e, _enemies, dmg, _fx, func(ce: Dictionary, cd: float) -> void:
				_damage_enemy(ce, cd, false, false)
			)
			for sg in segs:
				_chain_arcs.append(sg)
			if _damage_enemy(e, dmg, crit, is_finisher or broken):
				killed += 1

	if killed > 0:
		_player["slash_cd"] = 0.0
		_blink_resets += killed
		_hitstop_timer = 0.048
		AudioFX.play("crit_shatter", 1.1, -1.0)
		_cam.add_shake(9.5)
		_pulse.trigger(Color("#ec4899"), 0.20, 0.16)
		_fx.spawn_text(nx, py - 66.0, "✦ SLASH RESET! x%d" % killed if killed > 1 else "✦ SLASH RESET!", Color("#fde047"), 1.15)
		CombatJuice.trigger_haptic("crit")
	elif hit_any:
		_hitstop_timer = 0.024 if not is_finisher else 0.036
		_cam.add_shake(4.5 if not is_finisher else 7.5)
		CombatJuice.trigger_haptic("hit")
	else:
		CombatJuice.trigger_haptic("dash" if is_finisher else "light")

func _damage_enemy(e: Dictionary, dmg: float, is_crit: bool = false, is_heavy: bool = false) -> bool:
	if not _enemies.has(e):
		return false
	if EnemyAI.absorb_elite_shield(e, is_heavy):
		e["hit_flash"] = 0.10
		AudioFX.play("graze_spark", 1.15, -2.0, 50)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 42.0, "SHIELD!", Color("#38bdf8"), 0.95)
		return false
	var dealt := roundf(dmg * _relics.get_stun_bonus_mult(e))
	e["hp"] = float(e["hp"]) - dealt
	e["hit_flash"] = 0.14
	var hp_r := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	if is_crit:
		var ch := _boons.get_heal_on_kill_or_crit(hp_r)
		if ch > 0.0:
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + ch)
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 42.0, ("CRIT %d!" if is_crit else "%d") % int(roundf(dealt)), Color("#fde047") if is_crit else Color("#f9a8d4"), 1.2 if is_crit else 1.0)
	_fx.spawn_burst(float(e["x"]), float(e["y"]) - 28.0, Color("#ec4899"), 10, 190.0)
	if not is_heavy:
		_relics.on_hit(Vector2(float(e["x"]), float(e["y"])), e, dealt, is_crit, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, false, true)
		)
	if is_crit:
		AudioFX.play("crit_shatter", 1.05, -2.0, 50)
	else:
		AudioFX.play_hit(_combo.count)
	if float(e["hp"]) <= 0.0 and _enemies.has(e):
		var ex := float(e["x"]); var ey := float(e["y"]); var is_boss := str(e["type"]) == "shogun"
		var aff := str(e.get("elite", ""))
		var max_hp_e := float(e["max_hp"])
		_enemies.erase(e)
		_kills += 1
		_sparks += 35 if is_boss else (12 if aff == "swift" else (7 if not aff.is_empty() else 4))
		var cd_shave := _boons.get_cd_shave_on_kill()
		if cd_shave > 0.0:
			_player["step_cd"] = float(_player["step_cd"]) * (1.0 - cd_shave)
			_player["parry_cd"] = float(_player["parry_cd"]) * (1.0 - cd_shave * 0.65)
		var kh := _boons.get_heal_on_kill_or_crit(hp_r)
		if kh > 0.0:
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + kh)
		_combo.register_kill()
		var ms := _combo.consume_milestone()
		if not ms.is_empty():
			AudioFX.play("overdrive_pop")
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 86.0, "⚡ OVERDRIVE!" if _combo.is_overdrive() else ms, Color("#fde047"), 1.40)
		_boons.trigger_corpse_blast(Vector2(ex, ey - 24.0), max_hp_e, _enemies, _fx, func(be: Dictionary, bd: float) -> void:
			_damage_enemy(be, bd, true, true)
		, aff == "volatile")
		_relics.on_kill(Vector2(ex, ey), max_hp_e, _combo.count, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, true, true)
		)
		_gems.append({"x": ex, "y": ey, "xp": float(e["xp"]), "col": Color("#fde047") if (is_boss or aff == "swift") else Color("#38bdf8")})
		if is_boss or aff == "swift" or randf() < 0.24:
			_orbs.spawn(ex + randf_range(-16.0, 16.0), ey, "hp", 22 if is_boss else 10)
		_fx.spawn_burst(ex, ey - 28.0, Color("#a855f7"), 28 if is_boss else 14, 250.0)
		if is_boss:
			_impact_flash_t = 0.22
			_impact_flash_col = Color("#ec4899")
			_fx.spawn_ring(ex, ey - 32.0, 165.0, Color("#ec4899"), 0.48, 5.0)
			_fx.spawn_text(ex, ey - 84.0, "SHOGUN DEFEATED", Color("#fde047"), 1.35)
		return true
	return false

func _crack_posture(e: Dictionary, amount: float) -> void:
	if float(e["stun"]) > 0.0 or float(e["hp"]) <= 0.0:
		return
	e["posture"] = maxf(0.0, float(e.get("posture", 2.0)) - amount)
	if float(e["posture"]) <= 0.0:
		e["stun"] = 2.0
		e["state"] = "APPROACH"
		e["posture"] = float(e.get("max_posture", 2.0))
		_player["slash_cd"] = 0.0
		_hitstop_timer = 0.065
		_impact_flash_t = 0.14
		_impact_flash_col = Color("#fde047")
		_fx.spawn_burst(float(e["x"]), float(e["y"]) - 32.0, Color("#fde047"), 14, 210.0)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 58.0, "BROKEN!", Color("#fde047"), 1.2)
		AudioFX.play("parry_clang", 1.22, -0.5)
		CombatJuice.trigger_haptic("parry")

func _damage_player(dmg: float) -> void:
	if _over or float(_player["invuln"]) > 0.0:
		return
	var taken := roundf(dmg * _boons.get_damage_taken_mult())
	_player["hp"] = maxf(0.0, float(_player["hp"]) - taken)
	_player["invuln"] = 0.58; _player["hit_flash"] = 0.14
	AudioFX.play("player_hurt", 1.0, -1.5)
	_cam.add_shake(11.0); _pulse.trigger(Color("#ef4444"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]) - 28.0, Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 58.0, "-%d" % int(roundf(taken)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if _last_stand.check(float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))):
		_hitstop_timer = 0.14
		_pulse.trigger(Color("#fde047"), 0.36, 0.34)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 86.0, "⚡ LAST STAND!", Color("#fde047"), 1.35)
	if float(_player["hp"]) <= 0.0:
		if _relics.try_chrono_rewind(_player, _fx, _pulse, _cam):
			return
		_over = true
		_slash_held = false
		_player["vx"] = 0.0; _player["vy"] = 0.0
		_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
		_player["step_timer"] = 0.0; _player["atk_anim"] = 0.0; _player["slash_buffer"] = 0.0
		_hitstop_timer = 0.0
		_update_hud()
		_bg_canvas.queue_redraw(); _world_draw.queue_redraw(); _hd_draw.queue_redraw(); _overlay_draw.queue_redraw()
		var score_wave := maxi(1, maxi(_best_wave_cleared, _wave))
		victory_triggered.emit(score_wave, "Wave %d • Lv.%d • %d Kills • %d Parries" % [score_wave, _level, _kills, _parries])

func get_run_stats() -> Dictionary:
	var nm := ""
	for e in _enemies:
		if str(e["type"]) == "shogun":
			var pct := maxi(1, int(roundf((float(e["hp"]) / maxf(1.0, float(e["max_hp"]))) * 100.0)))
			nm = "Shogun Kurogane survived with %d%% HP!" % pct
			break
	if nm.is_empty() and _enemies.size() + _wave_spawn_left <= 2:
		nm = "Only %d foe(s) left in Wave %d!" % [maxi(1, _enemies.size() + _wave_spawn_left), _wave]
	return {
		"level": _level, "kills": _kills, "parries": _parries, "resets": _blink_resets,
		"elapsed_sec": _run_elapsed, "best_combo": _combo.best_combo,
		"overdrives": _combo.overdrive_count,
		"sparks": maxi(20, _sparks + _wave * 14 + _combo.best_combo * 3),
		"build": _relics.append_to_build_summary(_boons.get_build_summary()), "near_miss": nm,
	}

func _gain_xp(amt: float) -> void:
	AudioFX.play_xp()
	_xp += amt
	if _xp >= _xp_next:
		_xp -= _xp_next
		_level += 1
		_xp_next = roundf(_xp_next * 1.30 + 14.0)
		AudioFX.play("level_up")
		if _level % 2 == 1 and _boon_modal != null:
			_open_boon_draft("LEVEL %d SYNERGY BOON" % _level, "Pair matching tags to trigger a Duo Evolution!")
		else:
			_open_relic_picker()

func _open_relic_picker() -> void:
	_leveling = true
	for c in _relic_row.get_children():
		c.queue_free()
	var pool := RELIC_POOL.duplicate()
	pool.shuffle()
	_active_relics = []
	for idx in range(3):
		var r: Dictionary = pool[idx]
		_active_relics.append(r)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(182, 142)
		var col := Color(str(r["col"]))
		card.add_theme_stylebox_override("panel", AetherTheme.box(Color(14.0/255.0, 8.0/255.0, 26.0/255.0, 0.96), col, 2, 14, 14, 12))
		var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 8)
		vb.add_child(AetherTheme.make_label("LEVEL %d TECHNIQUE" % _level, 9, col, "black", HORIZONTAL_ALIGNMENT_CENTER))
		vb.add_child(AetherTheme.make_label(str(r["title"]), 14, Color.WHITE, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
		var dl := AetherTheme.make_label(str(r["desc"]), 11, AetherTheme.TEXT_SEC, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(dl)
		var pick := AetherTheme.make_button("[%d] SELECT" % (idx + 1), "primary", "sm")
		var ci := idx
		pick.pressed.connect(func() -> void: _pick_relic_idx(ci))
		vb.add_child(pick)
		card.add_child(vb)
		_relic_row.add_child(card)
	_relic_root.visible = true

func _pick_relic_idx(idx: int) -> void:
	if idx < 0 or idx >= _active_relics.size():
		return
	var rid := str(_active_relics[idx]["id"])
	match rid:
		"edge": _dmg_mult += 0.25; _reach_bonus += 16.0; _lane_tol += 10.0
		"blink": _blink_reach += 70.0; _crit_mult_bonus += 0.25
		"echo": _echo_wave_lvl += 1
		"gale": _move_mult += 0.14; _magnet_r += 45.0
		"ward": _player["max_hp"] = float(_player["max_hp"]) + 25.0; _player["hp"] = float(_player["max_hp"])
		"tempest": _parry_window_bonus += 0.14; _crit_mult_bonus += 0.35
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 72.0, "✦ %s" % str(_active_relics[idx]["title"]).to_upper(), Color("#fde047"), 1.2)
	_relic_root.visible = false
	_leveling = false

func _input(event: InputEvent) -> void:
	if not _started or _over or _shell_paused:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.keycode == KEY_J or ke.keycode == KEY_F or ke.keycode == KEY_Z:
			_slash_held = ke.pressed and not _leveling
			_slash_from_mouse = false
			if ke.pressed and not ke.echo and not _leveling:
				_player["slash_buffer"] = 0.16
			return
		if ke.pressed and not ke.echo:
			if _leveling:
				if _boon_modal != null and _boon_modal.handle_key(ke.keycode):
					return
				if ke.keycode == KEY_1: _pick_relic_idx(0)
				elif ke.keycode == KEY_2: _pick_relic_idx(1)
				elif ke.keycode == KEY_3: _pick_relic_idx(2)
				return
			var ks := SettingsStore.keycode_to_key_string(ke.keycode)
			if ks == SettingsStore.get_keybind("rift-blade", "step") or ke.keycode == KEY_SPACE or ke.keycode == KEY_SHIFT:
				_trigger_shadow_step()
			elif ks == SettingsStore.get_keybind("rift-blade", "parry") or ke.keycode == KEY_K:
				_trigger_parry()
	elif event is InputEventMouseButton and not _leveling:
		var mb := event as InputEventMouseButton
		if SettingsStore.is_emulated_mouse(mb):
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_slash_held = mb.pressed
			_slash_from_mouse = true
			if mb.pressed:
				_player["slash_buffer"] = 0.16
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_trigger_parry()

func _process(_delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	if _last_wall_msec == 0:
		_last_wall_msec = now_ms
	var wall_dt := clampf(float(now_ms - _last_wall_msec) / 1000.0, 0.0, 0.5)
	_last_wall_msec = now_ms
	_now_sec += wall_dt
	if _shell_paused or _leveling or _over:
		return
	if _started and not _over:
		_run_elapsed += wall_dt
	_bg_canvas.queue_redraw()
	_world_draw.queue_redraw()
	_hd_draw.queue_redraw()
	_overlay_draw.queue_redraw()

func _physics_process(raw_dt: float) -> void:
	if _shell_paused or _leveling or not _started or _over:
		return
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - raw_dt)
		return
	_step(raw_dt)

func _step(dt: float) -> void:
	_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
	_player["slash_cd"] = maxf(0.0, float(_player["slash_cd"]) - dt)
	_player["slash_buffer"] = maxf(0.0, float(_player["slash_buffer"]) - dt)
	_player["atk_anim"] = maxf(0.0, float(_player["atk_anim"]) - dt)
	_player["lunge"] = maxf(0.0, float(_player["lunge"]) - dt * 52.0)
	_player["parry_timer"] = maxf(0.0, float(_player["parry_timer"]) - dt)
	_player["parry_cd"] = maxf(0.0, float(_player["parry_cd"]) - dt * _relics.get_cd_rate_mult())
	_player["step_cd"] = maxf(0.0, float(_player["step_cd"]) - dt * _relics.get_cd_rate_mult())
	_step_buf = maxf(0.0, _step_buf - dt)
	_parry_buf = maxf(0.0, _parry_buf - dt)
	if _step_buf > 0.0 and float(_player["step_cd"]) <= 0.0:
		_trigger_shadow_step()
	if _parry_buf > 0.0 and float(_player["parry_cd"]) <= 0.0:
		_trigger_parry()
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["anim_t"] = float(_player["anim_t"]) + dt

	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= dt
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	# Street movement (faster X, tighter Y depth plane)
	var mv := SettingsStore.get_move_vector("rift-blade")
	if absf(mv.x) > 0.12:
		_player["facing"] = 1.0 if mv.x > 0.0 else -1.0
	if float(_player["step_timer"]) > 0.0:
		_player["step_timer"] = float(_player["step_timer"]) - dt
	else:
		var spd_x := 355.0 * _move_mult * _combo.get_speed_mult() * _boons.get_speed_mult()
		var spd_y := 235.0 * _move_mult * _boons.get_speed_mult()
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd_x, minf(1.0, dt * 15.0))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd_y, minf(1.0, dt * 15.0))
	_player["x"] = clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 34.0, HALF_W - 34.0)
	_player["y"] = clampf(float(_player["y"]) + float(_player["vy"]) * dt, LANE_TOP, LANE_BOTTOM)

	# Buffered or held combo slash (works seamlessly while moving in any direction!)
	var want_slash := float(_player["slash_buffer"]) > 0.0 or _slash_held or SettingsStore.touch_shoot_held
	if want_slash and float(_player["slash_cd"]) <= 0.0:
		_execute_combo_slash()

	# Wave spawner (both sides!)
	if _wave_spawn_left > 0:
		_wave_spawn_cd -= dt
		if _wave_spawn_cd <= 0.0:
			_wave_spawn_left -= 1
			_wave_spawn_cd = maxf(0.45, 1.25 - float(_wave) * 0.05)
			_spawn_enemy()
	elif _enemies.is_empty():
		_best_wave_cleared = _wave
		_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + 18.0)
		_begin_wave(_wave + 1)

	# Rhythm-Duel Samurai AI: active prowling, lane-weaving flanks, iaijutsu glint tells & posture!
	var px := float(_player["x"]); var py := float(_player["y"])
	var parrying := float(_player["parry_timer"]) > 0.0
	var active_windups := 0
	for ew in _enemies:
		if str(ew["state"]) == "WINDUP":
			active_windups += 1
	for e in _enemies.duplicate():
		if _over or not _enemies.has(e):
			continue
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		e["atk_anim"] = maxf(0.0, float(e["atk_anim"]) - dt)
		e["lunge"] = maxf(0.0, float(e["lunge"]) - dt * 44.0)
		e["anim_t"] = float(e["anim_t"]) + dt
		if float(e["stun"]) > 0.0:
			e["stun"] = maxf(0.0, float(e["stun"]) - dt)
			continue
		if float(e.get("recover_t", 0.0)) > 0.0:
			e["recover_t"] = maxf(0.0, float(e["recover_t"]) - dt)
			continue
		if float(e.get("backstep_t", 0.0)) > 0.0:
			e["backstep_t"] = maxf(0.0, float(e["backstep_t"]) - dt)
			e["x"] = clampf(float(e["x"]) - float(e["facing"]) * 240.0 * dt, -HALF_W + 30.0, HALF_W - 30.0)
			continue
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var abs_x := absf(dx); var abs_y := absf(dy)
		var face_e := 1.0 if dx >= 0.0 else -1.0
		var st := str(e["state"]); var etype := str(e["type"])
		var flank := float(e.get("flank_side", -face_e))
		var sep := EnemyAI.compute_separation(e, _enemies, 60.0, 78.0, 1.8)
		e["timer"] = float(e["timer"]) - dt
		if st == "APPROACH":
			e["facing"] = face_e
			var pph := float(e.get("prowl_ph", 0.0)) + dt * 2.1
			e["prowl_ph"] = pph
			# Never freeze: weave smoothly toward preferred flank side + depth sway!
			var desired_x := px + flank * (255.0 if etype == "slicer" else (78.0 if etype == "ashigaru" else 135.0))
			var desired_y := clampf(py + sin(pph) * (36.0 if etype == "slicer" else 28.0), LANE_TOP + 12.0, LANE_BOTTOM - 8.0)
			var mx := clampf((desired_x - float(e["x"])) * 3.0, -float(e["spd"]), float(e["spd"])) + sep.x
			var my := clampf((desired_y - float(e["y"])) * 2.6, -float(e["spd"]) * 0.65, float(e["spd"]) * 0.65) + sep.y
			e["x"] = clampf(float(e["x"]) + mx * dt, -HALF_W + 30.0, HALF_W - 30.0)
			e["y"] = clampf(float(e["y"]) + my * dt, LANE_TOP, LANE_BOTTOM)
			var in_range := (abs_x <= 420.0 and abs_y <= 50.0) if etype in ["slicer", "shogun"] else (abs_x <= 130.0 and abs_y <= 40.0)
			var max_w := 2 if _wave < 4 else 3
			if float(e["timer"]) <= 0.0 and in_range and (etype == "shogun" or active_windups < max_w):
				e["state"] = "WINDUP"
				e["timer"] = float(e["windup_max"])
				e["atk_dir"] = face_e
				active_windups += 1
				AudioFX.play("slash_swing", 1.55 if etype == "slicer" else 0.78, -6.5, 110)
		elif st == "WINDUP":
			if float(e["timer"]) <= 0.0:
				e["state"] = "APPROACH"
				e["atk_anim"] = 0.26
				e["atk_dur"] = 0.26
				e["lunge"] = 12.0 if etype == "shogun" else 7.5
				e["timer"] = randf_range(0.95, 1.45) if etype == "shogun" else randf_range(1.15, 1.85)
				e["flank_side"] = -flank if randf() < 0.45 else flank
				var ad := float(e["atk_dir"])
				_flash_arcs.append({
					"x": float(e["x"]) + ad * (48.0 if etype == "shogun" else 34.0),
					"y": float(e["y"]) - (38.0 if etype == "shogun" else 28.0),
					"a": 0.0 if ad >= 0.0 else PI,
					"life": 0.17, "max": 0.17, "s": 1.15 if etype == "shogun" else 0.78,
					"outer": Color("#ec4899") if etype == "shogun" else Color("#f43f5e"), "mid": Color("#fde047"),
				})
				if etype == "slicer":
					_waves_proj.append({"x": float(e["x"]) + ad * 24.0, "y": float(e["y"]), "vx": ad * 430.0, "vy": 0.0, "r": 14.0, "friendly": false, "pierce": false, "dmg": 18.0, "life": 2.4})
					e["backstep_t"] = 0.22
				elif etype == "shogun":
					var beat := int(e.get("phase_beat", 0))
					e["phase_beat"] = (beat + 1) % 2
					if beat == 0:
						e["x"] = clampf(float(e["x"]) + ad * 165.0, -HALF_W + 40.0, HALF_W - 40.0)
						e["recover_t"] = 0.48
						if absf(float(e["x"]) - px) <= 92.0 and absf(float(e["y"]) - py) <= 48.0:
							if parrying: _trigger_parry_success(e, px, py)
							else:
								_damage_player(24.0)
								if _over: return
					else:
						for off in [-26.0, 0.0, 26.0]:
							_waves_proj.append({"x": float(e["x"]) + ad * 28.0, "y": clampf(float(e["y"]) + float(off), LANE_TOP, LANE_BOTTOM), "vx": ad * 395.0, "vy": 0.0, "r": 14.0, "friendly": false, "pierce": false, "dmg": 22.0, "life": 2.6})
						e["recover_t"] = 0.58
				else:
					e["x"] = clampf(float(e["x"]) + ad * 72.0, -HALF_W + 34.0, HALF_W - 34.0)
					if absf(float(e["x"]) - px) <= 74.0 and absf(float(e["y"]) - py) <= 40.0:
						if parrying: _trigger_parry_success(e, px, py)
						else:
							_damage_player(16.0)
							if _over: return

	# Horizontal energy waves (parryable!)
	var i := _waves_proj.size() - 1
	while i >= 0:
		if _over or _waves_proj.is_empty(): return
		if i >= _waves_proj.size(): i = _waves_proj.size() - 1; continue
		var wp := _waves_proj[i]
		wp["life"] = float(wp["life"]) - dt
		if float(wp["life"]) <= 0.0:
			_waves_proj.remove_at(i); i -= 1; continue
		var wx := float(wp["x"]) + float(wp["vx"]) * dt
		var wy := float(wp["y"]) + float(wp["vy"]) * dt
		wp["x"] = wx; wp["y"] = wy
		if bool(wp["friendly"]):
			var hit := false
			for e in _enemies.duplicate():
				if not _enemies.has(e): continue
				if absf(wx - float(e["x"])) <= float(e["r"]) + float(wp["r"]) + 8.0 and absf(wy - float(e["y"])) <= 44.0:
					_damage_enemy(e, float(wp.get("dmg", 145.0)), true)
					if not bool(wp.get("pierce", false)):
						hit = true; break
			if hit and i < _waves_proj.size() and _waves_proj[i] == wp:
				_waves_proj.remove_at(i)
		else:
			if parrying and absf(wx - px) <= 68.0 and absf(wy - py) <= 50.0:
				wp["friendly"] = true
				wp["dmg"] = roundf(145.0 * (1.0 + _crit_mult_bonus) * _dmg_mult)
				wp["vx"] = -float(wp["vx"]) * 2.1
				_parries += 1
				_combo.extend_timer(2.4)
				_player["slash_cd"] = 0.0
				_player["parry_cd"] = 0.12
				_hitstop_timer = 0.088
				AudioFX.play("parry_clang", 1.05, 1.5)
				_cam.add_shake(12.0)
				_pulse.trigger(Color("#fde047"), 0.28, 0.22)
				_fx.spawn_ring(wx, wy - 28.0, 90.0, Color("#fde047"), 0.28, 4.0)
				_fx.spawn_text(wx, wy - 62.0, "⚡ DEFLECTED!", Color("#fde047"), 1.25)
				CombatJuice.trigger_haptic("crit")
			elif absf(wx - px) <= float(wp["r"]) + 22.0 and absf(wy - py) <= 32.0:
				_damage_player(float(wp["dmg"]))
				if i < _waves_proj.size() and _waves_proj[i] == wp:
					_waves_proj.remove_at(i)
				if _over: return
		i -= 1

	# Vacuum Spirit XP Gems (Overdrive vacuums entire bridge!)
	var g := _gems.size() - 1
	var eff_mag := 2600.0 if _combo.is_overdrive() else _magnet_r
	var mr2 := eff_mag * eff_mag
	while g >= 0:
		var gm := _gems[g]
		var gx := px - float(gm["x"]); var gy := py - float(gm["y"])
		var d2 := gx * gx + gy * gy
		if d2 <= mr2 and d2 > 1.0:
			var d := sqrt(d2)
			gm["x"] = float(gm["x"]) + (gx / d) * (760.0 if _combo.is_overdrive() else 460.0) * dt
			gm["y"] = float(gm["y"]) + (gy / d) * (760.0 if _combo.is_overdrive() else 460.0) * dt
		if d2 <= 32.0 * 32.0:
			_gain_xp(float(gm["xp"]))
			_gems.remove_at(g)
		g -= 1

	var ca_i := _chain_arcs.size() - 1
	while ca_i >= 0:
		_chain_arcs[ca_i]["life"] = float(_chain_arcs[ca_i]["life"]) - dt
		if float(_chain_arcs[ca_i]["life"]) <= 0.0:
			_chain_arcs.remove_at(ca_i)
		ca_i -= 1

	# Slash trail decay, live impact flares & drifting sakura petals
	var j := _slash_trails.size() - 1
	while j >= 0:
		_slash_trails[j]["life"] = float(_slash_trails[j]["life"]) - dt
		if float(_slash_trails[j]["life"]) <= 0.0:
			_slash_trails.remove_at(j)
		j -= 1
	var fa_i := _flash_arcs.size() - 1
	while fa_i >= 0:
		_flash_arcs[fa_i]["life"] = float(_flash_arcs[fa_i]["life"]) - dt
		if float(_flash_arcs[fa_i]["life"]) <= 0.0:
			_flash_arcs.remove_at(fa_i)
		fa_i -= 1
	for pt in _petals:
		pt["x"] = fposmod(float(pt["x"]) + (float(pt["vx"]) + sin(_now_sec * 2.1 + float(pt["ph"])) * 16.0) * dt + HALF_W, ARENA_W) - HALF_W
		pt["y"] = fposmod(float(pt["y"]) + float(pt["vy"]) * dt + 320.0, 620.0) - 320.0
	for rn in _rain:
		var ry := float(rn["y"]) + float(rn["spd"]) * dt
		rn["x"] = fposmod(float(rn["x"]) - float(rn["spd"]) * 0.24 * dt + HALF_W, ARENA_W) - HALF_W
		if ry > LANE_BOTTOM + 24.0:
			if randf() < 0.22 and _ripples.size() < 26:
				_ripples.append({"x": float(rn["x"]), "y": randf_range(LANE_TOP + 12.0, LANE_BOTTOM + 12.0), "t": 0.0, "dur": 0.42})
			ry = LANE_TOP - randf_range(280.0, 380.0)
		rn["y"] = ry
	var ri := _ripples.size() - 1
	while ri >= 0:
		_ripples[ri]["t"] = float(_ripples[ri]["t"]) + dt
		if float(_ripples[ri]["t"]) >= float(_ripples[ri]["dur"]):
			_ripples.remove_at(ri)
		ri -= 1
	if _impact_flash_t > 0.0:
		_impact_flash_t = maxf(0.0, _impact_flash_t - dt)

	_relics.update(dt, Vector2(px, py), _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, false, true)
	, -28.0)
	_events.update_altar(dt, Vector2(px, py), Vector2(clampf(px + 250.0, -HALF_W + 140.0, HALF_W - 140.0), (LANE_TOP + LANE_BOTTOM) * 0.5), _fx, func(_ap: Vector2) -> void:
		for k in range(3):
			_spawn_enemy("slicer" if k == 0 else "ashigaru")
			if not _enemies.is_empty():
				EnemyAI.roll_elite(_enemies.back(), 1.0)
	, func() -> void:
		_sparks += 85
		_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + 24.0)
		if not auto_start and _boon_modal != null:
			_open_boon_draft("☠ CURSE CONQUERED!", "Claim your free Bonus Synergy Boon + 85 Sparks!")
	)
	_combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_orbs.update(dt, px, py, _magnet_r, 30.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(v))
			_fx.spawn_text(px, py - 56.0, "+%d HP" % v, Color("#f472b6"), 0.9)
	)
	_cam.follow(clampf(px, -HALF_W + 460.0, HALF_W - 460.0), CAM_CENTER_Y, float(_player["facing"]), 0.0, 56.0, dt, 8.0)
	_update_hud()

func _trigger_parry_success(e: Dictionary, px: float, py: float) -> void:
	_parries += 1
	_combo.extend_timer(2.4)
	_player["slash_cd"] = 0.0
	_player["parry_cd"] = 0.12
	_hitstop_timer = 0.088
	_impact_flash_t = 0.12
	_impact_flash_col = Color("#fde047")
	AudioFX.play("parry_clang", 1.05, 1.5)
	_cam.add_shake(12.0)
	_pulse.trigger(Color("#fde047"), 0.28, 0.22)
	_fx.spawn_ring(px, py - 28.0, 96.0, Color("#fde047"), 0.30, 4.5)
	EnemyAI.absorb_elite_shield(e, true)
	_crack_posture(e, 2.0)
	if float(e["stun"]) <= 0.0:
		e["stun"] = 0.65
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 50.0, "PARRIED!", Color("#fde047"), 1.2)
	_relics.on_graze_spark(Vector2(px, py), _enemies, _fx, func(re: Dictionary, rd: float) -> void:
		_damage_enemy(re, rd, true, true)
	)
	CombatJuice.trigger_haptic("parry")

func _build_hud() -> void:
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12); vit.custom_minimum_size = Vector2(194, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 6.0/255.0, 22.0/255.0, 0.85), Color(236.0/255.0, 72.0/255.0, 153.0/255.0, 0.35), 1, 12, 12, 9))
	var vvb := VBoxContainer.new(); vvb.add_theme_constant_override("separation", 4)
	_hp_bar = _make_bar(vvb, "HP", Color("#ec4899"))
	_xp_bar = _make_bar(vvb, "XP", Color("#38bdf8"))
	_slash_bar = _make_bar(vvb, "SLASH", Color("#a855f7"))
	_parry_bar = _make_bar(vvb, "PARRY", Color("#fbbf24"))
	vit.add_child(vvb); _hud_layer.add_child(vit)

	var top_c := CenterContainer.new(); top_c.set_anchors_preset(Control.PRESET_TOP_WIDE); top_c.offset_top = 12; top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var op := PanelContainer.new(); op.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 6.0/255.0, 24.0/255.0, 0.88), Color("#ec4899"), 1, 12, 16, 6))
	var ovb := VBoxContainer.new(); ovb.alignment = BoxContainer.ALIGNMENT_CENTER; ovb.add_theme_constant_override("separation", 1)
	_wave_lbl = AetherTheme.make_label("WAVE 1", 13, Color("#fde68a"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_hud_lbl = AetherTheme.make_label("Lv.1 • 0 Kills • 0 Parries", 10, Color("#f9a8d4"), "bold", HORIZONTAL_ALIGNMENT_CENTER)
	ovb.add_child(_wave_lbl); ovb.add_child(_sub_hud_lbl); op.add_child(ovb); top_c.add_child(op); _hud_layer.add_child(top_c)

	# Relic Level-Up Modal
	_relic_root = ColorRect.new(); _relic_root.color = Color(5.0/255.0, 4.0/255.0, 14.0/255.0, 0.82); _relic_root.visible = false
	AetherTheme.fill_parent(_relic_root)
	var rc := CenterContainer.new(); AetherTheme.fill_parent(rc)
	var rvb := VBoxContainer.new(); rvb.add_theme_constant_override("separation", 14)
	rvb.add_child(AetherTheme.make_label("✦ CHOOSE A NEON TECHNIQUE ✦", 20, Color("#fde047"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	_relic_row = HBoxContainer.new(); _relic_row.alignment = BoxContainer.ALIGNMENT_CENTER; _relic_row.add_theme_constant_override("separation", 14)
	rvb.add_child(_relic_row); rc.add_child(rvb); _relic_root.add_child(rc); _hud_layer.add_child(_relic_root)

	_boon_modal = BoonDraftModal.create()
	_boon_modal.boon_picked.connect(_on_boon_picked)
	_hud_layer.add_child(_boon_modal)

	# Intro Modal
	_modal_root = ColorRect.new(); _modal_root.color = Color(5.0/255.0, 4.0/255.0, 14.0/255.0, 0.80); _modal_root.visible = false
	AetherTheme.fill_parent(_modal_root)
	var mc := CenterContainer.new(); AetherTheme.fill_parent(mc)
	_modal_card = PanelContainer.new(); _modal_card.custom_minimum_size = Vector2(470, 0)
	var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 12)
	_modal_title = AetherTheme.make_label("RIFT-BLADE: NEON RONIN", 22, Color("#ec4899"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	cvb.add_child(_modal_title)
	_modal_sub = AetherTheme.make_label("", 12, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER)
	_modal_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cvb.add_child(_modal_sub)
	var brow := HBoxContainer.new(); brow.alignment = BoxContainer.ALIGNMENT_CENTER; brow.add_theme_constant_override("separation", 10)
	_modal_cta = AetherTheme.make_button("ENTER THE STREET", "primary", "md"); _modal_cta.pressed.connect(restart_run)
	var mbtn := AetherTheme.make_button("← Menu", "glass", "md"); mbtn.pressed.connect(func() -> void: exit_requested.emit())
	brow.add_child(_modal_cta); brow.add_child(mbtn); cvb.add_child(brow)
	_modal_card.add_child(cvb); mc.add_child(_modal_card); _modal_root.add_child(mc); _hud_layer.add_child(_modal_root)

func _make_bar(parent: VBoxContainer, lbl: String, col: Color) -> ProgressBar:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var l := AetherTheme.make_label(lbl, 9, AetherTheme.TEXT_SEC, "extrabold"); l.custom_minimum_size = Vector2(40, 0); row.add_child(l)
	var bar := ProgressBar.new(); bar.show_percentage = false; bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.custom_minimum_size = Vector2(0, 7)
	bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	bar.add_theme_stylebox_override("fill", AetherTheme.box(col, Color.TRANSPARENT, 0, 999, 0, 0))
	row.add_child(bar); parent.add_child(row); return bar

func _show_intro_modal() -> void:
	_modal_root.visible = true
	_modal_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, Color("#ec4899"), 1, 20, 26, 22, 0.85, 28))
	_modal_sub.text = "2.5D Street-Fighter Wave Brawler! Samurai charge from BOTH sides of the neon shrine street. Chain 3-hit combos ending in Blink-Slash (kills reset cooldown!), parry waves back down the lane, and collect XP gems for 1-tap Technique Upgrades!"

func _update_hud() -> void:
	if _hp_bar == null:
		return
	_hp_bar.value = clampf((float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))) * 100.0, 0.0, 100.0)
	_xp_bar.value = clampf((_xp / maxf(1.0, _xp_next)) * 100.0, 0.0, 100.0)
	_slash_bar.value = clampf((1.0 - float(_player["slash_cd"]) / 0.54) * 100.0, 0.0, 100.0)
	_parry_bar.value = clampf((1.0 - float(_player["parry_cd"]) / 0.58) * 100.0, 0.0, 100.0)
	_wave_lbl.text = "WAVE %d  •  %d LEFT" % [_wave, _enemies.size() + _wave_spawn_left]
	_sub_hud_lbl.text = "Lv.%d • %d Kills • %d Parries • Hit %d/3" % [_level, _kills, _parries, _combo_step + 1]

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		SpriteAtlas.draw_parallax_backdrop(self, size, game._cam.x, 0.0, "riftblade", game._now_sec, Color("#0d081c"))

class _WorldDraw extends Node2D:
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 160.0, alpha)
		var now: float = game._now_sec

		# 2.5D Multi-District Shrine Bridge Deck (West Lantern Market -> Central Grand Torii -> East Pagoda Courtyard)
		var deck_y := LANE_TOP - 18.0
		var deck_h := (LANE_BOTTOM - LANE_TOP) + 54.0
		# Upper Temple Retaining Wall & Carved Vermilion Curb Cap
		SpriteAtlas.draw_tiled_wall(self, "riftblade", Rect2(-HALF_W, deck_y - 40.0, ARENA_W, 40.0), Vector2i(2, 0), Vector2i(3, 0), 32.0)
		# District Floor Tiling (GPU-batched hardware repeat!)
		var west_r := Rect2(-HALF_W, deck_y, 784.0, deck_h)
		if west_r.intersects(bounds):
			SpriteAtlas.draw_tiled_rect(self, "riftblade", 0, 0, west_r, 32.0, Color(1, 1, 1, 0.94))
			SpriteAtlas.draw_tiled_rect(self, "riftblade", 4, 0, Rect2(-HALF_W, deck_y, 784.0, 48.0), 32.0, Color(1, 1, 1, 0.92))
		var mid_r := Rect2(-416.0, deck_y, 832.0, deck_h)
		if mid_r.intersects(bounds):
			SpriteAtlas.draw_tiled_rect(self, "riftblade", 1, 0, mid_r, 32.0, Color(1, 1, 1, 0.95))
		var east_r := Rect2(416.0, deck_y, 784.0, deck_h)
		if east_r.intersects(bounds):
			SpriteAtlas.draw_tiled_rect(self, "riftblade", 0, 0, east_r, 32.0, Color(1, 1, 1, 0.94))
			SpriteAtlas.draw_tiled_rect(self, "riftblade", 4, 0, Rect2(416.0, deck_y + deck_h - 64.0, 784.0, 64.0), 32.0, Color(1, 1, 1, 0.88))
		# Neon-lit Stone Curb Edges (top & bottom of deck)
		SpriteAtlas.draw_tiled_rect(self, "riftblade", 5, 0, Rect2(-HALF_W, deck_y, ARENA_W, 12.0), 32.0, Color.WHITE)
		SpriteAtlas.draw_tiled_rect(self, "riftblade", 5, 0, Rect2(-HALF_W, LANE_BOTTOM + 24.0, ARENA_W, 12.0), 32.0, Color(0.75, 0.65, 1.0, 0.90))
		# Recessed Brass Rain Drains along the lane
		var dr_x := -HALF_W + 144.0
		while dr_x < HALF_W - 100.0:
			if dr_x >= bounds.position.x - 40.0 and dr_x <= bounds.end.x + 40.0:
				SpriteAtlas.draw_tile(self, "riftblade", 7, 0, Rect2(dr_x - 16.0, deck_y + 18.0, 32.0, 32.0), Color(1, 1, 1, 0.85))
			dr_x += 256.0
		# District 1 (West Market): Market Eaves + Hanging Warm Paper Lanterns
		var mx := -HALF_W + 120.0
		while mx <= -480.0:
			if mx >= bounds.position.x - 160.0 and mx <= bounds.end.x + 160.0:
				draw_rect(Rect2(mx - 64.0, deck_y - 102.0, 128.0, 14.0), Color("#1e1028"))
				draw_rect(Rect2(mx - 68.0, deck_y - 104.0, 136.0, 4.0), Color("#be123c"))
				draw_rect(Rect2(mx - 54.0, deck_y - 88.0, 8.0, 52.0), Color("#261530"))
				draw_rect(Rect2(mx + 46.0, deck_y - 88.0, 8.0, 52.0), Color("#261530"))
				var sw := sin(now * 2.6 + mx * 0.01) * 2.5
				draw_circle(Vector2(mx + sw, deck_y - 72.0), 26.0, Color(0.98, 0.45, 0.14, 0.14))
				SpriteAtlas.draw_tile(self, "riftblade", 1, 1, Rect2(mx - 14.0 + sw, deck_y - 88.0, 28.0, 28.0))
				draw_set_transform(Vector2(mx, deck_y + 38.0), 0.0, Vector2(1.8, 0.42))
				draw_circle(Vector2.ZERO, 36.0, Color(0.98, 0.48, 0.16, 0.08))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			mx += 220.0
		# District 2 (Central Grand Torii Crossing at x = 0): Towering Vermilion Torii + Carved Toro Lanterns
		if bounds.intersects(Rect2(-340.0, deck_y - 210.0, 680.0, 260.0)):
			for tx_p: float in [-132.0, 132.0]:
				SpriteAtlas.draw_tile(self, "riftblade", 6, 0, Rect2(tx_p - 22.0, deck_y - 44.0, 44.0, 32.0))
				draw_rect(Rect2(tx_p - 12.0, deck_y - 176.0, 24.0, 138.0), Color("#be123c"))
				draw_rect(Rect2(tx_p - 12.0, deck_y - 176.0, 5.0, 138.0), Color("#f43f5e"))
				draw_rect(Rect2(tx_p + 7.0, deck_y - 176.0, 5.0, 138.0), Color("#881337"))
				SpriteAtlas.draw_tile(self, "riftblade", 2, 1, Rect2(tx_p - 18.0, deck_y - 68.0, 36.0, 36.0))
			# Sweeping Torii Kasagi & Nuki beams + central gold plaque
			draw_rect(Rect2(-188.0, deck_y - 184.0, 376.0, 14.0), Color("#1e1028"))
			draw_rect(Rect2(-178.0, deck_y - 174.0, 356.0, 12.0), Color("#be123c"))
			draw_rect(Rect2(-156.0, deck_y - 144.0, 312.0, 10.0), Color("#9f1239"))
			draw_rect(Rect2(-18.0, deck_y - 172.0, 36.0, 34.0), Color("#1e1028"))
			draw_rect(Rect2(-14.0, deck_y - 168.0, 28.0, 26.0), Color("#eab308"), false, 2.0)
			# Soft crimson-neon rain reflection beneath Grand Torii
			draw_set_transform(Vector2(0.0, deck_y + 58.0), 0.0, Vector2(2.6, 0.45))
			draw_circle(Vector2.ZERO, 64.0, Color(0.93, 0.28, 0.58, 0.085))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for lx_s: float in [-265.0, 265.0]:
				draw_circle(Vector2(lx_s, deck_y - 54.0), 28.0, Color(0.99, 0.85, 0.42, 0.14 + sin(now * 3.5 + lx_s) * 0.03))
				SpriteAtlas.draw_tile(self, "riftblade", 0, 1, Rect2(lx_s - 20.0, deck_y - 74.0, 40.0, 42.0))
		# District 3 (East Pagoda Courtyard): Stepped Temple Buttresses & Stone Toro Lanterns
		var ex_p := 520.0
		while ex_p < HALF_W - 80.0:
			if ex_p >= bounds.position.x - 160.0 and ex_p <= bounds.end.x + 160.0:
				SpriteAtlas.draw_tile(self, "riftblade", 6, 0, Rect2(ex_p - 22.0, deck_y - 56.0, 44.0, 44.0))
				draw_circle(Vector2(ex_p, deck_y - 78.0), 30.0, Color(0.66, 0.33, 0.97, 0.15 + sin(now * 3.2 + ex_p) * 0.04))
				SpriteAtlas.draw_tile(self, "riftblade", 0, 1, Rect2(ex_p - 20.0, deck_y - 96.0, 40.0, 42.0))
				draw_set_transform(Vector2(ex_p, deck_y + 42.0), 0.0, Vector2(1.9, 0.42))
				draw_circle(Vector2.ZERO, 38.0, Color(0.66, 0.33, 0.97, 0.075))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			ex_p += 240.0
		# Subtle elliptical raindrop splash ripples on wet stone
		for rp in game._ripples:
			var rpos := Vector2(float(rp["x"]), float(rp["y"]))
			if not bounds.has_point(rpos): continue
			var rf := float(rp["t"]) / float(rp["dur"])
			draw_set_transform(rpos, 0.0, Vector2(1.8, 0.55))
			draw_arc(Vector2.ZERO, 4.0 + rf * 13.0, 0.0, TAU, 16, Color(0.75, 0.88, 1.0, (1.0 - rf) * 0.26), 1.2)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Spirit XP Gems on lane floor
		for gm in game._gems:
			var gp := Vector2(float(gm["x"]), float(gm["y"]))
			if not bounds.has_point(gp):
				continue
			draw_circle(gp, 5.5, gm["col"])
			draw_circle(gp, 2.4, Color.WHITE)

		game._orbs.render(self, now, bounds)

		# Chain Arc lightning bolts
		for ca in game._chain_arcs:
			var a := clampf(float(ca["life"]) / float(ca["max"]), 0.0, 1.0)
			var p1 := Vector2(float(ca["x1"]), float(ca["y1"]))
			var p2 := Vector2(float(ca["x2"]), float(ca["y2"]))
			var mid := p1.lerp(p2, 0.5) + Vector2(randf_range(-10.0, 10.0), randf_range(-14.0, 14.0))
			draw_line(p1, mid, Color(0.22, 0.74, 0.97, 0.88 * a), 3.6 * a)
			draw_line(mid, p2, Color(0.22, 0.74, 0.97, 0.88 * a), 3.6 * a)
			draw_line(p1, mid, Color(1, 1, 1, 0.95 * a), 1.4 * a)
			draw_line(mid, p2, Color(1, 1, 1, 0.95 * a), 1.4 * a)

		# Slash ribbons behind/across lane
		for st in game._slash_trails:
			var a := clampf(float(st["life"]) / float(st["max_life"]), 0.0, 1.0)
			var p1 := Vector2(float(st["x1"]), float(st["y1"]))
			var p2 := Vector2(float(st["x2"]), float(st["y2"]))
			var col: Color = st["col"]
			draw_line(p1, p2, Color(col.r, col.g, col.b, 0.55 * a), float(st["w"]) * a)
			draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.95 * a), 3.0 * a)

		# Y-Sorted Draw List (Player + Enemies; Felo pixel art stays NEAREST on _world_draw, Shogun draws HD on _hd_draw)
		var draw_list: Array = []
		var p: Dictionary = game._player
		var py_draw := lerpf(float(p["prev_y"]), float(p["y"]), alpha)
		draw_list.append({"kind": "player", "y": py_draw, "d": p})
		for e in game._enemies:
			draw_list.append({"kind": "enemy", "y": float(e["y"]), "d": e})
		draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))

		for item in draw_list:
			if item["kind"] == "player":
				_draw_player(item["d"], alpha, now)
			elif str(item["d"]["type"]) != "shogun":
				_draw_enemy(item["d"], bounds, now)

		# Energy slash waves
		for wp in game._waves_proj:
			var pos := Vector2(float(wp["x"]), float(wp["y"]) - 28.0)
			var dir_s := 1.0 if float(wp["vx"]) >= 0.0 else -1.0
			var fr := bool(wp["friendly"])
			if not SpriteAtlas.draw_slash_arc_vfx(self, pos, 54.0, 0.35 + fposmod(now * 2.5, 0.35), 0.0 if dir_s >= 0.0 else PI, Color("#38bdf8") if fr else Color.WHITE):
				draw_set_transform(pos, 0.0, Vector2(dir_s, 1.0))
				draw_arc(Vector2.ZERO, 18.0, -1.1, 1.1, 12, Color("#38bdf8") if fr else Color("#ec4899"), 6.5)
				draw_arc(Vector2.ZERO, 18.0, -1.0, 1.0, 10, Color.WHITE, 2.5)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Slanted atmospheric rain streaks + fluttering sakura petals
		for rn in game._rain:
			var rpx := float(rn["x"]); var rpy := float(rn["y"])
			if rpx < bounds.position.x - 40.0 or rpx > bounds.end.x + 40.0: continue
			var rl := float(rn["len"])
			draw_line(Vector2(rpx, rpy), Vector2(rpx - rl * 0.24, rpy + rl), Color(0.76, 0.88, 1.0, float(rn["a"])), 1.1)
		for pt in game._petals:
			var ptx := float(pt["x"]); var pty := float(pt["y"]); var s := float(pt["s"])
			var rot := sin(now * 3.0 + float(pt["ph"])) * 0.9
			draw_set_transform(Vector2(ptx, pty), rot, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(-s, 0.0), Vector2(0.0, -s * 0.48), Vector2(s, 0.0), Vector2(0.0, s * 0.48)]), Color(0.99, 0.72, 0.85, 0.62))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Subtle Translucent Foreground Bridge Railing Framing (below combat lane for 2.5D depth!)
		draw_rect(Rect2(-HALF_W, LANE_BOTTOM + 24.0, ARENA_W, 5.0), Color(0.16, 0.08, 0.20, 0.44))
		var fg_x := -HALF_W + 90.0
		while fg_x < HALF_W - 60.0:
			if fg_x >= bounds.position.x - 40.0 and fg_x <= bounds.end.x + 40.0:
				SpriteAtlas.draw_tile(self, "riftblade", 3, 1, Rect2(fg_x - 16.0, LANE_BOTTOM + 14.0, 32.0, 32.0), Color(1.0, 1.0, 1.0, 0.44))
			fg_x += 220.0

		game._events.render(self, now)
		game._relics.render(self, Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), py_draw), now, -28.0)
		game._fx.render(self, bounds)

	func _draw_player(p: Dictionary, alpha: float, _now: float) -> void:
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		SpriteRenderer.draw_drop_shadow(self, ppos.x, ppos.y + 4.0, 26.0, 10.0)
		var pat := float(p["anim_t"])
		var moving := absf(float(p["vx"])) > 28.0 or absf(float(p["vy"])) > 22.0
		var atk_t := float(p["atk_anim"])
		var face := float(p["facing"])
		var lunge := float(p["lunge"])
		var sc_xy := Vector2.ONE
		var bob_y := 0.0
		if float(p["step_timer"]) > 0.0:
			sc_xy = Vector2(1.10, 0.92)
		elif float(p["hit_flash"]) > 0.0:
			sc_xy = Vector2(1.06, 0.94)
		elif atk_t > 0.0:
			var ap := clampf(atk_t / maxf(0.01, float(p["atk_dur"])), 0.0, 1.0)
			sc_xy = Vector2(1.0 + 0.07 * ap, 1.0 - 0.05 * ap)
		elif moving:
			var sb := absf(sin(pat * 10.5))
			bob_y = sb * 2.5
			sc_xy = Vector2(1.0 - sb * 0.025, 1.0 + sb * 0.03)
		else:
			var br := sin(pat * 3.8)
			sc_xy = Vector2(1.0 - br * 0.012, 1.0 + br * 0.016)
		if float(p["parry_timer"]) > 0.0:
			draw_arc(ppos + Vector2(0.0, -34.0), 48.0, 0.0, TAU, 32, Color("#fde047"), 3.8)
			draw_circle(ppos + Vector2(0.0, -34.0), 46.0, Color(0.98, 0.88, 0.28, 0.14))
		if game._combo.is_overdrive():
			CombatJuice.draw_overdrive_aura(self, ppos + Vector2(0.0, -34.0), 34.0, _now)
		var hmod := Color(2.0, 2.0, 2.0, 1.0) if float(p["hit_flash"]) > 0.0 else (Color(1, 1, 1, 0.58) if float(p["invuln"]) > 0.0 else Color.WHITE)
		var atk_st := "attack3" if game._combo_step == 0 else ("attack" if game._combo_step == 1 else "attack2")
		var hst := "hurt" if float(p["hit_flash"]) > 0.0 else ("dash" if float(p["step_timer"]) > 0.0 else (atk_st if atk_t > 0.0 else ("move" if moving else "idle")))
		var ht := maxf(0.0, float(p["atk_dur"]) - atk_t) if atk_t > 0.0 else pat
		SpriteAtlas.draw_entity_state(self, "hero_ronin", hst, ht, ppos + Vector2(face * lunge, 6.0 - bob_y), 96.0, face < 0.0, 0.0, sc_xy, hmod, true)

	func _draw_enemy(e: Dictionary, bounds: Rect2, _now: float) -> void:
		var ep := Vector2(float(e["x"]), float(e["y"]))
		if not bounds.has_point(ep):
			return
		SpriteRenderer.draw_drop_shadow(self, ep.x, ep.y + 4.0, 24.0, 9.0)
		EnemyAI.draw_elite_aura(self, ep + Vector2(0.0, -30.0), float(e["r"]), e, _now)
		# Iaijutsu steel cross-glint tell (zero sci-fi lasers!)
		if str(e["state"]) == "WINDUP":
			var prog := clampf(1.0 - float(e["timer"]) / float(e["windup_max"]), 0.0, 1.0)
			var glint_p := ep + Vector2(float(e["atk_dir"]) * 18.0, -34.0)
			var gs := (10.0 + prog * 18.0) * (1.25 if prog > 0.7 else 1.0)
			var gc := Color(1.0, 0.96, 0.82, 0.55 + prog * 0.45)
			draw_line(glint_p + Vector2(-gs, 0.0), glint_p + Vector2(gs, 0.0), gc, 2.2)
			draw_line(glint_p + Vector2(0.0, -gs * 0.75), glint_p + Vector2(0.0, gs * 0.75), gc, 2.2)
			draw_circle(glint_p, 3.2 + prog * 2.5, Color.WHITE)
		var eat := float(e["anim_t"])
		var moving := str(e["state"]) == "APPROACH"
		var hurt_stun := float(e["hit_flash"]) > 0.0 or float(e["stun"]) > 0.0
		var atk_t := float(e["atk_anim"])
		var move_fps := 9.5
		var face := float(e["facing"])
		var lunge := float(e["lunge"])
		var sc_xy := Vector2.ONE
		var bob_y := 0.0
		if hurt_stun:
			sc_xy = Vector2(1.08, 0.86)
		elif str(e["state"]) == "WINDUP":
			sc_xy = Vector2(1.09, 0.88)
		elif atk_t > 0.0:
			var ap := clampf(atk_t / maxf(0.01, float(e["atk_dur"])), 0.0, 1.0)
			sc_xy = Vector2(1.0 + 0.07 * ap, 1.0 - 0.05 * ap)
		elif moving:
			var sb := absf(sin(eat * move_fps))
			bob_y = sb * 2.6
			sc_xy = Vector2(1.0 - sb * 0.02, 1.0 + sb * 0.025)
		else:
			var br := sin(eat * 3.6)
			sc_xy = Vector2(1.0 - br * 0.012, 1.0 + br * 0.016)
		var mod := Color(2.0, 2.0, 2.0, 1.0) if float(e["hit_flash"]) > 0.0 else (Color("#fde047") if float(e["stun"]) > 0.0 else Color.WHITE)
		var est := "hurt" if hurt_stun else ("attack" if atk_t > 0.0 else ("move" if moving else "idle"))
		var et := maxf(0.0, float(e["atk_dur"]) - atk_t) if atk_t > 0.0 else eat
		var sheet_key := "enemy_slicer" if str(e["type"]) == "slicer" else "enemy_samurai"
		SpriteAtlas.draw_entity_state(self, sheet_key, est, et, ep + Vector2(face * lunge, 6.0 - bob_y), 90.0 if sheet_key == "enemy_slicer" else 88.0, face < 0.0, 0.0, sc_xy, mod, true)
		var bw := 44.0
		var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
		var bar_y := ep.y - 94.0
		draw_rect(Rect2(ep.x - bw * 0.5, bar_y, bw, 4.0), Color(0.06, 0.09, 0.16, 0.85))
		draw_rect(Rect2(ep.x - bw * 0.5, bar_y, bw * ratio, 4.0), Color("#f43f5e"))
		# Thin Posture pips beneath HP
		var max_p := int(e.get("max_posture", 2.0))
		var cur_p := int(ceilf(float(e.get("posture", 2.0))))
		var pip_w := (bw - float(max_p - 1) * 3.0) / float(max_p)
		for pi in range(max_p):
			draw_rect(Rect2(ep.x - bw * 0.5 + float(pi) * (pip_w + 3.0), bar_y + 6.0, pip_w, 2.2), Color("#fde047") if pi < cur_p else Color(0.25, 0.25, 0.30, 0.65))

class _HDDraw extends Node2D:
	## HD painted layer (TEXTURE_FILTER_LINEAR_WITH_MIPMAPS) for AI Studio boss_shogun & animated VFX sheets
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 160.0, alpha)
		for e in game._enemies:
			if str(e["type"]) != "shogun":
				continue
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if not bounds.has_point(ep):
				continue
			SpriteRenderer.draw_drop_shadow(self, ep.x, ep.y + 4.0, 44.0, 14.0)
			if str(e["state"]) == "WINDUP":
				var prog := clampf(1.0 - float(e["timer"]) / float(e["windup_max"]), 0.0, 1.0)
				var gp := ep + Vector2(float(e["atk_dir"]) * 28.0, -48.0)
				var gs := (18.0 + prog * 28.0) * (1.28 if prog > 0.7 else 1.0)
				var gc := Color(1.0, 0.94, 0.72, 0.60 + prog * 0.40)
				draw_line(gp + Vector2(-gs, 0.0), gp + Vector2(gs, 0.0), gc, 3.0)
				draw_line(gp + Vector2(0.0, -gs * 0.7), gp + Vector2(0.0, gs * 0.7), gc, 3.0)
				draw_circle(gp, 4.5 + prog * 3.0, Color.WHITE)
			var eat := float(e["anim_t"])
			var moving := str(e["state"]) == "APPROACH"
			var hurt_stun := float(e["hit_flash"]) > 0.0 or float(e["stun"]) > 0.0
			var atk_t := float(e["atk_anim"])
			var face := float(e["facing"])
			var lunge := float(e["lunge"])
			var sc_xy := Vector2.ONE
			var bob_y := 0.0
			if hurt_stun:
				sc_xy = Vector2(1.05, 0.94)
			elif atk_t > 0.0:
				var ap := clampf(atk_t / maxf(0.01, float(e["atk_dur"])), 0.0, 1.0)
				sc_xy = Vector2(1.0 + 0.07 * ap, 1.0 - 0.05 * ap)
			elif moving:
				var sb := absf(sin(eat * 8.5))
				bob_y = sb * 2.2
				sc_xy = Vector2(1.0 - sb * 0.02, 1.0 + sb * 0.025)
			else:
				var br := sin(eat * 3.6)
				sc_xy = Vector2(1.0 - br * 0.012, 1.0 + br * 0.016)
			var mod := Color(2.0, 2.0, 2.0, 1.0) if float(e["hit_flash"]) > 0.0 else (Color("#fde047") if float(e["stun"]) > 0.0 else Color.WHITE)
			var bst := "hurt" if hurt_stun else ("attack" if atk_t > 0.0 else ("move" if moving else "idle"))
			var bt := maxf(0.0, float(e["atk_dur"]) - atk_t) if atk_t > 0.0 else eat
			SpriteAtlas.draw_entity_state(self, "boss_shogun", bst, bt, ep + Vector2(face * lunge, 6.0 - bob_y), 138.0, face < 0.0, 0.0, sc_xy, mod, true)
			var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
			var bar_y := ep.y - 144.0
			draw_rect(Rect2(ep.x - 44.0, bar_y, 88.0, 4.5), Color(0.06, 0.09, 0.16, 0.85))
			draw_rect(Rect2(ep.x - 44.0, bar_y, 88.0 * ratio, 4.5), Color("#ec4899"))
			var max_bp := int(e.get("max_posture", 4.0))
			var cur_bp := int(ceilf(float(e.get("posture", 4.0))))
			var bpw := (88.0 - float(max_bp - 1) * 3.0) / float(max_bp)
			for bpi in range(max_bp):
				draw_rect(Rect2(ep.x - 44.0 + float(bpi) * (bpw + 3.0), bar_y + 6.5, bpw, 2.5), Color("#fde047") if bpi < cur_bp else Color(0.25, 0.25, 0.30, 0.65))
		# Separate live HD katana slash arcs (auto-uses vfx_slash_arc when packed!)
		for fa in game._flash_arcs:
			var fp := clampf(float(fa["life"]) / float(fa["max"]), 0.0, 1.0)
			var pos := Vector2(float(fa["x"]), float(fa["y"]))
			if not SpriteAtlas.draw_slash_arc_vfx(self, pos, 92.0 * float(fa["s"]), 1.0 - fp, float(fa["a"]), Color.WHITE):
				SpriteAtlas.draw_muzzle_plume(self, pos, float(fa["a"]), fp, float(fa["s"]), fa["outer"], fa["mid"], Color.WHITE, "solar")

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if float(game._impact_flash_t) > 0.0:
			var fc: Color = game._impact_flash_col
			draw_rect(Rect2(Vector2.ZERO, size), Color(fc.r, fc.g, fc.b, clampf(float(game._impact_flash_t) * 1.4, 0.0, 0.22)))
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec, 62.0)
		# Off-screen left / right pincer chevrons
		var half_vw := (size.x * 0.5) / maxf(0.5, game._cam.compute_scale(size))
		var left_e := false
		var right_e := false
		for e in game._enemies:
			var dx := float(e["x"]) - float(game._cam.x)
			if dx < -half_vw + 8.0: left_e = true
			elif dx > half_vw - 8.0: right_e = true
		var pulse_a := 0.55 + sin(float(game._now_sec) * 9.0) * 0.35
		var cy := size.y * 0.56
		if left_e:
			draw_colored_polygon(PackedVector2Array([Vector2(18, cy), Vector2(36, cy - 14), Vector2(36, cy + 14)]), Color(0.93, 0.28, 0.60, pulse_a))
		if right_e:
			draw_colored_polygon(PackedVector2Array([Vector2(size.x - 18, cy), Vector2(size.x - 36, cy - 14), Vector2(size.x - 36, cy + 14)]), Color(0.93, 0.28, 0.60, pulse_a))
