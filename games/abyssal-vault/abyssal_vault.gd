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

var _tex_hero: Texture2D
var _tex_drone: Texture2D
var _tex_boss: Texture2D

var _player: Dictionary = {}
var _enemies: Array[Dictionary] = []
var _bullets: Array[Dictionary] = []
var _mines: Array[Dictionary] = []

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
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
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
	_tex_hero = load("res://assets/sprites/hero_bathysphere.png") as Texture2D
	_tex_drone = load("res://assets/sprites/enemy_kraken_drone.png") as Texture2D
	_tex_boss = load("res://assets/sprites/boss_leviathan.png") as Texture2D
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
	_world_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_node.add_child(_world_draw)

	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)
	_overlay_draw = _OverlayDraw.new(self)
	_hud_layer.add_child(_overlay_draw)
	AetherTheme.fill_parent(_overlay_draw)

func _seed_world() -> void:
	_bullets.clear(); _mines.clear(); _enemies.clear()
	_fx.clear(); _orbs.clear(); _combo.reset(); _pulse.clear()
	_over = false; _victory_slow_mo = false
	_portal_active = false; _portal_entered_flag = false
	_slow_mo_timer = 0.0; _hitstop_timer = 0.0
	_run_elapsed = 0.0; _last_wall_msec = 0
	_relays_broken = 0; _boss_exposed = false; _hud_last_state = -1

	_player = {
		"x": -620.0, "y": 0.0, "prev_x": -620.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "angle": 0.0, "aim_x": 1.0, "aim_y": 0.0,
		"hp": 100.0, "max_hp": 100.0,
		"fire_cd": 0.0, "jet_timer": 0.0, "jet_cd": 0.0, "sonar_cd": 0.0,
		"invuln": 0.0, "hit_flash": 0.0,
	}
	_cam.snap_to(-620.0, 0.0)

	# 3 Sunken Pressure Relays + Kraken-Drone escorts
	var rpos := [Vector2(-110.0, -400.0), Vector2(-60.0, 410.0), Vector2(410.0, -320.0)]
	for i in range(rpos.size()):
		var rp: Vector2 = rpos[i]
		_enemies.append({
			"type": "relay", "x": rp.x, "y": rp.y, "hp": 210.0, "max_hp": 210.0,
			"r": 34.0, "angle": PI, "fire_cd": 1.1 + float(i) * 0.3, "stun": 0.0,
			"detect_range": 640.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i),
		})
		for d in range(2):
			var off := Vector2(cos(float(d) * PI + 0.8) * 86.0, sin(float(d) * PI + 0.8) * 86.0)
			_enemies.append({
				"type": "drone", "x": rp.x + off.x, "y": rp.y + off.y, "hp": 76.0, "max_hp": 76.0,
				"r": 24.0, "angle": PI, "fire_cd": 1.3 + float(d) * 0.4, "stun": 0.0,
				"detect_range": 560.0, "alerted": false, "hit_flash": 0.0, "phase_t": float(i * 2 + d),
			})

	# Abyssal Clockwork Leviathan Boss
	_enemies.append({
		"type": "boss", "x": 670.0, "y": 0.0, "hp": 940.0, "max_hp": 940.0,
		"r": 64.0, "angle": PI, "fire_cd": 1.2, "volley_idx": 0, "stun": 0.0,
		"detect_range": 860.0, "alerted": false, "hit_flash": 0.0, "phase_t": 0.0,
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
	_cam.add_shake(5.0)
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
	for e in _enemies.duplicate():
		if Vector2(float(e["x"]) - px, float(e["y"]) - py).length() <= 300.0:
			e["stun"] = 1.6 if str(e["type"]) != "boss" else 0.7
			if str(e["type"]) != "boss" or _boss_exposed:
				_damage_enemy(e, 58.0)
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
	_player["jet_cd"] = maxf(0.0, float(_player["jet_cd"]) - dt)
	_player["sonar_cd"] = maxf(0.0, float(_player["sonar_cd"]) - dt)
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)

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
	_player["x"] = clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 48.0, HALF_W - 48.0)
	_player["y"] = clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 48.0, HALF_H - 48.0)

	# Plasma Harpoon Bolts
	if (_mouse_firing or SettingsStore.touch_shoot_held) and float(_player["fire_cd"]) <= 0.0 and not _over:
		_player["fire_cd"] = 0.16
		var a := float(_player["angle"])
		var fwd := Vector2(cos(a), sin(a))
		var px := float(_player["x"]); var py := float(_player["y"])
		_bullets.append({
			"x": px + fwd.x * 26.0, "y": py + fwd.y * 26.0, "sx": px, "sy": py,
			"vx": fwd.x * 880.0, "vy": fwd.y * 880.0,
			"dmg": roundf(26.0 * _combo.get_damage_mult()), "r": 5.5, "life": 0.90,
		})
		_fx.spawn_directional_sparks(px + fwd.x * 26.0, py + fwd.y * 26.0, a, 0.4, Color("#5eead4"), 4, 150.0)

	_update_bullets(dt, tight)
	_update_mines(dt)
	_update_enemies(dt)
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
		e["phase_t"] = float(e["phase_t"]) + dt
		var dist := sqrt(dist_sq)
		if dist <= dr:
			e["alerted"] = true
		if not bool(e["alerted"]):
			continue
		var etype := str(e["type"]); var ta := atan2(dy, dx)
		e["angle"] = ta
		if etype == "drone":
			var spd := 135.0 if dist > 190.0 else -50.0
			e["x"] = float(e["x"]) + (cos(ta) * spd + cos(ta + PI * 0.5) * 80.0) * dt
			e["y"] = float(e["y"]) + (sin(ta) * spd + sin(ta + PI * 0.5) * 80.0) * dt
			if float(e["fire_cd"]) <= 0.0 and dist < 500.0:
				e["fire_cd"] = 1.6
				_mines.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(ta) * 260.0, "vy": sin(ta) * 260.0, "r": 8.0, "dmg": 13.0, "life": 2.8, "col": Color("#a855f7")})
		elif etype == "relay":
			if float(e["fire_cd"]) <= 0.0 and dist < 620.0:
				e["fire_cd"] = 1.8
				for k in range(6):
					var ba := float(e["phase_t"]) + float(k) * (TAU / 6.0)
					_mines.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(ba) * 210.0, "vy": sin(ba) * 210.0, "r": 8.5, "dmg": 14.0, "life": 3.0, "col": Color("#14b8a6")})
		elif etype == "boss":
			var p2 := float(e["hp"]) < float(e["max_hp"]) * 0.5
			e["y"] = clampf(float(e["y"]) + sin(float(e["phase_t"]) * (1.4 if p2 else 0.9)) * (120.0 if p2 else 75.0) * dt, -430.0, 430.0)
			if float(e["fire_cd"]) <= 0.0 and dist < 840.0:
				e["fire_cd"] = 0.95 if p2 else 1.3
				var vi := int(e["volley_idx"]); e["volley_idx"] = vi + 1
				if vi % 3 == 0 and _boss_exposed:
					var cnt := 12 if p2 else 8
					for k in range(cnt):
						var ba := float(e["phase_t"]) + float(k) * (TAU / float(cnt))
						_mines.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(ba) * 240.0, "vy": sin(ba) * 240.0, "r": 9.0, "dmg": 16.0, "life": 3.2, "col": Color("#a855f7")})
				else:
					for k in range(-2 if p2 else -1, 3 if p2 else 2):
						var ba := ta + float(k) * 0.22
						_mines.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(ba) * 320.0, "vy": sin(ba) * 320.0, "r": 9.0, "dmg": 18.0, "life": 2.9, "col": Color("#14b8a6")})

