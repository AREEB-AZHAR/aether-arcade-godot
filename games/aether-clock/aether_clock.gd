extends Node2D
## Aether-Clock Citadel — 1:1 Godot 4.8 recreation of AetherClockGame.ts.
## 120-Second Time-Loop Metroidvania across 5 interconnected gothic cathedral wings.

signal victory_triggered(elapsed_ms: int, subtitle: String)
signal portal_entered(elapsed_ms: int)
signal exit_requested

var gauntlet_mode: bool = false
var auto_start: bool = false
var _portal_active: bool = false
var _portal_pos: Vector2 = Vector2.ZERO
var _portal_entered_flag: bool = false

const MAX_BULLET_RANGE: float = 440.0
const BASE_DASH_SPEED: float = 615.0
const BASE_DASH_DURATION: float = 0.14
const BASE_DASH_CD: float = 1.05
const UPGRADED_DASH_SPEED: float = 760.0
const UPGRADED_DASH_DURATION: float = 0.19
const UPGRADED_DASH_CD: float = 0.55
const RAPIER_CD: float = 0.34

var _cam := AetherCamera.new(720.0)
var _fx := ParticleSystem.new()
var _ghosts := CombatJuice.GhostTrail.new()
var _orbs := CombatJuice.MagneticOrbPool.new()
var _combo := CombatJuice.ComboTracker.new()
var _pulse := CombatJuice.ScreenPulse.new()

var _progression := {"loop_count": 1, "seals": {"dash": false, "wall": false, "phase": false, "kronos": false}}
var _rooms: Array[Dictionary] = []
var _platforms: Array[Dictionary] = []
var _solid_walls: Array[Rect2] = []
var _seals: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _urns: Array[Dictionary] = []
var _signposts: Array[Dictionary] = []
var _gears: Array[Dictionary] = []
var _bullets: Array[Dictionary] = []
var _enemy_orbs: Array[Dictionary] = []

var _player := {}
var _time_left: float = 120.0
var _total_elapsed: float = 0.0
var _started: bool = false
var _over: bool = false
var _shell_paused: bool = false
var _victory_slow_mo: bool = false
var _slow_mo_timer: float = 0.0
var _slow_mo_scale: float = 1.0
var _hitstop_timer: float = 0.0
var _gate_warn_cd: float = 0.0
var _dash_buf: float = 0.0
var _rapier_buf: float = 0.0
var _now_sec: float = 0.0
var _sim_tick: int = 0
var _ghost_cd: float = 0.0
var _recoil_ghost_timer: float = 0.0
var _recoil_ghost_cd: float = 0.0
var _last_wing: String = ""

var _bg_canvas: _BgDraw
var _world_node: Node2D
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _minimap_draw: _MinimapDraw
var _modal_root: Control

# HUD Refs
var _hp_bar: ProgressBar
var _shell_bar: ProgressBar
var _loop_lbl: Label
var _timer_lbl: Label
var _wing_lbl: Label
var _seal_badges: Dictionary = {}
var _boons := BoonEngine.new()
var _relics := RelicEngine.new()
var _drafting: bool = false
var _kills: int = 0
var _sparks: int = 0
var _boon_modal: BoonDraftModal

func _ready() -> void:
	_seed_gears()
	_setup_layers()
	_build_hud()
	_build_loop_world()
	if auto_start:
		restart_run()
	else:
		_show_intro_modal()

