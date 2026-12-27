extends Node2D
## Chrono-Siege: The Last Bastion — 1:1 Godot 4.8 recreation of ChronoSiegeGame.ts.
## Tactical Single-Bolt Tether Crossbow RPG across an inverted-T highland fortress valley.

signal victory_triggered(elapsed_ms: int, subtitle: String)
signal run_failed(stats: Dictionary)
signal portal_entered(elapsed_ms: int)
signal exit_requested

var gauntlet_mode: bool = false
var auto_start: bool = false
var _portal_active: bool = false
var _portal_pos: Vector2 = Vector2.ZERO
var _portal_entered_flag: bool = false
var _last_golem_pos: Vector2 = Vector2.ZERO

const MAX_BOLT_FLIGHT_DIST: float = 440.0
const MELEE_WINDUP_SEC: float = 0.38
const RAIDER_STRIKE_SEC: float = 0.18
const BULWARK_STRIKE_SEC: float = 0.22

const PLATEAU_RECTS: Array[Rect2] = [
	Rect2(-1160.0, -280.0, 2320.0, 750.0),
	Rect2(-440.0, -1060.0, 880.0, 780.0),
]
const CLIFF_SHADOW_RECTS: Array[Rect2] = [
	Rect2(-1168.0, -280.0, 10.0, 754.0),
	Rect2(1158.0, -280.0, 10.0, 754.0),
	Rect2(-448.0, -1060.0, 10.0, 780.0),
	Rect2(438.0, -1060.0, 10.0, 780.0),
]
const ROAD_SHADOW_RECTS: Array[Rect2] = [
	Rect2(-876.0, 34.0, 1752.0, 92.0),
	Rect2(-46.0, -776.0, 92.0, 1122.0),
	Rect2(-59.0, 21.0, 118.0, 118.0),
]
const ROAD_RIM_RECTS: Array[Rect2] = [
	Rect2(-872.0, 37.0, 1744.0, 86.0),
	Rect2(-43.0, -772.0, 86.0, 1114.0),
	Rect2(-54.0, 26.0, 108.0, 108.0),
]
const ROAD_COBBLE_RECTS: Array[Rect2] = [
	Rect2(-870.0, 39.0, 1740.0, 82.0),
	Rect2(-41.0, -770.0, 82.0, 1110.0),
	Rect2(-52.0, 28.0, 104.0, 104.0),
]

var _cam := AetherCamera.new(740.0)
var _fx := ParticleSystem.new()
var _ghosts := CombatJuice.GhostTrail.new()
var _orbs := CombatJuice.MagneticOrbPool.new()
var _combo := CombatJuice.ComboTracker.new()
var _pulse := CombatJuice.ScreenPulse.new()

var _walls: Array[Rect2] = []
var _towers: Array[Dictionary] = []
var _outposts: Array[Dictionary] = []
var _braziers: Array[Dictionary] = []
var _banners: Array[Dictionary] = []
var _barrels: Array[Dictionary] = []
var _crates: Array[Dictionary] = []
var _trees: Array[Dictionary] = []
var _tree_trunks: Array[Dictionary] = []
var _props: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _boulders: Array[Dictionary] = []
var _traps: Array[Dictionary] = []
var _pending_explosions: Array[Dictionary] = []
var _arcs: Array[Dictionary] = []
var _boons := BoonEngine.new()
var _relics := RelicEngine.new()
var _events := RunEvents.new()
var _drafting: bool = false
var _kills: int = 0
var _sparks: int = 0
var _boon_modal: BoonDraftModal

var _player := {}
var _bolt := {}
var _upgrades := {"lightning": false, "explosive": false}
var _yank_crit_ready: bool = false
var _elapsed: float = 0.0
var _started: bool = false
var _over: bool = false
var _shell_paused: bool = false
var _victory_slow_mo: bool = false
var _slow_mo_timer: float = 0.0
var _slow_mo_scale: float = 1.0
var _hitstop_timer: float = 0.0
var _roll_buf: float = 0.0
var _now_sec: float = 0.0
var _sim_tick: int = 0
var _ghost_cd: float = 0.0

var _bg_canvas: _BgDraw
var _world_node: Node2D
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _radar_draw: _RadarDraw
var _modal_root: Control

# HUD Refs
var _hp_bar: ProgressBar
var _dash_bar: ProgressBar
var _bolt_pill_lbl: Label
var _bolt_pill_panel: PanelContainer
var _op_tags: Array[Dictionary] = []
var _upg_light_lbl: Label
var _upg_det_lbl: Label
var _trap_lbl: Label

func _ready() -> void:
	_setup_layers()
	_build_hud()
	_seed_world()
	if auto_start:
		restart_run()
	else:
		_show_intro_modal()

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

func _is_inside_plateau(x: float, y: float, margin: float) -> bool:
	var in_main := x >= -1116.0 + margin and x <= 1116.0 - margin and y >= -236.0 + margin and y <= 426.0 - margin
	var in_north := x >= -396.0 + margin and x <= 396.0 - margin and y >= -1016.0 + margin and y <= -200.0
	return in_main or in_north

