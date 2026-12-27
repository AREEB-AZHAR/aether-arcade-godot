extends Node2D
## Sky-Forge: Aether Dreadnought — 4th Realm (Arcade Steampunk Airship Boss-Rush).
## Custom pixel-art sprites (hero_skyship, enemy_skydrone, boss_dreadnought),
## 360-degree cloud-sea free-flight, Graze-to-Charge Aether Nova, 3 Escort Frigates + Dreadnought Boss.

signal victory_triggered(elapsed_ms: int, subtitle: String)
signal run_failed(stats: Dictionary)
signal portal_entered(elapsed_ms: int)
signal exit_requested

const ARENA_W: float = 2200.0
const ARENA_H: float = 1480.0
const HALF_W: float = ARENA_W * 0.5
const HALF_H: float = ARENA_H * 0.5
const MAX_BULLET_RANGE: float = 760.0

var gauntlet_mode: bool = false
var auto_start: bool = false
var _portal_active: bool = false
var _portal_pos: Vector2 = Vector2.ZERO
var _portal_entered_flag: bool = false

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
var _muzzle_flashes: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _shell_sparks: Array[Dictionary] = []
var _chain_arcs: Array[Dictionary] = []
var _barrels: Array[Dictionary] = []
var _walls: Array[Rect2] = []
var _wall_caps: Array[Vector2] = []
var _dock_pads: Array[Rect2] = []
var _hazards: Array[Dictionary] = []
var _fever_timer: float = 0.0
var _boss_p2_warned: bool = false
var _bullets: Array[Dictionary] = []
var _enemy_orbs: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _radar_accum: float = 0.0
var _boost_buf: float = 0.0
var _nova_buf: float = 0.0

var _started: bool = false
var _over: bool = false
var _drafting: bool = false
var _kills: int = 0
var _sparks: int = 0
var _boon_modal: BoonDraftModal
var _shell_paused: bool = false
var _victory_slow_mo: bool = false
var _slow_mo_timer: float = 0.0
var _slow_mo_scale: float = 1.0
var _hitstop_timer: float = 0.0
var _run_elapsed: float = 0.0
var _now_sec: float = 0.0
var _last_wall_msec: int = 0
var _mouse_firing: bool = false
var _frigates_destroyed: int = 0
var _boss_exposed: bool = false

var _bg_canvas: _BgDraw
var _world_node: Node2D
var _tile_draw: _TileDraw
var _world_draw: _WorldDraw
var _radar_draw: _RadarDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _modal_root: ColorRect
var _modal_card: PanelContainer
var _modal_title: Label
var _modal_sub: Label
var _modal_cta: Button
var _hp_bar: ProgressBar
var _nova_bar: ProgressBar
var _boost_bar: ProgressBar
var _obj_lbl: Label
var _boss_hp_wrap: PanelContainer
var _boss_hp_bar: ProgressBar
var _hud_last_state: int = -1

func _ready() -> void:
	_seed_clouds()
	_setup_layers()
	_build_hud()
	_seed_world()
	if auto_start:
		restart_run()
	else:
		_show_intro_modal()

func _seed_clouds() -> void:
	_clouds.clear()
	for i in range(28):
		_clouds.append({
			"x": randf_range(-HALF_W - 200.0, HALF_W + 200.0),
			"y": randf_range(-HALF_H - 200.0, HALF_H + 200.0),
			"w": randf_range(120.0, 280.0),
			"h": randf_range(44.0, 96.0),
			"depth": 0.25 + float(i % 3) * 0.22,
			"spd": randf_range(10.0, 26.0),
			"alpha": randf_range(0.08, 0.20),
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

func _seed_world(keep_build: bool = false) -> void:
	_bullets.clear(); _enemy_orbs.clear(); _enemies.clear()
	_muzzle_flashes.clear(); _explosions.clear(); _shell_sparks.clear(); _chain_arcs.clear()
	_barrels.clear(); _walls.clear(); _wall_caps.clear(); _dock_pads.clear()
	_hazards.clear(); _fever_timer = 0.0; _boss_p2_warned = false
	_radar_accum = 0.0; _boost_buf = 0.0; _nova_buf = 0.0
	_fx.clear(); _orbs.clear(); _pulse.clear()

	# Aether Archipelago: 5 Brass Sky-Dock Landing Pads + 4 Mid-Sky Bastion Cover Walls (wide centerline & slipstreams clear!)
	_dock_pads = [
		Rect2(-716.0, -96.0, 192.0, 192.0),   # West Interceptor Launch Pad
		Rect2(-216.0, -516.0, 192.0, 192.0),  # NW Frigate Dock
		Rect2(-176.0, 324.0, 192.0, 192.0),   # SW Frigate Dock
		Rect2(324.0, -436.0, 192.0, 192.0),   # NE Frigate Dock
		Rect2(564.0, -160.0, 224.0, 320.0),   # East Dreadnought Flagship Dock
	]
	_walls = [
		Rect2(-380.0, -148.0, 44.0, 96.0),
		Rect2(-380.0, 52.0, 44.0, 96.0),
		Rect2(240.0, -156.0, 44.0, 108.0),
		Rect2(240.0, 48.0, 44.0, 108.0),
	]
	for w in _walls:
		_wall_caps.append(w.position)
		_wall_caps.append(Vector2(w.end.x - 32.0, w.end.y - 32.0))
	if not keep_build:
		_combo.reset(); _boons.reset(); _relics.reset(); _events.reset_full(); _last_stand.reset()
		_kills = 0; _sparks = 0; _run_elapsed = 0.0
	_over = false; _drafting = false; _victory_slow_mo = false
	if _boon_modal != null: _boon_modal.visible = false
	_slow_mo_timer = 0.0; _hitstop_timer = 0.0
	_last_wall_msec = 0
	_frigates_destroyed = 0; _boss_exposed = false; _hud_last_state = -1

	var prev_hp := float(_player.get("hp", 100.0))
	var prev_max := float(_player.get("max_hp", 100.0))
	var start_hp := minf(prev_max, prev_hp + prev_max * 0.40) if keep_build else 100.0
	var start_max := prev_max if keep_build else 100.0
	_player = {
		"x": -620.0, "y": 0.0, "prev_x": -620.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "angle": 0.0, "aim_x": 1.0, "aim_y": 0.0,
		"hp": start_hp, "max_hp": start_max,
		"nova": 35.0, "max_nova": 100.0,
		"fire_cd": 0.0, "boost_timer": 0.0, "boost_cd": 0.0,
		"invuln": 0.6 if keep_build else 0.0, "hit_flash": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.14,
	}
	_cam.snap_to(-620.0, 0.0)

	var hp_m := _events.get_enemy_hp_mult(false)
	var boss_hp_m := _events.get_enemy_hp_mult(true)
	var el_b := _events.get_elite_chance_bonus()
	# 3 Escort Sky-Frigates + Drone Wings
	var frig_pos := [Vector2(-120.0, -420.0), Vector2(-80.0, 420.0), Vector2(420.0, -340.0)]
	for i in range(frig_pos.size()):
		var fp: Vector2 = frig_pos[i]
		_enemies.append({
			"type": "frigate", "x": fp.x, "y": fp.y, "vx": 0.0, "vy": 0.0,
			"hp": roundf(220.0 * boss_hp_m), "max_hp": roundf(220.0 * boss_hp_m), "r": 34.0, "angle": PI,
			"fire_cd": 0.9 + float(i) * 0.3, "detect_range": 660.0, "alerted": false,
			"hit_flash": 0.0, "phase_t": float(i) * 1.4,
			"recoil": 0.0, "anim_t": float(i) * 0.7, "atk_anim": 0.0, "atk_dur": 0.24,
		})
		for d in range(2):
			var off := Vector2(cos(float(d) * PI + 0.6) * 85.0, sin(float(d) * PI + 0.6) * 85.0)
			var dr_e := {
				"type": "drone", "x": fp.x + off.x, "y": fp.y + off.y, "vx": 0.0, "vy": 0.0,
				"hp": roundf(72.0 * hp_m), "max_hp": roundf(72.0 * hp_m), "r": 22.0, "angle": PI,
				"fire_cd": 1.1 + float(d) * 0.45, "detect_range": 560.0, "alerted": false,
				"hit_flash": 0.0, "phase_t": float(i * 2 + d),
				"recoil": 0.0, "anim_t": float(i * 2 + d) * 0.45, "atk_anim": 0.0, "atk_dur": 0.20,
			}
			EnemyAI.roll_elite(dr_e, 0.40 + el_b)
			_enemies.append(dr_e)

	# The Aether Dreadnought Boss (East Sky-Dock)
	_enemies.append({
		"type": "boss", "x": 660.0, "y": 0.0, "vx": 0.0, "vy": 0.0,
		"hp": roundf(960.0 * boss_hp_m), "max_hp": roundf(960.0 * boss_hp_m), "r": 64.0, "angle": PI,
		"fire_cd": 1.2, "volley_idx": 0, "detect_range": 860.0, "alerted": false,
		"hit_flash": 0.0, "phase_t": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.28,
	})
	# 6 Floating Explosive Aether Fuel Canisters (chain-detonate enemy squadrons!)
	for bp: Vector2 in [Vector2(-240.0, -290.0), Vector2(-210.0, 290.0), Vector2(140.0, -260.0), Vector2(150.0, 260.0), Vector2(460.0, -180.0), Vector2(460.0, 180.0)]:
		_barrels.append({"x": bp.x, "y": bp.y, "r": 18.0, "hp": 22.0, "flash": 0.0})
	_update_hud()

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true
	if not auto_start and not gauntlet_mode and _boon_modal != null:
		_open_boon_draft("SKY-FORGE BLESSING", "Pick your starting Boon — pair tags for a Duo Evolution!")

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
		_player["max_hp"] = maxf(65.0, roundf(float(_player["max_hp"]) * 0.85))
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
		"boost":
			if pressed:
				_trigger_boost()
		"nova":
			if pressed:
				_trigger_nova()

func _apply_touch_auto_aim() -> void:
	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x
		_player["aim_y"] = SettingsStore.touch_aim.y
		return
	if not SettingsStore.aim_assist:
		return
	var vs := get_viewport().get_visible_rect().size
	var eb := _cam.get_visible_bounds(vs, 40.0)
	var cands: Array[Dictionary] = []
	for e in _enemies:
		if eb.has_point(Vector2(float(e["x"]), float(e["y"]))):
			cands.append(e)
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), cands, 580.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x; _player["aim_y"] = dv.y

func _trigger_boost() -> void:
	if float(_player["boost_cd"]) > 0.0:
		_boost_buf = 0.14
		return
	_boost_buf = 0.0
	var mv := SettingsStore.get_move_vector("sky-forge")
	var dir := mv.normalized() if mv.length() > 0.15 else Vector2(float(_player["aim_x"]), float(_player["aim_y"])).normalized()
	_player["vx"] = dir.x * 740.0
	_player["vy"] = dir.y * 740.0
	_player["boost_timer"] = 0.20
	_player["boost_cd"] = 0.95
	AudioFX.play("dash_whoosh", 1.1, -2.0)
	_player["invuln"] = maxf(float(_player["invuln"]), 0.28)
	_cam.add_shake(5.5)
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 56.0, Color("#38bdf8"), 0.24, 3.0)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#7dd3fc"), 14, 210.0)
	_boons.trigger_dash_nova(Vector2(float(_player["x"]), float(_player["y"])), _enemies, _enemy_orbs, _fx, func(te: Dictionary, td: float) -> void:
		if str(te["type"]) != "boss" or _boss_exposed:
			_damage_enemy(te, td, true, true)
	)
	var p1 := Vector2(float(_player["x"]), float(_player["y"]))
	_relics.on_dash(p1, p1 + dir * 155.0, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		if str(te["type"]) != "boss" or _boss_exposed:
			_damage_enemy(te, td, true, true)
	)
	CombatJuice.trigger_haptic("dash")