func _seed_gears() -> void:
	_gears.clear()
	for i in range(14):
		_gears.append({
			"x": float((i * 290) % 2400 - 1200),
			"y": float((i * 197) % 1200 - 600),
			"r": 50.0 + float(i % 4) * 28.0,
			"teeth": 10 + (i % 5) * 2,
			"speed": (1.0 if i % 2 == 0 else -1.0) * (0.12 + float(i % 3) * 0.08),
			"angle": float(i) * 0.7,
			"depth": 0.28 + float(i % 3) * 0.08,
			"color": Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.11) if i % 3 == 0 else Color(192.0/255.0, 132.0/255.0, 252.0/255.0, 0.08),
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
	_world_draw.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_world_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_node.add_child(_world_draw)

	_hud_layer = %HUDLayer
	_overlay_draw = _OverlayDraw.new(self)
	_hud_layer.add_child(_overlay_draw)
	_hud_layer.move_child(_overlay_draw, 0)
	AetherTheme.fill_parent(_overlay_draw)
	_boon_modal = BoonDraftModal.create()
	_boon_modal.boon_picked.connect(_on_boon_picked)
	_hud_layer.add_child(_boon_modal)

func _build_loop_world() -> void:
	_bullets.clear(); _enemy_orbs.clear()
	_fx.clear(); _ghosts.clear(); _orbs.clear()
	_combo.reset(); _pulse.clear()
	_time_left = 120.0
	_over = false
	_victory_slow_mo = false
	_slow_mo_timer = 0.0
	_hitstop_timer = 0.0
	_gate_warn_cd = 0.0

	_player = {
		"x": 0.0, "y": 70.0, "prev_x": 0.0, "prev_y": 70.0,
		"w": 26.0, "h": 42.0, "vx": 0.0, "vy": 0.0,
		"facing": 1.0, "aim_x": 1.0, "aim_y": 0.0,
		"on_ground": false, "on_wall": 0, "coyote_timer": 0.0,
		"jump_buffer": 0.0, "drop_through_timer": 0.0,
		"hp": 100.0, "max_hp": 100.0, "shells": 3, "max_shells": 3,
		"reload_timer": 0.0, "invuln": 0.0, "hit_flash": 0.0,
		"dash_timer": 0.0, "dash_cd": 0.0, "phase_timer": 0.0,
		"slash_timer": 0.0, "slash_cd": 0.0, "attack_anim": 0.0,
		"scale_x": 1.0, "scale_y": 1.0,
	}
	_cam.snap_to(0.0, 10.0)

	_rooms = [
		{"x": -360.0, "y": -260.0, "w": 720.0, "h": 436.0, "tint": Color(14.0/255.0, 11.0/255.0, 30.0/255.0, 0.30), "name": "GRAND NAVE", "decor": "nave"},
		{"x": 360.0, "y": -228.0, "w": 1108.0, "h": 404.0, "tint": Color(38.0/255.0, 12.0/255.0, 10.0/255.0, 0.36), "name": "THE FOUNDRY (EAST)", "decor": "foundry"},
		{"x": -968.0, "y": -632.0, "w": 608.0, "h": 808.0, "tint": Color(10.0/255.0, 22.0/255.0, 36.0/255.0, 0.34), "name": "THE BELFRY (WEST)", "decor": "belfry"},
		{"x": -580.0, "y": 176.0, "w": 1180.0, "h": 364.0, "tint": Color(10.0/255.0, 8.0/255.0, 22.0/255.0, 0.54), "name": "SUNKEN CRYPT (BELOW)", "decor": "crypt"},
		{"x": -360.0, "y": -632.0, "w": 720.0, "h": 372.0, "tint": Color(24.0/255.0, 12.0/255.0, 48.0/255.0, 0.24), "name": "ASTRAL OBSERVATORY (APEX)", "decor": "observatory"},
	]

	_platforms = [
		# Perimeter (4)
		{"x": -1020.0, "y": -680.0, "w": 2540.0, "h": 48.0, "type": "stone"},
		{"x": -1020.0, "y": -680.0, "w": 52.0, "h": 1260.0, "type": "stone"},
		{"x": 1468.0, "y": -680.0, "w": 52.0, "h": 1260.0, "type": "stone"},
		{"x": -1020.0, "y": 540.0, "w": 2540.0, "h": 56.0, "type": "stone"},
		# Grand Nave (10)
		{"x": -360.0, "y": 140.0, "w": 280.0, "h": 36.0, "type": "stone"},
		{"x": 80.0, "y": 140.0, "w": 280.0, "h": 36.0, "type": "stone"},
		{"x": -80.0, "y": 140.0, "w": 160.0, "h": 16.0, "type": "oneway"},
		{"x": -360.0, "y": -260.0, "w": 40.0, "h": 250.0, "type": "stone"},
		{"x": 320.0, "y": -260.0, "w": 40.0, "h": 250.0, "type": "stone"},
		{"x": -240.0, "y": 30.0, "w": 140.0, "h": 16.0, "type": "oneway"},
		{"x": 100.0, "y": 30.0, "w": 140.0, "h": 16.0, "type": "oneway"},
		{"x": -110.0, "y": -75.0, "w": 220.0, "h": 18.0, "type": "oneway"},
		{"x": -270.0, "y": -175.0, "w": 150.0, "h": 18.0, "type": "oneway"},
		{"x": 120.0, "y": -175.0, "w": 150.0, "h": 18.0, "type": "oneway"},
		# Foundry (8)
		{"x": 360.0, "y": 140.0, "w": 240.0, "h": 36.0, "type": "bridge"},
		{"x": 360.0, "y": -260.0, "w": 1108.0, "h": 32.0, "type": "stone"},
		{"x": 680.0, "y": 110.0, "w": 140.0, "h": 20.0, "type": "bridge"},
		{"x": 910.0, "y": 75.0, "w": 140.0, "h": 20.0, "type": "bridge"},
		{"x": 1140.0, "y": 40.0, "w": 328.0, "h": 36.0, "type": "stone"},
		{"x": 1180.0, "y": -85.0, "w": 220.0, "h": 16.0, "type": "oneway"},
		{"x": 600.0, "y": 176.0, "w": 40.0, "h": 364.0, "type": "stone"},
		{"x": 1140.0, "y": 76.0, "w": 40.0, "h": 464.0, "type": "stone"},
		# Belfry (10)
		{"x": -620.0, "y": 140.0, "w": 260.0, "h": 36.0, "type": "bridge"},
		{"x": -968.0, "y": 140.0, "w": 348.0, "h": 36.0, "type": "stone"},
		{"x": -620.0, "y": 176.0, "w": 40.0, "h": 364.0, "type": "stone"},
		{"x": -620.0, "y": -449.0, "w": 36.0, "h": 449.0, "type": "stone"},
		{"x": -968.0, "y": 15.0, "w": 130.0, "h": 16.0, "type": "oneway"},
		{"x": -750.0, "y": -105.0, "w": 130.0, "h": 16.0, "type": "oneway"},
		{"x": -968.0, "y": -225.0, "w": 130.0, "h": 16.0, "type": "oneway"},
		{"x": -750.0, "y": -345.0, "w": 130.0, "h": 16.0, "type": "oneway"},
		{"x": -968.0, "y": -465.0, "w": 260.0, "h": 28.0, "type": "stone"},
		{"x": -708.0, "y": -465.0, "w": 124.0, "h": 16.0, "type": "oneway"},
		# Sunken Crypt (5)
		{"x": -260.0, "y": 270.0, "w": 160.0, "h": 16.0, "type": "oneway"},
		{"x": 100.0, "y": 270.0, "w": 160.0, "h": 16.0, "type": "oneway"},
		{"x": -90.0, "y": 395.0, "w": 180.0, "h": 18.0, "type": "oneway"},
		{"x": -460.0, "y": 395.0, "w": 150.0, "h": 18.0, "type": "oneway"},
		{"x": 310.0, "y": 395.0, "w": 150.0, "h": 18.0, "type": "oneway"},
		# Observatory Apex (6)
		{"x": -584.0, "y": -260.0, "w": 224.0, "h": 32.0, "type": "stone"},
		{"x": -320.0, "y": -365.0, "w": 160.0, "h": 16.0, "type": "oneway"},
		{"x": 160.0, "y": -365.0, "w": 160.0, "h": 16.0, "type": "oneway"},
		{"x": -160.0, "y": -455.0, "w": 320.0, "h": 26.0, "type": "stone"},
		{"x": -160.0, "y": -632.0, "w": 22.0, "h": 177.0, "type": "phaseGate"},
		{"x": 138.0, "y": -632.0, "w": 22.0, "h": 177.0, "type": "phaseGate"},
	]

	_solid_walls.clear()
	for pl in _platforms:
		if str(pl["type"]) != "oneway":
			_solid_walls.append(Rect2(float(pl["x"]), float(pl["y"]), float(pl["w"]), float(pl["h"])))

	_signposts = [
		{"x": 265.0, "y": 112.0, "text": "FOUNDRY (HYPER-DASH) ➔", "color": Color("#38bdf8")},
		{"x": -265.0, "y": 112.0, "text": "⬅ BELFRY (WALL-CLING)", "color": Color("#34d399")},
		{"x": 0.0, "y": 112.0, "text": "⬇ SUNKEN CRYPT (PHASE)", "color": Color("#c084fc")},
		{"x": 0.0, "y": -215.0, "text": "⬆ OBSERVATORY (APEX SEAL)", "color": Color("#fbbf24")},
	]

	_seals.clear()
	var s_map: Dictionary = _progression["seals"]
	if not bool(s_map["dash"]):
		_seals.append({"id": "dash", "name": "SEAL OF ZEPHYR (HYPER-DASH)", "x": 1310.0, "y": -15.0, "color": Color("#38bdf8")})
	if not bool(s_map["wall"]):
		_seals.append({"id": "wall", "name": "SEAL OF IRONCLAW (WALL-CLING)", "x": -820.0, "y": -520.0, "color": Color("#34d399")})
	if not bool(s_map["phase"]):
		_seals.append({"id": "phase", "name": "SEAL OF ECLIPSE (PHASE-SHIFT)", "x": 0.0, "y": 485.0, "color": Color("#c084fc")})
	if not bool(s_map["kronos"]):
		_seals.append({"id": "kronos", "name": "APEX CHRONO-SEAL", "x": 0.0, "y": -510.0, "color": Color("#fbbf24")})

	_urns = [
		{"x": -290.0, "y": 128.0, "hp": 1, "hit_flash": 0.0}, {"x": -60.0, "y": -87.0, "hp": 1, "hit_flash": 0.0},
		{"x": 520.0, "y": 128.0, "hp": 1, "hit_flash": 0.0}, {"x": 1410.0, "y": 28.0, "hp": 1, "hit_flash": 0.0},
		{"x": -910.0, "y": 128.0, "hp": 1, "hit_flash": 0.0}, {"x": -915.0, "y": -477.0, "hp": 1, "hit_flash": 0.0},
		{"x": -420.0, "y": 528.0, "hp": 1, "hit_flash": 0.0}, {"x": 240.0, "y": -377.0, "hp": 1, "hit_flash": 0.0},
	]

	_enemies = [
		_make_enemy("sentinel", 200.0, 115.0, 70.0, 96.0, 330.0, 50.0),
		_make_enemy("sentinel", 740.0, 85.0, 55.0, 690.0, 810.0, 50.0),
		_make_enemy("automaton", 1260.0, 12.0, 85.0, 1155.0, 1430.0, 90.0),
		_make_enemy("sentinel", -790.0, 115.0, 75.0, -940.0, -640.0, 65.0),
		_make_enemy("automaton", -800.0, -492.0, 65.0, -940.0, -615.0, 90.0),
		_make_enemy("automaton", -240.0, 512.0, 95.0, -540.0, 540.0, 80.0),
		_make_enemy("automaton", 240.0, 512.0, -95.0, -540.0, 540.0, 80.0),
		_make_enemy("automaton", 0.0, -482.0, 75.0, -130.0, 130.0, 120.0),
	]
	_update_hud()

func _make_enemy(etype: String, x: float, y: float, vx: float, min_x: float, max_x: float, hp: float) -> Dictionary:
	var heavy := etype == "automaton"
	var spd_m := EndgameDirector.get_enemy_spd_mult()
	var sc_hp := roundf(hp * EndgameDirector.get_enemy_hp_mult(heavy))
	return {
		"type": etype, "x": x, "y": y, "vx": vx * spd_m, "kb_x": 0.0,
		"patrol_speed": absf(vx) * spd_m, "chase_speed": (136.0 if heavy else 190.0) * spd_m,
		"facing": 1.0 if vx >= 0.0 else -1.0, "min_x": min_x, "max_x": max_x,
		"hp": sc_hp, "max_hp": sc_hp, "hit_flash": 0.0,
		"detect_range": 340.0 if heavy else 300.0, "attack_range": 195.0 if heavy else 84.0,
		"ai_state": "PATROL", "state_timer": 0.0, "alerted": false,
		"lose_sight_timer": 0.0, "dealt_hit": false, "cached_sees": false,
	}

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_progression = {"loop_count": 1, "seals": {"dash": false, "wall": false, "phase": false, "kronos": false}}
	_boons.reset(); _relics.reset()
	_kills = 0; _sparks = 0; _drafting = false
	if _boon_modal != null: _boon_modal.visible = false
	_total_elapsed = 0.0
	_build_loop_world()
	_started = true
	if not auto_start and not gauntlet_mode and _boon_modal != null:
		_open_boon_draft("CITADEL BLESSING", "Pick your starting Boon — pair tags for a Duo Evolution!")

func _open_boon_draft(header: String, sub: String) -> void:
	_drafting = true
	_boon_modal.open_draft(_boons.roll_choices(3), header, sub)

func _on_boon_picked(bid: String) -> void:
	var res := _boons.pick(bid)
	_drafting = false
	if res.is_empty(): return
	var b: Dictionary = res["boon"]
	if bid == "vampiric_edge":
		_player["max_hp"] = maxf(65.0, roundf(float(_player["max_hp"]) * 0.85))
		_player["hp"] = minf(float(_player["hp"]), float(_player["max_hp"]))
	var evo: Dictionary = res["evolved"]
	if not evo.is_empty():
		_cam.add_shake(13.0); _pulse.trigger(Color(str(evo["col"])), 0.36, 0.32)
		AudioFX.play("level_up", 1.15, 1.5); CombatJuice.trigger_haptic("victory", true)
		_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 190.0, Color(str(evo["col"])), 0.45, 5.0)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 48.0, "%s DUO: %s!" % [str(evo["icon"]), str(evo["name"])], Color("#fde047"), 1.40)
	else:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 38.0, "✦ %s" % str(b["name"]).to_upper(), Color(str(b["col"])), 1.2)

func get_touch_dash_label() -> String:
	if bool(_progression["seals"].get("phase", false)):
		return "PHASE"
	if bool(_progression["seals"].get("dash", false)):
		return "DASH+"
	return "DASH"

func _on_citadel_cleared(sx: float, sy: float) -> void:
	_cam.add_shake(16.0)
	_fx.spawn_ring(sx, sy, 165.0, Color("#fbbf24"), 0.65, 6.0)
	_fx.spawn_ring(sx, sy, 115.0, Color("#c084fc"), 0.52, 4.0)
	if gauntlet_mode:
		_portal_active = true
		_portal_entered_flag = false
		_portal_pos = Vector2(sx, sy)
		_fx.spawn_text(sx, sy - 54.0, "ALL 4 SEALS UNITED — RIFT OPEN!", Color("#fde047"), 1.25)
		return
	_victory_slow_mo = true; _over = true
	_slow_mo_timer = 2.4; _slow_mo_scale = 0.2
	_fx.spawn_text(sx, sy - 50.0, "ALL 4 SEALS UNITED — AETHER-CLOCK STABILIZED!", Color("#fde047"), 1.25)
	var ms := maxi(3000, int(roundf(_total_elapsed * 1000.0)))
	victory_triggered.emit(ms, "All 4 Seals claimed in %d loop(s) (%.1fs left on clock)" % [int(_progression["loop_count"]), _time_left])

