extends Node2D
## Cinder-Rail: Magma Foundry — 6th Realm (Armored Steampunk Mech Arena Brawler).
## Custom pixel-art sprites (hero_mech, enemy_forge_spider, boss_colossus),
## 3-layer volcanic foundry parallax, 3-Pellet Molten Scatter-Cannon, Piston Charge, Anvil Quake.

signal victory_triggered(elapsed_ms: int, subtitle: String)
signal run_failed(stats: Dictionary)
signal exit_requested

const ARENA_W: float = 2200.0
const ARENA_H: float = 1480.0
const HALF_W: float = ARENA_W * 0.5
const HALF_H: float = ARENA_H * 0.5
const MAX_BULLET_RANGE: float = 640.0

var gauntlet_mode: bool = false
var auto_start: bool = false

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
var _corpses: Array[Dictionary] = []
var _muzzle_flashes: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _shell_sparks: Array[Dictionary] = []
var _chain_arcs: Array[Dictionary] = []
var _pillars: Array[Dictionary] = []
var _walls: Array[Rect2] = []
var _wall_caps: Array[Vector2] = []
var _sluices: Array[Rect2] = []
var _bridges: Array[Rect2] = []
var _braziers: Array[Vector2] = []
var _barrels: Array[Dictionary] = []
var _scorch: Array[Dictionary] = []
var _hazards: Array[Dictionary] = []
var _boss_p2_warned: bool = false
var _bullets: Array[Dictionary] = []
var _magma_bolts: Array[Dictionary] = []
var _radar_accum: float = 0.0
var _charge_buf: float = 0.0
var _quake_buf: float = 0.0

var _started: bool = false
var _over: bool = false
var _drafting: bool = false
var _kills: int = 0
var _sparks: int = 0
var _boon_modal: BoonDraftModal
var _death_t: float = 0.0
var _shell_paused: bool = false
var _victory_slow_mo: bool = false
var _slow_mo_timer: float = 0.0
var _slow_mo_scale: float = 1.0
var _hitstop_timer: float = 0.0
var _run_elapsed: float = 0.0
var _now_sec: float = 0.0
var _last_wall_msec: int = 0
var _mouse_firing: bool = false
var _crucibles_broken: int = 0
var _boss_exposed: bool = false

var _bg_canvas: _BgDraw
var _world_node: Node2D
var _tile_draw: _TileDraw
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _radar_draw: _RadarDraw
var _modal_root: ColorRect
var _modal_card: PanelContainer
var _modal_title: Label
var _modal_sub: Label
var _modal_cta: Button
var _hp_bar: ProgressBar
var _quake_bar: ProgressBar
var _charge_bar: ProgressBar
var _obj_lbl: Label
var _boss_hp_wrap: PanelContainer
var _boss_hp_bar: ProgressBar
var _hud_last_state: int = -1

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
	_tile_draw = _TileDraw.new(self)
	_tile_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tile_draw.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_world_node.add_child(_tile_draw)
	_world_draw = _WorldDraw.new(self)
	_world_draw.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_world_node.add_child(_world_draw)

	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)
	_overlay_draw = _OverlayDraw.new(self)
	_hud_layer.add_child(_overlay_draw)
	AetherTheme.fill_parent(_overlay_draw)

func _is_in_magma(x: float, y: float) -> bool:
	var pt := Vector2(x, y)
	for br in _bridges:
		if br.has_point(pt):
			return false
	for sl in _sluices:
		if sl.has_point(pt):
			return true
	return false

func _seed_world(keep_build: bool = false) -> void:
	_bullets.clear(); _magma_bolts.clear(); _enemies.clear(); _corpses.clear(); _muzzle_flashes.clear(); _explosions.clear(); _shell_sparks.clear(); _chain_arcs.clear()
	_pillars.clear(); _walls.clear(); _wall_caps.clear(); _sluices.clear(); _bridges.clear(); _braziers.clear()
	_barrels.clear(); _scorch.clear(); _hazards.clear(); _boss_p2_warned = false
	_fx.clear(); _orbs.clear(); _pulse.clear()
	if not keep_build:
		_combo.reset(); _boons.reset(); _relics.reset(); _events.reset_full(); _last_stand.reset()
		_kills = 0; _sparks = 0; _run_elapsed = 0.0
	_over = false; _drafting = false; _death_t = 0.0; _victory_slow_mo = false
	_radar_accum = 0.0
	if _boon_modal != null: _boon_modal.visible = false
	_slow_mo_timer = 0.0; _hitstop_timer = 0.0
	_last_wall_msec = 0
	_crucibles_broken = 0; _boss_exposed = false; _hud_last_state = -1

	# Ironworks Rail-Yard — Magma Sluices bridged by 3 wide Iron Rail-Crossings + Slag-Brick Blast Walls
	_sluices = [
		Rect2(-992.0, -480.0, 1504.0, 64.0),
		Rect2(-992.0, 416.0, 1504.0, 64.0),
	]
	_bridges = [
		Rect2(-672.0, -496.0, 160.0, 96.0), Rect2(-64.0, -496.0, 160.0, 96.0), Rect2(320.0, -496.0, 160.0, 96.0),
		Rect2(-672.0, 400.0, 160.0, 96.0),  Rect2(-64.0, 400.0, 160.0, 96.0),  Rect2(320.0, 400.0, 160.0, 96.0),
	]
	_walls = [
		Rect2(-380.0, -320.0, 44.0, 176.0), # NW Foundry Blast Wall
		Rect2(-380.0, 144.0, 44.0, 176.0),  # SW Foundry Blast Wall
		Rect2(140.0, -310.0, 152.0, 44.0),  # Central North Rail Divider
		Rect2(140.0, 266.0, 152.0, 44.0),   # Central South Rail Divider
		Rect2(500.0, -340.0, 44.0, 180.0),  # Anvil Hall North Gate
		Rect2(500.0, 160.0, 44.0, 180.0),   # Anvil Hall South Gate
	]
	for w in _walls:
		_wall_caps.append(w.position)
		_wall_caps.append(Vector2(w.end.x - 32.0, w.end.y - 32.0))
	_braziers = [
		Vector2(-880.0, -92.0), Vector2(-880.0, 92.0),
		Vector2(-420.0, -92.0), Vector2(-420.0, 92.0),
		Vector2(455.0, -120.0), Vector2(455.0, 120.0),
		Vector2(860.0, -280.0), Vector2(860.0, 280.0),
	]

	var prev_hp := float(_player.get("hp", 115.0))
	var prev_max := float(_player.get("max_hp", 115.0))
	_player = {
		"x": -760.0, "y": 0.0, "prev_x": -760.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "angle": 0.0, "aim_x": 1.0, "aim_y": 0.0,
		"hp": minf(prev_max, prev_hp + prev_max * 0.40) if keep_build else 115.0, "max_hp": prev_max if keep_build else 115.0,
		"fire_cd": 0.0, "charge_timer": 0.0, "charge_cd": 0.0, "quake_cd": 0.0,
		"invuln": 0.6 if keep_build else 0.0, "hit_flash": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.24,
	}
	_cam.snap_to(-760.0, 0.0)

	var hp_m := _events.get_enemy_hp_mult(false)
	var boss_hp_m := _events.get_enemy_hp_mult(true)
	var el_b := _events.get_elite_chance_bonus()
	# 3 Magma Crucibles (riveted catwalk bays) + Forge-Spiders & Iron Furnace War-Hounds
	var cpos := [Vector2(-170.0, -565.0), Vector2(-130.0, 565.0), Vector2(380.0, -565.0)]
	for i in range(cpos.size()):
		var cp: Vector2 = cpos[i]
		_enemies.append({
			"type": "crucible", "x": cp.x, "y": cp.y, "hp": roundf(230.0 * boss_hp_m), "max_hp": roundf(230.0 * boss_hp_m),
			"r": 36.0, "angle": PI, "fire_cd": 1.0 + float(i) * 0.3, "stun": 0.0,
			"detect_range": 640.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i),
			"recoil": 0.0, "anim_t": float(i) * 0.5, "atk_anim": 0.0, "atk_dur": 0.24,
		})
		var sp_e := {
			"type": "spider", "x": cp.x - 92.0, "y": cp.y + 16.0, "hp": roundf(84.0 * hp_m), "max_hp": roundf(84.0 * hp_m),
			"r": 24.0, "angle": PI, "fire_cd": 1.2, "stun": 0.0,
			"detect_range": 560.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i * 2),
			"recoil": 0.0, "anim_t": float(i) * 0.4, "atk_anim": 0.0, "atk_dur": 0.20,
		}
		EnemyAI.roll_elite(sp_e, 0.38 + el_b)
		_enemies.append(sp_e)
		var hd_e := {
			"type": "hound", "x": cp.x + 92.0, "y": cp.y + 16.0, "hp": roundf(96.0 * hp_m), "max_hp": roundf(96.0 * hp_m),
			"r": 24.0, "angle": PI, "fire_cd": 0.9 + float(i) * 0.25, "stun": 0.0,
			"leap_state": "stalk", "leap_t": 0.0, "leap_dir": Vector2.LEFT,
			"detect_range": 600.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i * 2 + 1),
			"recoil": 0.0, "anim_t": float(i) * 0.6, "atk_anim": 0.0, "atk_dur": 0.26,
		}
		EnemyAI.roll_elite(hd_e, 0.35 + el_b)
		_enemies.append(hd_e)
	# Roaming Central Rail-Yard Furnace Hound
	var roam_h := {
		"type": "hound", "x": 260.0, "y": 140.0, "hp": roundf(96.0 * hp_m), "max_hp": roundf(96.0 * hp_m),
		"r": 24.0, "angle": PI, "fire_cd": 1.0, "stun": 0.0,
		"leap_state": "stalk", "leap_t": 0.0, "leap_dir": Vector2.LEFT,
		"detect_range": 580.0, "alerted": false, "hit_flash": 0.0, "phase_t": 2.2,
		"recoil": 0.0, "anim_t": 0.5, "atk_anim": 0.0, "atk_dur": 0.26,
	}
	EnemyAI.roll_elite(roam_h, 0.35 + el_b)
	_enemies.append(roam_h)

	# Molten Anvil Colossus Boss (East Anvil Hall)
	_enemies.append({
		"type": "boss", "x": 760.0, "y": 0.0, "hp": roundf(1020.0 * boss_hp_m), "max_hp": roundf(1020.0 * boss_hp_m),
		"r": 68.0, "angle": PI, "fire_cd": 1.15, "volley_idx": 0, "stun": 0.0,
		"detect_range": 860.0, "alerted": false, "hit_flash": 0.0, "phase_t": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.28,
	})
	# 4 Tactical Iron Anvil Stanchions (real bullet/body cover, zero wall overlap)
	for pp: Vector2 in [Vector2(-540.0, -170.0), Vector2(-540.0, 170.0), Vector2(10.0, -145.0), Vector2(10.0, 145.0)]:
		_pillars.append({"x": pp.x, "y": pp.y, "r": 28.0})
	# 6 Explosive Slag Barrels (chain-detonate for massive AoE & combo extend!)
	for bp: Vector2 in [Vector2(-240.0, -240.0), Vector2(-240.0, 240.0), Vector2(190.0, -175.0), Vector2(190.0, 175.0), Vector2(620.0, -210.0), Vector2(620.0, 210.0)]:
		_barrels.append({"x": bp.x, "y": bp.y, "r": 18.0, "hp": 22.0, "flash": 0.0})
	_update_hud()

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true
	if not auto_start and _boon_modal != null:
		_open_boon_draft("FOUNDRY BLESSING", "Pick your starting Boon — pair tags for a Duo Evolution!")

