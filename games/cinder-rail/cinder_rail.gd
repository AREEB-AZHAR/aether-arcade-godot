extends Node2D
## Cinder-Rail: Magma Foundry — 6th Realm (Armored Steampunk Mech Arena Brawler).
## Custom pixel-art sprites (hero_mech, enemy_forge_spider, boss_colossus),
## 3-layer volcanic foundry parallax, 3-Pellet Molten Scatter-Cannon, Piston Charge, Anvil Quake.

signal victory_triggered(elapsed_ms: int, subtitle: String)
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

var _player: Dictionary = {}
var _enemies: Array[Dictionary] = []
var _corpses: Array[Dictionary] = []
var _muzzle_flashes: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _shell_sparks: Array[Dictionary] = []
var _bullets: Array[Dictionary] = []
var _magma_bolts: Array[Dictionary] = []

var _started: bool = false
var _over: bool = false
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
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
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
	_bullets.clear(); _magma_bolts.clear(); _enemies.clear(); _corpses.clear(); _muzzle_flashes.clear(); _explosions.clear(); _shell_sparks.clear()
	_fx.clear(); _orbs.clear(); _combo.reset(); _pulse.clear()
	_over = false; _death_t = 0.0; _victory_slow_mo = false
	_slow_mo_timer = 0.0; _hitstop_timer = 0.0
	_run_elapsed = 0.0; _last_wall_msec = 0
	_crucibles_broken = 0; _boss_exposed = false; _hud_last_state = -1

	_player = {
		"x": -620.0, "y": 0.0, "prev_x": -620.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "angle": 0.0, "aim_x": 1.0, "aim_y": 0.0,
		"hp": 115.0, "max_hp": 115.0,
		"fire_cd": 0.0, "charge_timer": 0.0, "charge_cd": 0.0, "quake_cd": 0.0,
		"invuln": 0.0, "hit_flash": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.24,
	}
	_cam.snap_to(-620.0, 0.0)

	# 3 Magma Crucibles + Clockwork Forge-Spiders
	var cpos := [Vector2(-120.0, -410.0), Vector2(-70.0, 410.0), Vector2(400.0, -330.0)]
	for i in range(cpos.size()):
		var cp: Vector2 = cpos[i]
		_enemies.append({
			"type": "crucible", "x": cp.x, "y": cp.y, "hp": 230.0, "max_hp": 230.0,
			"r": 36.0, "angle": PI, "fire_cd": 1.0 + float(i) * 0.3, "stun": 0.0,
			"detect_range": 640.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i),
			"recoil": 0.0, "anim_t": float(i) * 0.5, "atk_anim": 0.0, "atk_dur": 0.24,
		})
		for d in range(2):
			var off := Vector2(cos(float(d) * PI + 0.5) * 86.0, sin(float(d) * PI + 0.5) * 86.0)
			_enemies.append({
				"type": "spider", "x": cp.x + off.x, "y": cp.y + off.y, "hp": 84.0, "max_hp": 84.0,
				"r": 24.0, "angle": PI, "fire_cd": 1.2 + float(d) * 0.4, "stun": 0.0,
				"detect_range": 560.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i * 2 + d),
				"recoil": 0.0, "anim_t": float(i * 2 + d) * 0.4, "atk_anim": 0.0, "atk_dur": 0.20,
			})

	# Molten Anvil Colossus Boss
	_enemies.append({
		"type": "boss", "x": 670.0, "y": 0.0, "hp": 1020.0, "max_hp": 1020.0,
		"r": 68.0, "angle": PI, "fire_cd": 1.15, "volley_idx": 0, "stun": 0.0,
		"detect_range": 860.0, "alerted": false, "hit_flash": 0.0, "phase_t": 0.0,
		"recoil": 0.0, "anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.28,
	})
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
		return
	var mv := SettingsStore.get_move_vector("cinder-rail")
	var dir := mv.normalized() if mv.length() > 0.15 else Vector2(float(_player["aim_x"]), float(_player["aim_y"])).normalized()
	_player["vx"] = dir.x * 760.0; _player["vy"] = dir.y * 760.0
	_player["charge_timer"] = 0.22; _player["charge_cd"] = 0.95
	_player["invuln"] = maxf(float(_player["invuln"]), 0.30)
	_cam.add_shake(6.5)
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 58.0, Color("#f97316"), 0.24, 3.5)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#fbbf24"), 16, 220.0)
	CombatJuice.trigger_haptic("dash")