func _seed_world(keep_build: bool = false) -> void:
	_fx.clear(); _ghosts.clear(); _orbs.clear(); _pulse.clear()
	if not keep_build:
		_combo.reset(); _boons.reset(); _relics.reset(); _events.reset_full()
		_kills = 0; _sparks = 0; _elapsed = 0.0
	_boulders.clear(); _traps.clear(); _pending_explosions.clear(); _arcs.clear()
	_upgrades = {"lightning": false, "explosive": false}
	_yank_crit_ready = false
	_over = false; _drafting = false; _victory_slow_mo = false
	if _boon_modal != null: _boon_modal.visible = false
	_slow_mo_timer = 0.0; _hitstop_timer = 0.0

	var prev_hp := float(_player.get("hp", 100.0))
	var prev_max := float(_player.get("max_hp", 100.0))
	_player = {
		"x": 0.0, "y": 260.0, "prev_x": 0.0, "prev_y": 260.0,
		"vx": 0.0, "vy": 0.0, "r": 16.0,
		"hp": minf(prev_max, prev_hp + prev_max * 0.40) if keep_build else 100.0, "max_hp": prev_max if keep_build else 100.0, "traps": 2,
		"aim_x": 0.0, "aim_y": -1.0,
		"dash_cd": 0.0, "dash_time": 0.0, "dash_dx": 0.0, "dash_dy": -1.0,
		"invuln": 0.6 if keep_build else 0.0, "hit_flash": 0.0, "attack_anim": 0.0, "kb_timer": 0.0,
	}
	_bolt = {
		"state": "LOADED", "x": 0.0, "y": 240.0, "prev_x": 0.0, "prev_y": 240.0,
		"sx": 0.0, "sy": 240.0, "vx": 0.0, "vy": 0.0, "angle": -PI * 0.5, "pinned_time": 0.0,
	}
	_cam.snap_to(0.0, 200.0)

	_walls = [
		# Outer Cliff Parapets (8)
		Rect2(-1160, 426, 2320, 44), Rect2(-1160, -280, 44, 750), Rect2(1116, -280, 44, 750),
		Rect2(-1160, -280, 764, 44), Rect2(396, -280, 764, 44),
		Rect2(-440, -1060, 44, 824), Rect2(396, -1060, 44, 824), Rect2(-440, -1060, 880, 44),
		# Crossroads Ruins (4)
		Rect2(-210, -160, 90, 36), Rect2(120, -160, 90, 36), Rect2(-210, 130, 90, 36), Rect2(120, 130, 90, 36),
		# West Watch (3)
		Rect2(-1040, -120, 380, 36), Rect2(-1040, 260, 380, 36), Rect2(-1040, -120, 36, 416),
		# East Mill (3)
		Rect2(660, -120, 380, 36), Rect2(660, 260, 380, 36), Rect2(1004, -120, 36, 416),
		# North Keep (5)
		Rect2(-280, -960, 560, 40), Rect2(-280, -960, 40, 360), Rect2(240, -960, 40, 360),
		Rect2(-280, -600, 180, 36), Rect2(100, -600, 180, 36),
	]

	_towers = [
		{"x": -1160, "y": 426, "s": 44}, {"x": 1116, "y": 426, "s": 44}, {"x": -1160, "y": -280, "s": 44}, {"x": 1116, "y": -280, "s": 44},
		{"x": -440, "y": -280, "s": 44}, {"x": 396, "y": -280, "s": 44}, {"x": -440, "y": -1060, "s": 44}, {"x": 396, "y": -1060, "s": 44},
		{"x": -1040, "y": -120, "s": 36}, {"x": -1040, "y": 260, "s": 36}, {"x": -696, "y": -120, "s": 36}, {"x": -696, "y": 260, "s": 36},
		{"x": 1004, "y": -120, "s": 36}, {"x": 1004, "y": 260, "s": 36}, {"x": 660, "y": -120, "s": 36}, {"x": 660, "y": 260, "s": 36},
		{"x": -280, "y": -960, "s": 40}, {"x": 240, "y": -960, "s": 40}, {"x": -280, "y": -600, "s": 40}, {"x": 240, "y": -600, "s": 40},
		{"x": -136, "y": -600, "s": 36}, {"x": 100, "y": -600, "s": 36},
	]

	_outposts = [
		{"id": 0, "name": "WEST WATCH", "short": "WEST", "x": -870.0, "y": 80.0, "radius": 175.0, "name_y": -140.0, "liberated": false, "reward": "lightning"},
		{"id": 1, "name": "EAST MILL", "short": "EAST", "x": 870.0, "y": 80.0, "radius": 175.0, "name_y": -140.0, "liberated": false, "reward": "explosive"},
		{"id": 2, "name": "NORTH KEEP", "short": "KEEP", "x": 0.0, "y": -770.0, "radius": 210.0, "name_y": -982.0, "liberated": false, "reward": "victory"},
	]

	_braziers = [
		{"x": -695, "y": -68, "op": 0}, {"x": -695, "y": 236, "op": 0}, {"x": -984, "y": -68, "op": 0}, {"x": -984, "y": 236, "op": 0},
		{"x": 695, "y": -68, "op": 1}, {"x": 695, "y": 236, "op": 1}, {"x": 984, "y": -68, "op": 1}, {"x": 984, "y": 236, "op": 1},
		{"x": -116, "y": -544, "op": 2}, {"x": 116, "y": -544, "op": 2}, {"x": -214, "y": -896, "op": 2}, {"x": 214, "y": -896, "op": 2},
	]
	_banners = [
		{"x": -678, "y": -102, "op": 0}, {"x": -678, "y": 278, "op": 0}, {"x": -1022, "y": 80, "op": 0},
		{"x": 678, "y": -102, "op": 1}, {"x": 678, "y": 278, "op": 1}, {"x": 1022, "y": 80, "op": 1},
		{"x": -118, "y": -582, "op": 2}, {"x": 118, "y": -582, "op": 2}, {"x": 0, "y": -940, "op": 2},
	]
	_barrels = [
		{"x": -340.0, "y": 20.0, "r": 16.0}, {"x": 340.0, "y": 20.0, "r": 16.0},
		{"x": -860.0, "y": -30.0, "r": 16.0}, {"x": -860.0, "y": 190.0, "r": 16.0},
		{"x": 860.0, "y": -30.0, "r": 16.0}, {"x": 860.0, "y": 190.0, "r": 16.0},
		{"x": -110.0, "y": -750.0, "r": 16.0}, {"x": 110.0, "y": -750.0, "r": 16.0}, {"x": 0.0, "y": -460.0, "r": 16.0},
	]
	_crates = [
		{"x": -245.0, "y": -75.0, "r": 14.0, "hp": 1, "hit_flash": 0.0}, {"x": 245.0, "y": -75.0, "r": 14.0, "hp": 1, "hit_flash": 0.0},
		{"x": -610.0, "y": -25.0, "r": 14.0, "hp": 1, "hit_flash": 0.0}, {"x": 610.0, "y": 185.0, "r": 14.0, "hp": 1, "hit_flash": 0.0},
		{"x": -220.0, "y": -390.0, "r": 14.0, "hp": 1, "hit_flash": 0.0}, {"x": 220.0, "y": -510.0, "r": 14.0, "hp": 1, "hit_flash": 0.0},
	]

	_enemies = [
		_make_enemy("raider", -310, -40, 16, 60, 0.0, 0.90, 260, -1),
		_make_enemy("bulwark", 310, 60, 18, 90, PI, 1.10, 270, -1),
		_make_enemy("bulwark", -860, 80, 18, 95, 0.0, 1.00, 280, 0),
		_make_enemy("raider", -930, 10, 15, 55, 0.0, 0.85, 250, 0),
		_make_enemy("raider", -930, 150, 15, 55, 0.0, 0.85, 250, 0),
		_make_enemy("bulwark", 860, 80, 18, 95, PI, 1.00, 280, 1),
		_make_enemy("bulwark", 920, 10, 18, 95, PI, 1.10, 280, 1),
		_make_enemy("raider", 840, 165, 15, 55, PI, 0.85, 250, 1),
		_make_enemy("bulwark", -90, -440, 18, 95, PI * 0.5, 1.00, 270, -1),
		_make_enemy("raider", 90, -440, 15, 60, PI * 0.5, 0.85, 255, -1),
		_make_enemy("golem", 0, -820, 28, 280, PI * 0.5, 1.45, 380, 2),
		_make_enemy("bulwark", -140, -760, 18, 100, PI * 0.5, 1.05, 290, 2),
		_make_enemy("bulwark", 140, -760, 18, 100, PI * 0.5, 1.05, 290, 2),
	]

	# Deterministic Forest Trees (up to 36)
	_trees.clear(); _tree_trunks.clear()
	for i in range(140):
		if _trees.size() >= 36:
			break
		var a := float(i) * 2.39996
		var d := 240.0 + float((i * 37) % 860)
		var tx := cos(a) * d
		var ty := sin(a) * d - 120.0
		var r := 24.0 + float(i % 4) * 5.0
		if not _is_inside_plateau(tx, ty, r + 10.0): continue
		if absf(tx) < 115.0 and ty > -820.0 and ty < 390.0: continue
		if absf(ty - 80.0) < 110.0 and absf(tx) < 920.0: continue
		var ok := true
		for op in _outposts:
			if Vector2(tx - float(op["x"]), ty - float(op["y"])).length() < float(op["radius"]) + r + 26.0: ok = false; break
		if ok:
			for w in _walls:
				if w.grow(16.0).has_point(Vector2(tx, ty)): ok = false; break
		if ok:
			for br in _barrels:
				if Vector2(tx - float(br["x"]), ty - float(br["y"])).length() < r + float(br["r"]) + 18.0: ok = false; break
		if ok:
			for cr in _crates:
				if Vector2(tx - float(cr["x"]), ty - float(cr["y"])).length() < r + float(cr["r"]) + 18.0: ok = false; break
		if ok:
			for en in _enemies:
				if Vector2(tx - float(en["x"]), ty - float(en["y"])).length() < r + float(en["r"]) + 22.0: ok = false; break
		if ok:
			for ot in _trees:
				if Vector2(tx - float(ot["x"]), ty - float(ot["y"])).length() < r + float(ot["r"]) + 14.0: ok = false; break
		if ok:
			var tr_r := roundf(r * 0.54)
			_trees.append({"x": tx, "y": ty, "r": r, "trunk_r": tr_r, "variant": 1 if i % 3 == 0 else 0})
			_tree_trunks.append({"x": tx, "y": ty, "r": tr_r})

	# Deterministic Ground Decor Props (up to 34)
	_props.clear()
	for i in range(90):
		if _props.size() >= 34:
			break
		var a := float(i) * 1.91 + 0.4
		var d := 175.0 + float((i * 47) % 880)
		var px := cos(a) * d; var py := sin(a) * d - 100.0
		if not _is_inside_plateau(px, py, 24.0): continue
		if absf(px) < 70.0 and py > -780.0 and py < 360.0: continue
		if absf(py - 80.0) < 70.0 and absf(px) < 890.0: continue
		var ok := true
		for op in _outposts:
			if Vector2(px - float(op["x"]), py - float(op["y"])).length() < float(op["radius"]) + 18.0: ok = false; break
		if ok:
			for w in _walls:
				if w.grow(18.0).has_point(Vector2(px, py)): ok = false; break
		if ok:
			for tree_e in _trees:
				if Vector2(px - float(tree_e["x"]), py - float(tree_e["y"])).length() < float(tree_e["r"]) + 12.0: ok = false; break
		if ok:
			_props.append({"x": px, "y": py, "kind": "rubble" if i % 4 == 0 else "fern"})

	for e in _enemies:
		var is_b: bool = str(e["type"]) == "golem"
		var hp_m := _events.get_enemy_hp_mult(is_b)
		if hp_m != 1.0:
			e["hp"] = roundf(float(e["hp"]) * hp_m)
			e["max_hp"] = float(e["hp"])
	_update_hud()

func _make_enemy(etype: String, x: float, y: float, r: float, hp: float, facing: float, cd: float, dr: float, op_id: int) -> Dictionary:
	return {
		"type": etype, "x": float(x), "y": float(y), "r": float(r),
		"hp": float(hp), "max_hp": float(hp), "facing": facing,
		"hit_cd": 0.0, "attack_cd": cd, "flash": 0.0,
		"detect_range": float(dr), "alerted": false, "outpost_id": op_id,
		"ai_state": "CHASE", "state_timer": 0.0, "strike_angle": facing,
		"strike_hit": false, "volley_heavy": false, "kb_x": 0.0, "kb_y": 0.0,
	}

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true
	if not auto_start and not gauntlet_mode and _boon_modal != null:
		_open_boon_draft("BASTION BLESSING", "Pick your starting Boon — pair tags for a Duo Evolution!")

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
		_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 200.0, Color(str(evo["col"])), 0.45, 5.0)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 52.0, "%s DUO: %s!" % [str(evo["icon"]), str(evo["name"])], Color("#fde047"), 1.40)
	else:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 42.0, "✦ %s" % str(b["name"]).to_upper(), Color(str(b["col"])), 1.2)

func is_gameplay_active() -> bool:
	return _started and not _over and not _drafting and not _shell_paused

func get_touch_bolt_state() -> String:
	return str(_bolt.get("state", "LOADED"))

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if not is_gameplay_active() or not pressed:
		return
	match action_name:
		"roll":
			_trigger_roll()
		"recall":
			_recall_bolt()
		"trap":
			_place_trap()
		"shoot":
			if str(_bolt.get("state", "LOADED")) == "LOADED":
				_apply_touch_auto_aim()
			_fire_or_yank()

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
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), cands, 480.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x
		_player["aim_y"] = dv.y

func set_shell_paused(p: bool) -> void:
	_shell_paused = p

func _fire_or_yank() -> void:
	if not _started or _over or _shell_paused:
		return
	if str(_bolt["state"]) == "LOADED":
		_fire_bolt()
	elif str(_bolt["state"]) == "FLYING" or str(_bolt["state"]) == "PINNED":
		_recall_bolt()

func _fire_bolt() -> void:
	var ax := float(_player["aim_x"]); var ay := float(_player["aim_y"])
	var px := float(_player["x"]); var py := float(_player["y"])
	_player["attack_anim"] = 0.18
	for e in _enemies:
		e["hit_cd"] = 0.0
	var mx := px + ax * 20.0; var my := py + ay * 20.0
	_bolt["sx"] = px; _bolt["sy"] = py
	_bolt["prev_x"] = px; _bolt["prev_y"] = py
	_bolt["x"] = mx; _bolt["y"] = my
	_bolt["vx"] = ax * 1120.0; _bolt["vy"] = ay * 1120.0
	_bolt["angle"] = atan2(ay, ax)
	_bolt["state"] = "FLYING"
	_bolt["pinned_time"] = 0.0
	_cam.add_shake(5.0)
	_fx.spawn_burst(mx, my, Color("#34d399"), 10, 160.0)
	_check_bolt_hits(px, py, mx, my, 45.0, false)
	_update_hud()

