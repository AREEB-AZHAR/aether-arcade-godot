extends Node2D
## Abyssal Vault: Leviathan's Wake — 5th Realm (Deep-Sea Steampunk Submersible Boss-Rush).
## Custom pixel-art sprites (hero_bathysphere, enemy_kraken_drone, boss_leviathan),
## 3-layer underwater parallax, Plasma Harpoons, Hydro-Jet Dash, Sonar Depth-Charge.

signal victory_triggered(elapsed_ms: int, subtitle: String)
signal portal_entered(elapsed_ms: int)
signal exit_requested

const ARENA_W: float = 2200.0
const ARENA_H: float = 1480.0
const HALF_W: float = ARENA_W * 0.5
const HALF_H: float = ARENA_H * 0.5
const MAX_BULLET_RANGE: float = 740.0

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

var _player: Dictionary = {}
var _enemies: Array[Dictionary] = []
var _muzzle_flashes: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _bubbles: Array[Dictionary] = []
var _pillars: Array[Dictionary] = []
var _walls: Array[Rect2] = []
var _wall_caps: Array[Vector2] = []
var _corals: Array[Dictionary] = []
var _sea_mines: Array[Dictionary] = []
var _vents: Array[Dictionary] = []
var _hazards: Array[Dictionary] = []
var _boss_p2_warned: bool = false
var _bullets: Array[Dictionary] = []
var _mines: Array[Dictionary] = []
var _radar_accum: float = 0.0

var _started: bool = false
var _over: bool = false
var _shell_paused: bool = false
var _victory_slow_mo: bool = false
var _slow_mo_timer: float = 0.0
var _slow_mo_scale: float = 1.0
var _hitstop_timer: float = 0.0
var _run_elapsed: float = 0.0
var _now_sec: float = 0.0
var _last_wall_msec: int = 0
var _mouse_firing: bool = false
var _relays_broken: int = 0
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
var _sonar_bar: ProgressBar
var _jet_bar: ProgressBar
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

func _seed_world() -> void:
	_bullets.clear(); _mines.clear(); _enemies.clear()
	_muzzle_flashes.clear(); _explosions.clear(); _bubbles.clear()
	_pillars.clear(); _walls.clear(); _wall_caps.clear(); _corals.clear()
	_sea_mines.clear(); _vents.clear(); _hazards.clear(); _boss_p2_warned = false
	_fx.clear(); _orbs.clear(); _combo.reset(); _pulse.clear()
	_over = false; _victory_slow_mo = false
	_portal_active = false; _portal_entered_flag = false
	_slow_mo_timer = 0.0; _hitstop_timer = 0.0
	_run_elapsed = 0.0; _last_wall_msec = 0; _radar_accum = 0.0
	_relays_broken = 0; _boss_exposed = false; _hud_last_state = -1

	# Sunken Cathedral Trench — 3-Chamber Architectural Basalt Walls (generous 200px+ archways)
	_walls = [
		Rect2(-460.0, -680.0, 44.0, 240.0), # NW Cloister West Wall
		Rect2(-340.0, -210.0, 210.0, 44.0), # NW Cloister South Baffle
		Rect2(-460.0, 440.0, 44.0, 240.0),  # SW Bell-Crypt West Wall
		Rect2(-340.0, 166.0, 210.0, 44.0),  # SW Bell-Crypt North Baffle
		Rect2(130.0, -490.0, 44.0, 250.0),  # Central Nave North Spine
		Rect2(130.0, 240.0, 44.0, 250.0),   # Central Nave South Spine
		Rect2(470.0, -260.0, 44.0, 130.0),  # Leviathan Gate North Buttress
		Rect2(470.0, 130.0, 44.0, 130.0),   # Leviathan Gate South Buttress
	]
	for w in _walls:
		_wall_caps.append(w.position)
		_wall_caps.append(Vector2(w.end.x - 32.0, w.end.y - 32.0))
	for cd: Array in [[-500.0, -420.0, 2], [-500.0, 410.0, 2], [95.0, -220.0, 3], [95.0, 220.0, 3], [435.0, -135.0, 3], [435.0, 135.0, 3], [220.0, -560.0, 2], [220.0, 560.0, 2], [720.0, -420.0, 2], [720.0, 420.0, 2]]:
		_corals.append({"x": float(cd[0]), "y": float(cd[1]), "col": int(cd[2])})

	_player = {
		"x": -760.0, "y": 0.0, "prev_x": -760.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "angle": 0.0, "aim_x": 1.0, "aim_y": 0.0,
		"hp": 100.0, "max_hp": 100.0,
		"fire_cd": 0.0, "jet_timer": 0.0, "jet_cd": 0.0, "sonar_cd": 0.0,
		"invuln": 0.0, "hit_flash": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.16,
	}
	_cam.snap_to(-760.0, 0.0)

	# 3 Sunken Pressure Relays (NW Cloister, SW Bell-Crypt, NE Turbine Vault) + Kraken-Drones & Angler-Lurkers
	var rpos := [Vector2(-160.0, -440.0), Vector2(-130.0, 440.0), Vector2(390.0, -430.0)]
	for i in range(rpos.size()):
		var rp: Vector2 = rpos[i]
		_enemies.append({
			"type": "relay", "x": rp.x, "y": rp.y, "hp": 210.0, "max_hp": 210.0,
			"r": 34.0, "angle": PI, "fire_cd": 1.1 + float(i) * 0.3, "stun": 0.0,
			"detect_range": 640.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i),
			"recoil": 0.0, "anim_t": float(i) * 0.6, "atk_anim": 0.0, "atk_dur": 0.24,
		})
		# 1 Kraken-Drone + 1 Clockwork Angler-Lurker per chamber
		_enemies.append({
			"type": "drone", "x": rp.x - 92.0, "y": rp.y - 24.0, "hp": 76.0, "max_hp": 76.0,
			"r": 24.0, "angle": PI, "fire_cd": 1.3, "stun": 0.0,
			"detect_range": 560.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i * 2),
			"recoil": 0.0, "anim_t": float(i) * 0.5, "atk_anim": 0.0, "atk_dur": 0.22,
		})
		_enemies.append({
			"type": "lurker", "x": rp.x + 92.0, "y": rp.y + 24.0, "hp": 92.0, "max_hp": 92.0,
			"r": 25.0, "angle": PI, "fire_cd": 0.9 + float(i) * 0.25, "stun": 0.0,
			"lunge_state": "stalk", "lunge_t": 0.0, "lunge_dir": Vector2.LEFT,
			"detect_range": 580.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i * 2 + 1),
			"recoil": 0.0, "anim_t": float(i) * 0.7, "atk_anim": 0.0, "atk_dur": 0.28,
		})
	# Roaming SE Trench Angler-Lurker
	_enemies.append({
		"type": "lurker", "x": 340.0, "y": 390.0, "hp": 96.0, "max_hp": 96.0,
		"r": 25.0, "angle": PI, "fire_cd": 1.1, "stun": 0.0,
		"lunge_state": "stalk", "lunge_t": 0.0, "lunge_dir": Vector2.LEFT,
		"detect_range": 600.0, "alerted": false, "hit_flash": 0.0, "phase_t": 2.4,
		"recoil": 0.0, "anim_t": 0.9, "atk_anim": 0.0, "atk_dur": 0.28,
	})

	# Abyssal Clockwork Leviathan Boss (East Leviathan Trench)
	_enemies.append({
		"type": "boss", "x": 750.0, "y": 0.0, "hp": 940.0, "max_hp": 940.0,
		"r": 64.0, "angle": PI, "fire_cd": 1.2, "volley_idx": 0, "stun": 0.0,
		"detect_range": 860.0, "alerted": false, "hit_flash": 0.0, "phase_t": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.28,
	})
	# 4 Sculpted Basalt Sanctuary Pillars (open floor cover, zero wall overlap)
	for pp: Vector2 in [Vector2(-540.0, -140.0), Vector2(-540.0, 140.0), Vector2(0.0, 0.0), Vector2(330.0, 0.0)]:
		_pillars.append({"x": pp.x, "y": pp.y, "r": 30.0})
	# 6 Tethered Naval Mines (shoot or Sonar-pulse to chain-detonate!)
	for mp: Vector2 in [Vector2(-260.0, -340.0), Vector2(-240.0, 340.0), Vector2(240.0, -270.0), Vector2(240.0, 270.0), Vector2(600.0, -240.0), Vector2(600.0, 240.0)]:
		_sea_mines.append({"x": mp.x, "y": mp.y, "r": 18.0, "hp": 22.0, "flash": 0.0})
	# 4 Periodic Hydrothermal Steam Vents
	for vp: Vector2 in [Vector2(-590.0, -360.0), Vector2(-590.0, 360.0), Vector2(280.0, -110.0), Vector2(560.0, 380.0)]:
		_vents.append({"x": vp.x, "y": vp.y, "r": 54.0, "t": randf() * 4.0, "period": 4.8})
	_update_hud()

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true