func is_gameplay_active() -> bool:
	return _started and not _over and not _drafting and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if not is_gameplay_active():
		return
	match action_name:
		"jump":
			if pressed:
				_player["jump_buffer"] = 0.14
			elif float(_player["dash_timer"]) <= 0.0 and float(_player["vy"]) < -180.0:
				_player["vy"] = float(_player["vy"]) * 0.55
		"dash":
			if pressed:
				_trigger_dash()
		"slash":
			if pressed:
				_trigger_rapier()
		"rewind":
			if pressed:
				_trigger_collapse("TIME")
		"shoot":
			if pressed:
				_apply_touch_auto_aim()
				_fire_flintlock()

func _apply_touch_auto_aim() -> void:
	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x
		_player["aim_y"] = SettingsStore.touch_aim.y
		return
	if not SettingsStore.aim_assist:
		return
	var vs := get_viewport().get_visible_rect().size
	var eb := _cam.get_visible_bounds(vs, 24.0)
	var cands: Array[Dictionary] = []
	for e in _enemies:
		if eb.has_point(Vector2(float(e["x"]), float(e["y"]))):
			cands.append(e)
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), cands, 460.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x
		_player["aim_y"] = dv.y
		_player["facing"] = 1.0 if dv.x >= 0.0 else -1.0

func _begin_next_loop() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_build_loop_world()
	_started = true

func set_shell_paused(p: bool) -> void:
	_shell_paused = p

func _trigger_dash() -> void:
	if not _started or _over or _shell_paused:
		return
	if float(_player["dash_cd"]) > 0.0:
		_dash_buf = 0.14
		return
	_dash_buf = 0.0
	var seals: Dictionary = _progression["seals"]
	var upg := bool(seals["dash"])
	var spd := UPGRADED_DASH_SPEED if upg else BASE_DASH_SPEED
	var dur := UPGRADED_DASH_DURATION if upg else BASE_DASH_DURATION
	var cd := UPGRADED_DASH_CD if upg else BASE_DASH_CD
	var mv := SettingsStore.get_move_vector("aether-clock")
	var dir := CombatUtils.snap_8_dir(mv.x, mv.y) if mv.length() >= 0.18 else Vector2(float(_player["facing"]), 0.0)
	_player["vx"] = dir.x * spd
	_player["vy"] = dir.y * spd
	_player["dash_timer"] = dur
	_player["dash_cd"] = cd
	_player["invuln"] = maxf(float(_player["invuln"]), 0.26)
	_player["jump_buffer"] = 0.0
	if dir.y < 0.0:
		_player["on_ground"] = false
		_player["coyote_timer"] = 0.0
	if dir.y > 0.3:
		_player["drop_through_timer"] = maxf(float(_player["drop_through_timer"]), 0.22)
	var gv := "ghost_cyan"
	if bool(seals["phase"]):
		_player["phase_timer"] = 0.32
		gv = "ghost_violet"
		_pulse.trigger(Color("#c084fc"), 0.18, 0.18)
	_cam.add_shake(5.0 if upg else 4.0)
	_ghosts.spawn("seraphina", float(_player["x"]), float(_player["y"]) - 2.0, 50.0, 5, float(_player["facing"]) < 0.0, gv, 0.22)
	_fx.spawn_directional_sparks(float(_player["x"]), float(_player["y"]), atan2(-dir.y, -dir.x), 0.65, Color("#c084fc") if bool(seals["phase"]) else Color("#38bdf8"), 18 if upg else 14, 260.0)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#c084fc") if bool(seals["phase"]) else Color("#38bdf8"), 10, 145.0)
	var p1 := Vector2(float(_player["x"]), float(_player["y"]))
	_boons.trigger_dash_nova(p1, _enemies, _enemy_orbs, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, 0.0, true, true)
	)
	_relics.on_dash(p1, p1 + dir * 155.0, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, 0.0, true, true)
	)
	CombatJuice.trigger_haptic("dash")

func _fire_flintlock() -> void:
	if not _started or _over or _shell_paused:
		return
	if int(_player["shells"]) <= 0:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 28.0, "RELOADING...", Color("#fde047"), 0.95)
		return
	_player["shells"] = int(_player["shells"]) - 1
	_player["reload_timer"] = 1.02
	_player["attack_anim"] = 0.18
	var ax := float(_player["aim_x"]); var ay := float(_player["aim_y"])
	var px := float(_player["x"]); var py := float(_player["y"])
	var mx := px + ax * 22.0; var my := py + ay * 22.0
	var blocked := false
	for pl in _platforms:
		if str(pl["type"]) == "oneway":
			continue
		if str(pl["type"]) == "phaseGate" and float(_player["phase_timer"]) > 0.0:
			continue
		if AetherPhysics.segment_intersects_rect(px, py, mx, my, Rect2(float(pl["x"]), float(pl["y"]), float(pl["w"]), float(pl["h"]))):
			blocked = true
			break
	if not blocked:
		_bullets.append({"x": mx, "y": my, "sx": mx, "sy": my, "vx": ax * 990.0, "vy": ay * 990.0, "life": 0.78})
	else:
		_fx.spawn_directional_sparks(px + ax * 12.0, py + ay * 12.0, atan2(ay, ax), 0.7, Color("#fbbf24"), 6, 120.0)
	# Recoil propulsion (strong aerial recoil-jump, gentle grounded kick so running forward feels smooth!)
	var recoil := 495.0
	var h_scale := 0.26 if bool(_player["on_ground"]) else 0.85
	_player["vx"] = float(_player["vx"]) - ax * recoil * h_scale
	_player["vy"] = maxf(-680.0, minf(float(_player["vy"]), 0.0) - ay * recoil * 1.12)
	_player["scale_x"] = 0.84; _player["scale_y"] = 1.18
	_cam.add_shake(7.0)
	_fx.spawn_directional_sparks(px + ax * 20.0, py + ay * 20.0, atan2(ay, ax), 0.7, Color("#fbbf24"), 12, 260.0)
	if not bool(_player["on_ground"]) or ay > 0.35:
		_recoil_ghost_timer = 0.14
		_ghosts.spawn("seraphina", px, py - 2.0, 50.0, 5, float(_player["facing"]) < 0.0, "ghost_gold", 0.20)

func _trigger_rapier() -> void:
	if not _started or _over or _shell_paused:
		return
	if float(_player["slash_cd"]) > 0.0:
		_rapier_buf = 0.14
		return
	_rapier_buf = 0.0
	var f := float(_player["facing"])
	_player["slash_timer"] = 0.16
	_player["slash_cd"] = RAPIER_CD
	_player["vx"] = float(_player["vx"]) + f * 220.0
	var cx := float(_player["x"]) + f * 44.0
	var cy := float(_player["y"])
	var parried := false
	for orb in _enemy_orbs:
		if bool(orb.get("friendly", false)):
			continue
		if Vector2(float(orb["x"]) - (float(_player["x"]) + f * 42.0), float(orb["y"]) - cy).length() <= 68.0:
			orb["friendly"] = true
			var nvx := -float(orb["vx"]) * 2.1
			var nvy := -float(orb["vy"]) * 2.1
			if Vector2(nvx, nvy).length() < 540.0:
				nvx = f * 640.0; nvy = -45.0
			orb["vx"] = nvx; orb["vy"] = nvy; orb["dmg"] = 80.0; orb["r"] = 9.0; orb["life"] = 1.6
			_fx.spawn_ring(float(orb["x"]), float(orb["y"]), 82.0, Color("#fbbf24"), 0.32, 4.0)
			_fx.spawn_burst(float(orb["x"]), float(orb["y"]), Color("#fef08a"), 18, 250.0)
			_fx.spawn_text(float(orb["x"]), float(orb["y"]) - 24.0, "PARRY CRIT!", Color("#fde047"), 1.15)
			parried = true
	if parried:
		_hitstop_timer = 0.042; _cam.add_shake(12.0)
		_pulse.trigger(Color("#fbbf24"), 0.28, 0.22)
		CombatJuice.trigger_haptic("crit")
		_player["shells"] = mini(int(_player["max_shells"]), int(_player["shells"]) + 1)
		if bool(_progression["seals"]["dash"]):
			_player["dash_cd"] = 0.0

	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - cx, float(e["y"]) - cy).length() < 60.0:
			var dmg := roundf(35.0 * _combo.get_damage_mult())
			_damage_enemy(e, dmg, f * 310.0)
			_player["shells"] = mini(int(_player["max_shells"]), int(_player["shells"]) + 1)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 30.0, "+1 SHELL", Color("#fde047"), 0.95)
			if bool(_progression["seals"]["dash"]):
				_player["dash_cd"] = 0.0

	for u in _urns.duplicate():
		if Vector2(float(u["x"]) - cx, float(u["y"]) - cy).length() < 58.0:
			_shatter_urn(u)