func _trigger_nova() -> void:
	if float(_player["nova"]) < 100.0:
		if float(_player["nova"]) >= 94.0:
			_nova_buf = 0.14
		else:
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 34.0, "NOVA %d%%" % int(floorf(float(_player["nova"]))), Color("#c084fc"), 0.9)
		return
	_nova_buf = 0.0
	_player["nova"] = 0.0
	var px := float(_player["x"]); var py := float(_player["y"])
	_relics.on_ability(Vector2(px, py), _enemies, _fx)
	# Vaporize enemy plasma orbs (Graze Fever doubles radius & grants brief slow-mo!)
	var fever_on := _fever_timer > 0.0
	var blast_r := 520.0 if fever_on else 340.0
	if fever_on:
		_slow_mo_timer = maxf(_slow_mo_timer, 0.35); _slow_mo_scale = 0.45
	AudioFX.play("crit_shatter", 0.92 if fever_on else 1.05, 1.5)
	var cleared := 0
	var i := _enemy_orbs.size() - 1
	while i >= 0:
		var o := _enemy_orbs[i]
		if Vector2(float(o["x"]) - px, float(o["y"]) - py).length() <= blast_r:
			_fx.spawn_burst(float(o["x"]), float(o["y"]), Color("#fde68a"), 5, 110.0)
			_enemy_orbs.remove_at(i)
			cleared += 1
		i -= 1
	# Fire 10-way piercing Solar Volley
	var base_a := atan2(float(_player["aim_y"]), float(_player["aim_x"]))
	for k in range(10):
		var a := base_a + float(k) * (TAU / 10.0)
		_bullets.append({
			"x": px + cos(a) * 24.0, "y": py + sin(a) * 24.0,
			"sx": px, "sy": py, "vx": cos(a) * 860.0, "vy": sin(a) * 860.0,
			"dmg": 52.0, "pierce": true, "col": Color("#fde047"), "r": 7.5, "life": 0.95,
		})
	_player["recoil"] = 8.5
	_player["atk_anim"] = 0.24
	_player["atk_dur"] = 0.24
	for fk in range(6):
		var fa := base_a + float(fk) * (TAU / 6.0)
		_muzzle_flashes.append({
			"x": px + cos(fa) * 28.0, "y": py + sin(fa) * 28.0,
			"vx": cos(fa) * 90.0, "vy": sin(fa) * 90.0,
			"a": fa, "life": 0.26, "max": 0.26, "s": 1.25, "style": "solar",
			"outer": Color("#f43f5e"), "mid": Color("#fde047"), "core": Color.WHITE,
		})
	_cam.add_shake(14.0)
	_pulse.trigger(Color("#f43f5e"), 0.34, 0.28)
	_fx.spawn_ring(px, py, 340.0, Color("#f43f5e"), 0.42, 5.5)
	_fx.spawn_ring(px, py, 200.0, Color("#fde047"), 0.34, 4.0)
	_fx.spawn_text(px, py - 42.0, "AETHER NOVA! (%d CLEARED)" % cleared if cleared > 0 else "AETHER NOVA!", Color("#fde047"), 1.25)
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
			_trigger_nova()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ks := SettingsStore.keycode_to_key_string((event as InputEventKey).keycode)
		if ks == SettingsStore.get_keybind("sky-forge", "boost") or (event as InputEventKey).keycode == KEY_SPACE:
			_trigger_boost()
		elif ks == SettingsStore.get_keybind("sky-forge", "nova"):
			_trigger_nova()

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
	_player["boost_cd"] = maxf(0.0, float(_player["boost_cd"]) - dt * _relics.get_cd_rate_mult())
	_boost_buf = maxf(0.0, _boost_buf - dt)
	_nova_buf = maxf(0.0, _nova_buf - dt)
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["atk_anim"] = maxf(0.0, float(_player["atk_anim"]) - dt)
	_player["recoil"] = maxf(0.0, float(_player["recoil"]) - dt * 36.0)
	_player["anim_t"] = float(_player["anim_t"]) + dt
	_player["nova"] = minf(100.0, float(_player["nova"]) + dt * 4.5 * _relics.get_cd_rate_mult())
	if _boost_buf > 0.0 and float(_player["boost_cd"]) <= 0.0:
		_trigger_boost()
	if _nova_buf > 0.0 and float(_player["nova"]) >= 100.0:
		_trigger_nova()

	# Aim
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

	# Flight physics
	var mv := SettingsStore.get_move_vector("sky-forge")
	if float(_player["boost_timer"]) > 0.0:
		_player["boost_timer"] = float(_player["boost_timer"]) - dt
	else:
		var in_slip := (absf(float(_player["y"]) + 210.0) < 34.0 or absf(float(_player["y"]) - 210.0) < 34.0)
		var spd := 330.0 * _combo.get_speed_mult() * _boons.get_speed_mult() * (1.30 if in_slip else 1.0)
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * 10.0))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * 10.0))
	var nx_p := clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 48.0, HALF_W - 48.0)
	var ny_p := clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 48.0, HALF_H - 48.0)
	var pw_res := AetherPhysics.resolve_circle_rects(Vector2(nx_p, ny_p), 20.0, _walls)
	_player["x"] = pw_res.x
	_player["y"] = pw_res.y

	# Twin Aether Autocannons
	if (_mouse_firing or SettingsStore.touch_shoot_held) and float(_player["fire_cd"]) <= 0.0 and not _over:
		_player["fire_cd"] = 0.135 / _combo.get_fire_rate_mult()
		AudioFX.play("shoot_cannon", randf_range(0.94, 1.08), -3.5, 65)
		_player["atk_anim"] = 0.14
		_player["atk_dur"] = 0.14
		_player["recoil"] = 4.6
		var a := float(_player["angle"])
		var fwd := Vector2(cos(a), sin(a))
		var side := Vector2(-fwd.y, fwd.x)
		var px := float(_player["x"]); var py := float(_player["y"])
		var echo_shot := _boons.next_attack_is_echo()
		var pierce_on := _combo.is_overdrive() or _boons.has_evo("storm_engine")
		for sgn: float in [-1.0, 1.0]:
			var bx := px + fwd.x * 26.0 + side.x * sgn * 11.0
			var by := py + fwd.y * 26.0 + side.y * sgn * 11.0
			_bullets.append({
				"x": bx, "y": by, "sx": bx, "sy": by,
				"vx": fwd.x * 920.0, "vy": fwd.y * 920.0,
				"dmg": roundf(18.0 * _combo.get_damage_mult()), "pierce": pierce_on,
				"col": Color("#fde047") if pierce_on else Color("#38bdf8"), "r": 4.8, "life": 0.85,
			})
		if echo_shot:
			_bullets.append({
				"x": px + fwd.x * 30.0, "y": py + fwd.y * 30.0, "sx": px, "sy": py,
				"vx": fwd.x * 1140.0, "vy": fwd.y * 1140.0,
				"dmg": roundf(28.0 * _combo.get_damage_mult()), "pierce": true,
				"col": Color("#a855f7"), "r": 6.4, "life": 0.90,
			})
		for sgn2: float in [-1.0, 1.0]:
			var bx2 := px + fwd.x * 26.0 + side.x * sgn2 * 11.0
			var by2 := py + fwd.y * 26.0 + side.y * sgn2 * 11.0
			_muzzle_flashes.append({
				"x": bx2 + fwd.x * 3.0, "y": by2 + fwd.y * 3.0,
				"vx": fwd.x * 80.0, "vy": fwd.y * 80.0,
				"a": a, "life": 0.13, "max": 0.13, "s": 0.72, "style": "plasma",
				"outer": Color("#0ea5e9"), "mid": Color("#7dd3fc"), "core": Color.WHITE,
			})
			var eject_a := a + sgn2 * (PI * 0.62) + randf_range(-0.22, 0.22)
			_shell_sparks.append({
				"x": px + side.x * sgn2 * 12.0, "y": py + side.y * sgn2 * 12.0,
				"vx": cos(eject_a) * randf_range(90.0, 150.0), "vy": sin(eject_a) * randf_range(90.0, 150.0),
				"a": randf() * TAU, "spin": randf_range(-16.0, 16.0),
				"life": 0.28, "max": 0.28, "col": Color("#fde68a"),
			})
		_fx.spawn_directional_sparks(px + fwd.x * 26.0, py + fwd.y * 26.0, a, 0.45, Color("#7dd3fc"), 3, 140.0)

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
			sp["a"] = float(sp["a"]) + float(sp["spin"]) * dt
		sp_i -= 1
	var ex_i := _explosions.size() - 1
	while ex_i >= 0:
		_explosions[ex_i]["life"] = float(_explosions[ex_i]["life"]) - dt
		if float(_explosions[ex_i]["life"]) <= 0.0:
			_explosions.remove_at(ex_i)
		ex_i -= 1

	var ca_i := _chain_arcs.size() - 1
	while ca_i >= 0:
		_chain_arcs[ca_i]["life"] = float(_chain_arcs[ca_i]["life"]) - dt
		if float(_chain_arcs[ca_i]["life"]) <= 0.0:
			_chain_arcs.remove_at(ca_i)
		ca_i -= 1
	_update_bullets(dt, tight)
	_update_enemy_orbs(dt)
	_update_hazards(dt)
	_update_enemies(dt)
	if _fever_timer > 0.0:
		_fever_timer = maxf(0.0, _fever_timer - dt)
	for br in _barrels:
		if float(br["flash"]) > 0.0:
			br["flash"] = maxf(0.0, float(br["flash"]) - dt)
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
				var ae := {
					"type": "drone", "x": ap.x + cos(aa) * 140.0, "y": ap.y + sin(aa) * 140.0, "vx": 0.0, "vy": 0.0,
					"hp": roundf(78.0 * hp_m), "max_hp": roundf(78.0 * hp_m), "r": 22.0, "angle": PI,
					"fire_cd": 0.9, "detect_range": 900.0, "alerted": true, "hit_flash": 0.0, "phase_t": float(k),
					"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.20,
				}
				EnemyAI.roll_elite(ae, 1.0)
				_enemies.append(ae)
		, func() -> void:
			_sparks += 85
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + 20.0)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("☠ CURSE CONQUERED!", "Claim your free Bonus Synergy Boon + 85 Sparks!")
		)
		var dp := _events.update_dual_portals(dt, p_vec)
		if dp == "extract":
			_over = true; _victory_slow_mo = true; _slow_mo_timer = 1.1; _slow_mo_scale = 0.25
			var ltxt := (" (Loop %d Cleared!)" % _events.loop_level) if _events.loop_level > 0 else ""
			victory_triggered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))), "3 Escort Frigates & Aether Dreadnought shattered" + ltxt)
			return
		elif dp == "loop":
			_events.reset_for_loop(maxi(60, _sparks + _frigates_destroyed * 18))
			_sparks = 0
			_seed_world(true)
			_pulse.trigger(Color("#f43f5e"), 0.42, 0.35)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 54.0, "☠ LOOP %d (%dx SPARKS) — BUILD KEPT!" % [_events.loop_level, _events.get_loop_mult()], Color("#fda4af"), 1.38)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("☠ LOOP %d ASCENSION" % _events.loop_level, "Build kept! Draft another Boon for %dx Sparks!" % _events.get_loop_mult())
			return
	if _portal_active and not _portal_entered_flag:
		if Vector2(float(_player["x"]) - _portal_pos.x, float(_player["y"]) - _portal_pos.y).length() <= 52.0:
			_portal_entered_flag = true
			_over = true
			_pulse.trigger(Color("#14b8a6"), 0.45, 0.35)
			portal_entered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))))
			return
	_combo.update(dt)
	_pulse.update(dt)
	_fx.update(dt)
	_orbs.update(dt, float(_player["x"]), float(_player["y"]), 2400.0 if _combo.is_overdrive() else 165.0, 30.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(v))
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 24.0, "+%d HULL" % v, Color("#fb7185"), 0.9)
		elif k == "mana":
			_player["nova"] = minf(100.0, float(_player["nova"]) + float(v))
	)
	_cam.follow(float(_player["x"]), float(_player["y"]), float(_player["aim_x"]), float(_player["aim_y"]), 64.0, dt, 7.5)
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
		var nx := float(b["x"]) + float(b["vx"]) * dt
		var ny := float(b["y"]) + float(b["vy"]) * dt
		b["x"] = nx; b["y"] = ny
		var hit_wall := false
		for w in _walls:
			if w.has_point(Vector2(nx, ny)):
				_fx.spawn_burst(nx, ny, Color("#fbbf24"), 4, 85.0)
				hit_wall = true; break
		if hit_wall or Vector2(nx - float(b["sx"]), ny - float(b["sy"])).length() > MAX_BULLET_RANGE or not tight.has_point(Vector2(nx, ny)):
			_bullets.remove_at(i); i -= 1; continue
		var hit := false
		for br in _barrels.duplicate():
			if not _barrels.has(br): continue
			var brr := float(br["r"]) + float(b["r"])
			if Vector2(nx - float(br["x"]), ny - float(br["y"])).length_squared() <= brr * brr:
				br["hp"] = float(br["hp"]) - float(b["dmg"]); br["flash"] = 0.09
				if float(br["hp"]) <= 0.0:
					_detonate_canister(br)
				hit = true; break
		if hit:
			if i < _bullets.size() and _bullets[i] == b: _bullets.remove_at(i)
			i -= 1; continue
		for e in _enemies.duplicate():
			if not _enemies.has(e): continue
			var er := float(e["r"]) + float(b["r"])
			if Vector2(nx - float(e["x"]), ny - float(e["y"])).length_squared() <= er * er:
				if str(e["type"]) == "boss" and not _boss_exposed:
					_fx.spawn_burst(nx, ny, Color("#c084fc"), 5, 110.0)
					_fx.spawn_text(nx, ny - 18.0, "SHIELDED — DESTROY FRIGATES!", Color("#c084fc"), 0.85)
				else:
					_damage_enemy(e, float(b["dmg"]))
				if not bool(b["pierce"]):
					hit = true; break
		if _over or _bullets.is_empty(): return
		if hit and i < _bullets.size() and _bullets[i] == b:
			_bullets.remove_at(i)
		i -= 1