func set_shell_paused(p: bool) -> void:
	_shell_paused = p
	if p:
		_mouse_firing = false

func is_gameplay_active() -> bool:
	return _started and not _over and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if not is_gameplay_active():
		return
	match action_name:
		"shoot":
			_mouse_firing = pressed
			if pressed:
				_apply_touch_auto_aim()
		"jet":
			if pressed:
				_trigger_jet()
		"sonar":
			if pressed:
				_trigger_sonar()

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
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), cands, 580.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x; _player["aim_y"] = dv.y

func _trigger_jet() -> void:
	if float(_player["jet_cd"]) > 0.0:
		return
	var mv := SettingsStore.get_move_vector("abyssal-vault")
	var dir := mv.normalized() if mv.length() > 0.15 else Vector2(float(_player["aim_x"]), float(_player["aim_y"])).normalized()
	_player["vx"] = dir.x * 700.0; _player["vy"] = dir.y * 700.0
	_player["jet_timer"] = 0.22; _player["jet_cd"] = 0.90
	_player["invuln"] = maxf(float(_player["invuln"]), 0.28)
	var bpx := float(_player["x"]); var bpy := float(_player["y"])
	for _bk in range(6):
		_bubbles.append({
			"x": bpx - dir.x * 20.0 + randf_range(-10.0, 10.0),
			"y": bpy - dir.y * 20.0 + randf_range(-10.0, 10.0),
			"vx": -dir.x * randf_range(40.0, 90.0) + randf_range(-20.0, 20.0),
			"vy": randf_range(-55.0, -20.0),
			"r": randf_range(2.6, 5.2), "life": 0.55, "max": 0.55,
		})
	_cam.add_shake(5.0)
	AudioFX.play("dash_whoosh", 0.85, -2.0)
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 56.0, Color("#14b8a6"), 0.24, 3.0)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#5eead4"), 14, 190.0)
	CombatJuice.trigger_haptic("dash")

func _trigger_sonar() -> void:
	if float(_player["sonar_cd"]) > 0.0:
		return
	_player["sonar_cd"] = 4.2
	var px := float(_player["x"]); var py := float(_player["y"])
	# Detonate nearby mines & stun/damage nearby enemies
	var cleared := 0
	var i := _mines.size() - 1
	while i >= 0:
		var m := _mines[i]
		if Vector2(float(m["x"]) - px, float(m["y"]) - py).length() <= 320.0:
			_fx.spawn_burst(float(m["x"]), float(m["y"]), Color("#5eead4"), 6, 120.0)
			_mines.remove_at(i); cleared += 1
		i -= 1
	for sm in _sea_mines.duplicate():
		if Vector2(float(sm["x"]) - px, float(sm["y"]) - py).length() <= 320.0:
			_detonate_sea_mine(sm); cleared += 1
	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - px, float(e["y"]) - py).length() <= 300.0:
			e["stun"] = 2.0 if str(e["type"]) != "boss" else 0.85
			if str(e["type"]) != "boss" or _boss_exposed:
				_damage_enemy(e, 58.0)
	AudioFX.play("crit_shatter", 0.78, 0.5)
	_player["atk_anim"] = 0.24
	_player["atk_dur"] = 0.24
	_player["recoil"] = 5.0
	for fk in range(4):
		var fa := float(fk) * (TAU / 4.0) + _now_sec * 0.6
		_muzzle_flashes.append({
			"x": px + cos(fa) * 26.0, "y": py + sin(fa) * 26.0,
			"vx": cos(fa) * 65.0, "vy": sin(fa) * 65.0,
			"a": fa, "life": 0.26, "max": 0.26, "s": 1.15, "style": "solar",
			"outer": Color("#14b8a6"), "mid": Color("#a855f7"), "core": Color.WHITE,
		})
	_cam.add_shake(12.0)
	_pulse.trigger(Color("#14b8a6"), 0.30, 0.26)
	_fx.spawn_ring(px, py, 320.0, Color("#14b8a6"), 0.44, 5.0)
	_fx.spawn_ring(px, py, 190.0, Color("#a855f7"), 0.34, 3.5)
	_fx.spawn_text(px, py - 42.0, "SONAR PULSE! (%d MINES)" % cleared if cleared > 0 else "SONAR PULSE!", Color("#5eead4"), 1.2)
	CombatJuice.trigger_haptic("crit")

func _input(event: InputEvent) -> void:
	if not is_gameplay_active():
		return
	if event is InputEventMouseButton:
		if SettingsStore.should_show_touch_controls():
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_firing = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_trigger_sonar()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ks := SettingsStore.keycode_to_key_string((event as InputEventKey).keycode)
		if ks == SettingsStore.get_keybind("abyssal-vault", "jet") or (event as InputEventKey).keycode == KEY_SPACE:
			_trigger_jet()
		elif ks == SettingsStore.get_keybind("abyssal-vault", "sonar"):
			_trigger_sonar()