func _shatter_urn(u: Dictionary) -> void:
	var ux := float(u["x"]); var uy := float(u["y"])
	_urns.erase(u)
	_cam.add_shake(4.0)
	_fx.spawn_burst(ux, uy, Color("#60a5fa"), 10, 150.0)
	_fx.spawn_burst(ux, uy, Color("#fbbf24"), 8, 125.0)
	_orbs.spawn(ux - 6.0, uy - 6.0, "hp", 14)
	_orbs.spawn(ux + 6.0, uy - 6.0, "shell", 1)
	CombatJuice.trigger_haptic("light")

func _damage_enemy(e: Dictionary, dmg: float, kb_x: float, is_crit: bool = false, is_sub: bool = false) -> void:
	if not _enemies.has(e):
		return
	var hp_r := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	var t_r := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
	var ev := _boons.eval_damage(dmg * _relics.get_stun_bonus_mult(e), hp_r, t_r, is_crit, false)
	var final_d := float(ev["dmg"]); var crit := bool(ev["crit"])
	e["hp"] = float(e["hp"]) - final_d
	e["hit_flash"] = 0.14
	e["kb_x"] = float(e["kb_x"]) + kb_x * (0.65 if str(e["type"]) == "automaton" else 1.0)
	e["alerted"] = true
	e["lose_sight_timer"] = 3.0
	if crit:
		var ch := _boons.get_heal_on_kill_or_crit(hp_r)
		if ch > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + ch)
	if str(e["ai_state"]) == "PATROL":
		e["ai_state"] = "CHASE"
	_fx.spawn_text(float(e["x"]), float(e["y"]) - 34.0, ("CRIT %d!" if crit else "%d") % int(roundf(final_d)), Color("#fde047") if crit else Color.WHITE, 1.2 if crit else 1.0)
	if not is_sub:
		_boons.trigger_chain_arc(Vector2(float(e["x"]), float(e["y"])), e, _enemies, final_d, _fx, func(ce: Dictionary, cd: float) -> void:
			_damage_enemy(ce, cd, 0.0, false, true)
		)
		_relics.on_hit(Vector2(float(e["x"]), float(e["y"])), e, final_d, crit, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, 0.0, false, true)
		)
	CombatJuice.trigger_haptic("crit" if crit else "hit")
	if float(e["hp"]) <= 0.0 and _enemies.has(e):
		var ex := float(e["x"]); var ey := float(e["y"])
		var heavy := str(e["type"]) == "automaton"
		var max_hp_e := float(e["max_hp"])
		_enemies.erase(e)
		_kills += 1; _sparks += 12 if heavy else 7
		_combo.register_kill()
		var kh := _boons.get_heal_on_kill_or_crit(hp_r)
		if kh > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + kh)
		_boons.trigger_corpse_blast(Vector2(ex, ey), max_hp_e, _enemies, _fx, func(be: Dictionary, bd: float) -> void:
			_damage_enemy(be, bd, 0.0, true, true)
		)
		_relics.on_kill(Vector2(ex, ey), max_hp_e, _combo.count, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, 0.0, true, true)
		)
		_cam.add_shake(8.0 if heavy else 5.0)
		_fx.spawn_burst(ex, ey, Color("#f59e0b") if heavy else Color("#fb7185"), 22, 230.0)
		if bool(_progression["seals"]["dash"]):
			_player["dash_cd"] = 0.0
		_orbs.spawn(ex - 6.0, ey, "hp", 14)
		if heavy:
			_orbs.spawn(ex + 6.0, ey - 8.0, "hp", 14)
		_orbs.spawn(ex + 6.0, ey, "shell", 1)