func _update_enemy_orbs(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var i := _enemy_orbs.size() - 1
	while i >= 0:
		if _over or _enemy_orbs.is_empty(): return
		if i >= _enemy_orbs.size(): i = _enemy_orbs.size() - 1; continue
		var o := _enemy_orbs[i]
		o["life"] = float(o["life"]) - dt
		if float(o["life"]) <= 0.0:
			_enemy_orbs.remove_at(i); i -= 1; continue
		o["x"] = float(o["x"]) + float(o["vx"]) * dt
		o["y"] = float(o["y"]) + float(o["vy"]) * dt
		var hit_ow := false
		for w in _walls:
			if w.has_point(Vector2(float(o["x"]), float(o["y"]))):
				hit_ow = true; break
		if hit_ow:
			_enemy_orbs.remove_at(i); i -= 1; continue
		var d := Vector2(float(o["x"]) - px, float(o["y"]) - py).length()
		if d < float(o["r"]) + 15.0:
			if float(_player["invuln"]) <= 0.0 and float(_player["boost_timer"]) <= 0.0:
				_damage_player(float(o["dmg"]))
				if i < _enemy_orbs.size() and _enemy_orbs[i] == o: _enemy_orbs.remove_at(i)
				if _over: return
		elif d < 62.0 and not bool(o.get("grazed", false)):
			o["grazed"] = true
			_player["nova"] = minf(100.0, float(_player["nova"]) + 10.0)
			_fever_timer = 4.0
			_combo.extend_timer(0.8)
			AudioFX.play("graze_spark", clampf(0.95 + float(_player["nova"]) * 0.008, 0.9, 1.8), -3.0, 55)
			_fx.spawn_burst(px, py, Color("#38bdf8"), 5, 105.0)
			_fx.spawn_text(px, py - 24.0, "GRAZE +10", Color("#7dd3fc"), 0.85)
			_relics.on_graze_spark(Vector2(px, py), _enemies, _fx, func(te: Dictionary, td: float) -> void:
				if str(te["type"]) != "boss" or _boss_exposed:
					_damage_enemy(te, td, true, true)
			)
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
		var b_rate := 1.24 if (enraged_b and (str(e["type"]) == "boss" or str(e["type"]) == "frigate")) else 1.0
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
		var etype := str(e["type"])
		var ta := atan2(dy, dx)
		e["angle"] = ta
		if etype == "drone":
			var sep := EnemyAI.compute_separation(e, _enemies, 72.0, 130.0)
			var desired := 210.0
			var spd := 155.0 if dist > desired else -60.0
			var flank := 1.0 if int(float(e["phase_t"])) % 2 == 0 else -1.0
			var nx_d := clampf(float(e["x"]) + (cos(ta) * spd + cos(ta + PI * 0.5 * flank) * 95.0 + sep.x) * dt, -HALF_W + 30.0, HALF_W - 30.0)
			var ny_d := clampf(float(e["y"]) + (sin(ta) * spd + sin(ta + PI * 0.5 * flank) * 95.0 + sep.y) * dt, -HALF_H + 30.0, HALF_H - 30.0)
			var dw_res := AetherPhysics.resolve_circle_rects(Vector2(nx_d, ny_d), float(e["r"]), _walls)
			e["x"] = dw_res.x
			e["y"] = dw_res.y
			if float(e["fire_cd"]) <= 0.0 and dist < 520.0:
				e["fire_cd"] = 1.45
				e["atk_anim"] = 0.20; e["atk_dur"] = 0.20; e["recoil"] = 4.0
				var ex := float(e["x"]); var ey := float(e["y"])
				var ldir := EnemyAI.lead_aim_dir(Vector2(ex, ey), Vector2(px, py), Vector2(float(_player["vx"]), float(_player["vy"])), 320.0, 0.50)
				var la := ldir.angle()
				_enemy_orbs.append({"x": ex + cos(la) * 20.0, "y": ey + sin(la) * 20.0, "vx": ldir.x * 320.0, "vy": ldir.y * 320.0, "r": 7.5, "dmg": 12.0, "life": 2.4, "col": Color("#f43f5e")})
				_muzzle_flashes.append({
					"x": ex + cos(la) * 24.0, "y": ey + sin(la) * 24.0, "vx": ldir.x * 50.0, "vy": ldir.y * 50.0,
					"a": la, "life": 0.16, "max": 0.16, "s": 0.72, "style": "plasma",
					"outer": Color("#f43f5e"), "mid": Color("#fda4af"), "core": Color.WHITE,
				})
		elif etype == "frigate":
			e["y"] = clampf(float(e["y"]) + sin(float(e["phase_t"]) * 1.3) * 58.0 * dt, -HALF_H + 120.0, HALF_H - 120.0)
			if float(e["fire_cd"]) <= 0.0 and dist < 640.0:
				e["fire_cd"] = 1.65
				e["atk_anim"] = 0.24; e["atk_dur"] = 0.24; e["recoil"] = 5.5
				var ex := float(e["x"]); var ey := float(e["y"])
				for k in [-1, 0, 1]:
					var ba := ta + float(k) * 0.24
					_enemy_orbs.append({"x": ex + cos(ba) * 28.0, "y": ey + sin(ba) * 28.0, "vx": cos(ba) * 300.0, "vy": sin(ba) * 300.0, "r": 8.5, "dmg": 15.0, "life": 2.6, "col": Color("#fb923c")})
				_muzzle_flashes.append({
					"x": ex + cos(ta) * 36.0, "y": ey + sin(ta) * 36.0, "vx": cos(ta) * 55.0, "vy": sin(ta) * 55.0,
					"a": ta, "life": 0.20, "max": 0.20, "s": 0.96, "style": "fire",
					"outer": Color("#f97316"), "mid": Color("#fde047"), "core": Color.WHITE,
				})
		elif etype == "boss":
			var p2 := float(e["hp"]) < float(e["max_hp"]) * 0.5
			if p2 and not _boss_p2_warned:
				_boss_p2_warned = true
				AudioFX.play("boss_warn")
				_pulse.trigger(Color("#c084fc"), 0.36, 0.32)
				_fx.spawn_text(float(e["x"]), float(e["y"]) - 90.0, "⚠ DREADNOUGHT OVERDRIVE! ⚠", Color("#fde047"), 1.35)
			e["y"] = clampf(float(e["y"]) + sin(float(e["phase_t"]) * (1.5 if p2 else 0.9)) * (110.0 if p2 else 70.0) * dt, -420.0, 420.0)
			if float(e["fire_cd"]) <= 0.0 and dist < 840.0:
				e["fire_cd"] = 0.95 if p2 else 1.25
				e["atk_anim"] = 0.28; e["atk_dur"] = 0.28; e["recoil"] = 7.0
				var vi := int(e["volley_idx"])
				e["volley_idx"] = vi + 1
				var bx0 := float(e["x"]); var by0 := float(e["y"])
				if vi % 4 == 2:
					_hazards.append({"x1": bx0, "y1": by0, "x2": -HALF_W + 40.0, "y2": by0, "hw": 28.0, "t": 0.0, "dur": 0.95, "dmg": 22.0})
					AudioFX.play("boss_warn", 1.35, -4.0)
				if vi % 3 == 0 and _boss_exposed:
					var count := 12 if p2 else 8
					for k in range(count):
						var ba := float(e["phase_t"]) + float(k) * (TAU / float(count))
						_enemy_orbs.append({"x": bx0, "y": by0, "vx": cos(ba) * 265.0, "vy": sin(ba) * 265.0, "r": 8.5, "dmg": 16.0, "life": 3.0, "col": Color("#c084fc")})
					for fk in range(4):
						var fa := float(e["phase_t"]) + float(fk) * (TAU / 4.0)
						_muzzle_flashes.append({
							"x": bx0 + cos(fa) * 34.0, "y": by0 + sin(fa) * 34.0, "vx": cos(fa) * 40.0, "vy": sin(fa) * 40.0,
							"a": fa, "life": 0.26, "max": 0.26, "s": 1.32, "style": "solar",
							"outer": Color("#c084fc"), "mid": Color("#fde047"), "core": Color.WHITE,
						})
				else:
					var spread := 2 if p2 else 1
					for k in range(-spread, spread + 1):
						var ba := ta + float(k) * 0.20
						_enemy_orbs.append({"x": bx0 + cos(ta) * 58.0, "y": by0 + sin(ta) * 58.0, "vx": cos(ba) * 340.0, "vy": sin(ba) * 340.0, "r": 9.0, "dmg": 18.0, "life": 2.8, "col": Color("#f43f5e")})
					for yoff: float in [-24.0, 0.0, 24.0]:
						_muzzle_flashes.append({
							"x": bx0 + cos(ta) * 62.0, "y": by0 + sin(ta) * 44.0 + yoff, "vx": cos(ta) * 60.0, "vy": sin(ta) * 60.0,
							"a": ta, "life": 0.22, "max": 0.22, "s": 1.15, "style": "fire",
							"outer": Color("#f43f5e"), "mid": Color("#fde047"), "core": Color.WHITE,
						})

func _detonate_canister(br: Dictionary) -> void:
	if not _barrels.has(br): return
	var bx := float(br["x"]); var by := float(br["y"])
	_barrels.erase(br)
	_explosions.append({"x": bx, "y": by, "size": 195.0, "life": 0.42, "max": 0.42, "rot": randf() * TAU})
	_cam.add_shake(13.0); _hitstop_timer = 0.04
	_pulse.trigger(Color("#38bdf8"), 0.28, 0.22)
	_fx.spawn_ring(bx, by, 185.0, Color("#38bdf8"), 0.34, 4.5)
	_fx.spawn_text(bx, by - 28.0, "FUEL BLAST!", Color("#7dd3fc"), 1.3)
	AudioFX.play("barrel_boom")
	CombatJuice.trigger_haptic("crit")
	_combo.extend_timer(2.2)
	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - bx, float(e["y"]) - by).length() <= 185.0:
			if str(e["type"]) != "boss" or _boss_exposed:
				_damage_enemy(e, 100.0)
	for o in _barrels.duplicate():
		if Vector2(float(o["x"]) - bx, float(o["y"]) - by).length() <= 185.0:
			_detonate_canister(o)