func _open_boon_draft(header: String, sub: String) -> void:
	_drafting = true
	_mouse_firing = false
	_boon_modal.open_draft(_boons.roll_choices(3), header, sub)

func _on_boon_picked(bid: String) -> void:
	var res := _boons.pick(bid)
	_drafting = false
	if res.is_empty(): return
	var b: Dictionary = res["boon"]
	if bid == "vampiric_edge":
		_player["max_hp"] = maxf(70.0, roundf(float(_player["max_hp"]) * 0.85))
		_player["hp"] = minf(float(_player["hp"]), float(_player["max_hp"]))
	var evo: Dictionary = res["evolved"]
	if not evo.is_empty():
		_cam.add_shake(13.0); _pulse.trigger(Color(str(evo["col"])), 0.36, 0.32)
		AudioFX.play("level_up", 1.15, 1.5); CombatJuice.trigger_haptic("victory", true)
		_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 210.0, Color(str(evo["col"])), 0.48, 5.5)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 62.0, "%s DUO: %s!" % [str(evo["icon"]), str(evo["name"])], Color("#fde047"), 1.45)
	else:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 46.0, "✦ %s" % str(b["name"]).to_upper(), Color(str(b["col"])), 1.2)

func set_shell_paused(p: bool) -> void:
	_shell_paused = p
	if p:
		_mouse_firing = false

func is_gameplay_active() -> bool:
	return _started and not _over and not _drafting and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if not is_gameplay_active():
		return
	match action_name:
		"shoot":
			_mouse_firing = pressed
			if pressed:
				_apply_touch_auto_aim()
		"charge":
			if pressed:
				_trigger_charge()
		"quake":
			if pressed:
				_trigger_quake()

func _apply_touch_auto_aim() -> void:
	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x; _player["aim_y"] = SettingsStore.touch_aim.y
		return
	if not SettingsStore.aim_assist:
		return
	var vs := get_viewport().get_visible_rect().size
	var eb := _cam.get_visible_bounds(vs, 40.0)
	var cands: Array[Dictionary] = []
	for e in _enemies:
		if eb.has_point(Vector2(float(e["x"]), float(e["y"]))):
			cands.append(e)
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), cands, 560.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x; _player["aim_y"] = dv.y

func _trigger_charge() -> void:
	if float(_player["charge_cd"]) > 0.0:
		_charge_buf = 0.14
		return
	_charge_buf = 0.0
	var mv := SettingsStore.get_move_vector("cinder-rail")
	var dir := mv.normalized() if mv.length() > 0.15 else Vector2(float(_player["aim_x"]), float(_player["aim_y"])).normalized()
	_player["vx"] = dir.x * 760.0; _player["vy"] = dir.y * 760.0
	_player["charge_timer"] = 0.22; _player["charge_cd"] = 0.95
	_player["invuln"] = maxf(float(_player["invuln"]), 0.30)
	_cam.add_shake(6.5)
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 58.0, Color("#f97316"), 0.24, 3.5)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#fbbf24"), 16, 220.0)
	_boons.trigger_dash_nova(Vector2(float(_player["x"]), float(_player["y"])), _enemies, _magma_bolts, _fx, func(te: Dictionary, td: float) -> void:
		if str(te["type"]) != "boss" or _boss_exposed:
			_damage_enemy(te, td, true, true)
	)
	var p1 := Vector2(float(_player["x"]), float(_player["y"]))
	_relics.on_dash(p1, p1 + dir * 160.0, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		if str(te["type"]) != "boss" or _boss_exposed:
			_damage_enemy(te, td, true, true)
	)
	CombatJuice.trigger_haptic("dash")

func _trigger_quake() -> void:
	if float(_player["quake_cd"]) > 0.0:
		_quake_buf = 0.14
		return
	_quake_buf = 0.0
	_player["quake_cd"] = 4.0
	var px := float(_player["x"]); var py := float(_player["y"])
	_relics.on_ability(Vector2(px, py), _enemies, _fx)
	var cleared := 0
	var i := _magma_bolts.size() - 1
	while i >= 0:
		var m := _magma_bolts[i]
		if Vector2(float(m["x"]) - px, float(m["y"]) - py).length() <= 310.0:
			_fx.spawn_burst(float(m["x"]), float(m["y"]), Color("#fde047"), 5, 110.0)
			_magma_bolts.remove_at(i); cleared += 1
		i -= 1
	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - px, float(e["y"]) - py).length() <= 290.0:
			e["stun"] = 1.4 if str(e["type"]) != "boss" else 0.6
			if str(e["type"]) != "boss" or _boss_exposed:
				_damage_enemy(e, 72.0)
	_player["atk_anim"] = 0.28
	_player["atk_dur"] = 0.28
	_player["recoil"] = 6.0
	for fk in range(6):
		var fa := float(fk) * (TAU / 6.0) + _now_sec * 0.5
		_muzzle_flashes.append({
			"x": px + cos(fa) * 32.0, "y": py + sin(fa) * 32.0,
			"vx": cos(fa) * 75.0, "vy": sin(fa) * 75.0,
			"a": fa, "life": 0.26, "max": 0.26, "s": 1.22, "style": "solar",
			"outer": Color("#f97316"), "mid": Color("#fde047"), "core": Color.WHITE,
		})
	_cam.add_shake(15.0)
	_pulse.trigger(Color("#f97316"), 0.34, 0.28)
	_fx.spawn_ring(px, py, 310.0, Color("#f97316"), 0.42, 5.5)
	_fx.spawn_ring(px, py, 190.0, Color("#fde047"), 0.34, 4.0)
	_fx.spawn_text(px, py - 42.0, "ANVIL QUAKE! (%d SHATTERED)" % cleared if cleared > 0 else "ANVIL QUAKE!", Color("#fde047"), 1.25)
	CombatJuice.trigger_haptic("crit")