func _damage_player(dmg: float, kb_vx: float = 0.0, kb_vy: float = 0.0) -> void:
	if _over or _victory_slow_mo:
		return
	var taken := roundf(dmg * _boons.get_damage_taken_mult())
	_player["hp"] = maxf(0.0, float(_player["hp"]) - taken)
	_player["invuln"] = 0.62
	_player["hit_flash"] = 0.14
	if kb_vx != 0.0 or kb_vy != 0.0:
		_player["vx"] = kb_vx; _player["vy"] = kb_vy
	_cam.add_shake(11.0)
	_pulse.trigger(Color("#ef4444"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 28.0, "-%d" % int(roundf(taken)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if float(_player["hp"]) <= 0.0:
		if _relics.try_chrono_rewind(_player, _fx, _pulse, _cam):
			return
		_trigger_collapse("HP")

func get_run_stats() -> Dictionary:
	return {
		"kills": _kills, "elapsed_sec": _total_elapsed, "best_combo": _combo.best_combo,
		"overdrives": _combo.overdrive_count, "loop_level": 0,
		"sparks": maxi(75, _sparks + 60 + _combo.best_combo * 3),
		"build": _relics.append_to_build_summary(_boons.get_build_summary()),
	}

func _trigger_collapse(reason: String) -> void:
	if _over or _victory_slow_mo:
		return
	_over = true
	_player["vx"] = 0.0; _player["vy"] = 0.0
	_bullets.clear(); _enemy_orbs.clear()
	_progression["loop_count"] = int(_progression["loop_count"]) + 1
	var kept := 0
	for k in _progression["seals"].keys():
		if bool(_progression["seals"][k]):
			kept += 1
	var title := "THE CITADEL COLLAPSED!" if reason == "TIME" else "MORTALLY WOUNDED"
	SaveStore.add_sparks(25)
	_make_modal(title, Color("#fb7185"), "Time rewinds... (+25 ✦ Sparks banked!) You retain %d/4 Elemental Seals for Loop #%d." % [kept, int(_progression["loop_count"])], "BEGIN LOOP #%d (120.0s)" % int(_progression["loop_count"]), false)

func _input(event: InputEvent) -> void:
	if _drafting and event is InputEventKey and event.pressed and not event.echo:
		if _boon_modal != null and _boon_modal.handle_key((event as InputEventKey).keycode):
			return
	if not _started or _over or _drafting or _shell_paused:
		return
	if event is InputEventMouseButton and event.pressed:
		if SettingsStore.is_emulated_mouse(event as InputEventMouseButton):
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_fire_flintlock()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_trigger_rapier()
	elif event is InputEventKey:
		var ke := event as InputEventKey
		var ks := SettingsStore.keycode_to_key_string(ke.keycode)
		var is_jump: bool = ks == SettingsStore.get_keybind("aether-clock", "jump") or ke.keycode == KEY_SPACE or ke.keycode == KEY_UP
		if ke.pressed and not ke.echo:
			if is_jump:
				_player["jump_buffer"] = 0.14
			elif ks == SettingsStore.get_keybind("aether-clock", "drop") or event.keycode == KEY_DOWN:
				_player["drop_through_timer"] = 0.22
			elif ks == SettingsStore.get_keybind("aether-clock", "dash"):
				_trigger_dash()
			elif ks == SettingsStore.get_keybind("aether-clock", "rapier"):
				_trigger_rapier()
			elif ks == SettingsStore.get_keybind("aether-clock", "rewind"):
				_trigger_collapse("TIME")
		elif not event.pressed and is_jump and float(_player["dash_timer"]) <= 0.0 and float(_player["vy"]) < -180.0:
			_player["vy"] = float(_player["vy"]) * 0.55

var _last_wall_msec: int = 0
var _minimap_frame_tick: int = 0
var _hud_seal_mask: int = -1

func _process(_delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	if _last_wall_msec == 0:
		_last_wall_msec = now_ms
	var wall_dt := clampf(float(now_ms - _last_wall_msec) / 1000.0, 0.0, 0.5)
	_last_wall_msec = now_ms
	_now_sec += wall_dt
	if _shell_paused or _drafting:
		return
	if _started and not _over and not _victory_slow_mo:
		_total_elapsed += wall_dt
		_time_left = maxf(0.0, _time_left - wall_dt)
		if _time_left <= 0.0:
			_trigger_collapse("TIME")
	_bg_canvas.queue_redraw()
	_world_draw.queue_redraw()
	_overlay_draw.queue_redraw()
	_minimap_frame_tick += 1
	if _minimap_draw != null and _minimap_frame_tick % SettingsStore.get_minimap_interval() == 0:
		_minimap_draw.queue_redraw()

func _physics_process(raw_dt: float) -> void:
	if _shell_paused or _drafting or not _started or (_over and not _victory_slow_mo):
		return
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - raw_dt)
		return
	var ts := 1.0
	if _slow_mo_timer > 0.0:
		_slow_mo_timer = maxf(0.0, _slow_mo_timer - raw_dt)
		ts = _slow_mo_scale
	_step(raw_dt * ts)

func _step(dt: float) -> void:
	_sim_tick += 1
	var vs := get_viewport().get_visible_rect().size
	var tight := _cam.get_visible_bounds(vs, 24.0)
	_gate_warn_cd = maxf(0.0, _gate_warn_cd - dt)
	_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["dash_cd"] = maxf(0.0, float(_player["dash_cd"]) - dt * _relics.get_cd_rate_mult())
	_player["phase_timer"] = maxf(0.0, float(_player["phase_timer"]) - dt)
	_player["slash_timer"] = maxf(0.0, float(_player["slash_timer"]) - dt)
	_player["slash_cd"] = maxf(0.0, float(_player["slash_cd"]) - dt * _relics.get_cd_rate_mult())
	_dash_buf = maxf(0.0, _dash_buf - dt)
	_rapier_buf = maxf(0.0, _rapier_buf - dt)
	if _dash_buf > 0.0 and float(_player["dash_cd"]) <= 0.0:
		_trigger_dash()
	if _rapier_buf > 0.0 and float(_player["slash_cd"]) <= 0.0:
		_trigger_rapier()
	_player["attack_anim"] = maxf(0.0, float(_player["attack_anim"]) - dt)
	_player["coyote_timer"] = maxf(0.0, float(_player["coyote_timer"]) - dt)
	_player["jump_buffer"] = maxf(0.0, float(_player["jump_buffer"]) - dt)
	_player["drop_through_timer"] = maxf(0.0, float(_player["drop_through_timer"]) - dt)
	_player["scale_x"] = lerpf(float(_player["scale_x"]), 1.0, minf(1.0, dt * 14.0))
	_player["scale_y"] = lerpf(float(_player["scale_y"]), 1.0, minf(1.0, dt * 14.0))

	# Auto-reload shells
	if int(_player["shells"]) < int(_player["max_shells"]):
		_player["reload_timer"] = float(_player["reload_timer"]) - dt
		if float(_player["reload_timer"]) <= 0.0:
			_player["shells"] = int(_player["shells"]) + 1
			_player["reload_timer"] = 0.95

	# Aim
	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x
		_player["aim_y"] = SettingsStore.touch_aim.y
	elif not SettingsStore.should_show_touch_controls():
		var mw := _cam.screen_to_world(get_viewport().get_mouse_position(), vs)
		var av := Vector2(mw.x - float(_player["x"]), mw.y - float(_player["y"]))
		if av.length() > 2.0:
			var an := av.normalized()
			_player["aim_x"] = an.x; _player["aim_y"] = an.y

	var mv := SettingsStore.get_move_vector("aether-clock")
	if mv.y > 0.55:
		_player["drop_through_timer"] = maxf(float(_player["drop_through_timer"]), 0.22)
	var was_dashing := float(_player["dash_timer"]) > 0.0
	if was_dashing:
		_player["dash_timer"] = float(_player["dash_timer"]) - dt
		_ghost_cd -= dt
		if _ghost_cd <= 0.0:
			_ghost_cd = 0.036
			var gv := "ghost_violet" if bool(_progression["seals"]["phase"]) else "ghost_cyan"
			_ghosts.spawn("seraphina", float(_player["x"]), float(_player["y"]) - 2.0, 50.0, 5, float(_player["facing"]) < 0.0, gv, 0.22)
		if float(_player["dash_timer"]) <= 0.0 and float(_player["vy"]) < -280.0:
			_player["vy"] = float(_player["vy"]) * 0.62
	else:
		if absf(mv.x) > 0.16:
			_player["facing"] = 1.0 if mv.x > 0.0 else -1.0
		var max_run := 315.0 * _combo.get_speed_mult() * _boons.get_speed_mult()
		var accel := 18.0 if bool(_player["on_ground"]) else 10.0
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * max_run, minf(1.0, dt * accel))
		var grav := 1380.0
		var clinging := bool(_progression["seals"]["wall"]) and not bool(_player["on_ground"]) and int(_player["on_wall"]) != 0 and float(_player["vy"]) > 0.0 and signf(mv.x) == float(_player["on_wall"]) and absf(mv.x) > 0.25
		if clinging:
			grav = 240.0
			if randf() < 0.32:
				_fx.spawn_burst(float(_player["x"]) + float(_player["on_wall"]) * 12.0, float(_player["y"]), Color("#34d399"), 1, 35.0)
		_player["vy"] = minf(820.0, float(_player["vy"]) + grav * dt)

	# Jump / Wall-Jump
	if float(_player["jump_buffer"]) > 0.0:
		if bool(_progression["seals"]["wall"]) and int(_player["on_wall"]) != 0 and not bool(_player["on_ground"]):
			_player["dash_timer"] = 0.0
			_player["vy"] = -525.0
			_player["vx"] = -float(_player["on_wall"]) * 385.0
			_player["facing"] = -float(_player["on_wall"])
			_player["jump_buffer"] = 0.0
			_player["scale_x"] = 0.84; _player["scale_y"] = 1.18
			_fx.spawn_burst(float(_player["x"]) + float(_player["on_wall"]) * 12.0, float(_player["y"]), Color("#34d399"), 10, 155.0)
		elif float(_player["coyote_timer"]) > 0.0 and float(_player["dash_timer"]) <= 0.0:
			_player["vy"] = -555.0
			_player["coyote_timer"] = 0.0; _player["jump_buffer"] = 0.0
			_player["scale_x"] = 0.84; _player["scale_y"] = 1.18
			_fx.spawn_burst(float(_player["x"]), float(_player["y"]) + 21.0, Color("#cbd5e1"), 7, 115.0)

	if _recoil_ghost_timer > 0.0:
		_recoil_ghost_timer -= dt; _recoil_ghost_cd -= dt
		if _recoil_ghost_cd <= 0.0:
			_recoil_ghost_cd = 0.045
			_ghosts.spawn("seraphina", float(_player["x"]), float(_player["y"]) - 2.0, 50.0, 5, float(_player["facing"]) < 0.0, "ghost_gold", 0.18)

	var col_res := AetherPhysics.move_platformer_body(_player, _platforms, dt)
	if bool(col_res["landed"]):
		_player["scale_x"] = 1.22; _player["scale_y"] = 0.78
		_fx.spawn_burst(float(_player["x"]), float(_player["y"]) + 21.0, Color("#94a3b8"), 5, 75.0)
	if bool(col_res["hit_locked_phase_gate"]) and not bool(_progression["seals"]["phase"]) and _gate_warn_cd <= 0.0:
		_gate_warn_cd = 0.85
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 36.0, "LOCKED: NEED CRYPT PHASE-SEAL", Color("#c084fc"), 1.0)

	# Molten Smelter Pit Hazard
	if float(_player["x"]) > 640.0 and float(_player["x"]) < 1140.0 and float(_player["y"]) > 495.0:
		_player["x"] = 460.0; _player["y"] = 95.0
		_player["prev_x"] = 460.0; _player["prev_y"] = 95.0
		_player["vx"] = 0.0; _player["vy"] = 0.0
		_player["dash_timer"] = 0.0; _player["phase_timer"] = 0.0; _player["jump_buffer"] = 0.0
		_damage_player(18.0)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 36.0, "SCORCHED BY SMELTER PIT!", Color("#f97316"), 1.05)

	# Seals Pickup — ALL 4 Seals required to stabilize the Aether-Clock!
	for s in _seals.duplicate():
		if Vector2(float(s["x"]) - float(_player["x"]), float(s["y"]) - float(_player["y"])).length() <= 42.0:
			var sid: String = str(s["id"])
			_progression["seals"][sid] = true
			_seals.erase(s)
			_player["hp"] = float(_player["max_hp"])
			_hitstop_timer = 0.045; _cam.add_shake(12.0)
			_pulse.trigger(s["color"], 0.32, 0.28)
			_fx.spawn_ring(float(s["x"]), float(s["y"]), 110.0, s["color"], 0.45, 5.0)
			_fx.spawn_burst(float(s["x"]), float(s["y"]), s["color"], 30, 270.0)
			var collected_count := 0
			for sk in ["dash", "wall", "phase", "kronos"]:
				if bool(_progression["seals"].get(sk, false)):
					collected_count += 1
			var toast := "UNLOCKED: %s!" % str(s["name"])
			match sid:
				"dash":
					_player["dash_cd"] = 0.0
					toast = "DASH+ UNLOCKED: SUPER SPEED & KILL-RESET! (%d/4)" % collected_count
				"wall":
					toast = "WALL-CLING UNLOCKED: WALL-SLIDE & JUMP! (%d/4)" % collected_count
				"phase":
					toast = "PHASE DASH UNLOCKED: PASS VIOLET GATES! (%d/4)" % collected_count
				"kronos":
					toast = "APEX SEAL CLAIMED! (%d/4)" % collected_count if collected_count == 4 else "APEX SEAL CLAIMED! (%d/4 — CLAIM ALL 4 SEALS!)" % collected_count
			_fx.spawn_text(float(s["x"]), float(s["y"]) - 34.0, toast, s["color"], 1.15)
			CombatJuice.trigger_haptic("crit")
			if collected_count >= 4:
				_on_citadel_cleared(float(s["x"]), float(s["y"]))
			elif not auto_start and not gauntlet_mode and _boon_modal != null:
				_open_boon_draft("SEAL %d/4 CLAIMED" % collected_count, "Draft a Synergy Boon for the Citadel climb!")

	if _portal_active and not _portal_entered_flag:
		if Vector2(float(_player["x"]) - _portal_pos.x, float(_player["y"]) - _portal_pos.y).length() <= 46.0:
			_portal_entered_flag = true
			_over = true
			_pulse.trigger(Color("#38bdf8"), 0.45, 0.35)
			portal_entered.emit(maxi(3000, int(roundf(_total_elapsed * 1000.0))))
			return

	# Bullets, Orbs, Enemies, Juice
	_update_bullets(dt, tight)
	_update_enemy_orbs(dt)
	_update_enemies(dt)
	_relics.update(dt, Vector2(float(_player["x"]), float(_player["y"])), _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, 0.0, false, true)
	)
	_ghosts.update(dt)
	_combo.update(dt)
	_pulse.update(dt)
	_fx.update(dt)
	_orbs.update(dt, float(_player["x"]), float(_player["y"]), 145.0, 26.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(v))
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 22.0, "+%d HP" % v, Color("#fb7185"), 0.9)
		elif k == "shell":
			_player["shells"] = mini(int(_player["max_shells"]), int(_player["shells"]) + v)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 22.0, "+1 SHELL", Color("#fde047"), 0.9)
	)

	if not _victory_slow_mo:
		var vbias := 55.0 if float(_player["vy"]) > 260.0 else -25.0
		_cam.follow(float(_player["x"]), float(_player["y"]) + vbias, float(_player["aim_x"]), 0.0, 56.0, dt, 8.0)
	else:
		_cam.follow(float(_player["x"]), float(_player["y"]) - 20.0, 0.0, 0.0, 0.0, dt, 5.0)
	_update_hud()