func _update_hazards(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var hi := _hazards.size() - 1
	while hi >= 0:
		var hz := _hazards[hi]
		hz["t"] = float(hz["t"]) + dt
		if float(hz["t"]) >= float(hz["dur"]):
			var x1 := float(hz["x1"]); var x2 := float(hz["x2"]); var y1 := float(hz["y1"]); var hw := float(hz["hw"])
			_cam.add_shake(12.0); AudioFX.play("barrel_boom", 1.15, -3.0)
			for k in range(5):
				_explosions.append({"x": lerpf(x1, x2, float(k) / 4.0), "y": y1, "size": 110.0, "life": 0.28, "max": 0.28, "rot": randf() * TAU})
			if py >= y1 - hw and py <= y1 + hw and px >= minf(x1, x2) and px <= maxf(x1, x2) and float(_player["boost_timer"]) <= 0.0:
				_damage_player(float(hz["dmg"]))
			_hazards.remove_at(hi)
		hi -= 1

func _damage_enemy(e: Dictionary, dmg: float, is_crit: bool = false, is_heavy: bool = false) -> void:
	if not _enemies.has(e):
		return
	if EnemyAI.absorb_elite_shield(e, is_heavy):
		e["hit_flash"] = 0.10
		AudioFX.play("graze_spark", 1.15, -2.0, 50)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 12.0, "SHIELD!", Color("#38bdf8"), 0.9)
		return
	var hp_r := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	var t_r := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
	var ev := _boons.eval_damage(dmg * _relics.get_stun_bonus_mult(e), hp_r, t_r, is_crit, _last_stand.active)
	var final_dmg := float(ev["dmg"]); var crit := bool(ev["crit"])
	e["hp"] = float(e["hp"]) - final_dmg
	e["hit_flash"] = 0.12
	e["alerted"] = true
	if crit:
		var ch := _boons.get_heal_on_kill_or_crit(hp_r)
		if ch > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + ch)
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 10.0, ("CRIT %d!" if crit else "%d") % int(roundf(final_dmg)), Color("#fde047") if crit else Color("#fde68a"), 1.1 if crit else 0.95)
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
		_enemies.erase(e)
		_kills += 1
		_sparks += 60 if etype == "boss" else (24 if etype == "frigate" else (14 if aff == "swift" else 7))
		var cd_sh := _boons.get_cd_shave_on_kill()
		if cd_sh > 0.0:
			_player["boost_cd"] = float(_player["boost_cd"]) * (1.0 - cd_sh)
			_player["nova"] = minf(100.0, float(_player["nova"]) + 10.0 * cd_sh)
		var kh := _boons.get_heal_on_kill_or_crit(hp_r)
		if kh > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + kh)
		_combo.register_kill()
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
		if etype != "drone":
			AudioFX.play("barrel_boom", 0.95 if etype == "boss" else 1.12)
		_player["nova"] = minf(100.0, float(_player["nova"]) + (28.0 if etype == "frigate" else 14.0))
		_cam.add_shake(16.0 if etype == "boss" else (10.0 if etype == "frigate" else 5.0))
		_explosions.append({"x": ex, "y": ey, "size": 210.0 if etype == "boss" else (130.0 if etype == "frigate" else 88.0), "life": 0.42 if etype == "boss" else 0.30, "max": 0.42 if etype == "boss" else 0.30, "rot": randf() * TAU})
		_fx.spawn_burst(ex, ey, Color("#f43f5e"), 28 if etype == "boss" else 16, 240.0)
		_orbs.spawn(ex - 8.0, ey, "hp", 18 if (etype == "frigate" or aff == "swift") else 8)
		_orbs.spawn(ex + 8.0, ey, "mana", 16)
		if etype == "frigate":
			_frigates_destroyed += 1
			_fx.spawn_ring(ex, ey, 140.0, Color("#fbbf24"), 0.45, 5.0)
			if _frigates_destroyed >= 3:
				_boss_exposed = true
				_pulse.trigger(Color("#f43f5e"), 0.34, 0.30)
				_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 48.0, "DREADNOUGHT SHIELDS SHATTERED!", Color("#fde047"), 1.3)
			if not auto_start and not gauntlet_mode and _boon_modal != null:
				_open_boon_draft("FRIGATE %d/3 DESTROYED" % _frigates_destroyed, "Draft a Synergy Boon to crack the Dreadnought!")
		elif etype == "boss":
			_enemy_orbs.clear()
			_fx.spawn_ring(ex, ey, 240.0, Color("#f43f5e"), 0.65, 6.0)
			_fx.spawn_ring(ex, ey, 165.0, Color("#fde047"), 0.55, 5.0)
			if gauntlet_mode:
				_portal_active = true
				_portal_entered_flag = false
				_portal_pos = Vector2(ex, ey)
				_fx.spawn_text(ex, ey - 54.0, "DREADNOUGHT FALLEN — ENTER ABYSSAL RIFT!", Color("#5eead4"), 1.3)
				return
			_events.open_dual_portals(Vector2(ex, ey), HALF_W, HALF_H)
			_obj_lbl.text = "CHOOSE PORTAL: ✦ EXTRACT OR ☠ LOOP +%d!" % (_events.loop_level + 1)
			_boss_hp_wrap.visible = false
			_fx.spawn_text(ex, ey - 54.0, "DREADNOUGHT FALLEN — EXTRACT OR LOOP +%d!" % (_events.loop_level + 1), Color("#fde047"), 1.32)