func _recall_bolt() -> void:
	var st := str(_bolt["state"])
	if st != "FLYING" and st != "PINNED":
		return
	_player["attack_anim"] = 0.18
	for e in _enemies:
		e["hit_cd"] = 0.0
	if bool(_upgrades["explosive"]) and st == "PINNED":
		_trigger_shockwave(float(_bolt["x"]), float(_bolt["y"]), 118.0, 45.0, Color("#fbbf24"))
	_relics.on_ability(Vector2(float(_bolt["x"]), float(_bolt["y"])), _enemies, _fx)
	_bolt["state"] = "RECALLING"
	_fx.spawn_burst(float(_bolt["x"]), float(_bolt["y"]), Color("#fbbf24"), 12, 180.0)
	_update_hud()

func _trigger_roll() -> void:
	if not _started or _over or _shell_paused:
		return
	if float(_player["dash_cd"]) > 0.0:
		_roll_buf = 0.14
		return
	_roll_buf = 0.0
	var mv := SettingsStore.get_move_vector("chrono-siege")
	var d := mv.normalized() if mv.length() > 0.05 else Vector2(float(_player["aim_x"]), float(_player["aim_y"]))
	_player["dash_dx"] = d.x; _player["dash_dy"] = d.y
	_player["dash_time"] = 0.16; _player["dash_cd"] = 1.1
	_player["invuln"] = maxf(float(_player["invuln"]), 0.28)
	_player["kb_timer"] = 0.0
	_ghosts.spawn("kaelen", float(_player["x"]), float(_player["y"]) - 3.0, 48.0, 5, float(_player["aim_x"]) < -0.02, "ghost_emerald", 0.22)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#6ee7b7"), 12, 170.0)
	var p1 := Vector2(float(_player["x"]), float(_player["y"]))
	_boons.trigger_dash_nova(p1, _enemies, _boulders, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, Color("#c084fc"), 0.0, 0.0)
	)
	_relics.on_dash(p1, p1 + d * 155.0, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, Color("#ec4899"), 0.0, 0.0)
	)
	CombatJuice.trigger_haptic("dash")

func _place_trap() -> void:
	if not _started or _over or _shell_paused:
		return
	if int(_player["traps"]) <= 0:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 28.0, "SLAY FOES TO CRAFT TRAPS", Color("#94a3b8"), 0.95)
		return
	_player["traps"] = int(_player["traps"]) - 1
	_traps.append({"x": float(_player["x"]), "y": float(_player["y"]), "armed": 0.35})
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 26.0, "SPIKE TRAP SET!", Color("#34d399"), 1.0)
	_update_hud()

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
			_fire_or_yank()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_recall_bolt()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ks := SettingsStore.keycode_to_key_string(event.keycode)
		if ks == SettingsStore.get_keybind("chrono-siege", "roll"):
			_trigger_roll()
		elif ks == SettingsStore.get_keybind("chrono-siege", "recall"):
			_recall_bolt()
		elif ks == SettingsStore.get_keybind("chrono-siege", "trap"):
			_place_trap()

var _last_wall_msec: int = 0
var _radar_frame_tick: int = 0
var _hud_bolt_state: String = ""
var _hud_op_mask: int = -1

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
		_elapsed += wall_dt
	_bg_canvas.queue_redraw()
	_world_draw.queue_redraw()
	_overlay_draw.queue_redraw()
	_radar_frame_tick += 1
	if _radar_draw != null and _radar_frame_tick % SettingsStore.get_minimap_interval() == 0:
		_radar_draw.queue_redraw()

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
	_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["dash_cd"] = maxf(0.0, float(_player["dash_cd"]) - dt * _relics.get_cd_rate_mult())
	_roll_buf = maxf(0.0, _roll_buf - dt)
	if _roll_buf > 0.0 and float(_player["dash_cd"]) <= 0.0:
		_trigger_roll()
	_player["attack_anim"] = maxf(0.0, float(_player["attack_anim"]) - dt)
	_player["kb_timer"] = maxf(0.0, float(_player["kb_timer"]) - dt)

	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x
		_player["aim_y"] = SettingsStore.touch_aim.y
	elif not SettingsStore.should_show_touch_controls():
		var mw := _cam.screen_to_world(get_viewport().get_mouse_position(), vs)
		var av := Vector2(mw.x - float(_player["x"]), mw.y - float(_player["y"]))
		if av.length() > 2.0:
			var an := av.normalized()
			_player["aim_x"] = an.x; _player["aim_y"] = an.y

	if float(_player["dash_time"]) > 0.0:
		_player["dash_time"] = float(_player["dash_time"]) - dt
		_player["vx"] = float(_player["dash_dx"]) * 760.0
		_player["vy"] = float(_player["dash_dy"]) * 760.0
		_ghost_cd -= dt
		if _ghost_cd <= 0.0:
			_ghost_cd = 0.036
			_ghosts.spawn("kaelen", float(_player["x"]), float(_player["y"]) - 3.0, 48.0, 5, float(_player["aim_x"]) < -0.02, "ghost_emerald", 0.22)
		_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#10b981"), 1, 35.0)
	else:
		var mv := SettingsStore.get_move_vector("chrono-siege")
		var spd := 285.0 * _combo.get_speed_mult() * _boons.get_speed_mult()
		var accel := 5.5 if float(_player["kb_timer"]) > 0.0 else 15.0
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * accel))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * accel))

	if not _victory_slow_mo:
		var np := Vector2(float(_player["x"]) + float(_player["vx"]) * dt, float(_player["y"]) + float(_player["vy"]) * dt)
		np = _resolve_env(np, float(_player["r"]))
		_player["x"] = np.x; _player["y"] = np.y
		_cam.follow(np.x, np.y, float(_player["aim_x"]), float(_player["aim_y"]), 62.0, dt, 8.0)
	else:
		_cam.follow(float(_player["x"]), float(_player["y"]), 0.0, 0.0, 0.0, dt, 5.0)

	_update_bolt(dt, tight)
	_update_traps(dt)
	_update_explosions(dt, tight)
	_update_enemies(dt)
	_update_boulders(dt)
	_check_outposts()
	var p_vec := Vector2(float(_player["x"]), float(_player["y"]))
	_relics.update(dt, p_vec, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, Color("#eab308"), 0.0, 0.0)
	)
	if not gauntlet_mode and not _over:
		var dp := _events.update_dual_portals(dt, p_vec)
		if dp == "extract":
			_over = true; _victory_slow_mo = true; _slow_mo_timer = 1.1; _slow_mo_scale = 0.25
			var ltxt := (" (Loop %d Cleared!)" % _events.loop_level) if _events.loop_level > 0 else ""
			victory_triggered.emit(maxi(3000, int(roundf(_elapsed * 1000.0))), "All 3 valley outposts & Siege Golem defeated" + ltxt)
			return
		elif dp == "loop":
			_events.reset_for_loop(maxi(65, _sparks + 54))
			_sparks = 0
			_seed_world(true)
			_pulse.trigger(Color("#34d399"), 0.42, 0.35)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 50.0, "☠ LOOP %d (%dx SPARKS) — BUILD KEPT!" % [_events.loop_level, _events.get_loop_mult()], Color("#fde047"), 1.38)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("☠ LOOP %d ASCENSION" % _events.loop_level, "Build kept! Draft another Boon for %dx Sparks!" % _events.get_loop_mult())
			return

	if _sim_tick % 6 == 0:
		_yank_crit_ready = _compute_yank_crit(tight)

	var ai := _arcs.size() - 1
	while ai >= 0:
		_arcs[ai]["life"] = float(_arcs[ai]["life"]) - dt
		if float(_arcs[ai]["life"]) <= 0.0: _arcs.remove_at(ai)
		ai -= 1
	_ghosts.update(dt); _combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_orbs.update(dt, float(_player["x"]), float(_player["y"]), 175.0, 30.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(v))
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 22.0, "+%d HP" % v, Color("#fb7185"), 0.95)
		elif k == "trap":
			_player["traps"] = mini(5, int(_player["traps"]) + v)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 22.0, "+%d TRAP" % v, Color("#34d399"), 0.95)
	)
	_update_hud()

func _resolve_env(pos: Vector2, r: float) -> Vector2:
	var p := AetherPhysics.resolve_circle_rects(pos, r, _walls)
	p = AetherPhysics.resolve_circle_obstacles(p, r, _tree_trunks)
	p = AetherPhysics.resolve_circle_obstacles(p, r, _barrels)
	p = AetherPhysics.resolve_circle_obstacles(p, r, _crates)
	return AetherPhysics.resolve_circle_rects(p, r, _walls)