func _trigger_quake() -> void:
	if float(_player["quake_cd"]) > 0.0:
		return
	_player["quake_cd"] = 4.0
	var px := float(_player["x"]); var py := float(_player["y"])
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
	if not is_gameplay_active():
		return
	if event is InputEventMouseButton:
		if SettingsStore.should_show_touch_controls():
			return
		var mb := event as InputEventMouseButton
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
	if _shell_paused:
		return
	if _started and not _over and not _victory_slow_mo:
		_run_elapsed += wall_dt
	if _over and float(_player.get("hp", 1.0)) <= 0.0:
		_death_t += wall_dt
	_bg_canvas.queue_redraw()
	_world_draw.queue_redraw()
	_overlay_draw.queue_redraw()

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
	_player["charge_cd"] = maxf(0.0, float(_player["charge_cd"]) - dt)
	_player["quake_cd"] = maxf(0.0, float(_player["quake_cd"]) - dt)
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
		# Ram damage while piston-charging!
		for e in _enemies.duplicate():
			if Vector2(float(e["x"]) - float(_player["x"]), float(e["y"]) - float(_player["y"])).length() < float(e["r"]) + 28.0:
				if str(e["type"]) != "boss" or _boss_exposed:
					_damage_enemy(e, 24.0 * dt * 10.0)
	else:
		var spd := 310.0 * _combo.get_speed_mult()
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * 10.0))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * 10.0))
	_player["x"] = clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 48.0, HALF_W - 48.0)
	_player["y"] = clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 48.0, HALF_H - 48.0)

	# 3-Pellet Molten Scatter-Cannon
	if (_mouse_firing or SettingsStore.touch_shoot_held) and float(_player["fire_cd"]) <= 0.0 and not _over:
		_player["fire_cd"] = 0.28
		_player["atk_anim"] = 0.24
		_player["atk_dur"] = 0.24
		_player["recoil"] = 7.5
		var a := float(_player["angle"])
		var px := float(_player["x"]); var py := float(_player["y"])
		for off: float in [-0.14, 0.0, 0.14]:
			var ba := a + off
			_bullets.append({
				"x": px + cos(ba) * 28.0, "y": py + sin(ba) * 28.0, "sx": px, "sy": py,
				"vx": cos(ba) * 820.0, "vy": sin(ba) * 820.0,
				"dmg": roundf(17.0 * _combo.get_damage_mult()), "r": 5.2, "life": 0.72,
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

	_update_bullets(dt, tight)
	_update_magma_bolts(dt)
	_update_enemies(dt)
	_combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_orbs.update(dt, float(_player["x"]), float(_player["y"]), 165.0, 30.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(v))
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 24.0, "+%d ARMOR" % v, Color("#fbbf24"), 0.9)
	)
	_cam.follow(float(_player["x"]), float(_player["y"]), float(_player["aim_x"]), float(_player["aim_y"]), 60.0, dt, 7.5)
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
		var hit := false
		for e in _enemies.duplicate():
			var er := float(e["r"]) + float(b["r"])
			if Vector2(nx - float(e["x"]), ny - float(e["y"])).length_squared() <= er * er:
				if str(e["type"]) == "boss" and not _boss_exposed:
					_fx.spawn_burst(nx, ny, Color("#fbbf24"), 4, 100.0)
					_fx.spawn_text(nx, ny - 18.0, "SHIELDED — BREAK CRUCIBLES!", Color("#fbbf24"), 0.85)
				else:
					_damage_enemy(e, float(b["dmg"]))
				hit = true; break
		if hit:
			_bullets.remove_at(i)
		i -= 1