func _damage_player(dmg: float) -> void:
	if _over or _victory_slow_mo or float(_player["invuln"]) > 0.0:
		return
	var taken := roundf(dmg * _boons.get_damage_taken_mult())
	_player["hp"] = maxf(0.0, float(_player["hp"]) - taken)
	_player["invuln"] = 0.62; _player["hit_flash"] = 0.14
	AudioFX.play("player_hurt", 1.0, -1.5)
	_cam.add_shake(11.0)
	_pulse.trigger(Color("#fb7185"), 0.34, 0.24)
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
			nm = "Aether Dreadnought survived with %d%% HP!" % pct
			break
	if nm.is_empty() and _frigates_destroyed < 3:
		nm = "%d more Frigate(s) to break Dreadnought shields!" % (3 - _frigates_destroyed)
	var base_sp := maxi(20, _sparks + _frigates_destroyed * 18 + _combo.best_combo * 3)
	var sp_out := _events.compute_extract_sparks(base_sp) if float(_player.get("hp", 0.0)) > 0.0 else int(_events.compute_death_sparks(base_sp)["sparks"])
	if float(_player.get("hp", 0.0)) <= 0.0 and _events.loop_level > 0:
		nm = str(_events.compute_death_sparks(base_sp)["note"])
	return {
		"progress": ("Loop %d • %d/3" % [_events.loop_level, _frigates_destroyed]) if _events.loop_level > 0 else ("%d/3 Frigates" % _frigates_destroyed if not _boss_exposed else "Boss Exposed"),
		"kills": _kills, "elapsed_sec": _run_elapsed, "best_combo": _combo.best_combo,
		"overdrives": _combo.overdrive_count, "loop_level": _events.loop_level,
		"sparks": sp_out,
		"build": _relics.append_to_build_summary(_boons.get_build_summary()), "near_miss": nm,
	}