func _update_bolt(dt: float, tight: Rect2) -> void:
	var st := str(_bolt["state"])
	_bolt["prev_x"] = float(_bolt["x"]); _bolt["prev_y"] = float(_bolt["y"])
	if st == "LOADED":
		_bolt["x"] = float(_player["x"]) + float(_player["aim_x"]) * 20.0
		_bolt["y"] = float(_player["y"]) + float(_player["aim_y"]) * 20.0
		_bolt["angle"] = atan2(float(_player["aim_y"]), float(_player["aim_x"]))
	elif st == "FLYING":
		var x1 := float(_bolt["x"]); var y1 := float(_bolt["y"])
		var x2 := x1 + float(_bolt["vx"]) * dt; var y2 := y1 + float(_bolt["vy"]) * dt
		var should_pin := false
		if Vector2(x2 - float(_bolt["sx"]), y2 - float(_bolt["sy"])).length() >= MAX_BOLT_FLIGHT_DIST or not tight.has_point(Vector2(x2, y2)):
			should_pin = true
		else:
			for w in _walls:
				var t := AetherPhysics.segment_rect_hit_t(x1, y1, x2, y2, w)
				if t >= 0.0:
					x2 = lerpf(x1, x2, t) - float(_bolt["vx"]) * dt * 0.04
					y2 = lerpf(y1, y2, t) - float(_bolt["vy"]) * dt * 0.04
					should_pin = true; break
			if not should_pin:
				for trunk in _tree_trunks:
					if AetherPhysics.dist_to_segment(float(trunk["x"]), float(trunk["y"]), x1, y1, x2, y2) < float(trunk["r"]) + 3.0:
						should_pin = true; break
		_bolt["x"] = x2; _bolt["y"] = y2
		_check_bolt_hits(x1, y1, x2, y2, 45.0, false)
		if str(_bolt["state"]) == "FLYING" and should_pin:
			_bolt["state"] = "PINNED"; _bolt["pinned_time"] = 0.0
			_fx.spawn_burst(x2, y2, Color("#fbbf24"), 10, 140.0)
	elif st == "PINNED":
		_bolt["pinned_time"] = float(_bolt["pinned_time"]) + dt
		if Vector2(float(_player["x"]) - float(_bolt["x"]), float(_player["y"]) - float(_bolt["y"])).length() < 34.0 and float(_bolt["pinned_time"]) > 0.2:
			_bolt["state"] = "LOADED"
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 24.0, "BOLT RETRIEVED", Color("#34d399"), 0.95)
	elif st == "RECALLING":
		var bx := float(_bolt["x"]); var by := float(_bolt["y"])
		var px := float(_player["x"]); var py := float(_player["y"])
		var to_p := Vector2(px - bx, py - by)
		var dist := to_p.length()
		var step_d := 1340.0 * dt
		if dist <= maxf(32.0, step_d):
			_check_bolt_hits(bx, by, px, py, 55.0, true)
			_bolt["state"] = "LOADED"
			_fx.spawn_burst(px, py, Color("#34d399"), 8, 120.0)
		else:
			var dir := to_p / dist
			var nx := bx + dir.x * step_d; var ny := by + dir.y * step_d
			_bolt["x"] = nx; _bolt["y"] = ny; _bolt["angle"] = dir.angle()
			_check_bolt_hits(bx, by, nx, ny, 55.0, true)
			if bool(_upgrades["lightning"]) and randf() < 0.45:
				for e in _enemies.duplicate():
					if float(e["hit_cd"]) <= 0.0 and Vector2(float(e["x"]) - nx, float(e["y"]) - ny).length() < 98.0:
						if CombatUtils.is_enemy_engageable(px, py, float(e["x"]), float(e["y"]), float(e["detect_range"]), bool(e["alerted"]), tight):
							_arcs.append({"x1": nx, "y1": ny, "x2": float(e["x"]), "y2": float(e["y"]), "life": 0.16, "max_life": 0.16})
							_damage_enemy(e, roundf(24.0 * _combo.get_damage_mult()), Color("#38bdf8"), 0.0, 0.0)
							e["hit_cd"] = 0.25

func _check_bolt_hits(x1: float, y1: float, x2: float, y2: float, base_dmg: float, is_recall: bool) -> void:
	var vs := get_viewport().get_visible_rect().size
	var tight := _cam.get_visible_bounds(vs, 24.0)
	var bolt_ang := atan2(y2 - y1, x2 - x1)
	for br in _barrels.duplicate():
		if AetherPhysics.dist_to_segment(float(br["x"]), float(br["y"]), x1, y1, x2, y2) < 24.0:
			_barrels.erase(br)
			_trigger_shockwave(float(br["x"]), float(br["y"]), 148.0, 95.0, Color("#f97316"))
	for cr in _crates.duplicate():
		if AetherPhysics.dist_to_segment(float(cr["x"]), float(cr["y"]), x1, y1, x2, y2) < 24.0:
			_smash_crate(cr)

	var hits: Array[Dictionary] = []
	for e in _enemies:
		if float(e["hit_cd"]) <= 0.0 and AetherPhysics.dist_to_segment(float(e["x"]), float(e["y"]), x1, y1, x2, y2) < float(e["r"]) + 10.0:
			hits.append(e)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(float(a["x"]) - x1, float(a["y"]) - y1).length_squared() < Vector2(float(b["x"]) - x1, float(b["y"]) - y1).length_squared()
	)
	for e in hits:
		if not _enemies.has(e): continue
		if not CombatUtils.is_enemy_engageable(float(_player["x"]), float(_player["y"]), float(e["x"]), float(e["y"]), float(e["detect_range"]), bool(e["alerted"]), tight):
			e["hit_cd"] = 0.28
			_fx.spawn_text(float(e["x"]), float(e["y"]) - 24.0, "OUT OF RANGE", Color("#93c5fd"), 0.95)
			if not is_recall:
				_bolt["x"] = x1; _bolt["y"] = y1; _bolt["state"] = "PINNED"; _bolt["pinned_time"] = 0.0; return
			continue
		e["hit_cd"] = 0.25
		if str(e["type"]) == "bulwark" and AetherPhysics.angle_diff(bolt_ang + PI, float(e["facing"])) < 0.96:
			_alert_pack(float(e["x"]), float(e["y"]), 180.0)
			_fx.spawn_text(float(e["x"]), float(e["y"]) - 30.0, "SHIELD BLOCK! FLANK & YANK", Color("#94a3b8"), 0.95)
			_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#e2e8f0"), 8, 130.0)
			if not is_recall:
				_bolt["x"] = float(e["x"]) + cos(float(e["facing"])) * (float(e["r"]) + 10.0)
				_bolt["y"] = float(e["y"]) + sin(float(e["facing"])) * (float(e["r"]) + 10.0)
				_bolt["state"] = "PINNED"; _bolt["pinned_time"] = 0.0; return
			continue
		var mult := 1.5 if is_recall else 1.0
		var dmg := roundf(base_dmg * mult * _combo.get_damage_mult())
		var kb := 380.0 if is_recall else 250.0
		if is_recall:
			_hitstop_timer = 0.036; _pulse.trigger(Color("#fbbf24"), 0.22, 0.18)
			_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#fbbf24"), 14, 210.0)
			_fx.spawn_text(float(e["x"]), float(e["y"]) - 36.0, "CRIT %d!" % int(dmg), Color("#fbbf24"), 1.24)
			CombatJuice.trigger_haptic("crit")
		_damage_enemy(e, dmg, Color("#fbbf24") if is_recall else Color("#34d399"), cos(bolt_ang) * kb, sin(bolt_ang) * kb, is_recall)

func _smash_crate(cr: Dictionary) -> void:
	var cx := float(cr["x"]); var cy := float(cr["y"])
	_crates.erase(cr)
	_cam.add_shake(4.0)
	_fx.spawn_burst(cx, cy, Color("#d97706"), 12, 180.0)
	_fx.spawn_burst(cx, cy, Color("#fde68a"), 6, 130.0)
	_fx.spawn_text(cx, cy - 22.0, "SUPPLIES!", Color("#fde68a"), 0.95)
	_orbs.spawn(cx - 5.0, cy, "hp", 18)
	_orbs.spawn(cx + 5.0, cy, "trap", 1)

func _trigger_shockwave(x: float, y: float, radius: float, dmg: float, color: Color) -> void:
	_cam.add_shake(15.0); _pulse.trigger(color, 0.28, 0.24)
	_fx.spawn_ring(x, y, radius, color, 0.38, 6.0)
	_fx.spawn_burst(x, y, color, 30, 280.0)
	_fx.spawn_text(x, y - 26.0, "DETONATED!", color, 1.2)
	for br in _barrels.duplicate():
		if Vector2(float(br["x"]) - x, float(br["y"]) - y).length() <= radius + 16.0:
			_barrels.erase(br)
			_pending_explosions.append({"x": float(br["x"]), "y": float(br["y"]), "radius": 148.0, "dmg": 95.0, "color": Color("#f97316"), "timer": 0.10})
	for cr in _crates.duplicate():
		if Vector2(float(cr["x"]) - x, float(cr["y"]) - y).length() <= radius + 14.0:
			_smash_crate(cr)
	for e in _enemies.duplicate():
		var dv := Vector2(float(e["x"]) - x, float(e["y"]) - y)
		var d := dv.length()
		if d <= radius + float(e["r"]):
			var n := dv / maxf(1.0, d)
			_damage_enemy(e, roundf(dmg * _combo.get_damage_mult()), color, n.x * 420.0, n.y * 420.0)

func _update_explosions(dt: float, _tight: Rect2) -> void:
	var i := _pending_explosions.size() - 1
	while i >= 0:
		var pe := _pending_explosions[i]
		pe["timer"] = float(pe["timer"]) - dt
		if float(pe["timer"]) <= 0.0:
			_pending_explosions.remove_at(i)
			_trigger_shockwave(float(pe["x"]), float(pe["y"]), float(pe["radius"]), float(pe["dmg"]), pe["color"])
		i -= 1

func _update_traps(dt: float) -> void:
	var i := _traps.size() - 1
	while i >= 0:
		var trap_e := _traps[i]
		trap_e["armed"] = maxf(0.0, float(trap_e["armed"]) - dt)
		if float(trap_e["armed"]) <= 0.0:
			var hit := false
			for e in _enemies.duplicate():
				if Vector2(float(e["x"]) - float(trap_e["x"]), float(e["y"]) - float(trap_e["y"])).length() < float(e["r"]) + 22.0:
					_damage_enemy(e, roundf(75.0 * _combo.get_damage_mult()), Color("#34d399"), 0.0, 0.0)
					_fx.spawn_ring(float(trap_e["x"]), float(trap_e["y"]), 55.0, Color("#34d399"), 0.30, 4.0)
					_fx.spawn_burst(float(trap_e["x"]), float(trap_e["y"]), Color("#34d399"), 18, 200.0)
					hit = true; break
			if hit:
				_traps.remove_at(i)
		i -= 1

func _compute_yank_crit(tight: Rect2) -> bool:
	var st := str(_bolt["state"])
	if st != "PINNED" and st != "FLYING":
		return false
	var bx := float(_bolt["x"]); var by := float(_bolt["y"])
	var px := float(_player["x"]); var py := float(_player["y"])
	if Vector2(px - bx, py - by).length_squared() < 64.0:
		return false
	var rec_a := atan2(py - by, px - bx)
	for e in _enemies:
		if not CombatUtils.is_enemy_engageable(px, py, float(e["x"]), float(e["y"]), float(e["detect_range"]), bool(e["alerted"]), tight):
			continue
		if AetherPhysics.dist_to_segment(float(e["x"]), float(e["y"]), bx, by, px, py) < float(e["r"]) + 12.0:
			if str(e["type"]) == "bulwark" and AetherPhysics.angle_diff(rec_a + PI, float(e["facing"])) < 0.96:
				continue
			return true
	return false