func _damage_enemy(e: Dictionary, dmg: float) -> void:
	if not _enemies.has(e): return
	e["hp"] = float(e["hp"]) - dmg; e["hit_flash"] = 0.12; e["alerted"] = true
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 10.0, str(int(roundf(dmg))), Color("#5eead4"), 0.95)
	CombatJuice.trigger_haptic("hit")
	if float(e["hp"]) <= 0.0:
		var ex := float(e["x"]); var ey := float(e["y"]); var etype := str(e["type"])
		_enemies.erase(e); _combo.register_kill()
		_cam.add_shake(16.0 if etype == "boss" else (10.0 if etype == "relay" else 5.0))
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

class _WorldDraw extends Node2D:
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.08, 0.72, 0.65, 0.25), false, 3.0)
		game._orbs.render(self, now, bounds)

		for e in game._enemies:
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if not bounds.has_point(ep): continue
			var etype := str(e["type"])
			var mod := Color(2.0, 2.0, 2.0, 1.0) if float(e["hit_flash"]) > 0.0 else (Color("#7dd3fc") if float(e["stun"]) > 0.0 else Color.WHITE)
			if etype == "boss":
				if not game._boss_exposed:
					draw_arc(ep, 82.0, now * 1.4, now * 1.4 + TAU, 36, Color(0.66, 0.33, 0.97, 0.72), 3.5)
				if game._tex_boss != null:
					draw_texture_rect(game._tex_boss, Rect2(ep - Vector2(110, 55), Vector2(220, 110)), false, mod)
			elif etype == "relay":
				draw_circle(ep, 32.0, Color(0.08, 0.72, 0.65, 0.28))
				draw_arc(ep, 30.0, now * 2.0, now * 2.0 + PI * 1.5, 24, Color("#14b8a6"), 3.5)
				draw_circle(ep, 14.0, Color("#5eead4"))
			else:
				if game._tex_drone != null:
					draw_texture_rect(game._tex_drone, Rect2(ep - Vector2(30, 30), Vector2(60, 60)), false, mod)
			if etype != "boss":
				var bw := 50.0 if etype == "relay" else 34.0
				var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw, 4.0), Color(0.06, 0.09, 0.16, 0.85))
				draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 12.0, bw * ratio, 4.0), Color("#14b8a6"))

		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		draw_set_transform(ppos, float(p["angle"]), Vector2.ONE)
		if game._tex_hero != null:
			var hmod := Color(2.0, 2.0, 2.0, 1.0) if float(p["hit_flash"]) > 0.0 else (Color(1, 1, 1, 0.55) if float(p["invuln"]) > 0.0 else Color.WHITE)
			draw_texture_rect(game._tex_hero, Rect2(Vector2(-34, -28), Vector2(68, 56)), false, hmod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for b in game._bullets:
			var bp := Vector2(float(b["x"]), float(b["y"]))
			draw_circle(bp, 10.0, Color(0.08, 0.72, 0.65, 0.30))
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