func _build_hud() -> void:
	# Top-left vitals card
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12)
	vit.custom_minimum_size = Vector2(188, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.22), 1, 12, 12, 9))
	var vvb := VBoxContainer.new()
	vvb.add_theme_constant_override("separation", 5)
	_hp_bar = _make_bar(vvb, "HULL", Color("#f43f5e"))
	_nova_bar = _make_bar(vvb, "NOVA", Color("#c084fc"))
	_boost_bar = _make_bar(vvb, "BOOST", Color("#38bdf8"))
	vit.add_child(vvb)
	_hud_layer.add_child(vit)

	# Top-center objective pill + boss HP
	var top_c := CenterContainer.new()
	top_c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_c.offset_top = 12
	top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ovb := VBoxContainer.new()
	ovb.alignment = BoxContainer.ALIGNMENT_CENTER
	ovb.add_theme_constant_override("separation", 6)
	var op := PanelContainer.new()
	op.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.86), Color("#f43f5e"), 1, 12, 14, 6))
	_obj_lbl = AetherTheme.make_label("DESTROY ESCORT FRIGATES (0/3)", 11, Color("#fde68a"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	op.add_child(_obj_lbl)
	ovb.add_child(op)

	_boss_hp_wrap = PanelContainer.new()
	_boss_hp_wrap.visible = false
	_boss_hp_wrap.custom_minimum_size = Vector2(280, 0)
	_boss_hp_wrap.add_theme_stylebox_override("panel", AetherTheme.box(Color(18.0/255.0, 8.0/255.0, 24.0/255.0, 0.88), Color("#f43f5e"), 1, 10, 10, 6))
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 3)
	bvb.add_child(AetherTheme.make_label("AETHER DREADNOUGHT", 10, Color("#fda4af"), "black", HORIZONTAL_ALIGNMENT_CENTER))
	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.custom_minimum_size = Vector2(250, 9)
	_boss_hp_bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	_boss_hp_bar.add_theme_stylebox_override("fill", AetherTheme.box(Color("#f43f5e"), Color.TRANSPARENT, 0, 999, 0, 0))
	bvb.add_child(_boss_hp_bar)
	_boss_hp_wrap.add_child(bvb)
	ovb.add_child(_boss_hp_wrap)
	top_c.add_child(ovb)
	_hud_layer.add_child(top_c)

	# Intro/Defeat Modal
	_modal_root = ColorRect.new()
	_modal_root.color = Color(4.0/255.0, 6.0/255.0, 14.0/255.0, 0.78)
	_modal_root.visible = false
	AetherTheme.fill_parent(_modal_root)
	var mc := CenterContainer.new()
	AetherTheme.fill_parent(mc)
	var card := PanelContainer.new()
	_modal_card = card
	card.custom_minimum_size = Vector2(460, 0)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 12)
	var t_lbl := AetherTheme.make_label("SKY-FORGE: AETHER DREADNOUGHT", 22, Color("#f43f5e"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_modal_title = t_lbl
	cvb.add_child(t_lbl)
	var s_lbl := AetherTheme.make_label("", 12, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER)
	_modal_sub = s_lbl
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cvb.add_child(s_lbl)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 10)
	var cta := AetherTheme.make_button("LAUNCH INTERCEPTOR", "primary", "md")
	_modal_cta = cta
	cta.pressed.connect(restart_run)
	var mbtn := AetherTheme.make_button("← Menu", "glass", "md")
	mbtn.pressed.connect(func() -> void: exit_requested.emit())
	brow.add_child(cta); brow.add_child(mbtn)
	cvb.add_child(brow)
	card.add_child(cvb)
	mc.add_child(card)
	_modal_root.add_child(mc)
	_hud_layer.add_child(_modal_root)
	_boon_modal = BoonDraftModal.create()
	_boon_modal.boon_picked.connect(_on_boon_picked)
	_hud_layer.add_child(_boon_modal)

	# Bottom-left tactical Sky-Radar
	var rad_p := PanelContainer.new()
	rad_p.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	rad_p.offset_left = 12; rad_p.offset_bottom = -12
	rad_p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	rad_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rad_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 22.0/255.0, 0.80), Color(0.96, 0.25, 0.37, 0.35), 1, 10, 6, 6))
	_radar_draw = _RadarDraw.new(self)
	_radar_draw.custom_minimum_size = Vector2(138, 92)
	rad_p.add_child(_radar_draw)
	_hud_layer.add_child(rad_p)

func _make_bar(parent: VBoxContainer, lbl: String, col: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := AetherTheme.make_label(lbl, 9, AetherTheme.TEXT_SEC, "extrabold")
	l.custom_minimum_size = Vector2(40, 0)
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	bar.add_theme_stylebox_override("fill", AetherTheme.box(col, Color.TRANSPARENT, 0, 999, 0, 0))
	row.add_child(bar)
	parent.add_child(row)
	return bar

func _show_intro_modal() -> void:
	_show_modal("SKY-FORGE: AETHER DREADNOUGHT", Color("#f43f5e"), "Destroy 3 Escort Sky-Frigates to drop the Dreadnought's shields, graze plasma orbs to charge Aether Nova, and shatter the flagship!", "LAUNCH INTERCEPTOR")

func _show_modal(title: String, accent: Color, sub: String, cta: String) -> void:
	_modal_root.visible = true
	_modal_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent, 1, 20, 26, 22, 0.85, 28))
	_modal_title.text = title
	_modal_title.add_theme_color_override("font_color", accent)
	_modal_sub.text = sub
	_modal_cta.text = cta

func _update_hud() -> void:
	if _hp_bar == null:
		return
	_hp_bar.value = clampf(float(_player["hp"]), 0.0, 100.0)
	_nova_bar.value = clampf(float(_player["nova"]), 0.0, 100.0)
	_boost_bar.value = clampf((1.0 - float(_player["boost_cd"]) / 0.95) * 100.0, 0.0, 100.0)
	var state_id := (_frigates_destroyed * 2) + (1 if _boss_exposed else 0)
	if state_id != _hud_last_state:
		_hud_last_state = state_id
		if _boss_exposed:
			_obj_lbl.text = "SHATTER THE AETHER DREADNOUGHT!"
			_boss_hp_wrap.visible = true
		else:
			_obj_lbl.text = "DESTROY ESCORT FRIGATES (%d/3)" % _frigates_destroyed
			_boss_hp_wrap.visible = false
	if _boss_exposed:
		for e in _enemies:
			if str(e["type"]) == "boss":
				_boss_hp_bar.value = clampf((float(e["hp"]) / float(e["max_hp"])) * 100.0, 0.0, 100.0)
				break

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		SpriteAtlas.draw_parallax_backdrop(self, size, game._cam.x, game._cam.y, "skyforge", game._now_sec, Color("#0b0818"))