func _alert_pack(cx: float, cy: float, rng: float) -> void:
	for e in _enemies:
		if not bool(e["alerted"]) and Vector2(float(e["x"]) - cx, float(e["y"]) - cy).length() <= rng:
			e["alerted"] = true
			_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 22.0, "!", Color("#fde047"), 1.1)

func _damage_enemy(e: Dictionary, dmg: float, col: Color, kbx: float, kby: float, suppress_txt: bool = false, is_sub: bool = false) -> void:
	if not _enemies.has(e): return
	var hp_r := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	var t_r := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
	var ev := _boons.eval_damage(dmg * _relics.get_stun_bonus_mult(e), hp_r, t_r, col == Color("#fde047") or col == Color("#fbbf24"), false)
	var final_d := float(ev["dmg"]); var crit := bool(ev["crit"])
	e["hp"] = float(e["hp"]) - final_d
	e["flash"] = 0.14
	if crit:
		var ch := _boons.get_heal_on_kill_or_crit(hp_r)
		if ch > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + ch)
	var kw := 0.42 if str(e["type"]) == "golem" else (0.78 if str(e["type"]) == "bulwark" else 1.0)
	e["kb_x"] = float(e["kb_x"]) + kbx * kw
	e["kb_y"] = float(e["kb_y"]) + kby * kw
	if not bool(e["alerted"]):
		e["alerted"] = true
		_alert_pack(float(e["x"]), float(e["y"]), 180.0)
	if not suppress_txt:
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 12.0, str(int(roundf(final_d))), Color("#fde047") if crit else col, 1.1 if crit else 1.0)
		CombatJuice.trigger_haptic("hit")
	if not is_sub:
		var segs := _boons.trigger_chain_arc(Vector2(float(e["x"]), float(e["y"])), e, _enemies, final_d, _fx, func(ce: Dictionary, cd: float) -> void:
			_damage_enemy(ce, cd, Color("#38bdf8"), 0.0, 0.0, false, true)
		)
		for sg in segs:
			_arcs.append({"x1": float(sg["x1"]), "y1": float(sg["y1"]), "x2": float(sg["x2"]), "y2": float(sg["y2"]), "life": 0.18, "max_life": 0.18})
		_relics.on_hit(Vector2(float(e["x"]), float(e["y"])), e, final_d, crit, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, Color("#38bdf8"), 0.0, 0.0, false, true)
		)
	if float(e["hp"]) <= 0.0 and _enemies.has(e):
		var ex := float(e["x"]); var ey := float(e["y"]); var is_golem := str(e["type"]) == "golem"
		var max_hp_e := float(e["max_hp"])
		_enemies.erase(e); _kills += 1; _sparks += 45 if is_golem else 9; _combo.register_kill()
		var cd_sh := _boons.get_cd_shave_on_kill()
		if cd_sh > 0.0:
			_player["dash_cd"] = float(_player["dash_cd"]) * (1.0 - cd_sh)
		var kh := _boons.get_heal_on_kill_or_crit(hp_r)
		if kh > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + kh)
		_boons.trigger_corpse_blast(Vector2(ex, ey), max_hp_e, _enemies, _fx, func(be: Dictionary, bd: float) -> void:
			_damage_enemy(be, bd, Color("#f97316"), 0.0, 0.0, false, true)
		)
		_relics.on_kill(Vector2(ex, ey), max_hp_e, _combo.count, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, Color("#f97316"), 0.0, 0.0, false, true)
		)
		_hitstop_timer = 0.048 if is_golem else 0.036
		_cam.add_shake(14.0 if is_golem else 7.0)
		_pulse.trigger(Color("#fbbf24"), 0.34 if is_golem else 0.22, 0.22)
		_fx.spawn_burst(ex, ey, Color("#ef4444"), 20, 220.0)
		if is_golem:
			_last_golem_pos = Vector2(ex, ey)
			_orbs.spawn(ex - 14.0, ey, "hp", 14); _orbs.spawn(ex + 14.0, ey, "hp", 14)
			_orbs.spawn(ex, ey - 12.0, "trap", 1)
		else:
			_orbs.spawn(ex, ey, "hp", 10)
			if randf() < 0.55: _orbs.spawn(ex + 8.0, ey - 6.0, "trap", 1)