func _input(event: InputEvent) -> void:
	if _drafting and event is InputEventKey and event.pressed and not event.echo:
		if _boon_modal != null and _boon_modal.handle_key((event as InputEventKey).keycode):
			return
	if not is_gameplay_active():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if SettingsStore.is_emulated_mouse(mb):
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_firing = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_trigger_quake()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ks := SettingsStore.keycode_to_key_string((event as InputEventKey).keycode)
		if ks == SettingsStore.get_keybind("cinder-rail", "charge") or (event as InputEventKey).keycode == KEY_SPACE:
			_trigger_charge()
		elif ks == SettingsStore.get_keybind("cinder-rail", "quake"):
			_trigger_quake()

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
		_run_elapsed += wall_dt
	if _over and float(_player.get("hp", 1.0)) <= 0.0:
		_death_t += wall_dt
	_bg_canvas.queue_redraw()
	_tile_draw.queue_redraw()
	_world_draw.queue_redraw()
	_overlay_draw.queue_redraw()
	_radar_accum += wall_dt
	if _radar_draw != null and _radar_accum >= 0.15:
		_radar_accum = 0.0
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
	var vs := get_viewport().get_visible_rect().size
	var tight := _cam.get_visible_bounds(vs, 48.0)

	_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
	_player["fire_cd"] = maxf(0.0, float(_player["fire_cd"]) - dt)
	_player["charge_cd"] = maxf(0.0, float(_player["charge_cd"]) - dt * _relics.get_cd_rate_mult())
	_player["quake_cd"] = maxf(0.0, float(_player["quake_cd"]) - dt * _relics.get_cd_rate_mult())
	_charge_buf = maxf(0.0, _charge_buf - dt)
	_quake_buf = maxf(0.0, _quake_buf - dt)
	if _charge_buf > 0.0 and float(_player["charge_cd"]) <= 0.0:
		_trigger_charge()
	if _quake_buf > 0.0 and float(_player["quake_cd"]) <= 0.0:
		_trigger_quake()
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["atk_anim"] = maxf(0.0, float(_player["atk_anim"]) - dt)
	_player["recoil"] = maxf(0.0, float(_player["recoil"]) - dt * 34.0)
	_player["anim_t"] = float(_player["anim_t"]) + dt

	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x; _player["aim_y"] = SettingsStore.touch_aim.y
	elif SettingsStore.should_show_touch_controls():
		if _mouse_firing or SettingsStore.touch_shoot_held:
			_apply_touch_auto_aim()
	else:
		var mw := _cam.screen_to_world(get_viewport().get_mouse_position(), vs)
		var av := Vector2(mw.x - float(_player["x"]), mw.y - float(_player["y"]))
		if av.length() > 4.0:
			var an := av.normalized()
			_player["aim_x"] = an.x; _player["aim_y"] = an.y
	_player["angle"] = atan2(float(_player["aim_y"]), float(_player["aim_x"]))

	var mv := SettingsStore.get_move_vector("cinder-rail")
	if float(_player["charge_timer"]) > 0.0:
		_player["charge_timer"] = float(_player["charge_timer"]) - dt
		# Ram damage + strong knockback while piston-charging!
		for e in _enemies.duplicate():
			var ev := Vector2(float(e["x"]) - float(_player["x"]), float(e["y"]) - float(_player["y"]))
			if ev.length() < float(e["r"]) + 30.0:
				var kn := ev.normalized() if ev.length_squared() > 1.0 else Vector2(cos(float(_player["angle"])), sin(float(_player["angle"])))
				if str(e["type"]) in ["spider", "hound"]:
					e["x"] = clampf(float(e["x"]) + kn.x * 460.0 * dt, -HALF_W + 40.0, HALF_W - 40.0)
					e["y"] = clampf(float(e["y"]) + kn.y * 460.0 * dt, -HALF_H + 40.0, HALF_H - 40.0)
					e["stun"] = maxf(float(e["stun"]), 0.28)
				if str(e["type"]) != "boss" or _boss_exposed:
					_damage_enemy(e, 26.0 * dt * 10.0)
		for br in _barrels.duplicate():
			if Vector2(float(br["x"]) - float(_player["x"]), float(br["y"]) - float(_player["y"])).length() < float(br["r"]) + 28.0:
				_detonate_barrel(br)
	else:
		var spd := 310.0 * _combo.get_speed_mult() * _boons.get_speed_mult()
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * 10.0))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * 10.0))
	var nx_p := clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 48.0, HALF_W - 48.0)
	var ny_p := clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 48.0, HALF_H - 48.0)
	var pw_res := AetherPhysics.resolve_circle_rects(Vector2(nx_p, ny_p), 22.0, _walls)
	nx_p = pw_res.x; ny_p = pw_res.y
	for pl in _pillars:
		var res := EnemyAI.resolve_circle_pillar(nx_p, ny_p, 22.0, float(pl["x"]), float(pl["y"]), float(pl["r"]))
		nx_p = res.x; ny_p = res.y
	_player["x"] = nx_p; _player["y"] = ny_p
	# Unbridged Molten Magma Sluices burn if player steps off the iron rail-crossings without Piston Charge
	if _is_in_magma(nx_p, ny_p) and float(_player["charge_timer"]) <= 0.0 and float(_player["invuln"]) <= 0.0:
		_damage_player(10.0)

	# 3-Pellet Molten Scatter-Cannon
	if (_mouse_firing or SettingsStore.touch_shoot_held) and float(_player["fire_cd"]) <= 0.0 and not _over:
		_player["fire_cd"] = 0.28 / _combo.get_fire_rate_mult()
		AudioFX.play("shoot_scatter", randf_range(0.92, 1.08), -1.0, 75)
		_player["atk_anim"] = 0.24
		_player["atk_dur"] = 0.24
		_player["recoil"] = 7.5
		var a := float(_player["angle"])
		var px := float(_player["x"]); var py := float(_player["y"])
		var echo_shot := _boons.next_attack_is_echo()
		var offs: Array[float] = [-0.14, 0.0, 0.14]
		if echo_shot:
			offs = [-0.22, -0.11, 0.0, 0.11, 0.22]
		var pierce_on := _combo.is_overdrive() or _boons.has_evo("storm_engine")
		for off: float in offs:
			var ba := a + off
			_bullets.append({
				"x": px + cos(ba) * 28.0, "y": py + sin(ba) * 28.0, "sx": px, "sy": py,
				"vx": cos(ba) * (940.0 if echo_shot else 820.0), "vy": sin(ba) * (940.0 if echo_shot else 820.0),
				"dmg": roundf((20.0 if echo_shot else 17.0) * _combo.get_damage_mult()), "pierce": pierce_on, "r": 5.2, "life": 0.72,
			})
		_cam.add_shake(2.4)
		# Multi-stage live fire plume + secondary side-vent flame tongues (independent of mech sprite!)
		var mx := px + cos(a) * 35.0; var my := py + sin(a) * 35.0 - 3.0
		_muzzle_flashes.append({
			"x": mx, "y": my, "vx": cos(a) * 65.0, "vy": sin(a) * 65.0,
			"a": a, "life": 0.22, "max": 0.22, "s": 1.24, "style": "fire",
			"outer": Color("#f97316"), "mid": Color("#fde047"), "core": Color.WHITE,
		})
		for s_off: float in [-0.30, 0.30]:
			_muzzle_flashes.append({
				"x": mx, "y": my, "vx": cos(a + s_off) * 45.0, "vy": sin(a + s_off) * 45.0,
				"a": a + s_off, "life": 0.14, "max": 0.14, "s": 0.68, "style": "fire",
				"outer": Color("#ef4444"), "mid": Color("#fbbf24"), "core": Color.WHITE,
			})
		# Eject spinning brass/molten shells upward & backward
		var back_dir := -1.0 if cos(a) >= 0.0 else 1.0
		for _sk in range(2):
			_shell_sparks.append({
				"x": px + cos(a) * 10.0, "y": py - 10.0,
				"vx": back_dir * randf_range(75.0, 145.0), "vy": randf_range(-190.0, -110.0),
				"a": randf() * TAU, "spin": back_dir * randf_range(12.0, 22.0),
				"life": 0.42, "max": 0.42, "col": Color("#fbbf24"),
			})
		_fx.spawn_directional_sparks(mx, my, a, 0.55, Color("#fbbf24"), 7, 190.0)

	var mf_i := _muzzle_flashes.size() - 1
	while mf_i >= 0:
		var mf := _muzzle_flashes[mf_i]
		mf["life"] = float(mf["life"]) - dt
		if float(mf["life"]) <= 0.0:
			_muzzle_flashes.remove_at(mf_i)
		else:
			mf["x"] = float(mf["x"]) + float(mf["vx"]) * dt
			mf["y"] = float(mf["y"]) + float(mf["vy"]) * dt
		mf_i -= 1
	var sp_i := _shell_sparks.size() - 1
	while sp_i >= 0:
		var sp := _shell_sparks[sp_i]
		sp["life"] = float(sp["life"]) - dt
		if float(sp["life"]) <= 0.0:
			_shell_sparks.remove_at(sp_i)
		else:
			sp["x"] = float(sp["x"]) + float(sp["vx"]) * dt
			sp["y"] = float(sp["y"]) + float(sp["vy"]) * dt
			sp["vy"] = float(sp["vy"]) + 520.0 * dt
			sp["a"] = float(sp["a"]) + float(sp["spin"]) * dt
		sp_i -= 1
	var ex_i := _explosions.size() - 1
	while ex_i >= 0:
		_explosions[ex_i]["life"] = float(_explosions[ex_i]["life"]) - dt
		if float(_explosions[ex_i]["life"]) <= 0.0:
			_explosions.remove_at(ex_i)
		ex_i -= 1
	var cp_i := _corpses.size() - 1
	while cp_i >= 0:
		_corpses[cp_i]["t"] = float(_corpses[cp_i]["t"]) + dt
		if float(_corpses[cp_i]["t"]) >= float(_corpses[cp_i]["dur"]) + 0.25:
			_corpses.remove_at(cp_i)
		cp_i -= 1

	var ca_i := _chain_arcs.size() - 1
	while ca_i >= 0:
		_chain_arcs[ca_i]["life"] = float(_chain_arcs[ca_i]["life"]) - dt
		if float(_chain_arcs[ca_i]["life"]) <= 0.0:
			_chain_arcs.remove_at(ca_i)
		ca_i -= 1
	_update_bullets(dt, tight)
	_update_magma_bolts(dt)
	_update_hazards(dt)
	_update_enemies(dt)
	var p_vec := Vector2(float(_player["x"]), float(_player["y"]))
	_relics.update(dt, p_vec, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		if str(te["type"]) != "boss" or _boss_exposed:
			_damage_enemy(te, td, false, true)
	)
	if not gauntlet_mode and not _over:
		_events.update_altar(dt, p_vec, Vector2(0.0, 0.0), _fx, func(ap: Vector2) -> void:
			var hp_m := _events.get_enemy_hp_mult()
			for k in range(3):
				var aa := float(k) * (TAU / 3.0)
				var sp := AetherPhysics.resolve_circle_rects(ap + Vector2(cos(aa), sin(aa)) * 130.0, 26.0, _walls)
				var ae := {
					"type": "hound" if k % 2 == 0 else "spider", "x": sp.x, "y": sp.y,
					"hp": roundf(92.0 * hp_m), "max_hp": roundf(92.0 * hp_m), "r": 24.0, "angle": PI,
					"fire_cd": 0.9, "stun": 0.0, "leap_state": "stalk", "leap_t": 0.0, "leap_dir": Vector2.LEFT,
					"detect_range": 900.0, "alerted": true, "hit_flash": 0.0, "phase_t": float(k),
					"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.24,
				}
				EnemyAI.roll_elite(ae, 1.0)
				_enemies.append(ae)
		, func() -> void:
			_sparks += 85
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + 24.0)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("☠ CURSE CONQUERED!", "Claim your free Bonus Synergy Boon + 85 Sparks!")
		, _walls)
		var dp := _events.update_dual_portals(dt, p_vec)
		if dp == "extract":
			_over = true; _victory_slow_mo = true; _slow_mo_timer = 1.1; _slow_mo_scale = 0.25
			var ltxt := (" (Loop %d Cleared!)" % _events.loop_level) if _events.loop_level > 0 else ""
			victory_triggered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))), "3 Magma Crucibles & Molten Anvil Colossus toppled" + ltxt)
			return
		elif dp == "loop":
			_events.reset_for_loop(maxi(60, _sparks + _crucibles_broken * 18))
			_sparks = 0
			_seed_world(true)
			_pulse.trigger(Color("#f97316"), 0.42, 0.35)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 54.0, "☠ LOOP %d (%dx SPARKS) — BUILD KEPT!" % [_events.loop_level, _events.get_loop_mult()], Color("#fde047"), 1.38)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("☠ LOOP %d ASCENSION" % _events.loop_level, "Build kept! Draft another Boon for %dx Sparks!" % _events.get_loop_mult())
			return
	for br in _barrels:
		if float(br["flash"]) > 0.0:
			br["flash"] = maxf(0.0, float(br["flash"]) - dt)
	_combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_orbs.update(dt, float(_player["x"]), float(_player["y"]), 2400.0 if _combo.is_overdrive() else 165.0, 30.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(v))
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 24.0, "+%d ARMOR" % v, Color("#fbbf24"), 0.9)
	)
	_cam.follow(float(_player["x"]), float(_player["y"]), float(_player["aim_x"]), float(_player["aim_y"]), 60.0, dt, 7.5)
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
		var nx := float(b["x"]) + float(b["vx"]) * dt; var ny := float(b["y"]) + float(b["vy"]) * dt
		b["x"] = nx; b["y"] = ny
		if Vector2(nx - float(b["sx"]), ny - float(b["sy"])).length() > MAX_BULLET_RANGE or not tight.has_point(Vector2(nx, ny)):
			_bullets.remove_at(i); i -= 1; continue
		var b_hit_w := false
		for w in _walls:
			if w.grow(float(b["r"])).has_point(Vector2(nx, ny)):
				b_hit_w = true; break
		if b_hit_w or EnemyAI.point_hits_pillar(nx, ny, float(b["r"]), _pillars):
			_fx.spawn_burst(nx, ny, Color("#fde047"), 3, 90.0)
			_bullets.remove_at(i); i -= 1; continue
		var hit_br := false
		for br in _barrels.duplicate():
			if not _barrels.has(br): continue
			var brr := float(br["r"]) + float(b["r"])
			if Vector2(nx - float(br["x"]), ny - float(br["y"])).length_squared() <= brr * brr:
				br["hp"] = float(br["hp"]) - float(b["dmg"])
				br["flash"] = 0.09
				if float(br["hp"]) <= 0.0:
					_detonate_barrel(br)
				hit_br = true; break
		if hit_br:
			if i < _bullets.size() and _bullets[i] == b: _bullets.remove_at(i)
			i -= 1; continue
		var hit := false
		for e in _enemies.duplicate():
			if not _enemies.has(e): continue
			var er := float(e["r"]) + float(b["r"])
			if Vector2(nx - float(e["x"]), ny - float(e["y"])).length_squared() <= er * er:
				if str(e["type"]) == "boss" and not _boss_exposed:
					_fx.spawn_burst(nx, ny, Color("#fbbf24"), 4, 100.0)
					_fx.spawn_text(nx, ny - 18.0, "SHIELDED — BREAK CRUCIBLES!", Color("#fbbf24"), 0.85)
				else:
					_damage_enemy(e, float(b["dmg"]))
				if not bool(b.get("pierce", false)):
					hit = true; break
		if _over or _bullets.is_empty(): return
		if hit and i < _bullets.size() and _bullets[i] == b:
			_bullets.remove_at(i)
		i -= 1