class _TileDraw extends Node2D:
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var now: float = game._now_sec
		# Glowing Cyan Slipstream Boost Catwalks (y = -210 & y = +210)
		for sy_l: float in [-226.0, 194.0]:
			SpriteAtlas.draw_tiled_rect(self, "skyforge", 4, 0, Rect2(-HALF_W + 32.0, sy_l, ARENA_W - 64.0, 32.0), 32.0, Color(1, 1, 1, 0.34))
		# 5 Handcrafted Brass Sky-Dock Landing Pads
		var pad_c := SpriteAtlas.get_tile_tex("skyforge", 7, 0)
		var bollard_tex := SpriteAtlas.get_tile_tex("skyforge", 2, 1)
		var beacon_tex := SpriteAtlas.get_tile_tex("skyforge", 1, 1)
		var boost_tex := SpriteAtlas.get_tile_tex("skyforge", 3, 1)
		for dp: Rect2 in game._dock_pads:
			draw_rect(dp.grow(6.0), Color(0.03, 0.04, 0.09, 0.55))
			SpriteAtlas.draw_tiled_rect(self, "skyforge", 5, 0, dp, 32.0, Color(1, 1, 1, 0.85))
			SpriteAtlas.draw_tiled_rect(self, "skyforge", 0, 0, dp.grow(-14.0), 32.0, Color(1, 1, 1, 0.94))
			if pad_c != null:
				var c := dp.get_center()
				draw_texture_rect(pad_c, Rect2(c.x - 24.0, c.y - 24.0, 48.0, 48.0), false)
			draw_rect(dp, Color(0.98, 0.75, 0.14, 0.45), false, 2.0)
			if bollard_tex != null:
				for corner in [dp.position + Vector2(6, 6), Vector2(dp.end.x - 26, dp.position.y + 6), Vector2(dp.position.x + 6, dp.end.y - 26), dp.end - Vector2(26, 26)]:
					draw_texture_rect(bollard_tex, Rect2(corner, Vector2(20, 20)), false)
		if boost_tex != null:
			for bx_r: float in [-780.0, -260.0, 260.0, 780.0]:
				for by_r: float in [-210.0, 210.0]:
					var pulse_a := 0.55 + 0.30 * sin(now * 5.0 + bx_r * 0.01)
					draw_texture_rect(boost_tex, Rect2(bx_r - 16.0, by_r - 16.0, 32.0, 32.0), false, Color(1, 1, 1, pulse_a))
		# 4 Tiled Armored Brass Bastion Cover Walls
		var cap_turret := SpriteAtlas.get_tile_tex("skyforge", 6, 0)
		for w: Rect2 in game._walls:
			draw_rect(Rect2(w.position.x + 6.0, w.position.y + 10.0, w.size.x, w.size.y), Color(0.02, 0.03, 0.08, 0.55))
			if not SpriteAtlas.draw_tiled_wall(self, "skyforge", w, Vector2i(2, 0), Vector2i(3, 0), 32.0):
				draw_rect(w, Color("#3b3026"))
			draw_rect(w, Color(0.98, 0.75, 0.14, 0.55), false, 2.0)
		if cap_turret != null:
			for cp: Vector2 in game._wall_caps:
				draw_texture_rect(cap_turret, Rect2(cp.x + 6.0, cp.y + 4.0, 32.0, 32.0), false)
		if beacon_tex != null:
			for bpos: Vector2 in [Vector2(-524.0, -96.0), Vector2(-524.0, 96.0), Vector2(564.0, -160.0), Vector2(564.0, 160.0)]:
				draw_texture_rect(beacon_tex, Rect2(bpos.x - 14.0, bpos.y - 14.0, 28.0, 28.0), false)
		# Fuel Canisters (crisp pixel tile)
		var can_tex := SpriteAtlas.get_tile_tex("skyforge", 0, 1)
		if can_tex != null:
			for br in game._barrels:
				var bp := Vector2(float(br["x"]), float(br["y"]))
				var bfl := float(br["flash"]) > 0.0
				draw_circle(bp, 22.0, Color(0.22, 0.74, 0.97, 0.22 + sin(now * 6.0 + bp.x) * 0.08))
				draw_texture_rect(can_tex, Rect2(bp.x - 18.0, bp.y - 18.0, 36.0, 36.0), false, Color(2.0, 2.0, 2.0, 1.0) if bfl else Color.WHITE)

class _RadarDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.12, 0.85))
		var sx := size.x / ARENA_W; var sy := size.y / ARENA_H
		var to_r := func(wx: float, wy: float) -> Vector2:
			return Vector2((wx + HALF_W) * sx, (wy + HALF_H) * sy)
		for dp: Rect2 in game._dock_pads:
			var p0: Vector2 = to_r.call(dp.position.x, dp.position.y)
			draw_rect(Rect2(p0, Vector2(dp.size.x * sx, dp.size.y * sy)), Color(0.98, 0.75, 0.14, 0.25))
		for w: Rect2 in game._walls:
			var p0: Vector2 = to_r.call(w.position.x, w.position.y)
			draw_rect(Rect2(p0, Vector2(maxf(2.0, w.size.x * sx), maxf(2.0, w.size.y * sy))), Color(0.65, 0.55, 0.42, 0.85))
		for e in game._enemies:
			var et := str(e["type"])
			var ep: Vector2 = to_r.call(float(e["x"]), float(e["y"]))
			if et == "boss":
				draw_circle(ep, 4.2, Color("#f43f5e") if game._boss_exposed else Color("#c084fc"))
			elif et == "frigate":
				draw_circle(ep, 3.0, Color("#fbbf24"))
			else:
				draw_circle(ep, 1.7, Color("#fb7185"))
		var pp: Vector2 = to_r.call(float(game._player["x"]), float(game._player["y"]))
		draw_circle(pp, 3.0, Color("#38bdf8"))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.22, 0.74, 0.97, 0.30), false, 1.0)