func _damage_player(dmg: float, kbx: float = 0.0, kby: float = 0.0, kb_dur: float = 0.0) -> void:
	if _over or _victory_slow_mo or float(_player["invuln"]) > 0.0 or float(_player["dash_time"]) > 0.0:
		return
	var taken := roundf(dmg * _boons.get_damage_taken_mult())
	_player["hp"] = maxf(0.0, float(_player["hp"]) - taken)
	_player["invuln"] = 0.6; _player["hit_flash"] = 0.14
	if kb_dur > 0.0:
		_player["vx"] = kbx; _player["vy"] = kby; _player["kb_timer"] = maxf(float(_player["kb_timer"]), kb_dur)
	_cam.add_shake(11.0); _pulse.trigger(Color("#fb7185"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 24.0, "-%d" % int(roundf(taken)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if float(_player["hp"]) <= 0.0:
		if _relics.try_chrono_rewind(_player, _fx, _pulse, _cam):
			return
		_over = true
		_player["vx"] = 0.0; _player["vy"] = 0.0
		_update_hud()
		run_failed.emit(get_run_stats())

func get_run_stats() -> Dictionary:
	var freed := 0
	for op in _outposts:
		if bool(op["liberated"]): freed += 1
	var nm := ""
	if freed < 3:
		nm = "%d more Outpost(s) to liberate the Bastion!" % (3 - freed)
	var base_sp := maxi(20, _sparks + freed * 18 + _combo.best_combo * 3)
	var sp_out := _events.compute_extract_sparks(base_sp) if float(_player.get("hp", 0.0)) > 0.0 else int(_events.compute_death_sparks(base_sp)["sparks"])
	if float(_player.get("hp", 0.0)) <= 0.0 and _events.loop_level > 0:
		nm = str(_events.compute_death_sparks(base_sp)["note"])
	return {
		"progress": ("Loop %d • %d/3" % [_events.loop_level, freed]) if _events.loop_level > 0 else "%d/3 Outposts" % freed,
		"kills": _kills, "elapsed_sec": _elapsed, "best_combo": _combo.best_combo,
		"overdrives": _combo.overdrive_count, "loop_level": _events.loop_level,
		"sparks": sp_out,
		"build": _relics.append_to_build_summary(_boons.get_build_summary()), "near_miss": nm,
	}

func _update_enemies(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	for e in _enemies.duplicate():
		if _over or not _enemies.has(e): continue
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var dist_sq := dx * dx + dy * dy
		var dr := float(e["detect_range"])
		var sleep_r := dr * 1.65
		if not bool(e["alerted"]) and dist_sq > sleep_r * sleep_r and float(e["flash"]) <= 0.0 and absf(float(e["kb_x"])) <= 1.0 and absf(float(e["kb_y"])) <= 1.0:
			continue
		e["flash"] = maxf(0.0, float(e["flash"]) - dt)
		e["hit_cd"] = maxf(0.0, float(e["hit_cd"]) - dt)
		e["attack_cd"] = maxf(0.0, float(e["attack_cd"]) - dt)
		var kbx := float(e["kb_x"]); var kby := float(e["kb_y"])
		if absf(kbx) > 1.0 or absf(kby) > 1.0:
			var np := _resolve_env(Vector2(float(e["x"]) + kbx * dt, float(e["y"]) + kby * dt), float(e["r"]))
			e["x"] = np.x; e["y"] = np.y
			var dd := exp(-12.0 * dt)
			e["kb_x"] = kbx * dd; e["kb_y"] = kby * dd
		else:
			e["kb_x"] = 0.0; e["kb_y"] = 0.0

		if not bool(e["alerted"]) and dist_sq > sleep_r * sleep_r: continue
		var dist := sqrt(dist_sq)
		if not bool(e["alerted"]) and dist <= dr:
			e["alerted"] = true
			_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 22.0, "!", Color("#fde047"), 1.15)
		elif bool(e["alerted"]) and dist > maxf(dr * 2.0, 560.0):
			e["alerted"] = false; e["ai_state"] = "CHASE"; e["state_timer"] = 0.0; continue
		if not bool(e["alerted"]): continue

		var etype := str(e["type"])
		var target_a := atan2(dy, dx)
		if etype == "golem":
			e["facing"] = AetherPhysics.rotate_towards(float(e["facing"]), target_a, 3.8 * dt)
			var espd_m := _events.get_enemy_spd_mult()
			if dist > 145.0:
				var np := _resolve_env(Vector2(float(e["x"]) + cos(float(e["facing"])) * 78.0 * espd_m * dt, float(e["y"]) + sin(float(e["facing"])) * 78.0 * espd_m * dt), float(e["r"]))
				e["x"] = np.x; e["y"] = np.y
			if float(e["attack_cd"]) <= 0.0 and dist <= dr * 1.25:
				e["attack_cd"] = 1.45 / (espd_m * (1.20 if EndgameDirector.get_enemy_hp_mult(true) > 1.0 else 1.0))
				var heavy := bool(e["volley_heavy"])
				e["volley_heavy"] = not heavy
				var k_max := 2 if heavy else 1
				var step_a := 0.21 if heavy else 0.27
				for k in range(-k_max, k_max + 1):
					var ba := float(e["facing"]) + float(k) * step_a
					_boulders.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(ba) * 335.0, "vy": sin(ba) * 335.0, "life": 2.4})
				_fx.spawn_burst(float(e["x"]) + cos(float(e["facing"])) * 20.0, float(e["y"]) + sin(float(e["facing"])) * 20.0, Color("#f97316"), 14, 190.0)
				if dist < 84.0:
					_fx.spawn_ring(float(e["x"]), float(e["y"]), 92.0, Color("#f97316"), 0.40, 6.0)
					_cam.add_shake(11.0)
					var nv := Vector2(dx, dy).normalized()
					_damage_player(34.0, nv.x * 620.0, nv.y * 620.0, 0.16)
		else:
			var is_b := etype == "bulwark"
			var st := str(e["ai_state"])
			match st:
				"CHASE":
					e["facing"] = AetherPhysics.rotate_towards(float(e["facing"]), target_a, (1.65 if is_b else 5.2) * dt)
					if dist > (44.0 if is_b else 34.0):
						var spd := (96.0 if is_b else 172.0) * _events.get_enemy_spd_mult()
						var np := _resolve_env(Vector2(float(e["x"]) + cos(float(e["facing"])) * spd * dt, float(e["y"]) + sin(float(e["facing"])) * spd * dt), float(e["r"]))
						e["x"] = np.x; e["y"] = np.y
					var can_start := dist <= (80.0 if is_b else 92.0) and float(e["attack_cd"]) <= 0.0 and ((not is_b) or AetherPhysics.angle_diff(float(e["facing"]), target_a) < 1.05) and AetherPhysics.has_line_of_sight(float(e["x"]), float(e["y"]), px, py, _walls)
					if can_start:
						e["ai_state"] = "WINDUP"; e["state_timer"] = MELEE_WINDUP_SEC; e["strike_hit"] = false
						e["strike_angle"] = float(e["facing"]) if is_b else target_a
				"WINDUP":
					e["state_timer"] = float(e["state_timer"]) - dt
					if float(e["state_timer"]) > (0.209 if is_b else 0.19):
						e["facing"] = AetherPhysics.rotate_towards(float(e["facing"]), target_a, (0.55 if is_b else 2.0) * dt)
						e["strike_angle"] = float(e["facing"])
					if float(e["state_timer"]) <= 0.0:
						e["ai_state"] = "STRIKE"; e["state_timer"] = BULWARK_STRIKE_SEC if is_b else RAIDER_STRIKE_SEC
						if is_b:
							var slam := Vector2(float(e["x"]), float(e["y"])) + Vector2(cos(float(e["strike_angle"])), sin(float(e["strike_angle"]))) * 24.0
							_fx.spawn_ring(slam.x, slam.y, 64.0, Color("#fbbf24"), 0.36, 5.0)
							_fx.spawn_burst(slam.x, slam.y, Color("#f59e0b"), 16, 220.0); _cam.add_shake(8.0)
						else:
							_fx.spawn_directional_sparks(float(e["x"]), float(e["y"]), float(e["strike_angle"]), 1.0, Color("#fb7185"), 10, 220.0)
				"STRIKE":
					e["state_timer"] = float(e["state_timer"]) - dt
					var sa := float(e["strike_angle"])
					if is_b:
						if float(e["state_timer"]) > 0.099:
							var np := _resolve_env(Vector2(float(e["x"]) + cos(sa) * 185.0 * dt, float(e["y"]) + sin(sa) * 185.0 * dt), float(e["r"]))
							e["x"] = np.x; e["y"] = np.y
						if not bool(e["strike_hit"]):
							var slam := Vector2(float(e["x"]), float(e["y"])) + Vector2(cos(sa), sin(sa)) * 24.0
							if slam.distance_to(Vector2(px, py)) < 72.0:
								e["strike_hit"] = true
								var nv := Vector2(px - float(e["x"]), py - float(e["y"])).normalized()
								_damage_player(30.0, nv.x * 640.0, nv.y * 640.0, 0.16)
								_fx.spawn_text(px, py - 30.0, "SHIELD BASH!", Color("#fbbf24"), 1.0)
					else:
						var np := _resolve_env(Vector2(float(e["x"]) + cos(sa) * 440.0 * dt, float(e["y"]) + sin(sa) * 440.0 * dt), float(e["r"]))
						e["x"] = np.x; e["y"] = np.y
						if not bool(e["strike_hit"]) and Vector2(px - float(e["x"]), py - float(e["y"])).length() < float(e["r"]) + 34.0:
							e["strike_hit"] = true
							_damage_player(24.0, cos(sa) * 260.0, sin(sa) * 260.0, 0.05)
					if float(e["state_timer"]) <= 0.0:
						e["ai_state"] = "COOLDOWN"; e["state_timer"] = 0.62 if is_b else 0.50; e["attack_cd"] = 1.25 if is_b else 0.85
				"COOLDOWN":
					e["state_timer"] = float(e["state_timer"]) - dt
					e["facing"] = AetherPhysics.rotate_towards(float(e["facing"]), target_a, (0.85 if is_b else 2.2) * dt)
					if float(e["state_timer"]) <= 0.0: e["ai_state"] = "CHASE"

		# Contact
		if dist < float(_player["r"]) + float(e["r"]):
			var nv := Vector2(dx, dy).normalized()
			var cdmg := 34.0 if etype == "golem" else (22.0 if etype == "bulwark" else 20.0)
			var ckb := 560.0 if etype == "golem" else (360.0 if etype == "bulwark" else 220.0)
			_damage_player(cdmg, nv.x * ckb, nv.y * ckb, 0.14 if etype == "golem" else 0.06)

func _update_boulders(dt: float) -> void:
	var i := _boulders.size() - 1
	while i >= 0:
		if _over or _boulders.is_empty(): return
		if i >= _boulders.size(): i = _boulders.size() - 1; continue
		var b := _boulders[i]
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0: _boulders.remove_at(i); i -= 1; continue
		var px := float(b["x"]); var py := float(b["y"])
		var nx := px + float(b["vx"]) * dt; var ny := py + float(b["vy"]) * dt
		b["x"] = nx; b["y"] = ny
		var hit_w := false
		for w in _walls:
			if AetherPhysics.segment_intersects_rect(px, py, nx, ny, w): hit_w = true; break
		if not hit_w:
			for trunk in _tree_trunks:
				if Vector2(nx - float(trunk["x"]), ny - float(trunk["y"])).length() < float(trunk["r"]) + 9.0: hit_w = true; break
		if hit_w:
			_fx.spawn_burst(nx, ny, Color("#fb923c"), 6, 120.0); _boulders.remove_at(i); i -= 1; continue
		if Vector2(nx - float(_player["x"]), ny - float(_player["y"])).length() < 25.0:
			var d := Vector2(float(b["vx"]), float(b["vy"])).normalized()
			_damage_player(26.0, d.x * 280.0, d.y * 280.0, 0.08)
			if i < _boulders.size() and _boulders[i] == b: _boulders.remove_at(i)
			if _over: return
		i -= 1

func _check_outposts() -> void:
	if _over or _victory_slow_mo: return
	var freed := 0
	for op in _outposts:
		if bool(op["liberated"]):
			freed += 1; continue
		var alive := 0
		for e in _enemies:
			if int(e["outpost_id"]) == int(op["id"]): alive += 1
		if alive == 0:
			op["liberated"] = true; freed += 1
			_player["hp"] = float(_player["max_hp"])
			_player["traps"] = mini(5, int(_player["traps"]) + 2)
			_cam.add_shake(14.0); _pulse.trigger(Color("#34d399"), 0.36, 0.34)
			_fx.spawn_ring(float(op["x"]), float(op["y"]), 170.0, Color("#34d399"), 0.50, 5.0)
			_fx.spawn_burst(float(op["x"]), float(op["y"]), Color("#34d399"), 36, 290.0)
			if str(op["reward"]) == "lightning":
				_upgrades["lightning"] = true
				_fx.spawn_text(float(op["x"]), float(op["y"]) - 30.0, "WEST WATCH FREED! +LIGHTNING TETHER", Color("#38bdf8"), 1.15)
			elif str(op["reward"]) == "explosive":
				_upgrades["explosive"] = true
				_fx.spawn_text(float(op["x"]), float(op["y"]) - 30.0, "EAST MILL FREED! +DETONATOR YANK", Color("#fbbf24"), 1.15)
			else:
				_fx.spawn_text(float(op["x"]), float(op["y"]) - 30.0, "NORTH KEEP FREED!", Color("#34d399"), 1.2)
			if freed < 3 and not auto_start and not gauntlet_mode and _boon_modal != null:
				_open_boon_draft("OUTPOST %d/3 LIBERATED" % freed, "Draft a Synergy Boon before the next Outpost!")
	if _portal_active and not _portal_entered_flag:
		if Vector2(float(_player["x"]) - _portal_pos.x, float(_player["y"]) - _portal_pos.y).length() <= 48.0:
			_portal_entered_flag = true
			_over = true
			_pulse.trigger(Color("#f43f5e"), 0.45, 0.35)
			portal_entered.emit(maxi(3000, int(roundf(_elapsed * 1000.0))))
			return
	if freed >= 3 and not _portal_active and not _events.dual_active:
		_boulders.clear(); _pending_explosions.clear()
		_cam.add_shake(16.0)
		var px := float(_player["x"]); var py := float(_player["y"])
		_fx.spawn_ring(px, py, 220.0, Color("#34d399"), 0.65, 6.0)
		_fx.spawn_ring(px, py, 155.0, Color("#fbbf24"), 0.52, 5.0)
		_fx.spawn_burst(px, py, Color("#34d399"), 42, 310.0)
		_fx.spawn_burst(px, py, Color("#fbbf24"), 32, 260.0)
		if gauntlet_mode:
			_portal_active = true
			_portal_entered_flag = false
			_portal_pos = _last_golem_pos if _last_golem_pos != Vector2.ZERO else Vector2(px, py - 56.0)
			_fx.spawn_text(_portal_pos.x, _portal_pos.y - 54.0, "BASTION LIBERATED — ENTER SKY-FORGE RIFT!", Color("#fde68a"), 1.25)
			return
		var anchor := _last_golem_pos if _last_golem_pos != Vector2.ZERO else Vector2(px, py - 40.0)
		_events.open_dual_portals(anchor, 360.0, 960.0, _walls)
		_fx.spawn_text(anchor.x, anchor.y - 56.0, "BASTION LIBERATED — EXTRACT OR LOOP +%d!" % (_events.loop_level + 1), Color("#fde68a"), 1.32)

func _build_hud() -> void:
	_hp_bar = %HpBar
	_dash_bar = %DashBar
	_bolt_pill_panel = %BoltPillPanel
	_bolt_pill_lbl = %BoltPillLabel
	_boon_modal = BoonDraftModal.create()
	_boon_modal.boon_picked.connect(_on_boon_picked)
	_hud_layer.add_child(_boon_modal)
	_op_tags = [
		{"panel": %OpTag0, "label": %OpTagLbl0},
		{"panel": %OpTag1, "label": %OpTagLbl1},
		{"panel": %OpTag2, "label": %OpTagLbl2},
	]
	_upg_light_lbl = %UpgLightLabel
	_upg_det_lbl = %UpgDetLabel
	_trap_lbl = %TrapLabel

	var rc: PanelContainer = %RadarCard
	_radar_draw = _RadarDraw.new(self)
	_radar_draw.custom_minimum_size = Vector2(92, 92)
	rc.add_child(_radar_draw)

	_modal_root = %IntroModal
	var leg := get_node_or_null("HUDLayer/LegendLabel") as Label
	if leg != null:
		leg.visible = not SettingsStore.should_show_touch_controls()
	(%ModalCtaButton as Button).pressed.connect(restart_run)
	(%ModalMenuButton as Button).pressed.connect(func() -> void: exit_requested.emit())

func _update_hud() -> void:
	if _hp_bar == null: return
	_hp_bar.value = clampf(float(_player["hp"]), 0.0, 100.0)
	_dash_bar.value = clampf((1.0 - float(_player["dash_cd"]) / 1.1) * 100.0, 0.0, 100.0)
	var bst := str(_bolt["state"])
	if bst != _hud_bolt_state:
		_hud_bolt_state = bst
		if bst == "LOADED":
			_bolt_pill_lbl.text = "🏹 TETHER-BOLT LOADED"
			_bolt_pill_lbl.add_theme_color_override("font_color", Color("#a7f3d0"))
			_bolt_pill_panel.add_theme_stylebox_override("panel", AetherTheme.box(Color(6.0/255.0, 24.0/255.0, 18.0/255.0, 0.8), Color("#34d399"), 1, 999, 10, 3))
		elif bst == "PINNED":
			_bolt_pill_lbl.text = "⚡ PINNED — CLICK / E TO YANK!"
			_bolt_pill_lbl.add_theme_color_override("font_color", Color("#fde68a"))
			_bolt_pill_panel.add_theme_stylebox_override("panel", AetherTheme.box(Color(38.0/255.0, 24.0/255.0, 6.0/255.0, 0.86), Color("#fbbf24"), 1, 999, 10, 3))
		else:
			_bolt_pill_lbl.text = "🌪 BOLT IN FLIGHT..."
			_bolt_pill_lbl.add_theme_color_override("font_color", Color("#fde68a"))
	var op_mask := (1 if bool(_outposts[0]["liberated"]) else 0) | (2 if bool(_outposts[1]["liberated"]) else 0) | (4 if bool(_outposts[2]["liberated"]) else 0)
	if op_mask != _hud_op_mask:
		_hud_op_mask = op_mask
		for i in range(3):
			var freed := bool(_outposts[i]["liberated"])
			var tp: PanelContainer = _op_tags[i]["panel"]
			var tl: Label = _op_tags[i]["label"]
			if freed:
				tp.add_theme_stylebox_override("panel", AetherTheme.box(Color("#10b981"), Color("#d1fae5"), 1, 999, 9, 2))
				tl.add_theme_color_override("font_color", Color("#051f15"))
			else:
				tp.add_theme_stylebox_override("panel", AetherTheme.box(Color(30.0/255.0, 41.0/255.0, 59.0/255.0, 0.75), Color(1, 1, 1, 0.1), 1, 999, 9, 2))
				tl.add_theme_color_override("font_color", Color("#94a3b8"))
	_upg_light_lbl.text = "⚡ LIGHTNING TETHER (ACTIVE)" if bool(_upgrades["lightning"]) else "⚡ LIGHTNING (West Watch)"
	_upg_light_lbl.add_theme_color_override("font_color", Color("#38bdf8") if bool(_upgrades["lightning"]) else Color("#64748b"))
	_upg_det_lbl.text = "💥 DETONATOR YANK (ACTIVE)" if bool(_upgrades["explosive"]) else "💥 DETONATOR (East Mill)"
	_upg_det_lbl.add_theme_color_override("font_color", Color("#fbbf24") if bool(_upgrades["explosive"]) else Color("#64748b"))
	_trap_lbl.text = "🪤 TRAPS: %d" % int(_player["traps"])

func _show_intro_modal() -> void:
	_make_modal("CHRONO-SIEGE: THE LAST BASTION", Color("#34d399"), "Liberate 3 valley outposts and defeat the Siege Golem. Pin your Tether-Bolt behind shielded Bulwark Knights and yank for 1.5x backstab crits!", "ENTER THE SIEGE VALLEY", true)

func _make_modal(title_text: String, accent: Color, sub_text: String, cta_text: String, _is_intro: bool) -> void:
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
		WorldArtRenderer.draw_valley_backdrop(self, size, game._cam.x, game._cam.y, game._now_sec)

class _WorldDraw extends Node2D:
	var game
	var _sb_yank: StyleBoxFlat
	var _sb_op_freed: StyleBoxFlat
	var _sb_op_locked: StyleBoxFlat
	func _init(g) -> void:
		game = g
		_sb_yank = AetherTheme.box(Color(9.0/255.0, 13.0/255.0, 22.0/255.0, 0.88), Color("#fbbf24"), 1, 6, 0, 0)
		_sb_op_freed = AetherTheme.box(Color(6.0/255.0, 13.0/255.0, 10.0/255.0, 0.84), Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.78), 1, 999, 0, 0)
		_sb_op_locked = AetherTheme.box(Color(6.0/255.0, 13.0/255.0, 10.0/255.0, 0.84), Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.65), 1, 999, 0, 0)
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 110.0, alpha)
		var now: float = game._now_sec

		# 1. Plateau Cliff Skirt, Shadows, Meadow Grass & Roads
		SpriteAtlas.draw_tiled_rect(self, "siege", 0, 0, Rect2(-1160, 470, 2320, 22), 32.0)
		draw_rect(Rect2(-1160, 470, 2320, 24), Color(4.0/255.0, 10.0/255.0, 8.0/255.0, 0.56))
		for cs in game.CLIFF_SHADOW_RECTS:
			draw_rect(cs, Color(4.0/255.0, 10.0/255.0, 8.0/255.0, 0.62))
		for pr in game.PLATEAU_RECTS:
			if pr.intersects(bounds):
				SpriteAtlas.draw_tiled_rect(self, "siege", 4, 0, pr, 32.0)
		for rs in game.ROAD_SHADOW_RECTS: draw_rect(rs, Color(8.0/255.0, 15.0/255.0, 11.0/255.0, 0.65))
		for rr in game.ROAD_RIM_RECTS: draw_rect(rr, Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.18))
		for rc in game.ROAD_COBBLE_RECTS:
			SpriteAtlas.draw_tiled_rect(self, "siege", 3, 0, rc, 32.0)

		# 2. Outpost Courtyards & Liberation Rings
		var fs_tex := SpriteAtlas.get_tile_tex("siege", 0, 1)
		for op in game._outposts:
			var oc := Vector2(float(op["x"]), float(op["y"]))
			var orad := float(op["radius"])
			var freed := bool(op["liberated"])
			if fs_tex != null:
				var pts := PackedVector2Array(); var uvs := PackedVector2Array(); var cols := PackedColorArray()
				for k in range(36):
					var a := float(k) * TAU / 36.0
					var pt := oc + Vector2(cos(a), sin(a)) * orad
					pts.append(pt); uvs.append(pt / 32.0); cols.append(Color.WHITE)
				draw_polygon(pts, cols, uvs, fs_tex)
			else:
				draw_circle(oc, orad, Color("#1e2924"))
			if SettingsStore.get_effective_tier() != "low":
				draw_circle(oc, orad, Color(16.0/255.0, 185.0/255.0, 129.0/255.0, 0.14) if freed else Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.08))
			SpriteRenderer.draw_dashed_circle(self, oc, orad, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.72) if freed else Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.48), 3.0, 28)

		# 3. Ground Decor Props
		if SettingsStore.get_effective_tier() != "low":
			for dp in game._props:
				var col_i := 3 if str(dp["kind"]) == "rubble" else 7
				SpriteAtlas.draw_tile(self, "siege", col_i, 1, Rect2(float(dp["x"]) - 16.0, float(dp["y"]) - 16.0, 32.0, 32.0))

		# 4. Fortress Walls & Corner Towers
		for w in game._walls:
			if not w.intersects(bounds): continue
			draw_rect(Rect2(w.position + Vector2(4, 6), w.size), Color(5.0/255.0, 10.0/255.0, 8.0/255.0, 0.58))
			SpriteAtlas.draw_tiled_wall(self, "siege", w, Vector2i(0, 0), Vector2i(1, 0), 32.0)
			draw_rect(w, Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.85), false, 2.0)
		for tw in game._towers:
			var tw_rect := Rect2(float(tw["x"]), float(tw["y"]), float(tw["s"]), float(tw["s"]))
			SpriteAtlas.draw_tile(self, "siege", 2, 0, tw_rect)
			draw_rect(tw_rect, Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.78), false, 1.5)

		# 5. Spike Traps, Braziers, Barrels, Crates, Banners
		for trap_d in game._traps:
			var armed := float(trap_d["armed"]) <= 0.0
			draw_circle(Vector2(float(trap_d["x"]), float(trap_d["y"])), 22.0, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.18) if armed else Color(100.0/255.0, 116.0/255.0, 139.0/255.0, 0.16))
			draw_arc(Vector2(float(trap_d["x"]), float(trap_d["y"])), 22.0, 0.0, TAU, 24, Color("#34d399") if armed else Color("#64748b"), 2.0)
			SpriteAtlas.draw_tile(self, "siege", 4, 1, Rect2(float(trap_d["x"]) - 20.0, float(trap_d["y"]) - 20.0, 40.0, 40.0))
		for i in range(game._braziers.size()):
			var br: Dictionary = game._braziers[i]
			var freed := bool(game._outposts[int(br["op"])]["liberated"])
			var fl := 0.88 + sin(now * 9.0 + float(i) * 1.9) * 0.12
			draw_circle(Vector2(float(br["x"]), float(br["y"]) - 2.0), 24.0 * fl, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.18) if freed else Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.20))
			var col_i := 1 if (int(floorf(now * 6.0 + float(i))) % 2 == 0) else 2
			SpriteAtlas.draw_tile(self, "siege", col_i, 1, Rect2(float(br["x"]) - 16.0, float(br["y"]) - 18.0, 32.0, 32.0))
		for br in game._barrels:
			var bx := float(br["x"]); var by := float(br["y"])
			SpriteRenderer.draw_drop_shadow(self, bx, by + 12.0, 15.0, 8.0)
			draw_arc(Vector2(bx, by), 19.0, 0.0, TAU, 24, Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.24 + (0.5 + 0.5 * sin(now * 4.5 + bx * 0.02)) * 0.26), 1.6)
			SpriteAtlas.draw_tile(self, "siege", 7, 0, Rect2(bx - 18.0, by - 19.0, 36.0, 36.0))
		for cr in game._crates:
			CombatJuice.draw_pixel_crate(self, float(cr["x"]), float(cr["y"]), float(cr["hit_flash"]) > 0.0)
		for bn in game._banners:
			var freed := bool(game._outposts[int(bn["op"])]["liberated"])
			if freed:
				draw_circle(Vector2(float(bn["x"]), float(bn["y"])), 17.0, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.22))
			SpriteAtlas.draw_tile(self, "siege", 5, 1, Rect2(float(bn["x"]) - 16.0, float(bn["y"]) - 16.0, 32.0, 32.0))

		# 6. Enemies & Melee Telegraphs
		for e in game._enemies:
			var ex := float(e["x"]); var ey := float(e["y"])
			if not bounds.has_point(Vector2(ex, ey)): continue
			if str(e["type"]) != "golem" and str(e["ai_state"]) == "WINDUP":
				var is_b := str(e["type"]) == "bulwark"
				var prog := clampf(1.0 - float(e["state_timer"]) / MELEE_WINDUP_SEC, 0.0, 1.0)
				if is_b:
					var slam := Vector2(ex, ey) + Vector2(cos(float(e["strike_angle"])), sin(float(e["strike_angle"]))) * 24.0
					SpriteRenderer.draw_telegraph_ring(self, slam.x, slam.y, 56.0, prog, Color("#fbbf24"))
					draw_circle(slam, 18.0 + prog * 38.0, Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.09 + prog * 0.18))
				else:
					SpriteRenderer.draw_telegraph_ring(self, ex, ey, float(e["r"]) + 22.0, prog, Color("#fb7185"))
			SpriteRenderer.draw_siege_enemy(self, e, now)

		# 7. Orbs, Ghosts, Kaelen
		game._orbs.render(self, now, bounds)
		game._ghosts.render(self)
		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		SpriteRenderer.draw_kaelen(self, ppos.x, ppos.y, float(p["aim_x"]), float(p["aim_y"]), str(game._bolt["state"]) == "LOADED", now, {
			"invuln": float(p["invuln"]), "rolling": float(p["dash_time"]) > 0.0,
			"move_speed": Vector2(float(p["vx"]), float(p["vy"])).length(),
			"attacking": float(p["attack_anim"]) > 0.0, "hit_flash": float(p["hit_flash"]) > 0.0,
		})

		# 8. Tether Filament, Lightning Arcs, Pinned Beacon & Bolt
		var b: Dictionary = game._bolt
		var bpos := Vector2(lerpf(float(b["prev_x"]), float(b["x"]), alpha), lerpf(float(b["prev_y"]), float(b["y"]), alpha))
		if str(b["state"]) != "LOADED":
			if bool(game._yank_crit_ready):
				var gp := 0.78 + sin(now * 14.0) * 0.22
				draw_line(ppos, bpos, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.34 * gp), 8.5)
				draw_line(ppos, bpos, Color("#fbbf24"), 3.4)
				draw_line(ppos, bpos, Color("#fefce8"), 1.4)
			elif str(b["state"]) == "RECALLING":
				draw_line(ppos, bpos, Color("#38bdf8") if bool(game._upgrades["lightning"]) else Color("#fbbf24"), 3.5)
			else:
				SpriteRenderer.draw_dashed_segment(self, ppos, bpos, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.62), 2.0, 8.0, 6.0)
			if str(b["state"]) == "PINNED" or bool(game._yank_crit_ready):
				var crit := bool(game._yank_crit_ready)
				draw_arc(bpos, (16.0 if crit else 13.0) + sin(now * (12.0 if crit else 8.0)) * 3.5, 0.0, TAU, 24, Color("#fef08a") if crit else Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.72), 2.6 if crit else 2.0)
				if crit:
					var bp := Vector2(bpos.x - 44.0, bpos.y - 34.0 + sin(now * 10.0) * 2.0)
					draw_style_box(_sb_yank, Rect2(bp, Vector2(88, 18)))
					draw_string(SpriteAtlas.font_inter_black, bp + Vector2(8, 13), "⚡ YANK CRIT!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fef08a"))

		var rec_or_crit := str(b["state"]) == "RECALLING" or bool(game._yank_crit_ready)
		draw_circle(bpos, 15.0, Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.36) if rec_or_crit else Color(16.0/255.0, 185.0/255.0, 129.0/255.0, 0.28))
		draw_set_transform(bpos, float(b["angle"]), Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(14, 0), Vector2(-10, -7), Vector2(-6, 0), Vector2(-10, 7)]), Color("#fbbf24") if rec_or_crit else Color("#6ee7b7"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for arc in game._arcs:
			var a := clampf(float(arc["life"]) / float(arc["max_life"]), 0.0, 1.0)
			var p1 := Vector2(float(arc["x1"]), float(arc["y1"]))
			var p2 := Vector2(float(arc["x2"]), float(arc["y2"]))
			var mid := (p1 + p2) * 0.5 + Vector2(sin(now * 70.0 + p2.x) * 14.0, cos(now * 70.0 + p2.y) * 14.0)
			var pts := PackedVector2Array([p1, mid, p2])
			draw_polyline(pts, Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.45 * a), 6.0)
			draw_polyline(pts, Color(224.0/255.0, 242.0/255.0, 254.0/255.0, 0.95 * a), 2.0)

		# 9. Enemy Boulders
		for bd in game._boulders:
			var bp := Vector2(float(bd["x"]), float(bd["y"]))
			draw_circle(bp, 15.75, Color(234.0/255.0, 88.0/255.0, 12.0/255.0, 0.32))
			draw_circle(bp, 9.0, Color("#f97316"))
			draw_circle(bp + Vector2(-2, -2), 3.8, Color("#fef08a"))

		# 10. Overhead Forest Canopies
		for tree_d in game._trees:
			var tx := float(tree_d["x"]); var ty := float(tree_d["y"]); var r := float(tree_d["r"])
			if not bounds.has_point(Vector2(tx, ty)): continue
			var sway := sin(now * 1.4 + tx * 0.01) * 1.5
			SpriteRenderer.draw_drop_shadow(self, tx + 2.0, ty + float(tree_d["trunk_r"]) * 0.55, r * 0.78, r * 0.42)
			var ds := roundf(r * 2.35)
			SpriteAtlas.draw_tile(self, "siege", 6 if int(tree_d["variant"]) == 1 else 5, 0, Rect2(tx - ds * 0.5 + sway, ty - ds * 0.64, ds, ds))

		# 11. Outpost Nameplate Banners
		for op in game._outposts:
			var freed := bool(op["liberated"])
			var lbl := "%s — LIBERATED" % str(op["name"]) if freed else "%s OUTPOST" % str(op["name"])
			var pw := roundf(float(lbl.length()) * 8.6 + 22.0)
			var rect := Rect2(float(op["x"]) - pw * 0.5, float(op["name_y"]) - 12.0, pw, 24.0)
			draw_style_box(_sb_op_freed if freed else _sb_op_locked, rect)
			var tw := SpriteAtlas.font_cinzel_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(SpriteAtlas.font_cinzel_black, Vector2(float(op["x"]) - tw * 0.5, float(op["name_y"]) + 4.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#6ee7b7") if freed else Color("#fde68a"))

		if game._portal_active:
			CombatJuice.draw_rift_portal(self, game._portal_pos, now, "✦ PORTAL: SKY-FORGE ✦", Color("#f43f5e"))
		game._events.render(self, now)
		game._relics.render(self, Vector2(lerpf(float(game._player["prev_x"]), float(game._player["x"]), alpha), lerpf(float(game._player["prev_y"]), float(game._player["y"]), alpha)), now)
		game._fx.render(self, bounds)

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec, 10.0)
		# Rim Outpost Compass Chevrons
		for op in game._outposts:
			if bool(op["liberated"]): continue
			var sp: Vector2 = game._cam.world_to_screen(Vector2(float(op["x"]), float(op["y"])), size)
			if sp.x >= 28 and sp.x <= size.x - 28 and sp.y >= 28 and sp.y <= size.y - 28: continue
			var c := size * 0.5
			var dir := (sp - c).normalized()
			var cp := Vector2(clampf(c.x + dir.x * (size.x * 0.45), 46.0, size.x - 46.0), clampf(c.y + dir.y * (size.y * 0.42), 98.0, size.y - 56.0))
			var pscale := 1.0 + sin(game._now_sec * 5.2) * 0.1
			draw_set_transform(cp, dir.angle(), Vector2(pscale, pscale))
			var dart := PackedVector2Array([Vector2(11, 0), Vector2(-7, -8), Vector2(-3, 0), Vector2(-7, 8)])
			draw_colored_polygon(dart, Color("#fbbf24"))
			var cl := dart.duplicate(); cl.append(dart[0])
			draw_polyline(cl, Color("#090b12"), 2.4)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class _RadarDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Vector2(46.0, 46.0)
		var rr := 42.0
		var sc := rr / 1350.0
		var px := float(game._player["x"]); var py := float(game._player["y"])
		for e in game._enemies:
			var ep := c + Vector2(float(e["x"]) - px, float(e["y"]) - py) * sc
			if ep.distance_to(c) <= rr - 6.0:
				draw_circle(ep, 3.0 if str(e["type"]) == "golem" else 1.9, Color("#fb7185"))
		for op in game._outposts:
			var dv := Vector2(float(op["x"]) - px, float(op["y"]) - py) * sc
			if dv.length() > rr - 6.0: dv = dv.normalized() * (rr - 6.0)
			draw_circle(c + dv, 4.5, Color("#10b981") if bool(op["liberated"]) else Color("#fbbf24"))
		draw_circle(c, 3.0, Color.WHITE)