func _update_magma_bolts(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var i := _magma_bolts.size() - 1
	while i >= 0:
		if _over or _magma_bolts.is_empty(): return
		if i >= _magma_bolts.size(): i = _magma_bolts.size() - 1; continue
		var m := _magma_bolts[i]
		m["life"] = float(m["life"]) - dt
		if float(m["life"]) <= 0.0:
			_magma_bolts.remove_at(i); i -= 1; continue
		m["x"] = float(m["x"]) + float(m["vx"]) * dt
		m["y"] = float(m["y"]) + float(m["vy"]) * dt
		var m_hit_w := false
		for w in _walls:
			if w.grow(float(m["r"])).has_point(Vector2(float(m["x"]), float(m["y"]))):
				m_hit_w = true; break
		if m_hit_w or EnemyAI.point_hits_pillar(float(m["x"]), float(m["y"]), float(m["r"]), _pillars):
			_fx.spawn_burst(float(m["x"]), float(m["y"]), Color("#f97316"), 4, 95.0)
			_magma_bolts.remove_at(i); i -= 1; continue
		if Vector2(float(m["x"]) - px, float(m["y"]) - py).length() < float(m["r"]) + 16.0:
			if float(_player["invuln"]) <= 0.0 and float(_player["charge_timer"]) <= 0.0:
				_damage_player(float(m["dmg"]))
				if i < _magma_bolts.size() and _magma_bolts[i] == m: _magma_bolts.remove_at(i)
				if _over: return
		i -= 1

func _update_enemies(dt: float) -> void:
	dt *= _events.get_enemy_spd_mult()
	var enraged_b := EndgameDirector.get_enemy_hp_mult(true) > 1.0
	var px := float(_player["x"]); var py := float(_player["y"])
	for e in _enemies.duplicate():
		if _over or not _enemies.has(e): continue
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var dist_sq := dx * dx + dy * dy
		var dr := float(e["detect_range"])
		if not bool(e["alerted"]) and dist_sq > dr * dr * 1.6 and float(e["hit_flash"]) <= 0.0:
			continue
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		e["stun"] = maxf(0.0, float(e["stun"]) - dt)
		if float(e["stun"]) > 0.0:
			continue
		var b_rate := 1.24 if (enraged_b and (str(e["type"]) == "boss" or str(e["type"]) == "crucible")) else 1.0
		e["fire_cd"] = maxf(0.0, float(e["fire_cd"]) - dt * b_rate)
		e["atk_anim"] = maxf(0.0, float(e["atk_anim"]) - dt)
		e["recoil"] = maxf(0.0, float(e["recoil"]) - dt * 28.0)
		e["anim_t"] = float(e["anim_t"]) + dt
		e["phase_t"] = float(e["phase_t"]) + dt
		var dist := sqrt(dist_sq)
		if dist <= dr:
			e["alerted"] = true
		if not bool(e["alerted"]):
			continue
		var etype := str(e["type"]); var ta := atan2(dy, dx)
		e["angle"] = ta
		if etype == "spider":
			var sep := EnemyAI.compute_separation(e, _enemies, 68.0, 125.0)
			var flank_sign := 1.0 if int(float(e["phase_t"])) % 2 == 0 else -1.0
			var spd := 165.0 if dist > 175.0 else -42.0
			var steer_x := cos(ta) * spd + (-sin(ta) * flank_sign * 72.0 if dist < 340.0 else 0.0) + sep.x
			var steer_y := sin(ta) * spd + (cos(ta) * flank_sign * 72.0 if dist < 340.0 else 0.0) + sep.y
			var ex_n := clampf(float(e["x"]) + steer_x * dt, -HALF_W + 44.0, HALF_W - 44.0)
			var ey_n := clampf(float(e["y"]) + steer_y * dt, -HALF_H + 44.0, HALF_H - 44.0)
			var ew_res := AetherPhysics.resolve_circle_rects(Vector2(ex_n, ey_n), float(e["r"]), _walls)
			ex_n = ew_res.x; ey_n = ew_res.y
			for pl in _pillars:
				var pres := EnemyAI.resolve_circle_pillar(ex_n, ey_n, float(e["r"]), float(pl["x"]), float(pl["y"]), float(pl["r"]))
				ex_n = pres.x; ey_n = pres.y
			e["x"] = ex_n; e["y"] = ey_n
			# Environmental hazard kill bonus: knocking/luring spiders into unbridged magma sluices melts them!
			if _is_in_magma(ex_n, ey_n):
				e["burn_cd"] = float(e.get("burn_cd", 0.0)) - dt
				if float(e["burn_cd"]) <= 0.0:
					e["burn_cd"] = 0.45
					_fx.spawn_text(ex_n, ey_n - 26.0, "🔥 MELTED!", Color("#fde047"), 1.05)
					_combo.extend_timer(1.4)
					_damage_enemy(e, 34.0)
					continue
			if float(e["fire_cd"]) <= 0.0 and dist < 480.0 and AetherPhysics.has_line_of_sight(ex_n, ey_n, px, py, _walls):
				e["fire_cd"] = 1.45
				e["atk_anim"] = 0.20; e["atk_dur"] = 0.20; e["recoil"] = 3.5
				var ex := float(e["x"]); var ey := float(e["y"])
				var ldir := EnemyAI.lead_aim_dir(Vector2(ex, ey), Vector2(px, py), Vector2(float(_player["vx"]), float(_player["vy"])), 315.0, 0.45)
				var la := ldir.angle()
				_magma_bolts.append({"x": ex + cos(la) * 18.0, "y": ey + sin(la) * 18.0, "vx": ldir.x * 315.0, "vy": ldir.y * 315.0, "r": 8.0, "dmg": 14.0, "life": 2.4, "col": Color("#f97316")})
				_muzzle_flashes.append({
					"x": ex + cos(la) * 20.0, "y": ey + sin(la) * 20.0, "vx": ldir.x * 45.0, "vy": ldir.y * 45.0,
					"a": la, "life": 0.16, "max": 0.16, "s": 0.65, "style": "fire",
					"outer": Color("#f97316"), "mid": Color("#fde047"), "core": Color.WHITE,
				})
		elif etype == "hound":
			var lst := str(e.get("leap_state", "stalk"))
			var ex_n := float(e["x"]); var ey_n := float(e["y"])
			if lst == "telegraph":
				e["leap_t"] = float(e["leap_t"]) - dt
				if float(e["leap_t"]) <= 0.0:
					e["leap_state"] = "leap"
					e["leap_t"] = 0.26
					e["atk_anim"] = 0.26; e["atk_dur"] = 0.26
					AudioFX.play("dash_whoosh", 1.15, -4.0, 90)
			elif lst == "leap":
				e["leap_t"] = float(e["leap_t"]) - dt
				var ldir: Vector2 = e["leap_dir"]
				ex_n = clampf(ex_n + ldir.x * 520.0 * dt, -HALF_W + 44.0, HALF_W - 44.0)
				ey_n = clampf(ey_n + ldir.y * 520.0 * dt, -HALF_H + 44.0, HALF_H - 44.0)
				if Vector2(ex_n - px, ey_n - py).length() <= float(e["r"]) + 20.0 and float(_player["charge_timer"]) <= 0.0:
					_damage_player(15.0)
					e["leap_state"] = "stalk"; e["fire_cd"] = 1.50
				elif float(e["leap_t"]) <= 0.0:
					e["leap_state"] = "stalk"; e["fire_cd"] = 1.40
			else:
				var sep := EnemyAI.compute_separation(e, _enemies, 66.0, 120.0)
				ex_n = clampf(ex_n + (cos(ta) * 205.0 + sep.x) * dt, -HALF_W + 44.0, HALF_W - 44.0)
				ey_n = clampf(ey_n + (sin(ta) * 205.0 + sep.y) * dt, -HALF_H + 44.0, HALF_H - 44.0)
				if float(e["fire_cd"]) <= 0.0 and dist < 260.0 and AetherPhysics.has_line_of_sight(ex_n, ey_n, px, py, _walls):
					e["leap_state"] = "telegraph"
					e["leap_t"] = 0.45
					e["leap_dir"] = Vector2(cos(ta), sin(ta))
					_fx.spawn_ring(ex_n, ey_n, 46.0, Color("#f97316"), 0.32, 2.6)
			var hw_res := AetherPhysics.resolve_circle_rects(Vector2(ex_n, ey_n), float(e["r"]), _walls)
			ex_n = hw_res.x; ey_n = hw_res.y
			for pl in _pillars:
				var pres := EnemyAI.resolve_circle_pillar(ex_n, ey_n, float(e["r"]), float(pl["x"]), float(pl["y"]), float(pl["r"]))
				ex_n = pres.x; ey_n = pres.y
			e["x"] = ex_n; e["y"] = ey_n
			if _is_in_magma(ex_n, ey_n):
				e["burn_cd"] = float(e.get("burn_cd", 0.0)) - dt
				if float(e["burn_cd"]) <= 0.0:
					e["burn_cd"] = 0.45
					_fx.spawn_text(ex_n, ey_n - 26.0, "🔥 MELTED!", Color("#fde047"), 1.05)
					_combo.extend_timer(1.4)
					_damage_enemy(e, 36.0)
					continue
		elif etype == "crucible":
			if float(e["fire_cd"]) <= 0.0 and dist < 600.0:
				e["fire_cd"] = 1.75
				var cx := float(e["x"]); var cy := float(e["y"])
				for k in [-1, 0, 1]:
					var ba := ta + float(k) * 0.25
					_magma_bolts.append({"x": cx, "y": cy, "vx": cos(ba) * 280.0, "vy": sin(ba) * 280.0, "r": 9.0, "dmg": 16.0, "life": 2.6, "col": Color("#fbbf24")})
				_muzzle_flashes.append({
					"x": cx, "y": cy, "vx": 0.0, "vy": 0.0,
					"a": ta, "life": 0.22, "max": 0.22, "s": 0.96, "style": "solar",
					"outer": Color("#f97316"), "mid": Color("#fde047"), "core": Color.WHITE,
				})
		elif etype == "boss":
			var p2 := float(e["hp"]) < float(e["max_hp"]) * 0.5
			if p2 and not _boss_p2_warned:
				_boss_p2_warned = true
				AudioFX.play("boss_warn")
				_pulse.trigger(Color("#ef4444"), 0.35, 0.32)
				_fx.spawn_text(float(e["x"]), float(e["y"]) - 92.0, "⚠ COLOSSUS OVERHEATED! ⚠", Color("#fde047"), 1.35)
			e["y"] = clampf(float(e["y"]) + sin(float(e["phase_t"]) * (1.45 if p2 else 0.85)) * (115.0 if p2 else 68.0) * dt, -390.0, 390.0)
			if float(e["fire_cd"]) <= 0.0 and dist < 860.0:
				e["fire_cd"] = 0.92 if p2 else 1.25
				e["atk_anim"] = 0.28; e["atk_dur"] = 0.28; e["recoil"] = 7.0
				var vi := int(e["volley_idx"]); e["volley_idx"] = vi + 1
				var bx0 := float(e["x"]); var by0 := float(e["y"])
				if vi % 3 == 0:
					# Telegraphed Hammer Slam / Shoulder Mortar Rain!
					var drops := 3 if p2 else 2
					for _dk in range(drops):
						var tx := clampf(px + randf_range(-130.0, 130.0), -HALF_W + 80.0, HALF_W - 80.0)
						var ty := clampf(py + randf_range(-110.0, 110.0), -420.0, 420.0)
						_hazards.append({"kind": "slam", "x": tx, "y": ty, "r": 76.0, "t": 0.0, "dur": 0.82, "dmg": 22.0})
					AudioFX.play("boss_warn", 1.25, -4.0)
				if vi % 4 == 2 and p2:
					# Phase 2 Rail-Track Bull Charge corridor warning!
					_hazards.append({"kind": "beam", "x1": bx0, "y1": by0, "x2": -HALF_W + 40.0, "y2": by0, "hw": 36.0, "t": 0.0, "dur": 0.95, "dmg": 24.0})
				if vi % 3 == 0 and _boss_exposed:
					var cnt := 12 if p2 else 8
					for k in range(cnt):
						var ba := float(e["phase_t"]) + float(k) * (TAU / float(cnt))
						_magma_bolts.append({"x": bx0, "y": by0, "vx": cos(ba) * 270.0, "vy": sin(ba) * 270.0, "r": 9.5, "dmg": 18.0, "life": 2.9, "col": Color("#ef4444")})
					_muzzle_flashes.append({
						"x": bx0, "y": by0 - 6.0, "vx": 0.0, "vy": 0.0,
						"a": float(e["phase_t"]), "life": 0.28, "max": 0.28, "s": 1.65, "style": "solar",
						"outer": Color("#ef4444"), "mid": Color("#fde047"), "core": Color.WHITE,
					})
				else:
					for k in range(-2 if p2 else -1, 3 if p2 else 2):
						var ba := ta + float(k) * 0.20
						_magma_bolts.append({"x": bx0 + cos(ta) * 52.0, "y": by0 + sin(ta) * 32.0, "vx": cos(ba) * 340.0, "vy": sin(ba) * 340.0, "r": 9.5, "dmg": 18.0, "life": 2.8, "col": Color("#f97316")})
					_muzzle_flashes.append({
						"x": bx0 + cos(ta) * 56.0, "y": by0 - 16.0, "vx": cos(ta) * 55.0, "vy": sin(ta) * 55.0,
						"a": ta, "life": 0.24, "max": 0.24, "s": 1.50, "style": "fire",
						"outer": Color("#ef4444"), "mid": Color("#fde047"), "core": Color.WHITE,
					})

func _detonate_barrel(br: Dictionary) -> void:
	if not _barrels.has(br): return
	var bx := float(br["x"]); var by := float(br["y"])
	_barrels.erase(br)
	_scorch.append({"x": bx, "y": by, "r": 58.0, "life": 12.0})
	_explosions.append({"x": bx, "y": by, "size": 195.0, "life": 0.42, "max": 0.42, "rot": randf() * TAU})
	_cam.add_shake(14.0); _hitstop_timer = 0.045
	_pulse.trigger(Color("#f97316"), 0.30, 0.22)
	_fx.spawn_ring(bx, by, 175.0, Color("#f97316"), 0.34, 4.5)
	_fx.spawn_burst(bx, by, Color("#fde047"), 18, 220.0)
	_fx.spawn_text(bx, by - 28.0, "BOOM!", Color("#fde047"), 1.35)
	AudioFX.play("barrel_boom")
	CombatJuice.trigger_haptic("crit")
	_combo.extend_timer(2.2)
	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - bx, float(e["y"]) - by).length() <= 175.0:
			if str(e["type"]) != "boss" or _boss_exposed:
				_damage_enemy(e, 105.0)
	for o in _barrels.duplicate():
		if Vector2(float(o["x"]) - bx, float(o["y"]) - by).length() <= 175.0:
			_detonate_barrel(o)