func _process(_delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	if _last_wall_msec == 0:
		_last_wall_msec = now_ms
	var wall_dt := clampf(float(now_ms - _last_wall_msec) / 1000.0, 0.0, 0.5)
	_last_wall_msec = now_ms
	_now_sec += wall_dt
	if _shell_paused:
		return
	if _started and not _over and not _victory_slow_mo:
		_run_elapsed += wall_dt
	_bg_canvas.queue_redraw()
	_tile_draw.queue_redraw()
	_world_draw.queue_redraw()
	_overlay_draw.queue_redraw()
	_radar_accum += wall_dt
	if _radar_draw != null and _radar_accum >= SettingsStore.get_minimap_interval():
		_radar_accum = 0.0
		_radar_draw.queue_redraw()

func _physics_process(raw_dt: float) -> void:
	if _shell_paused or not _started:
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
	_player["jet_cd"] = maxf(0.0, float(_player["jet_cd"]) - dt)
	_player["sonar_cd"] = maxf(0.0, float(_player["sonar_cd"]) - dt)
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["atk_anim"] = maxf(0.0, float(_player["atk_anim"]) - dt)
	_player["recoil"] = maxf(0.0, float(_player["recoil"]) - dt * 32.0)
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

	var mv := SettingsStore.get_move_vector("abyssal-vault")
	if float(_player["jet_timer"]) > 0.0:
		_player["jet_timer"] = float(_player["jet_timer"]) - dt
	else:
		var spd := 305.0 * _combo.get_speed_mult()
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * 7.5))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * 7.5))
	var nx_p := clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 48.0, HALF_W - 48.0)
	var ny_p := clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 48.0, HALF_H - 48.0)
	var pw_res := AetherPhysics.resolve_circle_rects(Vector2(nx_p, ny_p), 22.0, _walls)
	nx_p = pw_res.x; ny_p = pw_res.y
	for pl in _pillars:
		var res := EnemyAI.resolve_circle_pillar(nx_p, ny_p, 22.0, float(pl["x"]), float(pl["y"]), float(pl["r"]))
		nx_p = res.x; ny_p = res.y
	_player["x"] = nx_p; _player["y"] = ny_p

	# Plasma Harpoon Bolts
	if (_mouse_firing or SettingsStore.touch_shoot_held) and float(_player["fire_cd"]) <= 0.0 and not _over:
		_player["fire_cd"] = 0.16 / _combo.get_fire_rate_mult()
		AudioFX.play("shoot_harpoon", randf_range(0.92, 1.08), -2.5, 70)
		_player["atk_anim"] = 0.16
		_player["atk_dur"] = 0.16
		_player["recoil"] = 5.4
		var a := float(_player["angle"])
		var fwd := Vector2(cos(a), sin(a))
		var px := float(_player["x"]); var py := float(_player["y"])
		var mx := px + fwd.x * 30.0; var my := py + fwd.y * 30.0
		_bullets.append({
			"x": mx, "y": my, "sx": px, "sy": py,
			"vx": fwd.x * 880.0, "vy": fwd.y * 880.0,
			"dmg": roundf(26.0 * _combo.get_damage_mult()), "r": 5.5, "life": 0.90,
		})
		_muzzle_flashes.append({
			"x": mx, "y": my, "vx": fwd.x * 75.0, "vy": fwd.y * 75.0,
			"a": a, "life": 0.16, "max": 0.16, "s": 0.94, "style": "harpoon",
			"outer": Color("#0d9488"), "mid": Color("#5eead4"), "core": Color.WHITE,
		})
		for _bk in range(2):
			_bubbles.append({
				"x": mx + randf_range(-4.0, 4.0), "y": my + randf_range(-4.0, 4.0),
				"vx": fwd.x * randf_range(35.0, 80.0) + randf_range(-28.0, 28.0),
				"vy": randf_range(-48.0, -18.0),
				"r": randf_range(2.2, 4.2), "life": 0.42, "max": 0.42,
			})
		_fx.spawn_directional_sparks(mx, my, a, 0.4, Color("#5eead4"), 4, 150.0)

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
	var bi := _bubbles.size() - 1
	while bi >= 0:
		var bb := _bubbles[bi]
		bb["life"] = float(bb["life"]) - dt
		if float(bb["life"]) <= 0.0:
			_bubbles.remove_at(bi)
		else:
			bb["x"] = float(bb["x"]) + float(bb["vx"]) * dt
			bb["y"] = float(bb["y"]) + float(bb["vy"]) * dt
			bb["vy"] = float(bb["vy"]) - 28.0 * dt
		bi -= 1
	var ex_i := _explosions.size() - 1
	while ex_i >= 0:
		_explosions[ex_i]["life"] = float(_explosions[ex_i]["life"]) - dt
		if float(_explosions[ex_i]["life"]) <= 0.0:
			_explosions.remove_at(ex_i)
		ex_i -= 1

	_update_bullets(dt, tight)
	_update_mines(dt)
	_update_hazards(dt)
	_update_enemies(dt)
	for sm in _sea_mines:
		if float(sm["flash"]) > 0.0:
			sm["flash"] = maxf(0.0, float(sm["flash"]) - dt)
	if _portal_active and not _portal_entered_flag:
		if Vector2(float(_player["x"]) - _portal_pos.x, float(_player["y"]) - _portal_pos.y).length() <= 52.0:
			_portal_entered_flag = true; _over = true
			_pulse.trigger(Color("#f97316"), 0.45, 0.35)
			portal_entered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))))
			return
	_combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_orbs.update(dt, float(_player["x"]), float(_player["y"]), 165.0, 30.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(100.0, float(_player["hp"]) + float(v))
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 24.0, "+%d HULL" % v, Color("#5eead4"), 0.9)
	)
	_cam.follow(float(_player["x"]), float(_player["y"]), float(_player["aim_x"]), float(_player["aim_y"]), 60.0, dt, 7.0)
	_update_hud()

func _update_bullets(dt: float, tight: Rect2) -> void:
	var i := _bullets.size() - 1
	while i >= 0:
		var b := _bullets[i]
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0:
			_bullets.remove_at(i); i -= 1; continue
		var nx := float(b["x"]) + float(b["vx"]) * dt; var ny := float(b["y"]) + float(b["vy"]) * dt
		b["x"] = nx; b["y"] = ny
		if Vector2(nx - float(b["sx"]), ny - float(b["sy"])).length() > MAX_BULLET_RANGE or not tight.has_point(Vector2(nx, ny)):
			_bullets.remove_at(i); i -= 1; continue
		var hit_w := false
		for w in _walls:
			if w.grow(float(b["r"])).has_point(Vector2(nx, ny)):
				hit_w = true; break
		if hit_w or EnemyAI.point_hits_pillar(nx, ny, float(b["r"]), _pillars):
			_fx.spawn_burst(nx, ny, Color("#5eead4"), 4, 90.0)
			_bullets.remove_at(i); i -= 1; continue
		var hit_sm := false
		for sm in _sea_mines.duplicate():
			var smr := float(sm["r"]) + float(b["r"])
			if Vector2(nx - float(sm["x"]), ny - float(sm["y"])).length_squared() <= smr * smr:
				sm["hp"] = float(sm["hp"]) - float(b["dmg"]); sm["flash"] = 0.09
				if float(sm["hp"]) <= 0.0:
					_detonate_sea_mine(sm)
				hit_sm = true; break
		if hit_sm:
			_bullets.remove_at(i); i -= 1; continue
		var hit := false
		for e in _enemies.duplicate():
			var er := float(e["r"]) + float(b["r"])
			if Vector2(nx - float(e["x"]), ny - float(e["y"])).length_squared() <= er * er:
				if str(e["type"]) == "boss" and not _boss_exposed:
					_fx.spawn_burst(nx, ny, Color("#a855f7"), 5, 100.0)
					_fx.spawn_text(nx, ny - 18.0, "SHIELDED — BREAK RELAYS!", Color("#a855f7"), 0.85)
				else:
					_damage_enemy(e, float(b["dmg"]))
				hit = true; break
		if hit:
			_bullets.remove_at(i)
		i -= 1