class _WorldDraw extends Node2D:
	const COL_THRUST_OUT := Color("#0ea5e9")
	const COL_THRUST_IN := Color("#e0f2fe")
	const COL_BOSS_OUT := Color("#f43f5e")
	const COL_BOSS_IN := Color("#fde68a")
	const COL_FRIGATE_MOD := Color(1.0, 0.78, 0.48, 1.0)
	const COL_FLASH := Color(2.0, 2.0, 2.0, 1.0)
	const COL_INVULN := Color(1.0, 1.0, 1.0, 0.58)
	const COL_SHIELD := Color(0.75, 0.52, 0.99, 0.72)
	const COL_HP_BG := Color(0.06, 0.09, 0.16, 0.85)
	const COL_HP_FRIG := Color("#fbbf24")
	const COL_HP_DRONE := Color("#f43f5e")
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec

		# 4 Floating Brass Sky-Docks, Tether Cables, Slipstream Boost Lanes & Fuel Canisters
		var docks := [Vector2(-620.0, 0.0), Vector2(-120.0, -420.0), Vector2(-80.0, 420.0), Vector2(420.0, -340.0), Vector2(660.0, 0.0)]
		for di in range(docks.size() - 1):
			draw_line(docks[di], docks[di + 1], Color(0.22, 0.74, 0.97, 0.10), 1.4)
		for dk: Vector2 in docks:
			draw_circle(dk, 60.0, Color(0.08, 0.11, 0.20, 0.22))
			draw_arc(dk, 60.0, 0.0, TAU, 24, Color(0.98, 0.75, 0.14, 0.18), 1.6)
			draw_arc(dk, 42.0, now * 0.9, now * 0.9 + PI * 1.3, 18, Color(0.22, 0.74, 0.97, 0.16), 1.4)
		for sy_lane: float in [-210.0, 210.0]:
			var sx_w := -HALF_W + fposmod(now * 260.0, 140.0)
			while sx_w < HALF_W - 60.0:
				if sx_w >= bounds.position.x - 60.0 and sx_w <= bounds.end.x + 60.0:
					draw_line(Vector2(sx_w, sy_lane - 10.0), Vector2(sx_w + 34.0, sy_lane - 10.0), Color(0.49, 0.89, 0.99, 0.16), 1.4)
					draw_line(Vector2(sx_w + 22.0, sy_lane + 10.0), Vector2(sx_w + 58.0, sy_lane + 10.0), Color(0.49, 0.89, 0.99, 0.12), 1.2)
				sx_w += 140.0
		for hz in game._hazards:
			EnemyAI.draw_dash_corridor(self, Vector2(float(hz["x1"]), float(hz["y1"])), Vector2(float(hz["x2"]), float(hz["y2"])), float(hz["hw"]), clampf(float(hz["t"]) / float(hz["dur"]), 0.0, 1.0), Color("#f43f5e"))
		if SpriteAtlas.get_tile_tex("skyforge", 0, 1) == null:
			for br in game._barrels:
				var bp := Vector2(float(br["x"]), float(br["y"]))
				if not bounds.has_point(bp): continue
				var bfl := float(br["flash"]) > 0.0
				draw_circle(bp, 22.0, Color(0.22, 0.74, 0.97, 0.24 + sin(now * 6.0 + bp.x) * 0.08))
				draw_circle(bp, float(br["r"]), Color.WHITE if bfl else Color("#0369a1"))
				draw_arc(bp, float(br["r"]) - 3.0, 0.0, TAU, 14, Color("#fde047"), 2.4)
				draw_circle(bp, 5.5, Color("#7dd3fc"))
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.96, 0.25, 0.37, 0.32), false, 3.0)

		# Orbs
		game._orbs.render(self, now, bounds)

		# Enemies (custom pixel-art sprites with proper rotation/flip_x + live engine thrusters!)
		for e in game._enemies:
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if not bounds.has_point(ep):
				continue
			var etype := str(e["type"])
			var flash := float(e["hit_flash"]) > 0.0
			var mod := COL_FLASH if flash else Color.WHITE
			var ea := float(e["angle"])
			var rec := float(e["recoil"])
			var draw_p := ep - Vector2(cos(ea), sin(ea)) * rec
			var eat := float(e["anim_t"])
			if etype == "boss":
				draw_p.y += sin(now * 1.8) * 5.0
				if not game._boss_exposed:
					draw_arc(draw_p, 82.0, now * 1.5, now * 1.5 + TAU, 36, COL_SHIELD, 3.5)
				var bst := "hurt" if flash else ("attack" if float(e["atk_anim"]) > 0.0 else "move")
				var bt := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if bst == "attack" else eat
				SpriteAtlas.draw_thruster_flare(self, draw_p + Vector2(68.0, -14.0), 0.0, 28.0, 8.5, now, COL_BOSS_OUT, COL_BOSS_IN, 0.0)
				SpriteAtlas.draw_thruster_flare(self, draw_p + Vector2(68.0, 14.0), 0.0, 28.0, 8.5, now, COL_BOSS_OUT, COL_BOSS_IN, 1.4)
				var b_sc := Vector2(1.0 + sin(now * 2.4) * 0.015, 1.0 - sin(now * 2.4) * 0.015)
				SpriteAtlas.draw_entity_state(self, "boss_dreadnought", bst, bt, draw_p, 118.0, false, sin(now * 1.3) * 0.035, b_sc, mod)
			else:
				var sc := 1.25 if etype == "frigate" else 0.78
				var est := "hurt" if flash else ("attack" if float(e["atk_anim"]) > 0.0 else ("move" if bool(e["alerted"]) else "idle"))
				var et := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if est == "attack" else eat
				var facing_right := cos(ea) > 0.0
				var erot := ea if facing_right else (ea - PI)
				var th_pos := draw_p - Vector2(cos(ea), sin(ea)) * (26.0 * sc)
				SpriteAtlas.draw_thruster_flare(self, th_pos, ea + PI, 16.0 * sc, 5.2 * sc, now, COL_BOSS_OUT, COL_BOSS_IN, eat)
				if etype == "frigate" and (SpriteAtlas.has_entity_state("subboss_frigate", "idle") or SpriteAtlas.get_sheet_tex("subboss_frigate") != null):
					SpriteAtlas.draw_entity_state(self, "subboss_frigate", est, et, draw_p, 84.0, facing_right, erot, Vector2.ONE, mod)
				else:
					SpriteAtlas.draw_entity_state(self, "enemy_skydrone", est, et, draw_p, 62.0 * sc, facing_right, erot, Vector2.ONE, COL_FRIGATE_MOD if (etype == "frigate" and not flash) else mod)
				var bw := 54.0 if etype == "frigate" else 34.0
				EnemyAI.draw_elite_aura(self, draw_p, float(e["r"]), e, now)
				var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw, 4.0), COL_HP_BG)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw * ratio, 4.0), COL_HP_FRIG if etype == "frigate" else COL_HP_DRONE)

		# Player Aether-Wing Interceptor (fixed draw_set_transform + live dual thrusters + recoil!)
		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		var pa := float(p["angle"])
		var fwd := Vector2(cos(pa), sin(pa))
		var side := Vector2(-fwd.y, fwd.x)
		var prec := float(p["recoil"])
		var ship_p := ppos - fwd * prec
		var boosting := float(p["boost_timer"]) > 0.0
		if float(p["nova"]) >= 100.0:
			draw_arc(ship_p, 36.0, now * 3.0, now * 3.0 + PI * 1.4, 28, Color("#fde047"), 2.5)
		var tlen := 30.0 if boosting else (19.0 + (2.0 if (absf(float(p["vx"])) > 24.0 or absf(float(p["vy"])) > 24.0) else -4.0))
		var twid := 6.8 if boosting else 4.8
		SpriteAtlas.draw_thruster_flare(self, ship_p - fwd * 22.0 + side * 7.5, pa + PI, tlen, twid, now, COL_THRUST_OUT, COL_THRUST_IN, 0.0)
		SpriteAtlas.draw_thruster_flare(self, ship_p - fwd * 22.0 - side * 7.5, pa + PI, tlen, twid, now, COL_THRUST_OUT, COL_THRUST_IN, 1.9)
		var hmod := COL_FLASH if float(p["hit_flash"]) > 0.0 else (COL_INVULN if float(p["invuln"]) > 0.0 else Color.WHITE)
		var p_moving := absf(float(p["vx"])) > 24.0 or absf(float(p["vy"])) > 24.0
		var hst := "hurt" if float(p["hit_flash"]) > 0.0 else ("dash" if boosting else ("attack" if float(p["atk_anim"]) > 0.0 else ("move" if p_moving else "idle")))
		var ht := maxf(0.0, float(p["atk_dur"]) - float(p["atk_anim"])) if hst == "attack" else float(p["anim_t"])
		var h_sc := Vector2(1.12, 0.90) if boosting else Vector2(1.0 - prec * 0.012, 1.0 + prec * 0.009)
		if game._combo.is_overdrive():
			CombatJuice.draw_overdrive_aura(self, ship_p, 34.0, now)
		SpriteAtlas.draw_entity_state(self, "hero_skyship", hst, ht, ship_p, 64.0, false, pa, h_sc, hmod)

		for ca in game._chain_arcs:
			var ca_a := clampf(float(ca["life"]) / float(ca["max"]), 0.0, 1.0)
			var cp1 := Vector2(float(ca["x1"]), float(ca["y1"])); var cp2 := Vector2(float(ca["x2"]), float(ca["y2"]))
			var cm := cp1.lerp(cp2, 0.5) + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
			draw_line(cp1, cm, Color(0.22, 0.74, 0.97, 0.88 * ca_a), 3.4 * ca_a)
			draw_line(cm, cp2, Color(0.22, 0.74, 0.97, 0.88 * ca_a), 3.4 * ca_a)
			draw_line(cp1, cm, Color(1, 1, 1, 0.95 * ca_a), 1.3 * ca_a)
			draw_line(cm, cp2, Color(1, 1, 1, 0.95 * ca_a), 1.3 * ca_a)

		# Separate live VFX layers: shell sparks + muzzle plumes!
		for sp in game._shell_sparks:
			SpriteAtlas.draw_shell_spark(self, Vector2(float(sp["x"]), float(sp["y"])), float(sp["a"]), float(sp["life"]) / float(sp["max"]), sp["col"])
		for mf in game._muzzle_flashes:
			var prog := clampf(float(mf["life"]) / float(mf["max"]), 0.0, 1.0)
			SpriteAtlas.draw_muzzle_plume(self, Vector2(float(mf["x"]), float(mf["y"])), float(mf["a"]), prog, float(mf["s"]), mf["outer"], mf["mid"], mf["core"], str(mf["style"]))
		for exv in game._explosions:
			var eprog := 1.0 - clampf(float(exv["life"]) / float(exv["max"]), 0.0, 1.0)
			SpriteAtlas.draw_explosion_vfx(self, Vector2(float(exv["x"]), float(exv["y"])), float(exv["size"]), eprog, float(exv["rot"]))

		# Bullets & Enemy Orbs
		for b in game._bullets:
			var bp := Vector2(float(b["x"]), float(b["y"]))
			var bc: Color = b["col"]
			var br := float(b["r"])
			draw_circle(bp, br * 1.9, Color(bc.r, bc.g, bc.b, 0.28))
			draw_circle(bp, br, bc)
		for o in game._enemy_orbs:
			var op := Vector2(float(o["x"]), float(o["y"]))
			var oc: Color = o["col"]
			var orad := float(o["r"])
			draw_circle(op, orad * 1.85, Color(oc.r, oc.g, oc.b, 0.30))
			draw_circle(op, orad, oc)
			draw_circle(op, orad * 0.45, Color.WHITE)

		if game._portal_active:
			CombatJuice.draw_rift_portal(self, game._portal_pos, now, "✦ PORTAL: ABYSSAL VAULT ✦", Color("#14b8a6"))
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
		# Rim compass pointers to remaining Frigates / Exposed Boss
		for e in game._enemies:
			var etype := str(e["type"])
			if etype != "frigate" and not (etype == "boss" and game._boss_exposed):
				continue
			var sp: Vector2 = game._cam.world_to_screen(Vector2(float(e["x"]), float(e["y"])), size)
			if sp.x >= 28 and sp.x <= size.x - 28 and sp.y >= 28 and sp.y <= size.y - 28:
				continue
			var c := size * 0.5
			var dir := (sp - c).normalized()
			var cp := Vector2(clampf(c.x + dir.x * (size.x * 0.44), 44.0, size.x - 44.0), clampf(c.y + dir.y * (size.y * 0.40), 92.0, size.y - 52.0))
			var col := Color("#f43f5e") if etype == "boss" else Color("#fbbf24")
			draw_circle(cp, 8.0, col)
			draw_circle(cp, 3.5, Color.WHITE)