func _update_hazards(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var sc_i := _scorch.size() - 1
	while sc_i >= 0:
		_scorch[sc_i]["life"] = float(_scorch[sc_i]["life"]) - dt
		if float(_scorch[sc_i]["life"]) <= 0.0:
			_scorch.remove_at(sc_i)
		sc_i -= 1
	var hi := _hazards.size() - 1
	while hi >= 0:
		var hz := _hazards[hi]
		hz["t"] = float(hz["t"]) + dt
		if float(hz["t"]) >= float(hz["dur"]):
			if str(hz["kind"]) == "slam":
				var hx := float(hz["x"]); var hy := float(hz["y"]); var hr := float(hz["r"])
				_scorch.append({"x": hx, "y": hy, "r": hr * 0.72, "life": 8.0})
				_explosions.append({"x": hx, "y": hy, "size": hr * 2.1, "life": 0.36, "max": 0.36, "rot": randf() * TAU})
				AudioFX.play("barrel_boom", 1.15, -3.0)
				_cam.add_shake(10.0)
				if Vector2(px - hx, py - hy).length() <= hr and float(_player["charge_timer"]) <= 0.0:
					_damage_player(float(hz["dmg"]))
			else:
				var y1 := float(hz["y1"]); var x1 := float(hz["x1"]); var x2 := float(hz["x2"])
				var hw := float(hz["hw"])
				_cam.add_shake(12.0); AudioFX.play("barrel_boom", 0.90, -2.0)
				for k in range(5):
					_explosions.append({"x": lerpf(x1, x2, float(k) / 4.0), "y": y1, "size": 120.0, "life": 0.30, "max": 0.30, "rot": randf() * TAU})
				if py >= y1 - hw and py <= y1 + hw and px >= minf(x1, x2) and px <= maxf(x1, x2) and float(_player["charge_timer"]) <= 0.0:
					_damage_player(float(hz["dmg"]))
			_hazards.remove_at(hi)
		hi -= 1

func _damage_enemy(e: Dictionary, dmg: float, is_crit: bool = false, is_heavy: bool = false) -> void:
	if not _enemies.has(e): return
	if EnemyAI.absorb_elite_shield(e, is_heavy):
		e["hit_flash"] = 0.10
		AudioFX.play("graze_spark", 1.15, -2.0, 50)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 12.0, "SHIELD!", Color("#38bdf8"), 0.9)
		return
	var hp_r := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	var t_r := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
	var ev := _boons.eval_damage(dmg * _relics.get_stun_bonus_mult(e), hp_r, t_r, is_crit, _last_stand.active)
	var final_dmg := float(ev["dmg"]); var crit := bool(ev["crit"])
	e["hp"] = float(e["hp"]) - final_dmg; e["hit_flash"] = 0.12; e["alerted"] = true
	if crit:
		var ch := _boons.get_heal_on_kill_or_crit(hp_r)
		if ch > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + ch)
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 10.0, ("CRIT %d!" if crit else "%d") % int(roundf(final_dmg)), Color("#fde047") if crit else Color("#fdba74"), 1.1 if crit else 0.95)
	if not is_heavy:
		var segs := _boons.trigger_chain_arc(Vector2(float(e["x"]), float(e["y"])), e, _enemies, final_dmg, _fx, func(ce: Dictionary, cd: float) -> void:
			if str(ce["type"]) != "boss" or _boss_exposed:
				_damage_enemy(ce, cd, false, true)
		)
		for sg in segs: _chain_arcs.append(sg)
		_relics.on_hit(Vector2(float(e["x"]), float(e["y"])), e, final_dmg, crit, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			if str(re["type"]) != "boss" or _boss_exposed:
				_damage_enemy(re, rd, false, true)
		)
	AudioFX.play_hit(_combo.count)
	CombatJuice.trigger_haptic("hit")
	if float(e["hp"]) <= 0.0 and _enemies.has(e):
		var ex := float(e["x"]); var ey := float(e["y"]); var etype := str(e["type"])
		var aff := str(e.get("elite", "")); var max_hp_e := float(e["max_hp"])
		var death_key := "boss_colossus" if etype == "boss" else ("subboss_crucible" if etype == "crucible" else ("enemy_cinder_hound" if etype == "hound" else "enemy_forge_spider"))
		if SpriteAtlas.has_entity_state(death_key, "death"):
			var ea_d := float(e["angle"])
			_corpses.append({
				"key": death_key, "x": ex, "y": ey,
				"h": 160.0 if etype == "boss" else (96.0 if etype == "crucible" else 64.0),
				"flip": (ex < float(_player["x"])) if etype == "boss" else false,
				"rot": (ea_d + PI * 0.5) if etype == "spider" else 0.0,
				"t": 0.0, "dur": SpriteAtlas.get_entity_state_duration(death_key, "death", 0.65),
			})
		_enemies.erase(e); _kills += 1; _combo.register_kill()
		_sparks += 60 if etype == "boss" else (24 if etype == "crucible" else (14 if aff == "swift" else 7))
		var cd_sh := _boons.get_cd_shave_on_kill()
		if cd_sh > 0.0:
			_player["charge_cd"] = float(_player["charge_cd"]) * (1.0 - cd_sh)
			_player["quake_cd"] = float(_player["quake_cd"]) * (1.0 - cd_sh * 0.5)
		var kh := _boons.get_heal_on_kill_or_crit(hp_r)
		if kh > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + kh)
		var ms := _combo.consume_milestone()
		if not ms.is_empty():
			AudioFX.play("overdrive_pop")
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 58.0, "⚡ OVERDRIVE!" if _combo.is_overdrive() else ms, Color("#fde047"), 1.40)
		_boons.trigger_corpse_blast(Vector2(ex, ey), max_hp_e, _enemies, _fx, func(be: Dictionary, bd: float) -> void:
			if str(be["type"]) != "boss" or _boss_exposed:
				_damage_enemy(be, bd, true, true)
		, aff == "volatile")
		_relics.on_kill(Vector2(ex, ey), max_hp_e, _combo.count, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			if str(re["type"]) != "boss" or _boss_exposed:
				_damage_enemy(re, rd, true, true)
		)
		if etype != "spider":
			AudioFX.play("barrel_boom", 0.95 if etype == "boss" else 1.1)
		_cam.add_shake(16.0 if etype == "boss" else (10.0 if etype == "crucible" else 5.0))
		_explosions.append({"x": ex, "y": ey, "size": 220.0 if etype == "boss" else (138.0 if etype == "crucible" else 92.0), "life": 0.44 if etype == "boss" else 0.30, "max": 0.44 if etype == "boss" else 0.30, "rot": randf() * TAU})
		_fx.spawn_burst(ex, ey, Color("#f97316"), 28 if etype == "boss" else 16, 240.0)
		_orbs.spawn(ex, ey, "hp", 18 if (etype == "crucible" or aff == "swift") else 9)
		if etype == "crucible":
			_crucibles_broken += 1
			_fx.spawn_ring(ex, ey, 140.0, Color("#f97316"), 0.45, 5.0)
			if _crucibles_broken >= 3:
				_boss_exposed = true
				_pulse.trigger(Color("#f97316"), 0.34, 0.30)
				_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 48.0, "COLOSSUS HEAT-SHIELD SHATTERED!", Color("#fde047"), 1.3)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("CRUCIBLE %d/3 SHATTERED" % _crucibles_broken, "Draft a Synergy Boon before facing the Colossus!")
		elif etype == "boss":
			_magma_bolts.clear()
			_fx.spawn_ring(ex, ey, 240.0, Color("#f97316"), 0.65, 6.0)
			_fx.spawn_ring(ex, ey, 165.0, Color("#fde047"), 0.55, 5.0)
			if gauntlet_mode:
				_over = true; _victory_slow_mo = true; _slow_mo_timer = 1.1; _slow_mo_scale = 0.25
				_fx.spawn_text(ex, ey - 50.0, "MOLTEN ANVIL COLOSSUS TOPPLED!", Color("#fde047"), 1.35)
				victory_triggered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))), "3 Magma Crucibles & Molten Anvil Colossus toppled")
				return
			_events.open_dual_portals(Vector2(ex, ey), HALF_W, HALF_H, _walls)
			_obj_lbl.text = "CHOOSE PORTAL: ✦ EXTRACT OR ☠ LOOP +%d!" % (_events.loop_level + 1)
			_boss_hp_wrap.visible = false
			_fx.spawn_text(ex, ey - 54.0, "COLOSSUS TOPPLED — EXTRACT OR LOOP +%d!" % (_events.loop_level + 1), Color("#fde047"), 1.32)