func _update_bullets(dt: float, tight: Rect2) -> void:
	var i := _bullets.size() - 1
	while i >= 0:
		if _over or _bullets.is_empty(): return
		if i >= _bullets.size(): i = _bullets.size() - 1; continue
		var b := _bullets[i]
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0:
			_bullets.remove_at(i); i -= 1; continue
		var px := float(b["x"]); var py := float(b["y"])
		var nx := px + float(b["vx"]) * dt; var ny := py + float(b["vy"]) * dt
		b["x"] = nx; b["y"] = ny
		if Vector2(nx - float(b["sx"]), ny - float(b["sy"])).length() > MAX_BULLET_RANGE or not tight.has_point(Vector2(nx, ny)):
			_bullets.remove_at(i); i -= 1; continue
		var hit := false
		for pl in _platforms:
			if str(pl["type"]) == "oneway": continue
			if str(pl["type"]) == "phaseGate" and float(_player["phase_timer"]) > 0.0: continue
			if AetherPhysics.segment_intersects_rect(px, py, nx, ny, Rect2(float(pl["x"]), float(pl["y"]), float(pl["w"]), float(pl["h"]))):
				_fx.spawn_burst(nx, ny, Color("#c084fc") if str(pl["type"]) == "phaseGate" else Color("#fbbf24"), 7, 130.0)
				hit = true; break
		if not hit:
			for u in _urns.duplicate():
				if not _urns.has(u): continue
				if AetherPhysics.segment_intersects_rect(px, py, nx, ny, Rect2(float(u["x"]) - 13.0, float(u["y"]) - 16.0, 26.0, 30.0)):
					_shatter_urn(u); hit = true; break
		if not hit:
			for e in _enemies.duplicate():
				if not _enemies.has(e): continue
				if AetherPhysics.segment_intersects_rect(px, py, nx, ny, Rect2(float(e["x"]) - 24.0, float(e["y"]) - 28.0, 48.0, 56.0)):
					if CombatUtils.is_enemy_engageable(float(_player["x"]), float(_player["y"]), float(e["x"]), float(e["y"]), float(e["detect_range"]), bool(e["alerted"]), tight):
						_damage_enemy(e, roundf(45.0 * _combo.get_damage_mult()), signf(float(b["vx"]) if float(b["vx"]) != 0.0 else 1.0) * 260.0)
					else:
						_fx.spawn_burst(nx, ny, Color("#94a3b8"), 8, 120.0)
						_fx.spawn_text(nx, ny - 18.0, "OUT OF RANGE", Color("#94a3b8"), 0.9)
					hit = true; break
		if _over or _bullets.is_empty(): return
		if hit and i < _bullets.size() and _bullets[i] == b:
			_bullets.remove_at(i)
		i -= 1

func _update_enemy_orbs(dt: float) -> void:
	var i := _enemy_orbs.size() - 1
	while i >= 0:
		if _over or _enemy_orbs.is_empty(): return
		if i >= _enemy_orbs.size(): i = _enemy_orbs.size() - 1; continue
		var o := _enemy_orbs[i]
		o["life"] = float(o["life"]) - dt
		if float(o["life"]) <= 0.0:
			_enemy_orbs.remove_at(i); i -= 1; continue
		var fr := bool(o.get("friendly", false))
		var px := float(o["x"]); var py := float(o["y"])
		o["vy"] = float(o["vy"]) + (60.0 if fr else 180.0) * dt
		var nx := px + float(o["vx"]) * dt; var ny := py + float(o["vy"]) * dt
		o["x"] = nx; o["y"] = ny
		var hit_w := false
		for w in _solid_walls:
			if AetherPhysics.segment_intersects_rect(px, py, nx, ny, w):
				_fx.spawn_burst(nx, ny, Color("#fbbf24") if fr else Color("#f97316"), 7, 135.0)
				hit_w = true; break
		if hit_w:
			_enemy_orbs.remove_at(i); i -= 1; continue
		if fr:
			for e in _enemies.duplicate():
				if not _enemies.has(e): continue
				if Vector2(nx - float(e["x"]), ny - float(e["y"])).length() < 34.0:
					_damage_enemy(e, 80.0, signf(float(o["vx"])) * 340.0, true)
					_fx.spawn_ring(nx, ny, 76.0, Color("#fbbf24"), 0.30, 4.0)
					_fx.spawn_burst(nx, ny, Color("#fef08a"), 18, 230.0)
					if i < _enemy_orbs.size() and _enemy_orbs[i] == o: _enemy_orbs.remove_at(i)
					break
		else:
			if Vector2(nx - float(_player["x"]), ny - float(_player["y"])).length() < 22.0 and float(_player["invuln"]) <= 0.0 and float(_player["dash_timer"]) <= 0.0:
				_damage_player(float(o["dmg"]))
				if i < _enemy_orbs.size() and _enemy_orbs[i] == o: _enemy_orbs.remove_at(i)
				if _over: return
		i -= 1