func _update_mines(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var i := _mines.size() - 1
	while i >= 0:
		var m := _mines[i]
		m["life"] = float(m["life"]) - dt
		if float(m["life"]) <= 0.0:
			_mines.remove_at(i); i -= 1; continue
		m["x"] = float(m["x"]) + float(m["vx"]) * dt
		m["y"] = float(m["y"]) + float(m["vy"]) * dt
		var m_hit_w := false
		for w in _walls:
			if w.grow(float(m["r"])).has_point(Vector2(float(m["x"]), float(m["y"]))):
				m_hit_w = true; break
		if m_hit_w or EnemyAI.point_hits_pillar(float(m["x"]), float(m["y"]), float(m["r"]), _pillars):
			_fx.spawn_burst(float(m["x"]), float(m["y"]), Color("#14b8a6"), 4, 90.0)
			_mines.remove_at(i); i -= 1; continue
		if Vector2(float(m["x"]) - px, float(m["y"]) - py).length() < float(m["r"]) + 15.0:
			if float(_player["invuln"]) <= 0.0 and float(_player["jet_timer"]) <= 0.0:
				_damage_player(float(m["dmg"]))
				_mines.remove_at(i)
		i -= 1

func _update_enemies(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	for e in _enemies:
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var dist_sq := dx * dx + dy * dy
		var dr := float(e["detect_range"])
		if not bool(e["alerted"]) and dist_sq > dr * dr * 1.6 and float(e["hit_flash"]) <= 0.0:
			continue
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		e["stun"] = maxf(0.0, float(e["stun"]) - dt)
		if float(e["stun"]) > 0.0:
			continue
		e["fire_cd"] = maxf(0.0, float(e["fire_cd"]) - dt)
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
		if etype == "drone":
			var sep := EnemyAI.compute_separation(e, _enemies, 72.0, 130.0)
			var flank := 1.0 if int(float(e["phase_t"])) % 2 == 0 else -1.0
			var spd := 135.0 if dist > 190.0 else -50.0
			var ex_n := clampf(float(e["x"]) + (cos(ta) * spd + cos(ta + PI * 0.5 * flank) * 82.0 + sep.x) * dt, -HALF_W + 44.0, HALF_W - 44.0)
			var ey_n := clampf(float(e["y"]) + (sin(ta) * spd + sin(ta + PI * 0.5 * flank) * 82.0 + sep.y) * dt, -HALF_H + 44.0, HALF_H - 44.0)
			var ew_res := AetherPhysics.resolve_circle_rects(Vector2(ex_n, ey_n), float(e["r"]), _walls)
			ex_n = ew_res.x; ey_n = ew_res.y
			for pl in _pillars:
				var pres := EnemyAI.resolve_circle_pillar(ex_n, ey_n, float(e["r"]), float(pl["x"]), float(pl["y"]), float(pl["r"]))
				ex_n = pres.x; ey_n = pres.y
			e["x"] = ex_n; e["y"] = ey_n
			if float(e["fire_cd"]) <= 0.0 and dist < 500.0 and AetherPhysics.has_line_of_sight(ex_n, ey_n, px, py, _walls):
				e["fire_cd"] = 1.6
				e["atk_anim"] = 0.22; e["atk_dur"] = 0.22; e["recoil"] = 3.5
				var ex := float(e["x"]); var ey := float(e["y"])
				var ldir := EnemyAI.lead_aim_dir(Vector2(ex, ey), Vector2(px, py), Vector2(float(_player["vx"]), float(_player["vy"])), 265.0, 0.45)
				var la := ldir.angle()
				_mines.append({"x": ex + cos(la) * 18.0, "y": ey + sin(la) * 18.0, "vx": ldir.x * 265.0, "vy": ldir.y * 265.0, "r": 8.0, "dmg": 13.0, "life": 2.8, "col": Color("#a855f7")})
				_muzzle_flashes.append({
					"x": ex + cos(la) * 20.0, "y": ey + sin(la) * 20.0, "vx": ldir.x * 40.0, "vy": ldir.y * 40.0,
					"a": la, "life": 0.18, "max": 0.18, "s": 0.78, "style": "plasma",
					"outer": Color("#9333ea"), "mid": Color("#d8b4fe"), "core": Color.WHITE,
				})
		elif etype == "lurker":
			var lst := str(e.get("lunge_state", "stalk"))
			var ex_n := float(e["x"]); var ey_n := float(e["y"])
			if lst == "telegraph":
				e["lunge_t"] = float(e["lunge_t"]) - dt
				if float(e["lunge_t"]) <= 0.0:
					e["lunge_state"] = "dash"
					e["lunge_t"] = 0.28
					e["atk_anim"] = 0.28; e["atk_dur"] = 0.28
					AudioFX.play("dash_whoosh", 1.25, -4.0, 90)
			elif lst == "dash":
				e["lunge_t"] = float(e["lunge_t"]) - dt
				var ldir: Vector2 = e["lunge_dir"]
				ex_n = clampf(ex_n + ldir.x * 495.0 * dt, -HALF_W + 44.0, HALF_W - 44.0)
				ey_n = clampf(ey_n + ldir.y * 495.0 * dt, -HALF_H + 44.0, HALF_H - 44.0)
				if Vector2(ex_n - px, ey_n - py).length() <= float(e["r"]) + 20.0 and float(_player["jet_timer"]) <= 0.0:
					_damage_player(16.0)
					e["lunge_state"] = "stalk"; e["fire_cd"] = 1.65
				elif float(e["lunge_t"]) <= 0.0:
					e["lunge_state"] = "stalk"; e["fire_cd"] = 1.55
			else:
				var sep := EnemyAI.compute_separation(e, _enemies, 68.0, 120.0)
				ex_n = clampf(ex_n + (cos(ta) * 165.0 + sep.x) * dt, -HALF_W + 44.0, HALF_W - 44.0)
				ey_n = clampf(ey_n + (sin(ta) * 165.0 + sep.y) * dt, -HALF_H + 44.0, HALF_H - 44.0)
				if float(e["fire_cd"]) <= 0.0 and dist < 290.0 and AetherPhysics.has_line_of_sight(ex_n, ey_n, px, py, _walls):
					e["lunge_state"] = "telegraph"
					e["lunge_t"] = 0.50
					e["lunge_dir"] = Vector2(cos(ta), sin(ta))
					_fx.spawn_ring(ex_n, ey_n, 48.0, Color("#5eead4"), 0.35, 2.5)
			var lw_res := AetherPhysics.resolve_circle_rects(Vector2(ex_n, ey_n), float(e["r"]), _walls)
			ex_n = lw_res.x; ey_n = lw_res.y
			for pl in _pillars:
				var pres := EnemyAI.resolve_circle_pillar(ex_n, ey_n, float(e["r"]), float(pl["x"]), float(pl["y"]), float(pl["r"]))
				ex_n = pres.x; ey_n = pres.y
			e["x"] = ex_n; e["y"] = ey_n
		elif etype == "relay":
			if float(e["fire_cd"]) <= 0.0 and dist < 620.0:
				e["fire_cd"] = 1.8
				var rx := float(e["x"]); var ry := float(e["y"])
				for k in range(6):
					var ba := float(e["phase_t"]) + float(k) * (TAU / 6.0)
					_mines.append({"x": rx, "y": ry, "vx": cos(ba) * 210.0, "vy": sin(ba) * 210.0, "r": 8.5, "dmg": 14.0, "life": 3.0, "col": Color("#14b8a6")})
				_muzzle_flashes.append({
					"x": rx, "y": ry, "vx": 0.0, "vy": 0.0,
					"a": float(e["phase_t"]), "life": 0.24, "max": 0.24, "s": 1.05, "style": "solar",
					"outer": Color("#0d9488"), "mid": Color("#5eead4"), "core": Color.WHITE,
				})
		elif etype == "boss":
			var p2 := float(e["hp"]) < float(e["max_hp"]) * 0.5
			if p2 and not _boss_p2_warned:
				_boss_p2_warned = true
				AudioFX.play("boss_warn", 0.78)
				_pulse.trigger(Color("#14b8a6"), 0.36, 0.32)
				_fx.spawn_text(float(e["x"]), float(e["y"]) - 90.0, "⚠ THERMAL FRENZY! ⚠", Color("#5eead4"), 1.35)
			e["y"] = clampf(float(e["y"]) + sin(float(e["phase_t"]) * (1.4 if p2 else 0.9)) * (120.0 if p2 else 75.0) * dt, -430.0, 430.0)
			if float(e["fire_cd"]) <= 0.0 and dist < 840.0:
				e["fire_cd"] = 0.95 if p2 else 1.3
				e["atk_anim"] = 0.28; e["atk_dur"] = 0.28; e["recoil"] = 6.5
				var vi := int(e["volley_idx"]); e["volley_idx"] = vi + 1
				var bx0 := float(e["x"]); var by0 := float(e["y"])
				if vi % 4 == 2:
					_hazards.append({"x1": bx0, "y1": by0, "x2": -HALF_W + 40.0, "y2": by0, "hw": 32.0, "t": 0.0, "dur": 0.95, "dmg": 22.0})
					AudioFX.play("boss_warn", 1.15, -4.0)
				if vi % 3 == 0 and _boss_exposed:
					var cnt := 12 if p2 else 8
					for k in range(cnt):
						var ba := float(e["phase_t"]) + float(k) * (TAU / float(cnt))
						_mines.append({"x": bx0, "y": by0, "vx": cos(ba) * 240.0, "vy": sin(ba) * 240.0, "r": 9.0, "dmg": 16.0, "life": 3.2, "col": Color("#a855f7")})
					_muzzle_flashes.append({
						"x": bx0, "y": by0, "vx": 0.0, "vy": 0.0,
						"a": float(e["phase_t"]), "life": 0.28, "max": 0.28, "s": 1.55, "style": "solar",
						"outer": Color("#a855f7"), "mid": Color("#5eead4"), "core": Color.WHITE,
					})
				else:
					for k in range(-2 if p2 else -1, 3 if p2 else 2):
						var ba := ta + float(k) * 0.22
						_mines.append({"x": bx0 + cos(ta) * 56.0, "y": by0 + sin(ta) * 32.0, "vx": cos(ba) * 320.0, "vy": sin(ba) * 320.0, "r": 9.0, "dmg": 18.0, "life": 2.9, "col": Color("#14b8a6")})
					_muzzle_flashes.append({
						"x": bx0 + cos(ta) * 62.0, "y": by0 + sin(ta) * 36.0, "vx": cos(ta) * 60.0, "vy": sin(ta) * 60.0,
						"a": ta, "life": 0.24, "max": 0.24, "s": 1.38, "style": "harpoon",
						"outer": Color("#0d9488"), "mid": Color("#5eead4"), "core": Color.WHITE,
					})

func _detonate_sea_mine(sm: Dictionary) -> void:
	if not _sea_mines.has(sm): return
	var mx := float(sm["x"]); var my := float(sm["y"])
	_sea_mines.erase(sm)
	_explosions.append({"x": mx, "y": my, "size": 185.0, "life": 0.40, "max": 0.40, "rot": randf() * TAU, "vfx": "vfx_plasma_burst"})
	_cam.add_shake(13.0); _hitstop_timer = 0.04
	_pulse.trigger(Color("#14b8a6"), 0.28, 0.22)
	_fx.spawn_ring(mx, my, 175.0, Color("#5eead4"), 0.34, 4.5)
	_fx.spawn_text(mx, my - 26.0, "DEPTH BLAST!", Color("#5eead4"), 1.25)
	AudioFX.play("barrel_boom", 0.85)
	CombatJuice.trigger_haptic("crit")
	_combo.extend_timer(2.2)
	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - mx, float(e["y"]) - my).length() <= 175.0:
			e["stun"] = maxf(float(e["stun"]), 1.2)
			if str(e["type"]) != "boss" or _boss_exposed:
				_damage_enemy(e, 105.0)
	for o in _sea_mines.duplicate():
		if Vector2(float(o["x"]) - mx, float(o["y"]) - my).length() <= 175.0:
			_detonate_sea_mine(o)

func _update_hazards(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	for v in _vents:
		var old_t := float(v["t"])
		var nt := fposmod(old_t + dt, float(v["period"]))
		v["t"] = nt
		# Erupt pulse on wrap past 3.9s
		if old_t < 3.9 and nt >= 3.9:
			var vx := float(v["x"]); var vy := float(v["y"]); var vr := float(v["r"])
			_fx.spawn_ring(vx, vy, vr * 1.4, Color("#5eead4"), 0.36, 3.0)
			if Vector2(px - vx, py - vy).length() <= vr and float(_player["jet_timer"]) <= 0.0:
				_damage_player(9.0)
			for e in _enemies.duplicate():
				if str(e["type"]) == "drone" and Vector2(float(e["x"]) - vx, float(e["y"]) - vy).length() <= vr * 1.15:
					_fx.spawn_text(float(e["x"]), float(e["y"]) - 24.0, "SCALDED!", Color("#5eead4"), 0.95)
					_damage_enemy(e, 38.0)
	var hi := _hazards.size() - 1
	while hi >= 0:
		var hz := _hazards[hi]
		hz["t"] = float(hz["t"]) + dt
		if float(hz["t"]) >= float(hz["dur"]):
			var x1 := float(hz["x1"]); var x2 := float(hz["x2"]); var y1 := float(hz["y1"]); var hw := float(hz["hw"])
			_cam.add_shake(12.0); AudioFX.play("barrel_boom", 0.92, -2.0)
			for k in range(5):
				_explosions.append({"x": lerpf(x1, x2, float(k) / 4.0), "y": y1, "size": 120.0, "life": 0.30, "max": 0.30, "rot": randf() * TAU, "vfx": "vfx_plasma_burst"})
			if py >= y1 - hw and py <= y1 + hw and px >= minf(x1, x2) and px <= maxf(x1, x2) and float(_player["jet_timer"]) <= 0.0:
				_damage_player(float(hz["dmg"]))
			_hazards.remove_at(hi)
		hi -= 1

func _damage_enemy(e: Dictionary, dmg: float) -> void:
	if not _enemies.has(e): return
	# Sonar-Stun Weak-Point Crit (1.75x!)
	var is_crit := float(e.get("stun", 0.0)) > 0.0
	var final_dmg := roundf(dmg * (1.75 if is_crit else 1.0))
	e["hp"] = float(e["hp"]) - final_dmg; e["hit_flash"] = 0.12; e["alerted"] = true
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 10.0, ("CRIT %d!" if is_crit else "%d") % int(roundf(final_dmg)), Color("#fde047") if is_crit else Color("#5eead4"), 1.2 if is_crit else 0.95)
	if is_crit:
		AudioFX.play("crit_shatter", 1.15, -1.5, 60)
	else:
		AudioFX.play_hit(_combo.count)
	CombatJuice.trigger_haptic("crit" if is_crit else "hit")
	if float(e["hp"]) <= 0.0:
		var ex := float(e["x"]); var ey := float(e["y"]); var etype := str(e["type"])
		_enemies.erase(e); _combo.register_kill()
		var ms := _combo.consume_milestone()
		if not ms.is_empty():
			AudioFX.play("overdrive_pop")
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 58.0, ms, Color("#5eead4"), 1.35)
		if etype != "drone":
			AudioFX.play("barrel_boom", 0.88 if etype == "boss" else 1.08)
		_cam.add_shake(16.0 if etype == "boss" else (10.0 if etype == "relay" else 5.0))
		_explosions.append({"x": ex, "y": ey, "size": 210.0 if etype == "boss" else (130.0 if etype == "relay" else 88.0), "life": 0.42 if etype == "boss" else 0.30, "max": 0.42 if etype == "boss" else 0.30, "rot": randf() * TAU, "vfx": "vfx_plasma_burst" if etype != "boss" else "vfx_explosion"})
		_fx.spawn_burst(ex, ey, Color("#14b8a6"), 26 if etype == "boss" else 16, 230.0)
		_orbs.spawn(ex, ey, "hp", 14 if etype == "relay" else 8)
		if etype == "relay":
			_relays_broken += 1
			_fx.spawn_ring(ex, ey, 140.0, Color("#14b8a6"), 0.45, 5.0)
			if _relays_broken >= 3:
				_boss_exposed = true
				_pulse.trigger(Color("#14b8a6"), 0.34, 0.30)
				_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 48.0, "LEVIATHAN SHIELD BROKEN!", Color("#5eead4"), 1.3)
		elif etype == "boss":
			_mines.clear()
			_fx.spawn_ring(ex, ey, 240.0, Color("#14b8a6"), 0.65, 6.0)
			_fx.spawn_ring(ex, ey, 165.0, Color("#a855f7"), 0.55, 5.0)
			if gauntlet_mode:
				_portal_active = true; _portal_entered_flag = false; _portal_pos = Vector2(ex, ey)
				_fx.spawn_text(ex, ey - 54.0, "LEVIATHAN FALLEN — ENTER CINDER-RAIL RIFT!", Color("#fb923c"), 1.3)
				return
			_over = true; _victory_slow_mo = true; _slow_mo_timer = 2.4; _slow_mo_scale = 0.2
			_fx.spawn_text(ex, ey - 50.0, "ABYSSAL LEVIATHAN CONQUERED!", Color("#5eead4"), 1.35)
			victory_triggered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))), "3 Pressure Relays & Abyssal Leviathan defeated")