func _damage_player(dmg: float) -> void:
	if _over or _victory_slow_mo or float(_player["invuln"]) > 0.0: return
	var taken := roundf(dmg * _boons.get_damage_taken_mult())
	_player["hp"] = maxf(0.0, float(_player["hp"]) - taken)
	_player["invuln"] = 0.62; _player["hit_flash"] = 0.14
	AudioFX.play("player_hurt", 1.0, -1.5)
	_cam.add_shake(11.0); _pulse.trigger(Color("#fb7185"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 26.0, "-%d" % int(roundf(taken)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if _last_stand.check(float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))):
		_hitstop_timer = 0.14
		_pulse.trigger(Color("#fde047"), 0.36, 0.34)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 52.0, "⚡ LAST STAND!", Color("#fde047"), 1.35)
	if float(_player["hp"]) <= 0.0:
		if _relics.try_chrono_rewind(_player, _fx, _pulse, _cam):
			return
		_over = true; _mouse_firing = false
		_player["vx"] = 0.0; _player["vy"] = 0.0
		_update_hud()
		run_failed.emit(get_run_stats())

func get_run_stats() -> Dictionary:
	var nm := ""
	for e in _enemies:
		if str(e["type"]) == "boss" and _boss_exposed:
			var pct := maxi(1, int(roundf((float(e["hp"]) / maxf(1.0, float(e["max_hp"]))) * 100.0)))
			nm = "Anvil Colossus survived with %d%% HP!" % pct
			break
	if nm.is_empty() and _crucibles_broken < 3:
		nm = "%d more Crucible(s) to crack the Colossus shield!" % (3 - _crucibles_broken)
	var base_sp := maxi(20, _sparks + _crucibles_broken * 18 + _combo.best_combo * 3)
	var sp_out := _events.compute_extract_sparks(base_sp) if float(_player.get("hp", 0.0)) > 0.0 else int(_events.compute_death_sparks(base_sp)["sparks"])
	if float(_player.get("hp", 0.0)) <= 0.0 and _events.loop_level > 0:
		nm = str(_events.compute_death_sparks(base_sp)["note"])
	return {
		"progress": ("Loop %d • %d/3" % [_events.loop_level, _crucibles_broken]) if _events.loop_level > 0 else ("%d/3 Crucibles" % _crucibles_broken if not _boss_exposed else "Boss Exposed"),
		"kills": _kills, "elapsed_sec": _run_elapsed, "best_combo": _combo.best_combo,
		"overdrives": _combo.overdrive_count, "loop_level": _events.loop_level,
		"sparks": sp_out,
		"build": _relics.append_to_build_summary(_boons.get_build_summary()), "near_miss": nm,
	}