func _update_enemies(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var idx := -1
	for e in _enemies.duplicate():
		idx += 1
		if _over or not _enemies.has(e): continue
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var dist_sq := dx * dx + dy * dy
		var dr := float(e["detect_range"])
		var sleep_r := dr * 1.55
		if not bool(e["alerted"]) and dist_sq > sleep_r * sleep_r and float(e["hit_flash"]) <= 0.0 and absf(float(e["kb_x"])) <= 1.0:
			continue
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		var kbx := float(e["kb_x"])
		if absf(kbx) > 1.0:
			e["x"] = clampf(float(e["x"]) + kbx * dt, float(e["min_x"]), float(e["max_x"]))
			e["kb_x"] = kbx * exp(-12.0 * dt)
		else:
			e["kb_x"] = 0.0
		if not bool(e["alerted"]) and dist_sq > sleep_r * sleep_r:
			continue
		var dist := sqrt(dist_sq)
		var dir_to_p := 1.0 if dx >= 0.0 else -1.0
		var in_cone := (dir_to_p == float(e["facing"])) or dist < 120.0 or bool(e["alerted"])
		if dist <= dr and in_cone and ((_sim_tick + idx) % 4 == 0):
			e["cached_sees"] = AetherPhysics.has_line_of_sight(float(e["x"]), float(e["y"]) - 8.0, px, py - 4.0, _solid_walls)
		if bool(e["cached_sees"]) and dist <= dr and in_cone:
			if not bool(e["alerted"]):
				e["alerted"] = true
				_fx.spawn_text(float(e["x"]), float(e["y"]) - 42.0, "SPOTTED!", Color("#fde047"), 1.05)
			e["lose_sight_timer"] = 2.6
		elif bool(e["alerted"]):
			e["lose_sight_timer"] = float(e["lose_sight_timer"]) - dt
			if float(e["lose_sight_timer"]) <= 0.0 or dist > dr * 1.45:
				e["alerted"] = false; e["ai_state"] = "PATROL"

		var heavy := str(e["type"]) == "automaton"
		var st: String = str(e["ai_state"])
		match st:
			"PATROL":
				var nx := float(e["x"]) + float(e["vx"]) * dt
				if nx <= float(e["min_x"]):
					nx = float(e["min_x"]); e["vx"] = float(e["patrol_speed"])
				elif nx >= float(e["max_x"]):
					nx = float(e["max_x"]); e["vx"] = -float(e["patrol_speed"])
				e["x"] = nx; e["facing"] = 1.0 if float(e["vx"]) >= 0.0 else -1.0
				if bool(e["alerted"]): e["ai_state"] = "CHASE"
			"CHASE":
				e["facing"] = dir_to_p
				if bool(e["cached_sees"]) and dist <= float(e["attack_range"]) and absf(dy) < (128.0 if heavy else 66.0):
					e["ai_state"] = "WINDUP"; e["state_timer"] = 0.46 if heavy else 0.34; e["dealt_hit"] = false
				elif absf(dx) > 18.0:
					e["x"] = clampf(float(e["x"]) + dir_to_p * float(e["chase_speed"]) * dt, float(e["min_x"]), float(e["max_x"]))
			"WINDUP":
				e["facing"] = dir_to_p
				e["state_timer"] = float(e["state_timer"]) - dt
				if float(e["state_timer"]) <= 0.0:
					e["ai_state"] = "ATTACK"; e["state_timer"] = 0.22
					if heavy:
						var enraged := float(e["hp"]) < float(e["max_hp"]) * 0.5
						_cam.add_shake(8.0 if enraged else 6.0)
						_fx.spawn_ring(float(e["x"]), float(e["y"]), 82.0 if enraged else 72.0, Color("#f97316"), 0.32, 4.0)
						_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#fb923c"), 18 if enraged else 14, 200.0)
						var ox := float(e["x"]) + float(e["facing"]) * 18.0; var oy := float(e["y"]) - 4.0
						var nv := Vector2(px - ox, py - oy).normalized()
						if enraged:
							_enemy_orbs.append({"x": ox, "y": oy - 4.0, "vx": nv.x * 385.0, "vy": nv.y * 385.0 - 115.0, "r": 7.5, "dmg": 26.0, "life": 2.0, "friendly": false})
							_enemy_orbs.append({"x": ox, "y": oy + 4.0, "vx": nv.x * 395.0, "vy": nv.y * 395.0 + 18.0, "r": 7.5, "dmg": 26.0, "life": 1.9, "friendly": false})
						else:
							_enemy_orbs.append({"x": ox, "y": oy, "vx": nv.x * 385.0, "vy": nv.y * 385.0 - 35.0, "r": 7.5, "dmg": 26.0, "life": 1.9, "friendly": false})
					else:
						e["x"] = clampf(float(e["x"]) + float(e["facing"]) * 30.0, float(e["min_x"]), float(e["max_x"]))
						_fx.spawn_directional_sparks(float(e["x"]), float(e["y"]), 0.0 if float(e["facing"]) > 0.0 else PI, 1.1, Color("#fb7185"), 12, 210.0)
			"ATTACK":
				e["state_timer"] = float(e["state_timer"]) - dt
				if not bool(e["dealt_hit"]) and float(_player["invuln"]) <= 0.0 and float(_player["dash_timer"]) <= 0.0:
					var scx := float(e["x"]) + float(e["facing"]) * (22.0 if heavy else 38.0)
					if Vector2(px - scx, py - float(e["y"])).length() < (68.0 if heavy else 60.0):
						e["dealt_hit"] = true
						_damage_player(36.0 if heavy else 30.0, float(e["facing"]) * 355.0, -255.0)
				if float(e["state_timer"]) <= 0.0:
					e["ai_state"] = "COOLDOWN"
					e["state_timer"] = (0.72 if float(e["hp"]) < float(e["max_hp"]) * 0.5 else 0.80) if heavy else 0.44
			"COOLDOWN":
				e["state_timer"] = float(e["state_timer"]) - dt
				if float(e["state_timer"]) <= 0.0:
					e["ai_state"] = "CHASE" if bool(e["alerted"]) else "PATROL"

		if absf(dx) < 26.0 and absf(dy) < 32.0 and float(_player["invuln"]) <= 0.0 and float(_player["dash_timer"]) <= 0.0:
			_damage_player(24.0 if heavy else 22.0, (1.0 if dx >= 0.0 else -1.0) * 310.0, -245.0)

var _modal_is_intro: bool = true

func _build_hud() -> void:
	_hp_bar = %HpBar
	_shell_bar = %ShellBar
	_loop_lbl = %LoopLabel
	_timer_lbl = %TimerLabel
	_wing_lbl = %WingLabel
	_seal_badges = {
		"dash": {"panel": %SealDash, "label": %SealDashLbl, "color": Color("#38bdf8")},
		"wall": {"panel": %SealWall, "label": %SealWallLbl, "color": Color("#34d399")},
		"phase": {"panel": %SealPhase, "label": %SealPhaseLbl, "color": Color("#c084fc")},
		"kronos": {"panel": %SealKronos, "label": %SealKronosLbl, "color": Color("#fbbf24")},
	}
	var mvb: VBoxContainer = %MinimapVBox
	_minimap_draw = _MinimapDraw.new(self)
	_minimap_draw.custom_minimum_size = Vector2(160, 98)
	mvb.add_child(_minimap_draw)

	_modal_root = %IntroModal
	var leg := get_node_or_null("HUDLayer/LegendLabel") as Label
	if leg != null:
		leg.visible = not SettingsStore.should_show_touch_controls()
	(%ModalMenuButton as Button).pressed.connect(func() -> void: exit_requested.emit())
	(%ModalCtaButton as Button).pressed.connect(func() -> void:
		if _modal_is_intro:
			restart_run()
		else:
			_begin_next_loop()
	)

func _update_hud() -> void:
	if _hp_bar == null:
		return
	_hp_bar.value = clampf(float(_player["hp"]), 0.0, 100.0)
	_shell_bar.value = (float(_player["shells"]) / float(_player["max_shells"])) * 100.0
	var scount := 0
	for sk in ["dash", "wall", "phase", "kronos"]:
		if bool(_progression["seals"].get(sk, false)):
			scount += 1
	_loop_lbl.text = "LOOP #%d • SEALS %d/4 (COLLECT ALL 4)" % [int(_progression["loop_count"]), scount]
	_timer_lbl.text = "%.1fs" % _time_left
	_timer_lbl.add_theme_color_override("font_color", Color("#fb7185") if _time_left <= 20.0 else Color("#fef3c7"))
	var px := float(_player["x"]); var py := float(_player["y"])
	var wing := "GRAND NAVE — CENTRAL SANCTUM"
	if py > 176.0 and px >= -580.0 and px <= 600.0: wing = "SUNKEN CRYPT — DEPTHS"
	elif px > 360.0: wing = "THE FOUNDRY — EAST WING"
	elif px < -584.0 or (px < -360.0 and py >= -260.0): wing = "THE BELFRY — WEST TOWER"
	elif py < -260.0: wing = "ASTRAL OBSERVATORY — APEX SANCTUM"
	if wing != _last_wing:
		_last_wing = wing; _wing_lbl.text = wing
	var mask := (1 if bool(_progression["seals"]["dash"]) else 0) | (2 if bool(_progression["seals"]["wall"]) else 0) | (4 if bool(_progression["seals"]["phase"]) else 0) | (8 if bool(_progression["seals"]["kronos"]) else 0)
	if mask != _hud_seal_mask:
		_hud_seal_mask = mask
		for k in _seal_badges.keys():
			var info: Dictionary = _seal_badges[k]
			var unlocked := bool(_progression["seals"][k])
			var bp: PanelContainer = info["panel"]
			var bl: Label = info["label"]
			var col: Color = info["color"]
			if unlocked:
				bp.add_theme_stylebox_override("panel", AetherTheme.box(col, Color("#fef08a"), 1, 999, 8, 2))
				bl.add_theme_color_override("font_color", Color("#080710"))
			else:
				bp.add_theme_stylebox_override("panel", AetherTheme.box(Color(30.0/255.0, 41.0/255.0, 59.0/255.0, 0.72), Color(1, 1, 1, 0.12), 1, 999, 8, 2))
				bl.add_theme_color_override("font_color", Color("#94a3b8"))

func _show_intro_modal() -> void:
	_make_modal("AETHER-CLOCK CITADEL", Color("#fbbf24"), "Explore 5 gothic cathedral wings and claim the Apex Chrono-Seal before the 120s clock collapses. Seals persist across loops!", "IGNITE THE AETHER-CLOCK", true)

func _make_modal(title_text: String, accent: Color, sub_text: String, cta_text: String, is_intro: bool) -> void:
	_modal_is_intro = is_intro
	_modal_root.visible = true
	(%ModalCard as PanelContainer).add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent, 1, 22, 28, 24, 0.85, 32))
	var title_lbl: Label = %ModalTitle
	title_lbl.text = title_text
	title_lbl.add_theme_color_override("font_color", accent)
	(%ModalSub as Label).text = sub_text
	(%ModalCtaButton as Button).text = cta_text

# ---------------- DRAW HELPERS ----------------

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		WorldArtRenderer.draw_citadel_backdrop(self, size, game._cam.x, game._cam.y, game._gears, game._now_sec)