func _damage_player(dmg: float) -> void:
	if _over or _victory_slow_mo or float(_player["invuln"]) > 0.0: return
	_player["hp"] = maxf(0.0, float(_player["hp"]) - dmg)
	_player["invuln"] = 0.62; _player["hit_flash"] = 0.14
	_cam.add_shake(11.0); _pulse.trigger(Color("#fb7185"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 26.0, "-%d" % int(roundf(dmg)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if float(_player["hp"]) <= 0.0:
		_over = true; _mouse_firing = false
		SaveStore.record_result("abyssal-vault", false)
		_show_modal("HULL BREACHED", Color("#fb7185"), "Tip: Trigger Sonar Depth-Charge (E / SONAR) to stun Kraken-Drones and detonate sea-mines!", "RELAUNCH NAUTILUS-IX")

func _build_hud() -> void:
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12); vit.custom_minimum_size = Vector2(188, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), Color(20.0/255.0, 184.0/255.0, 166.0/255.0, 0.30), 1, 12, 12, 9))
	var vvb := VBoxContainer.new(); vvb.add_theme_constant_override("separation", 5)
	_hp_bar = _make_bar(vvb, "HULL", Color("#14b8a6"))
	_sonar_bar = _make_bar(vvb, "SONAR", Color("#a855f7"))
	_jet_bar = _make_bar(vvb, "JET", Color("#38bdf8"))
	vit.add_child(vvb); _hud_layer.add_child(vit)

	var radar_box := PanelContainer.new()
	radar_box.position = Vector2(12, 92); radar_box.custom_minimum_size = Vector2(92, 92)
	radar_box.add_theme_stylebox_override("panel", AetherTheme.box(Color(5.0/255.0, 12.0/255.0, 22.0/255.0, 0.84), Color(20.0/255.0, 184.0/255.0, 166.0/255.0, 0.36), 1, 14, 0, 0))
	_radar_draw = _RadarDraw.new(self)
	_radar_draw.custom_minimum_size = Vector2(92, 92)
	radar_box.add_child(_radar_draw); _hud_layer.add_child(radar_box)

	var top_c := CenterContainer.new(); top_c.set_anchors_preset(Control.PRESET_TOP_WIDE); top_c.offset_top = 12; top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ovb := VBoxContainer.new(); ovb.alignment = BoxContainer.ALIGNMENT_CENTER; ovb.add_theme_constant_override("separation", 6)
	var op := PanelContainer.new(); op.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.86), Color("#14b8a6"), 1, 12, 14, 6))
	_obj_lbl = AetherTheme.make_label("SHATTER PRESSURE RELAYS (0/3)", 11, Color("#5eead4"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	op.add_child(_obj_lbl); ovb.add_child(op)

	_boss_hp_wrap = PanelContainer.new(); _boss_hp_wrap.visible = false; _boss_hp_wrap.custom_minimum_size = Vector2(280, 0)
	_boss_hp_wrap.add_theme_stylebox_override("panel", AetherTheme.box(Color(8.0/255.0, 18.0/255.0, 28.0/255.0, 0.88), Color("#14b8a6"), 1, 10, 10, 6))
	var bvb := VBoxContainer.new(); bvb.add_theme_constant_override("separation", 3)
	bvb.add_child(AetherTheme.make_label("ABYSSAL CLOCKWORK LEVIATHAN", 10, Color("#5eead4"), "black", HORIZONTAL_ALIGNMENT_CENTER))
	_boss_hp_bar = ProgressBar.new(); _boss_hp_bar.show_percentage = false; _boss_hp_bar.custom_minimum_size = Vector2(250, 9)
	_boss_hp_bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	_boss_hp_bar.add_theme_stylebox_override("fill", AetherTheme.box(Color("#14b8a6"), Color.TRANSPARENT, 0, 999, 0, 0))
	bvb.add_child(_boss_hp_bar); _boss_hp_wrap.add_child(bvb); ovb.add_child(_boss_hp_wrap)
	top_c.add_child(ovb); _hud_layer.add_child(top_c)

	_modal_root = ColorRect.new(); _modal_root.color = Color(4.0/255.0, 6.0/255.0, 14.0/255.0, 0.78); _modal_root.visible = false
	AetherTheme.fill_parent(_modal_root)
	var mc := CenterContainer.new(); AetherTheme.fill_parent(mc)
	_modal_card = PanelContainer.new(); _modal_card.custom_minimum_size = Vector2(460, 0)
	var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 12)
	_modal_title = AetherTheme.make_label("ABYSSAL VAULT: LEVIATHAN'S WAKE", 22, Color("#14b8a6"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	cvb.add_child(_modal_title)
	_modal_sub = AetherTheme.make_label("", 12, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER)
	_modal_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cvb.add_child(_modal_sub)
	var brow := HBoxContainer.new(); brow.alignment = BoxContainer.ALIGNMENT_CENTER; brow.add_theme_constant_override("separation", 10)
	_modal_cta = AetherTheme.make_button("DIVE INTO THE ABYSS", "primary", "md"); _modal_cta.pressed.connect(restart_run)
	var mbtn := AetherTheme.make_button("← Menu", "glass", "md"); mbtn.pressed.connect(func() -> void: exit_requested.emit())
	brow.add_child(_modal_cta); brow.add_child(mbtn); cvb.add_child(brow)
	_modal_card.add_child(cvb); mc.add_child(_modal_card); _modal_root.add_child(mc); _hud_layer.add_child(_modal_root)

func _make_bar(parent: VBoxContainer, lbl: String, col: Color) -> ProgressBar:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var l := AetherTheme.make_label(lbl, 9, AetherTheme.TEXT_SEC, "extrabold"); l.custom_minimum_size = Vector2(40, 0); row.add_child(l)
	var bar := ProgressBar.new(); bar.show_percentage = false; bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	bar.add_theme_stylebox_override("fill", AetherTheme.box(col, Color.TRANSPARENT, 0, 999, 0, 0))
	row.add_child(bar); parent.add_child(row); return bar

func _show_intro_modal() -> void:
	_show_modal("ABYSSAL VAULT: LEVIATHAN'S WAKE", Color("#14b8a6"), "Pilot Nautilus-IX into the sunken trench, shatter 3 Pressure Relays, use Sonar Depth-Charge to stun foes & clear mines, and defeat the Clockwork Leviathan!", "DIVE INTO THE ABYSS")

func _show_modal(title: String, accent: Color, sub: String, cta: String) -> void:
	_modal_root.visible = true
	_modal_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent, 1, 20, 26, 22, 0.85, 28))
	_modal_title.text = title; _modal_title.add_theme_color_override("font_color", accent)
	_modal_sub.text = sub; _modal_cta.text = cta

func _update_hud() -> void:
	if _hp_bar == null: return
	_hp_bar.value = clampf(float(_player["hp"]), 0.0, 100.0)
	_sonar_bar.value = clampf((1.0 - float(_player["sonar_cd"]) / 4.2) * 100.0, 0.0, 100.0)
	_jet_bar.value = clampf((1.0 - float(_player["jet_cd"]) / 0.90) * 100.0, 0.0, 100.0)
	var st := (_relays_broken * 2) + (1 if _boss_exposed else 0)
	if st != _hud_last_state:
		_hud_last_state = st
		if _boss_exposed:
			_obj_lbl.text = "DEFEAT THE ABYSSAL LEVIATHAN!"
			_boss_hp_wrap.visible = true
		else:
			_obj_lbl.text = "SHATTER PRESSURE RELAYS (%d/3)" % _relays_broken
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
		SpriteAtlas.draw_parallax_backdrop(self, size, game._cam.x, game._cam.y, "abyssal", game._now_sec, Color("#04101c"))

class _TileDraw extends Node2D:
	## Crisp NEAREST pixel-art architectural floor, cathedral walls, walkways & tile props
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		# 1. Deep Abyssal Trench Rim + Tiled Cathedral Flagstone Deck
		SpriteAtlas.draw_tiled_rect(self, "abyssal", 5, 0, Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), 32.0, Color(1, 1, 1, 0.72))
		SpriteAtlas.draw_tiled_rect(self, "abyssal", 0, 0, Rect2(-1056.0, -672.0, 2112.0, 1344.0), 32.0, Color(1, 1, 1, 0.78))
		# 2. Bioluminescent Mossy Chamber Floors (NW Cloister, SW Bell-Crypt, NE Turbine Vault, East Sanctum)
		for cr: Rect2 in [
			Rect2(-416.0, -640.0, 544.0, 416.0),
			Rect2(-416.0, 224.0, 544.0, 416.0),
			Rect2(192.0, -640.0, 416.0, 384.0),
			Rect2(544.0, -448.0, 480.0, 896.0),
		]:
			if cr.intersects(bounds):
				SpriteAtlas.draw_tiled_rect(self, "abyssal", 1, 0, cr, 32.0, Color(1, 1, 1, 0.84))
		# 3. Submerged Brass-Grate Walkways connecting Spawn -> Central Nave -> Leviathan Gate
		for wr: Rect2 in [
			Rect2(-960.0, -48.0, 1888.0, 96.0),
			Rect2(-192.0, -448.0, 64.0, 896.0),
			Rect2(352.0, -448.0, 64.0, 896.0),
		]:
			if wr.intersects(bounds):
				SpriteAtlas.draw_tiled_rect(self, "abyssal", 4, 0, wr, 32.0, Color(1, 1, 1, 0.88))
		# 4. Inlaid Bronze Rune Medallions beneath Relays & Leviathan Sanctum
		for mp: Vector2 in [Vector2(-160.0, -440.0), Vector2(-130.0, 440.0), Vector2(390.0, -430.0), Vector2(750.0, 0.0)]:
			var mr := Rect2(mp.x - 48.0, mp.y - 48.0, 96.0, 96.0)
			if mr.intersects(bounds):
				SpriteAtlas.draw_tile(self, "abyssal", 7, 0, mr, Color(1, 1, 1, 0.90))
		# 5. Architectural Basalt Cathedral Partition Walls + Bastion End-Caps
		for w: Rect2 in game._walls:
			if not w.intersects(bounds): continue
			draw_rect(Rect2(w.position + Vector2(6, 8), w.size), Color(0.02, 0.05, 0.09, 0.68))
			SpriteAtlas.draw_tiled_wall(self, "abyssal", w, Vector2i(2, 0), Vector2i(3, 0), 32.0)
			draw_rect(w, Color(0.08, 0.72, 0.65, 0.45), false, 2.0)
		for cp: Vector2 in game._wall_caps:
			var cr := Rect2(cp.x, cp.y, 32.0, 32.0)
			if cr.intersects(bounds):
				SpriteAtlas.draw_tile(self, "abyssal", 6, 0, cr)
		# 6. Sculpted Sanctuary Pillars, Hydrothermal Chimney Vents, Coral Clusters & Naval Mines
		for pl in game._pillars:
			var pp := Vector2(float(pl["x"]), float(pl["y"])); var pr := float(pl["r"])
			if not bounds.has_point(pp): continue
			draw_circle(pp + Vector2(4, 6), pr + 3.0, Color(0.02, 0.05, 0.09, 0.58))
			SpriteAtlas.draw_tile(self, "abyssal", 6, 0, Rect2(pp.x - pr, pp.y - pr, pr * 2.0, pr * 2.0))
			draw_rect(Rect2(pp.x - pr, pp.y - pr, pr * 2.0, pr * 2.0), Color("#14b8a6"), false, 1.8)
		for v in game._vents:
			var vp := Vector2(float(v["x"]), float(v["y"]))
			if not bounds.has_point(vp): continue
			var warn := clampf((float(v["t"]) - 2.6) / 1.3, 0.0, 1.0)
			SpriteAtlas.draw_tile(self, "abyssal", 1, 1, Rect2(vp.x - 24.0, vp.y - 24.0, 48.0, 48.0))
			draw_arc(vp, float(v["r"]) * (0.45 + warn * 0.55), 0.0, TAU, 20, Color(0.37, 0.92, 0.84, 0.28 + warn * 0.60), 2.2)
		for co in game._corals:
			var cp2 := Vector2(float(co["x"]), float(co["y"]))
			if not bounds.has_point(cp2): continue
			var col_i := int(co["col"])
			if col_i == 3:
				draw_circle(cp2, 26.0, Color(0.08, 0.72, 0.65, 0.14 + sin(now * 4.0 + cp2.x) * 0.04))
			SpriteAtlas.draw_tile(self, "abyssal", col_i, 1, Rect2(cp2.x - 18.0, cp2.y - 18.0, 36.0, 36.0))
		for sm in game._sea_mines:
			var mp2 := Vector2(float(sm["x"]), float(sm["y"]))
			if not bounds.has_point(mp2): continue
			var sfl := float(sm["flash"]) > 0.0
			draw_circle(mp2, 22.0, Color(0.66, 0.33, 0.97, 0.16 + sin(now * 5.0 + mp2.x) * 0.06))
			SpriteAtlas.draw_tile(self, "abyssal", 0, 1, Rect2(mp2.x - 20.0, mp2.y - 20.0, 40.0, 40.0), Color(2.0, 2.0, 2.0, 1.0) if sfl else Color.WHITE)
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.08, 0.72, 0.65, 0.42), false, 3.0)