func _build_hud() -> void:
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12); vit.custom_minimum_size = Vector2(188, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.32), 1, 12, 12, 9))
	var vvb := VBoxContainer.new(); vvb.add_theme_constant_override("separation", 5)
	_hp_bar = _make_bar(vvb, "ARMOR", Color("#f97316"))
	_quake_bar = _make_bar(vvb, "QUAKE", Color("#ef4444"))
	_charge_bar = _make_bar(vvb, "DASH", Color("#fbbf24"))
	vit.add_child(vvb); _hud_layer.add_child(vit)

	var radar_box := PanelContainer.new()
	radar_box.position = Vector2(12, 92); radar_box.custom_minimum_size = Vector2(92, 92)
	radar_box.add_theme_stylebox_override("panel", AetherTheme.box(Color(16.0/255.0, 8.0/255.0, 10.0/255.0, 0.84), Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.36), 1, 14, 0, 0))
	_radar_draw = _RadarDraw.new(self)
	_radar_draw.custom_minimum_size = Vector2(92, 92)
	radar_box.add_child(_radar_draw); _hud_layer.add_child(radar_box)

	var top_c := CenterContainer.new(); top_c.set_anchors_preset(Control.PRESET_TOP_WIDE); top_c.offset_top = 12; top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ovb := VBoxContainer.new(); ovb.alignment = BoxContainer.ALIGNMENT_CENTER; ovb.add_theme_constant_override("separation", 6)
	var op := PanelContainer.new(); op.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.86), Color("#f97316"), 1, 12, 14, 6))
	_obj_lbl = AetherTheme.make_label("DESTROY MAGMA CRUCIBLES (0/3)", 11, Color("#fde68a"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	op.add_child(_obj_lbl); ovb.add_child(op)

	_boss_hp_wrap = PanelContainer.new(); _boss_hp_wrap.visible = false; _boss_hp_wrap.custom_minimum_size = Vector2(280, 0)
	_boss_hp_wrap.add_theme_stylebox_override("panel", AetherTheme.box(Color(24.0/255.0, 10.0/255.0, 8.0/255.0, 0.88), Color("#f97316"), 1, 10, 10, 6))
	var bvb := VBoxContainer.new(); bvb.add_theme_constant_override("separation", 3)
	bvb.add_child(AetherTheme.make_label("MOLTEN ANVIL COLOSSUS", 10, Color("#fdba74"), "black", HORIZONTAL_ALIGNMENT_CENTER))
	_boss_hp_bar = ProgressBar.new(); _boss_hp_bar.show_percentage = false; _boss_hp_bar.custom_minimum_size = Vector2(250, 9)
	_boss_hp_bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	_boss_hp_bar.add_theme_stylebox_override("fill", AetherTheme.box(Color("#f97316"), Color.TRANSPARENT, 0, 999, 0, 0))
	bvb.add_child(_boss_hp_bar); _boss_hp_wrap.add_child(bvb); ovb.add_child(_boss_hp_wrap)
	top_c.add_child(ovb); _hud_layer.add_child(top_c)

	_modal_root = ColorRect.new(); _modal_root.color = Color(4.0/255.0, 6.0/255.0, 14.0/255.0, 0.78); _modal_root.visible = false
	AetherTheme.fill_parent(_modal_root)
	var mc := CenterContainer.new(); AetherTheme.fill_parent(mc)
	_modal_card = PanelContainer.new(); _modal_card.custom_minimum_size = Vector2(460, 0)
	var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 12)
	_modal_title = AetherTheme.make_label("CINDER-RAIL: MAGMA FOUNDRY", 22, Color("#f97316"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	cvb.add_child(_modal_title)
	_modal_sub = AetherTheme.make_label("", 12, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER)
	_modal_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cvb.add_child(_modal_sub)
	var brow := HBoxContainer.new(); brow.alignment = BoxContainer.ALIGNMENT_CENTER; brow.add_theme_constant_override("separation", 10)
	_modal_cta = AetherTheme.make_button("IGNITE VULCAN-IV", "primary", "md"); _modal_cta.pressed.connect(restart_run)
	var mbtn := AetherTheme.make_button("← Menu", "glass", "md"); mbtn.pressed.connect(func() -> void: exit_requested.emit())
	brow.add_child(_modal_cta); brow.add_child(mbtn); cvb.add_child(brow)
	_modal_card.add_child(cvb); mc.add_child(_modal_card); _modal_root.add_child(mc); _hud_layer.add_child(_modal_root)
	_boon_modal = BoonDraftModal.create()
	_boon_modal.boon_picked.connect(_on_boon_picked)
	_hud_layer.add_child(_boon_modal)

func _make_bar(parent: VBoxContainer, lbl: String, col: Color) -> ProgressBar:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var l := AetherTheme.make_label(lbl, 9, AetherTheme.TEXT_SEC, "extrabold"); l.custom_minimum_size = Vector2(42, 0); row.add_child(l)
	var bar := ProgressBar.new(); bar.show_percentage = false; bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	bar.add_theme_stylebox_override("fill", AetherTheme.box(col, Color.TRANSPARENT, 0, 999, 0, 0))
	row.add_child(bar); parent.add_child(row); return bar

func _show_intro_modal() -> void:
	_show_modal("CINDER-RAIL: MAGMA FOUNDRY", Color("#f97316"), "Deploy the Vulcan-IV Clockwork Mech, blast Forge-Spiders with your Molten Scatter-Cannon, destroy 3 Magma Crucibles, and topple the Molten Anvil Colossus!", "IGNITE VULCAN-IV")

func _show_modal(title: String, accent: Color, sub: String, cta: String) -> void:
	_modal_root.visible = true
	_modal_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent, 1, 20, 26, 22, 0.85, 28))
	_modal_title.text = title; _modal_title.add_theme_color_override("font_color", accent)
	_modal_sub.text = sub; _modal_cta.text = cta

func _update_hud() -> void:
	if _hp_bar == null: return
	_hp_bar.value = clampf((float(_player["hp"]) / float(_player["max_hp"])) * 100.0, 0.0, 100.0)
	_quake_bar.value = clampf((1.0 - float(_player["quake_cd"]) / 4.0) * 100.0, 0.0, 100.0)
	_charge_bar.value = clampf((1.0 - float(_player["charge_cd"]) / 0.95) * 100.0, 0.0, 100.0)
	var st := (_crucibles_broken * 2) + (1 if _boss_exposed else 0)
	if st != _hud_last_state:
		_hud_last_state = st
		if _boss_exposed:
			_obj_lbl.text = "TOPPLE THE MOLTEN ANVIL COLOSSUS!"
			_boss_hp_wrap.visible = true
		else:
			_obj_lbl.text = "DESTROY MAGMA CRUCIBLES (%d/3)" % _crucibles_broken
			_boss_hp_wrap.visible = false
	if _boss_exposed:
		for e in _enemies:
			if str(e["type"]) == "boss":
				_boss_hp_bar.value = clampf((float(e["hp"]) / float(e["max_hp"])) * 100.0, 0.0, 100.0); break

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		SpriteAtlas.draw_parallax_backdrop(self, size, game._cam.x, game._cam.y, "cinder", game._now_sec, Color("#12080a"))

class _TileDraw extends Node2D:
	## Crisp NEAREST pixel-art Ironworks Rail-Yard deck, magma sluices, rail-crossings, blast walls & slag barrels
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		# 1. Forged Iron Flagstone Main Deck + Riveted Catwalk Crucible Bays
		SpriteAtlas.draw_tiled_rect(self, "cinder", 0, 0, Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), 32.0, Color(1, 1, 1, 0.80))
		for cw: Rect2 in [
			Rect2(-1024.0, -688.0, 1568.0, 208.0),
			Rect2(-1024.0, 480.0, 1568.0, 208.0),
			Rect2(544.0, -480.0, 512.0, 960.0),
		]:
			if cw.intersects(bounds):
				SpriteAtlas.draw_tiled_rect(self, "cinder", 1, 0, cw, 32.0, Color(1, 1, 1, 0.88))
		# 2. Central Bolted Steel Rail Track leading straight to the Anvil Colossus Hall
		var track_r := Rect2(-HALF_W, -48.0, ARENA_W, 96.0)
		if track_r.intersects(bounds):
			SpriteAtlas.draw_tiled_rect(self, "cinder", 4, 0, track_r, 32.0, Color(1, 1, 1, 0.94))
		# 3. Flowing Molten Magma Sluices + 3 Iron Rail-Crossings per side
		var lava_m := Color(1.0, 0.90 + sin(now * 4.2) * 0.10, 0.85, 0.92)
		for sl: Rect2 in game._sluices:
			if sl.intersects(bounds):
				SpriteAtlas.draw_tiled_rect(self, "cinder", 5, 0, sl, 32.0, lava_m)
				draw_rect(sl, Color(0.98, 0.62, 0.18, 0.55), false, 2.0)
		for br: Rect2 in game._bridges:
			if br.intersects(bounds):
				draw_rect(Rect2(br.position + Vector2(0, 4), br.size), Color(0.05, 0.02, 0.03, 0.55))
				SpriteAtlas.draw_tiled_rect(self, "cinder", 7, 0, br, 32.0, Color.WHITE)
				draw_rect(br, Color("#f59e0b"), false, 2.0)
		# 4. Crucible Foundry Pad Rings
		for c_pad: Vector2 in [Vector2(-170.0, -565.0), Vector2(-130.0, 565.0), Vector2(380.0, -565.0), Vector2(760.0, 0.0)]:
			if bounds.has_point(c_pad):
				draw_circle(c_pad, 58.0, Color(0.08, 0.04, 0.05, 0.34))
				draw_arc(c_pad, 58.0, 0.0, TAU, 24, Color(0.98, 0.45, 0.09, 0.34), 2.0)
		# 5. Architectural Foundry Blast Walls + Iron Bastion Caps
		for w: Rect2 in game._walls:
			if not w.intersects(bounds): continue
			draw_rect(Rect2(w.position + Vector2(6, 8), w.size), Color(0.05, 0.02, 0.03, 0.68))
			SpriteAtlas.draw_tiled_wall(self, "cinder", w, Vector2i(2, 0), Vector2i(3, 0), 32.0)
			draw_rect(w, Color(0.96, 0.58, 0.14, 0.48), false, 2.0)
		for cp: Vector2 in game._wall_caps:
			var cr := Rect2(cp.x, cp.y, 32.0, 32.0)
			if cr.intersects(bounds):
				SpriteAtlas.draw_tile(self, "cinder", 6, 0, cr)
		# 6. Iron Anvil Cover Pillars, Glowing Forge Braziers & Pixel-Art Explosive Slag Barrels
		for pl in game._pillars:
			var pp := Vector2(float(pl["x"]), float(pl["y"])); var pr := float(pl["r"])
			if not bounds.has_point(pp): continue
			draw_circle(pp + Vector2(4, 6), pr + 3.0, Color(0.05, 0.02, 0.03, 0.56))
			SpriteAtlas.draw_tile(self, "cinder", 6, 0, Rect2(pp.x - pr, pp.y - pr, pr * 2.0, pr * 2.0))
			draw_rect(Rect2(pp.x - pr, pp.y - pr, pr * 2.0, pr * 2.0), Color("#f59e0b"), false, 1.8)
		for bz: Vector2 in game._braziers:
			if not bounds.has_point(bz): continue
			draw_circle(bz, 28.0, Color(0.98, 0.45, 0.09, 0.16 + sin(now * 7.0 + bz.x) * 0.05))
			SpriteAtlas.draw_tile(self, "cinder", 1, 1, Rect2(bz.x - 16.0, bz.y - 16.0, 32.0, 32.0))
		for br in game._barrels:
			var bp := Vector2(float(br["x"]), float(br["y"]))
			if not bounds.has_point(bp): continue
			var bfl := float(br["flash"]) > 0.0
			draw_circle(bp, 22.0, Color(0.98, 0.35, 0.08, 0.22 + sin(now * 6.0 + bp.x) * 0.07))
			SpriteAtlas.draw_tile(self, "cinder", 0, 1, Rect2(bp.x - 19.0, bp.y - 19.0, 38.0, 38.0), Color(2.0, 2.0, 2.0, 1.0) if bfl else Color.WHITE)
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.98, 0.45, 0.09, 0.44), false, 3.0)