class _WorldDraw extends Node2D:
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 96.0, alpha)
		var now: float = game._now_sec

		# 1. Room Interiors, Pilasters, Arches, Banners & Torches
		for rm in game._rooms:
			var rr := Rect2(float(rm["x"]), float(rm["y"]), float(rm["w"]), float(rm["h"]))
			if not rr.intersects(bounds):
				continue
			draw_rect(rr, rm["tint"])
			if str(rm["decor"]) == "crypt":
				SpriteAtlas.draw_tiled_rect(self, "citadel", 0, 1, rr, 32.0, Color(1, 1, 1, 0.28))
			SpriteAtlas.draw_tiled_rect(self, "citadel", 0, 1, Rect2(rr.position.x, rr.position.y, rr.size.x, 28.0), 32.0, Color(1, 1, 1, 0.72))
			draw_rect(Rect2(rr.position.x, rr.position.y + 28.0, rr.size.x, 3.0), Color(8.0/255.0, 6.0/255.0, 16.0/255.0, 0.45))
			var px := rr.position.x + 144.0
			var bay_idx := 0
			while px < rr.position.x + rr.size.x - 32.0:
				SpriteAtlas.draw_tiled_rect(self, "citadel", 0, 1, Rect2(px, rr.position.y + 28.0, 32.0, rr.size.y - 28.0), 32.0, Color(1, 1, 1, 0.72))
				var ax := rr.position.x + 80.0 + float(bay_idx) * 160.0
				var arch_c := Color(186.0/255.0, 178.0/255.0, 224.0/255.0, 0.13)
				draw_line(Vector2(ax - 64.0, rr.position.y + rr.size.y), Vector2(ax - 64.0, rr.position.y + 94.0), arch_c, 2.5)
				draw_arc(Vector2(ax, rr.position.y + 94.0), 64.0, PI, TAU, 20, arch_c, 2.5)
				draw_line(Vector2(ax + 64.0, rr.position.y + 94.0), Vector2(ax + 64.0, rr.position.y + rr.size.y), arch_c, 2.5)
				SpriteAtlas.draw_tile(self, "citadel", 5, 1, Rect2(px, rr.position.y + 78.0, 32.0, 32.0))
				if bay_idx % 2 == 0 and str(rm["decor"]) != "crypt":
					SpriteAtlas.draw_tile(self, "citadel", 6, 1, Rect2(px, rr.position.y + 112.0, 32.0, 38.0))
				if bay_idx % 2 == 0 and str(rm["decor"]) == "crypt":
					SpriteAtlas.draw_tile(self, "citadel", 4, 1, Rect2(ax - 24.0, rr.position.y + 44.0, 48.0, 48.0), Color(1, 1, 1, 0.58))
				# Animated Wall Torch
				var ty := minf(rr.position.y + rr.size.y - 74.0, rr.position.y + 158.0)
				var tcol := 6 if (int(floorf(now * 6.5 + float(bay_idx))) % 2 == 0) else 7
				draw_circle(Vector2(px + 16.0, ty + 8.0), 28.0 + sin(now * 11.0 + float(bay_idx) * 2.1) * 3.0, Color(192.0/255.0, 132.0/255.0, 252.0/255.0, 0.14) if str(rm["decor"]) == "crypt" else Color(251.0/255.0, 146.0/255.0, 60.0/255.0, 0.16))
				SpriteAtlas.draw_tile(self, "citadel", tcol, 0, Rect2(px, ty, 32.0, 32.0))
				px += 160.0; bay_idx += 1
			var t_str := str(rm["name"])
			var tw := SpriteAtlas.font_cinzel_black.get_string_size(t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(SpriteAtlas.font_cinzel_black, Vector2(rr.position.x + rr.size.x * 0.5 - tw * 0.5, rr.position.y + 20.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(253.0/255.0, 230.0/255.0, 138.0/255.0, 0.22))

		# 2. Molten Smelter Pit + Animated Lava & Embers
		var pit := Rect2(640, 176, 500, 364)
		if pit.intersects(bounds):
			draw_rect(pit, Color(34.0/255.0, 10.0/255.0, 8.0/255.0, 0.52))
			draw_rect(Rect2(640, 440, 500, 100), Color(234.0/255.0, 88.0/255.0, 12.0/255.0, 0.26))
			var col_i := 0
			var lx := 640.0
			while lx < 1140.0:
				var lc := 2 if (int(floorf(now * 4.2 + float(col_i) * 0.7)) % 2 == 0) else 3
				SpriteAtlas.draw_tile(self, "citadel", lc, 1, Rect2(lx, 508.0, 32.0, 32.0))
				lx += 32.0; col_i += 1
			for ei in range(7):
				var ph := fposmod(now * (0.45 + float(ei % 3) * 0.12) + float(ei) * 0.37, 1.0)
				var ex := 675.0 + float((ei * 73) % 430) + sin(now * 3.0 + float(ei)) * 12.0
				var ey := 506.0 - ph * 110.0
				draw_rect(Rect2(ex, ey, 3.0, 3.0), Color(253.0/255.0, 224.0/255.0, 71.0/255.0, (1.0 - ph) * 0.75))

		# 3. Signposts
		for sp in game._signposts:
			var st: String = str(sp["text"])
			var sw := SpriteAtlas.font_inter_extrabold.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(SpriteAtlas.font_inter_extrabold, Vector2(float(sp["x"]) - sw * 0.5, float(sp["y"])), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sp["color"])

		# 4. Platforms & Phase Gates
		for pl in game._platforms:
			var pr := Rect2(float(pl["x"]), float(pl["y"]), float(pl["w"]), float(pl["h"]))
			if not pr.intersects(bounds):
				continue
			var pt: String = str(pl["type"])
			if pt == "stone":
				var cap := Vector2i(1, 0) if pr.position.y > -680.0 else Vector2i(-1, -1)
				SpriteAtlas.draw_tiled_wall(self, "citadel", pr, Vector2i(0, 0), cap, 32.0)
				draw_rect(pr, Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.85), false, 1.5)
			elif pt == "bridge":
				SpriteAtlas.draw_tiled_wall(self, "citadel", pr, Vector2i(2, 0), Vector2i(3, 0), 32.0)
				draw_rect(pr, Color(217.0/255.0, 119.0/255.0, 6.0/255.0, 0.72), false, 1.5)
			elif pt == "oneway":
				SpriteAtlas.draw_tiled_rect(self, "citadel", 4, 0, Rect2(pr.position.x, pr.position.y, pr.size.x, maxf(pr.size.y, 22.0)), 32.0)
			elif pt == "phaseGate":
				var phased := float(game._player["phase_timer"]) > 0.0
				var ga := 0.26 if phased else (0.88 + sin(now * 6.0) * 0.12)
				draw_rect(pr, Color(168.0/255.0, 85.0/255.0, 247.0/255.0, 0.22 if phased else 0.68))
				SpriteAtlas.draw_tiled_rect(self, "citadel", 5, 0, pr, 22.0, Color(1, 1, 1, ga))
				draw_rect(pr, Color(232.0/255.0, 121.0/255.0, 249.0/255.0, 0.35 if phased else 1.0), false, 2.0)

		# 5. Seals
		for s in game._seals:
			var sx := float(s["x"]); var sy := float(s["y"]) + sin(now * 3.5) * 6.0
			var sc: Color = s["color"]
			draw_circle(Vector2(sx, sy), 26.0, Color(sc.r, sc.g, sc.b, 0.22))
			draw_set_transform(Vector2(sx, sy), now * 0.8, Vector2.ONE)
			draw_rect(Rect2(-14, -14, 28, 28), sc, false, 3.0)
			draw_set_transform(Vector2(sx, sy), -now * 0.8, Vector2.ONE)
			draw_rect(Rect2(-8, -8, 16, 16), sc)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var sn := str(s["name"])
			var sw := SpriteAtlas.font_inter_extrabold.get_string_size(sn, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(SpriteAtlas.font_inter_extrabold, Vector2(sx - sw * 0.5, sy - 26.0), sn, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sc)

		# 6. Urns, Orbs, Enemies, Ghosts, Player
		for u in game._urns:
			CombatJuice.draw_pixel_urn(self, float(u["x"]), float(u["y"]), float(u["hit_flash"]) > 0.0, now)
		game._orbs.render(self, now, bounds)
		for e in game._enemies:
			if bounds.has_point(Vector2(float(e["x"]), float(e["y"]))):
				SpriteRenderer.draw_citadel_enemy(self, e, now)
		game._ghosts.render(self)
		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		SpriteRenderer.draw_seraphina(self, ppos.x, ppos.y, float(p["w"]), float(p["h"]), float(p["facing"]), float(p["aim_x"]), float(p["aim_y"]), now, {
			"vx": float(p["vx"]), "vy": float(p["vy"]), "on_ground": bool(p["on_ground"]),
			"invuln": float(p["invuln"]), "phase_timer": float(p["phase_timer"]),
			"slash_timer": float(p["slash_timer"]), "dash_timer": float(p["dash_timer"]),
			"attacking": float(p["attack_anim"]) > 0.0, "hit_flash": float(p["hit_flash"]) > 0.0,
			"scale_x": float(p["scale_x"]), "scale_y": float(p["scale_y"]),
		})

		# 7. Bullets & Enemy Orbs
		for b in game._bullets:
			draw_circle(Vector2(float(b["x"]), float(b["y"])), 10.0, Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.32))
			draw_circle(Vector2(float(b["x"]), float(b["y"])), 5.0, Color("#fef08a"))
		for o in game._enemy_orbs:
			var r := float(o.get("r", 8.0))
			if bool(o.get("friendly", false)):
				draw_circle(Vector2(float(o["x"]), float(o["y"])), r * 2.1, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.36))
				draw_circle(Vector2(float(o["x"]), float(o["y"])), r, Color("#fbbf24"))
				draw_circle(Vector2(float(o["x"]), float(o["y"])), r * 0.52, Color.WHITE)
			else:
				draw_circle(Vector2(float(o["x"]), float(o["y"])), r * 1.9, Color(234.0/255.0, 88.0/255.0, 12.0/255.0, 0.32))
				draw_circle(Vector2(float(o["x"]), float(o["y"])), r, Color("#fb923c"))
				draw_circle(Vector2(float(o["x"]), float(o["y"])), r * 0.48, Color("#fef08a"))

		if game._portal_active:
			CombatJuice.draw_rift_portal(self, game._portal_pos, now, "✦ PORTAL: CHRONO-SIEGE ✦", Color("#34d399"))
		game._relics.render(self, ppos, now)
		game._fx.render(self, bounds)

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec, 68.0)

class _MinimapDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var sx := (160.0 - 12.0) / 2540.0
		var sy := (98.0 - 12.0) / 1276.0
		for rm in game._rooms:
			draw_rect(Rect2(6.0 + (float(rm["x"]) + 1020.0) * sx, 6.0 + (float(rm["y"]) + 680.0) * sy, float(rm["w"]) * sx, float(rm["h"]) * sy), Color(1, 1, 1, 0.06))
		for pl in game._platforms:
			var col := Color("#c084fc") if str(pl["type"]) == "phaseGate" else (Color("#d97706") if str(pl["type"]) == "oneway" else Color("#64748b"))
			draw_rect(Rect2(6.0 + (float(pl["x"]) + 1020.0) * sx, 6.0 + (float(pl["y"]) + 680.0) * sy, maxf(2.0, float(pl["w"]) * sx), maxf(2.0, float(pl["h"]) * sy)), col)
		for s in game._seals:
			draw_circle(Vector2(6.0 + (float(s["x"]) + 1020.0) * sx, 6.0 + (float(s["y"]) + 680.0) * sy), 3.4, s["color"])
		draw_circle(Vector2(6.0 + (float(game._player["x"]) + 1020.0) * sx, 6.0 + (float(game._player["y"]) + 680.0) * sy), 3.5, Color.WHITE)