class _WorldDraw extends Node2D:
	const COL_JET_OUT := Color("#0d9488")
	const COL_JET_IN := Color("#ccfbf1")
	const COL_FLASH := Color(2.0, 2.0, 2.0, 1.0)
	const COL_STUN := Color("#7dd3fc")
	const COL_INVULN := Color(1.0, 1.0, 1.0, 0.58)
	const COL_SHIELD := Color(0.66, 0.33, 0.97, 0.72)
	const COL_HP_BG := Color(0.06, 0.09, 0.16, 0.85)
	const COL_TEAL := Color("#14b8a6")
	const COL_TEAL_GLOW := Color(0.08, 0.72, 0.65, 0.28)
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		# Sunken Cathedral God-Rays & Dash Corridor Telegraphs
		for gx_i in range(4):
			var rx := -680.0 + float(gx_i) * 440.0 + sin(now * 0.4 + float(gx_i)) * 28.0
			draw_colored_polygon(PackedVector2Array([Vector2(rx - 50.0, -HALF_H), Vector2(rx + 65.0, -HALF_H), Vector2(rx + 260.0, HALF_H), Vector2(rx + 85.0, HALF_H)]), Color(0.20, 0.72, 0.78, 0.045))
		for hz in game._hazards:
			EnemyAI.draw_dash_corridor(self, Vector2(float(hz["x1"]), float(hz["y1"])), Vector2(float(hz["x2"]), float(hz["y2"])), float(hz["hw"]), clampf(float(hz["t"]) / float(hz["dur"]), 0.0, 1.0), Color("#a855f7"))
		game._orbs.render(self, now, bounds)
		var p_ref: Dictionary = game._player
		var ppos_e := Vector2(lerpf(float(p_ref["prev_x"]), float(p_ref["x"]), alpha), lerpf(float(p_ref["prev_y"]), float(p_ref["y"]), alpha))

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
				draw_p.y += sin(now * 1.5) * 6.0
				if not game._boss_exposed:
					draw_arc(draw_p, 82.0, now * 1.4, now * 1.4 + TAU, 36, COL_SHIELD, 3.5)
				var bst := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else "move")
				var bt := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if bst == "attack" else eat
				var b_sc := Vector2(1.0 + sin(now * 3.8) * 0.025, 1.0 - sin(now * 3.8) * 0.02)
				SpriteAtlas.draw_entity_state(self, "boss_leviathan", bst, bt, draw_p, 124.0, false, sin(now * 1.9) * 0.045, b_sc, mod)
			elif etype == "relay":
				var rst := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else "move")
				var rt := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if rst == "attack" else eat
				if not SpriteAtlas.draw_entity_state(self, "subboss_relay", rst, rt, draw_p, 96.0, false, 0.0, Vector2.ONE, mod):
					draw_circle(ep, 32.0, COL_TEAL_GLOW)
					draw_arc(ep, 30.0, now * 2.0, now * 2.0 + PI * 1.5, 24, COL_TEAL, 3.5)
					draw_circle(ep, 14.0 + sin(now * 5.0) * 1.8, COL_JET_IN)
			elif etype == "lurker":
				var l_tel := str(e.get("lunge_state", "")) == "telegraph"
				var l_dash := str(e.get("lunge_state", "")) == "dash"
				if l_tel:
					var ldir: Vector2 = e["lunge_dir"]
					draw_line(ep, ep + ldir * 165.0, Color(0.37, 0.92, 0.84, 0.55), 3.0)
					draw_circle(ep, 32.0, Color(0.08, 0.72, 0.65, 0.25))
				draw_p.y += sin(now * 4.0 + float(e["phase_t"])) * 3.2
				var lst := "hurt" if (flash or stunned) else ("attack" if (l_dash or float(e["atk_anim"]) > 0.0) else ("move" if bool(e["alerted"]) else "idle"))
				var lt := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if lst == "attack" else eat
				var l_sc := Vector2(1.16, 0.88) if l_dash else Vector2.ONE
				# enemy_angler_lurker faces LEFT natively -> flip when player is to its right
				SpriteAtlas.draw_entity_state(self, "enemy_angler_lurker", lst, lt, draw_p, 68.0, ep.x < ppos_e.x, 0.0, l_sc, mod)
			else:
				draw_p.y += sin(now * 3.0 + float(e["phase_t"])) * 4.5
				var est := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else ("move" if bool(e["alerted"]) else "idle"))
				var et := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if est == "attack" else eat
				SpriteAtlas.draw_entity_state(self, "enemy_kraken_drone", est, et, draw_p, 64.0, false, sin(now * 2.2 + float(e["phase_t"])) * 0.06, Vector2.ONE, mod)
			if etype != "boss":
				var bw := 50.0 if etype == "relay" else 34.0
				var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw, 4.0), COL_HP_BG)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw * ratio, 4.0), COL_TEAL)

		# Player Bathysphere (fixed draw_set_transform + live hydro-jet flare + recoil!)
		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		var pa := float(p["angle"])
		var fwd := Vector2(cos(pa), sin(pa))
		# Atmospheric Submersible Headlight Cone
		var side_l := Vector2(-fwd.y, fwd.x)
		draw_colored_polygon(PackedVector2Array([ppos + fwd * 18.0, ppos + fwd * 250.0 + side_l * 72.0, ppos + fwd * 250.0 - side_l * 72.0]), Color(0.55, 0.95, 0.92, 0.09))
		var prec := float(p["recoil"])
		var sub_p := ppos - fwd * prec
		var jetting := float(p["jet_timer"]) > 0.0
		var p_moving := absf(float(p["vx"])) > 24.0 or absf(float(p["vy"])) > 24.0
		var jlen := 34.0 if jetting else (20.0 if p_moving else 11.0)
		SpriteAtlas.draw_thruster_flare(self, sub_p - fwd * 28.0, pa + PI, jlen, 7.2 if jetting else 5.0, now, COL_JET_OUT, COL_JET_IN, 0.0)
		var hmod := COL_FLASH if float(p["hit_flash"]) > 0.0 else (COL_INVULN if float(p["invuln"]) > 0.0 else Color.WHITE)
		var hst := "hurt" if float(p["hit_flash"]) > 0.0 else ("dash" if jetting else ("attack" if float(p["atk_anim"]) > 0.0 else ("move" if p_moving else "idle")))
		var ht := maxf(0.0, float(p["atk_dur"]) - float(p["atk_anim"])) if hst == "attack" else float(p["anim_t"])
		var h_sc := Vector2(1.10, 0.92) if jetting else Vector2(1.0 - prec * 0.012, 1.0 + prec * 0.009)
		var b_flip := cos(pa) < 0.0
		var b_rot := clampf(atan2(sin(pa), absf(cos(pa))), -0.45, 0.45) * (-1.0 if b_flip else 1.0)
		SpriteAtlas.draw_entity_state(self, "hero_bathysphere", hst, ht, sub_p, 60.0, b_flip, b_rot, h_sc, hmod)

		# Live VFX layers: cavitation bubbles + harpoon/sonar/maw flashes!
		for bb in game._bubbles:
			var ba := clampf(float(bb["life"]) / float(bb["max"]), 0.0, 1.0)
			var bp2 := Vector2(float(bb["x"]), float(bb["y"]))
			draw_arc(bp2, float(bb["r"]), 0.0, TAU, 10, Color(0.75, 0.98, 0.95, 0.55 * ba), 1.3)
		for mf in game._muzzle_flashes:
			var prog := clampf(float(mf["life"]) / float(mf["max"]), 0.0, 1.0)
			SpriteAtlas.draw_muzzle_plume(self, Vector2(float(mf["x"]), float(mf["y"])), float(mf["a"]), prog, float(mf["s"]), mf["outer"], mf["mid"], mf["core"], str(mf["style"]))
		for exv in game._explosions:
			var eprog := 1.0 - clampf(float(exv["life"]) / float(exv["max"]), 0.0, 1.0)
			SpriteAtlas.draw_vfx_anim(self, str(exv.get("vfx", "vfx_explosion")), Vector2(float(exv["x"]), float(exv["y"])), float(exv["size"]), eprog, float(exv["rot"]))

		for b in game._bullets:
			var bp := Vector2(float(b["x"]), float(b["y"]))
			draw_circle(bp, 10.0, COL_TEAL_GLOW)
			draw_circle(bp, 5.2, Color("#5eead4"))
		for m in game._mines:
			var mp := Vector2(float(m["x"]), float(m["y"]))
			var mc: Color = m["col"]
			draw_circle(mp, float(m["r"]) * 1.8, Color(mc.r, mc.g, mc.b, 0.28))
			draw_circle(mp, float(m["r"]), mc)
			draw_circle(mp, float(m["r"]) * 0.45, Color.WHITE)

		if game._portal_active:
			CombatJuice.draw_rift_portal(self, game._portal_pos, now, "✦ PORTAL: CINDER-RAIL ✦", Color("#f97316"))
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
			if etype != "relay" and not (etype == "boss" and game._boss_exposed): continue
			var sp: Vector2 = game._cam.world_to_screen(Vector2(float(e["x"]), float(e["y"])), size)
			if sp.x >= 28 and sp.x <= size.x - 28 and sp.y >= 28 and sp.y <= size.y - 28: continue
			var c := size * 0.5; var dir := (sp - c).normalized()
			var cp := Vector2(clampf(c.x + dir.x * (size.x * 0.44), 44.0, size.x - 44.0), clampf(c.y + dir.y * (size.y * 0.40), 92.0, size.y - 52.0))
			draw_circle(cp, 8.0, Color("#14b8a6") if etype == "relay" else Color("#a855f7"))
			draw_circle(cp, 3.5, Color.WHITE)

class _RadarDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var sx := (size.x - 10.0) / ARENA_W
		var sy := (size.y - 10.0) / ARENA_H
		var ox := size.x * 0.5; var oy := size.y * 0.5
		for w: Rect2 in game._walls:
			draw_rect(Rect2(ox + w.position.x * sx, oy + w.position.y * sy, maxf(2.0, w.size.x * sx), maxf(2.0, w.size.y * sy)), Color(0.16, 0.36, 0.46, 0.85))
		for e in game._enemies:
			var et := str(e["type"])
			var ep := Vector2(ox + float(e["x"]) * sx, oy + float(e["y"]) * sy)
			var col := Color("#a855f7") if et == "boss" else (Color("#14b8a6") if et == "relay" else Color("#fb7185"))
			draw_circle(ep, 4.2 if et == "boss" else (3.4 if et == "relay" else 2.0), col)
		var pp := Vector2(ox + float(game._player["x"]) * sx, oy + float(game._player["y"]) * sy)
		draw_circle(pp, 3.0, Color.WHITE)