class _WorldDraw extends Node2D:
	const COL_FLASH := Color(2.0, 2.0, 2.0, 1.0)
	const COL_STUN := Color("#fde047")
	const COL_INVULN := Color(1.0, 1.0, 1.0, 0.58)
	const COL_SHIELD := Color(0.98, 0.75, 0.14, 0.75)
	const COL_HP_BG := Color(0.06, 0.09, 0.16, 0.85)
	const COL_ORANGE := Color("#f97316")
	const COL_ORANGE_GLOW := Color(0.98, 0.45, 0.09, 0.30)
	const COL_JET_IN := Color("#fef08a")
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		# Scorch Decals & Ground Hazard Telegraphs
		for sc in game._scorch:
			var sa := clampf(float(sc["life"]) / 8.0, 0.0, 1.0) * 0.45
			draw_circle(Vector2(float(sc["x"]), float(sc["y"])), float(sc["r"]), Color(0.05, 0.03, 0.04, sa))
		for hz in game._hazards:
			var hp := clampf(float(hz["t"]) / float(hz["dur"]), 0.0, 1.0)
			if str(hz["kind"]) == "slam":
				EnemyAI.draw_impact_circle(self, Vector2(float(hz["x"]), float(hz["y"])), float(hz["r"]), hp, Color("#ef4444"))
			else:
				EnemyAI.draw_dash_corridor(self, Vector2(float(hz["x1"]), float(hz["y1"])), Vector2(float(hz["x2"]), float(hz["y2"])), float(hz["hw"]), hp, Color("#f97316"))
		game._orbs.render(self, now, bounds)

		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))

		for cp in game._corpses:
			var cp_pos := Vector2(float(cp["x"]), float(cp["y"]))
			if not bounds.has_point(cp_pos): continue
			var fade := clampf((float(cp["dur"]) + 0.25 - float(cp["t"])) / 0.25, 0.0, 1.0)
			SpriteAtlas.draw_entity_state(self, str(cp["key"]), "death", float(cp["t"]), cp_pos, float(cp["h"]), bool(cp["flip"]), float(cp["rot"]), Vector2.ONE, Color(1, 1, 1, fade), false, Transform2D.IDENTITY, true)

		for e in game._enemies:
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if not bounds.has_point(ep): continue
			var etype := str(e["type"])
			var flash := float(e["hit_flash"]) > 0.0
			var stunned := float(e["stun"]) > 0.0
			var mod := COL_FLASH if flash else (COL_STUN if stunned else Color.WHITE)
			var eat := float(e["anim_t"])
			var rec := float(e["recoil"])
			var ea := float(e["angle"])
			var draw_p := ep - Vector2(cos(ea), sin(ea)) * rec
			if etype == "boss":
				if not game._boss_exposed:
					draw_arc(draw_p, 88.0, now * 1.4, now * 1.4 + TAU, 36, COL_SHIELD, 3.5)
				var bst := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else "move")
				var bt := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if bst == "attack" else eat
				# boss_colossus faces LEFT naturally -> flip horizontally when player is to its right
				var flip_boss := ep.x < ppos.x
				var bob_b := absf(sin(eat * 8.2)) * 3.0
				var b_sc := Vector2(1.0 + sin(eat * 3.6) * 0.015 - rec * 0.008, 1.0 - sin(eat * 3.6) * 0.012 + rec * 0.006)
				SpriteAtlas.draw_entity_state(self, "boss_colossus", bst, bt, draw_p + Vector2(0.0, -bob_b), 160.0, flip_boss, 0.0, b_sc, mod)
			elif etype == "crucible":
				var cst := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else "idle")
				var ct := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if cst == "attack" else eat
				if not SpriteAtlas.draw_entity_state(self, "subboss_crucible", cst, ct, draw_p, 96.0, false, 0.0, Vector2.ONE, mod):
					draw_circle(ep, 34.0, COL_ORANGE_GLOW)
					draw_arc(ep, 32.0, -now * 2.0, -now * 2.0 + PI * 1.5, 24, COL_ORANGE, 3.5)
					draw_circle(ep, 16.0 + sin(now * 6.0) * 1.6, COL_STUN)
			elif etype == "hound":
				var h_tel := str(e.get("leap_state", "")) == "telegraph"
				var h_leap := str(e.get("leap_state", "")) == "leap"
				if h_tel:
					var ldir: Vector2 = e["leap_dir"]
					draw_line(ep, ep + ldir * 160.0, Color(0.98, 0.56, 0.12, 0.62), 3.0)
					draw_circle(ep, 30.0, Color(0.98, 0.45, 0.09, 0.24))
				var hst := "hurt" if (flash or stunned) else ("attack" if (h_leap or float(e["atk_anim"]) > 0.0) else ("move" if bool(e["alerted"]) else "idle"))
				var ht := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if hst == "attack" else eat
				var h_bob := absf(sin(eat * 12.0)) * 3.0 if (bool(e["alerted"]) and not h_leap) else 0.0
				var h_sc := Vector2(1.16, 0.88) if h_leap else Vector2.ONE
				# enemy_cinder_hound faces LEFT natively -> flip when player is to its right
				SpriteAtlas.draw_entity_state(self, "enemy_cinder_hound", hst, ht, draw_p + Vector2(0.0, -h_bob), 66.0, ep.x < ppos.x, 0.0, h_sc, mod)
			else:
				var est := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else ("move" if bool(e["alerted"]) else "idle"))
				var et := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if est == "attack" else eat
				var s_bob := absf(sin(eat * 11.0)) * 2.0 if bool(e["alerted"]) else 0.0
				# enemy_forge_spider faces UP (-PI/2) natively -> rotate by ea + PI/2 so mandibles face the player!
				var spider_rot := ea + PI * 0.5 + (sin(eat * 11.0) * 0.06 if bool(e["alerted"]) else 0.0)
				SpriteAtlas.draw_entity_state(self, "enemy_forge_spider", est, et, draw_p + Vector2(0.0, -s_bob), 64.0, false, spider_rot, Vector2.ONE, mod)
			if etype != "boss":
				EnemyAI.draw_elite_aura(self, draw_p, float(e["r"]), e, now)
				var bw := 52.0 if etype == "crucible" else 34.0
				var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw, 4.0), COL_HP_BG)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw * ratio, 4.0), COL_ORANGE)

		var pa := float(p["angle"])
		var fwd := Vector2(cos(pa), sin(pa))
		var prec := float(p["recoil"])
		var charging := float(p["charge_timer"]) > 0.0
		var moving := absf(float(p["vx"])) > 24.0 or absf(float(p["vy"])) > 24.0
		var mech_p := ppos - fwd * prec
		var flip_mech := cos(pa) < 0.0
		var pat := float(p["anim_t"])
		var m_bob := absf(sin(pat * 10.0)) * 2.6 if (moving and not charging) else sin(pat * 3.8) * 1.2
		if charging:
			var jdir := -1.0 if not flip_mech else 1.0
			SpriteAtlas.draw_thruster_flare(self, mech_p + Vector2(jdir * 26.0, -10.0), PI if not flip_mech else 0.0, 32.0, 7.5, now, COL_ORANGE, COL_JET_IN, 0.0)
			SpriteAtlas.draw_thruster_flare(self, mech_p + Vector2(jdir * 26.0, 6.0), PI if not flip_mech else 0.0, 28.0, 6.5, now, COL_ORANGE, COL_JET_IN, 1.8)
		var hmod := COL_FLASH if float(p["hit_flash"]) > 0.0 else (COL_INVULN if float(p["invuln"]) > 0.0 else Color.WHITE)
		var p_dead := float(p["hp"]) <= 0.0
		var hst := "death" if p_dead else ("hurt" if float(p["hit_flash"]) > 0.0 else ("dash" if charging else ("attack" if float(p["atk_anim"]) > 0.0 else ("move" if moving else "idle"))))
		var ht := float(game._death_t) if p_dead else (maxf(0.0, float(p["atk_dur"]) - float(p["atk_anim"])) if hst == "attack" else pat)
		var h_sc := Vector2.ONE if p_dead else (Vector2(1.10, 0.92) if charging else Vector2(1.0 - prec * 0.011, 1.0 + prec * 0.008))
		if game._combo.is_overdrive():
			CombatJuice.draw_overdrive_aura(self, mech_p, 34.0, now)
		SpriteAtlas.draw_entity_state(self, "hero_mech", hst, ht, mech_p + Vector2(0.0, 0.0 if p_dead else -m_bob), 76.0, flip_mech, 0.0, h_sc, Color.WHITE if p_dead else hmod, false, Transform2D.IDENTITY, p_dead)

		for ca in game._chain_arcs:
			var ca_a := clampf(float(ca["life"]) / float(ca["max"]), 0.0, 1.0)
			var cp1 := Vector2(float(ca["x1"]), float(ca["y1"])); var cp2 := Vector2(float(ca["x2"]), float(ca["y2"]))
			var cm := cp1.lerp(cp2, 0.5) + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
			draw_line(cp1, cm, Color(0.22, 0.74, 0.97, 0.88 * ca_a), 3.4 * ca_a)
			draw_line(cm, cp2, Color(0.22, 0.74, 0.97, 0.88 * ca_a), 3.4 * ca_a)
			draw_line(cp1, cm, Color(1, 1, 1, 0.95 * ca_a), 1.3 * ca_a)
			draw_line(cm, cp2, Color(1, 1, 1, 0.95 * ca_a), 1.3 * ca_a)

		# Separate live VFX layers: spinning shell casings + multi-stage fire plumes!
		for sp in game._shell_sparks:
			SpriteAtlas.draw_shell_spark(self, Vector2(float(sp["x"]), float(sp["y"])), float(sp["a"]), float(sp["life"]) / float(sp["max"]), sp["col"])
		for mf in game._muzzle_flashes:
			var prog := clampf(float(mf["life"]) / float(mf["max"]), 0.0, 1.0)
			SpriteAtlas.draw_muzzle_plume(self, Vector2(float(mf["x"]), float(mf["y"])), float(mf["a"]), prog, float(mf["s"]), mf["outer"], mf["mid"], mf["core"], str(mf["style"]))
		for exv in game._explosions:
			var eprog := 1.0 - clampf(float(exv["life"]) / float(exv["max"]), 0.0, 1.0)
			SpriteAtlas.draw_explosion_vfx(self, Vector2(float(exv["x"]), float(exv["y"])), float(exv["size"]), eprog, float(exv["rot"]))

		for b in game._bullets:
			var bp := Vector2(float(b["x"]), float(b["y"]))
			draw_circle(bp, 9.5, COL_ORANGE_GLOW)
			draw_circle(bp, 5.0, COL_STUN)
		for m in game._magma_bolts:
			var mp := Vector2(float(m["x"]), float(m["y"]))
			var mc: Color = m["col"]
			draw_circle(mp, float(m["r"]) * 1.8, Color(mc.r, mc.g, mc.b, 0.30))
			draw_circle(mp, float(m["r"]), mc)
			draw_circle(mp, float(m["r"]) * 0.45, Color.WHITE)

		game._events.render(self, now)
		game._relics.render(self, ppos, now)
		game._fx.render(self, bounds)

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec, 62.0)
		for e in game._enemies:
			var etype := str(e["type"])
			if etype != "crucible" and not (etype == "boss" and game._boss_exposed): continue
			var sp: Vector2 = game._cam.world_to_screen(Vector2(float(e["x"]), float(e["y"])), size)
			if sp.x >= 28 and sp.x <= size.x - 28 and sp.y >= 28 and sp.y <= size.y - 28: continue
			var c := size * 0.5; var dir := (sp - c).normalized()
			var cp := Vector2(clampf(c.x + dir.x * (size.x * 0.44), 44.0, size.x - 44.0), clampf(c.y + dir.y * (size.y * 0.40), 92.0, size.y - 52.0))
			draw_circle(cp, 8.0, Color("#f97316") if etype == "crucible" else Color("#ef4444"))
			draw_circle(cp, 3.5, Color.WHITE)

class _RadarDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var sx := (size.x - 10.0) / ARENA_W
		var sy := (size.y - 10.0) / ARENA_H
		var ox := size.x * 0.5; var oy := size.y * 0.5
		for sl: Rect2 in game._sluices:
			draw_rect(Rect2(ox + sl.position.x * sx, oy + sl.position.y * sy, maxf(2.0, sl.size.x * sx), maxf(2.0, sl.size.y * sy)), Color(0.92, 0.30, 0.06, 0.55))
		for w: Rect2 in game._walls:
			draw_rect(Rect2(ox + w.position.x * sx, oy + w.position.y * sy, maxf(2.0, w.size.x * sx), maxf(2.0, w.size.y * sy)), Color(0.55, 0.42, 0.36, 0.88))
		for e in game._enemies:
			var et := str(e["type"])
			var ep := Vector2(ox + float(e["x"]) * sx, oy + float(e["y"]) * sy)
			var col := Color("#ef4444") if et == "boss" else (Color("#f97316") if et == "crucible" else Color("#fde047"))
			draw_circle(ep, 4.2 if et == "boss" else (3.4 if et == "crucible" else 2.0), col)
		var pp := Vector2(ox + float(game._player["x"]) * sx, oy + float(game._player["y"]) * sy)
		draw_circle(pp, 3.0, Color.WHITE)