func _update_magma_bolts(dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var i := _magma_bolts.size() - 1
	while i >= 0:
		var m := _magma_bolts[i]
		m["life"] = float(m["life"]) - dt
		if float(m["life"]) <= 0.0:
			_magma_bolts.remove_at(i); i -= 1; continue
		m["x"] = float(m["x"]) + float(m["vx"]) * dt
		m["y"] = float(m["y"]) + float(m["vy"]) * dt
		if Vector2(float(m["x"]) - px, float(m["y"]) - py).length() < float(m["r"]) + 16.0:
			if float(_player["invuln"]) <= 0.0 and float(_player["charge_timer"]) <= 0.0:
				_damage_player(float(m["dmg"]))
				_magma_bolts.remove_at(i)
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
		if etype == "spider":
			var spd := 165.0 if dist > 160.0 else -40.0
			e["x"] = float(e["x"]) + cos(ta) * spd * dt
			e["y"] = float(e["y"]) + sin(ta) * spd * dt
			if float(e["fire_cd"]) <= 0.0 and dist < 480.0:
				e["fire_cd"] = 1.45
				e["atk_anim"] = 0.20; e["atk_dur"] = 0.20; e["recoil"] = 3.5
				var ex := float(e["x"]); var ey := float(e["y"])
				_magma_bolts.append({"x": ex + cos(ta) * 18.0, "y": ey + sin(ta) * 18.0, "vx": cos(ta) * 310.0, "vy": sin(ta) * 310.0, "r": 8.0, "dmg": 14.0, "life": 2.4, "col": Color("#f97316")})
				_muzzle_flashes.append({
					"x": ex + cos(ta) * 20.0, "y": ey + sin(ta) * 20.0, "vx": cos(ta) * 45.0, "vy": sin(ta) * 45.0,
					"a": ta, "life": 0.16, "max": 0.16, "s": 0.65, "style": "fire",
					"outer": Color("#f97316"), "mid": Color("#fde047"), "core": Color.WHITE,
				})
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
			e["y"] = clampf(float(e["y"]) + sin(float(e["phase_t"]) * (1.4 if p2 else 0.85)) * (110.0 if p2 else 68.0) * dt, -420.0, 420.0)
			if float(e["fire_cd"]) <= 0.0 and dist < 840.0:
				e["fire_cd"] = 0.90 if p2 else 1.25
				e["atk_anim"] = 0.28; e["atk_dur"] = 0.28; e["recoil"] = 7.0
				var vi := int(e["volley_idx"]); e["volley_idx"] = vi + 1
				var bx0 := float(e["x"]); var by0 := float(e["y"])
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

func _damage_enemy(e: Dictionary, dmg: float) -> void:
	if not _enemies.has(e): return
	e["hp"] = float(e["hp"]) - dmg; e["hit_flash"] = 0.12; e["alerted"] = true
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 10.0, str(int(roundf(dmg))), Color("#fde047"), 0.95)
	CombatJuice.trigger_haptic("hit")
	if float(e["hp"]) <= 0.0:
		var ex := float(e["x"]); var ey := float(e["y"]); var etype := str(e["type"])
		var death_key := "boss_colossus" if etype == "boss" else ("subboss_crucible" if etype == "crucible" else "enemy_forge_spider")
		if SpriteAtlas.has_entity_state(death_key, "death"):
			var ea_d := float(e["angle"])
			_corpses.append({
				"key": death_key, "x": ex, "y": ey,
				"h": 160.0 if etype == "boss" else (96.0 if etype == "crucible" else 64.0),
				"flip": (ex < float(_player["x"])) if etype == "boss" else false,
				"rot": (ea_d + PI * 0.5) if etype == "spider" else 0.0,
				"t": 0.0, "dur": SpriteAtlas.get_entity_state_duration(death_key, "death", 0.65),
			})
		_enemies.erase(e); _combo.register_kill()
		_cam.add_shake(16.0 if etype == "boss" else (10.0 if etype == "crucible" else 5.0))
		_explosions.append({"x": ex, "y": ey, "size": 220.0 if etype == "boss" else (138.0 if etype == "crucible" else 92.0), "life": 0.44 if etype == "boss" else 0.30, "max": 0.44 if etype == "boss" else 0.30, "rot": randf() * TAU})
		_fx.spawn_burst(ex, ey, Color("#f97316"), 28 if etype == "boss" else 16, 240.0)
		_orbs.spawn(ex, ey, "hp", 16 if etype == "crucible" else 9)
		if etype == "crucible":
			_crucibles_broken += 1
			_fx.spawn_ring(ex, ey, 140.0, Color("#f97316"), 0.45, 5.0)
			if _crucibles_broken >= 3:
				_boss_exposed = true
				_pulse.trigger(Color("#f97316"), 0.34, 0.30)
				_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 48.0, "COLOSSUS HEAT-SHIELD SHATTERED!", Color("#fde047"), 1.3)
		elif etype == "boss":
			_over = true; _victory_slow_mo = true; _slow_mo_timer = 2.4; _slow_mo_scale = 0.2
			_magma_bolts.clear()
			_fx.spawn_ring(ex, ey, 240.0, Color("#f97316"), 0.65, 6.0)
			_fx.spawn_ring(ex, ey, 165.0, Color("#fde047"), 0.55, 5.0)
			_fx.spawn_text(ex, ey - 50.0, "MOLTEN ANVIL COLOSSUS TOPPLED!", Color("#fde047"), 1.35)
			victory_triggered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))), "3 Magma Crucibles & Molten Anvil Colossus toppled")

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
		SaveStore.record_result("cinder-rail", false)
		_show_modal("MECH OVERHEATED", Color("#fb7185"), "Tip: Smash Forge-Spiders with Piston Charge and trigger Anvil Quake (E / QUAKE) to clear magma salvos!", "REBOOT VULCAN-IV")

func _build_hud() -> void:
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12); vit.custom_minimum_size = Vector2(188, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.84), Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.32), 1, 12, 12, 9))
	var vvb := VBoxContainer.new(); vvb.add_theme_constant_override("separation", 5)
	_hp_bar = _make_bar(vvb, "ARMOR", Color("#f97316"))
	_quake_bar = _make_bar(vvb, "QUAKE", Color("#ef4444"))
	_charge_bar = _make_bar(vvb, "DASH", Color("#fbbf24"))
	vit.add_child(vvb); _hud_layer.add_child(vit)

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
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.98, 0.45, 0.09, 0.28), false, 3.0)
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
			else:
				var est := "hurt" if (flash or stunned) else ("attack" if float(e["atk_anim"]) > 0.0 else ("move" if bool(e["alerted"]) else "idle"))
				var et := maxf(0.0, float(e["atk_dur"]) - float(e["atk_anim"])) if est == "attack" else eat
				var s_bob := absf(sin(eat * 11.0)) * 2.0 if bool(e["alerted"]) else 0.0
				# enemy_forge_spider faces UP (-PI/2) natively -> rotate by ea + PI/2 so mandibles face the player!
				var spider_rot := ea + PI * 0.5 + (sin(eat * 11.0) * 0.06 if bool(e["alerted"]) else 0.0)
				SpriteAtlas.draw_entity_state(self, "enemy_forge_spider", est, et, draw_p + Vector2(0.0, -s_bob), 64.0, false, spider_rot, Vector2.ONE, mod)
			if etype != "boss":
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
		SpriteAtlas.draw_entity_state(self, "hero_mech", hst, ht, mech_p + Vector2(0.0, 0.0 if p_dead else -m_bob), 76.0, flip_mech, 0.0, h_sc, Color.WHITE if p_dead else hmod, false, Transform2D.IDENTITY, p_dead)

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
