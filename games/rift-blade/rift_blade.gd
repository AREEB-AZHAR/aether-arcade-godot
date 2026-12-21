extends Node2D
## Rift-Blade: Neon Ronin — Standalone Endless Wave Melee Katana Arena.
## Pure melee combat: Blink-Slash (kills reset cooldown!), Katana Parry (reflects
## energy waves & staggers telegraphed strikes), Shadow-Step, escalating waves + Shogun Kurogane boss.
## Leaderboard ranks by Highest Wave Reached.

signal victory_triggered(score_val: int, subtitle: String)
signal exit_requested

const ARENA_W: float = 1600.0
const ARENA_H: float = 1000.0
const HALF_W: float = ARENA_W * 0.5
const HALF_H: float = ARENA_H * 0.5

var _cam := AetherCamera.new(720.0)
var _fx := ParticleSystem.new()
var _orbs := CombatJuice.MagneticOrbPool.new()
var _combo := CombatJuice.ComboTracker.new()
var _pulse := CombatJuice.ScreenPulse.new()

var _tex_hero: Texture2D
var _tex_enemy: Texture2D
var _tex_boss: Texture2D

var _player: Dictionary = {}
var _enemies: Array[Dictionary] = []
var _waves_proj: Array[Dictionary] = []
var _slash_trails: Array[Dictionary] = []
var _petals: Array[Dictionary] = []

var _started: bool = false
var _over: bool = false
var _shell_paused: bool = false
var _hitstop_timer: float = 0.0
var _run_elapsed: float = 0.0
var _now_sec: float = 0.0
var _last_wall_msec: int = 0

var _wave: int = 1
var _best_wave_cleared: int = 0
var _wave_spawn_left: int = 0
var _wave_spawn_cd: float = 0.0
var _wave_banner_timer: float = 0.0
var _kills: int = 0
var _parries: int = 0
var _blink_resets: int = 0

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
var _slash_bar: ProgressBar
var _parry_bar: ProgressBar
var _wave_lbl: Label
var _sub_hud_lbl: Label

func _ready() -> void:
	_tex_hero = load("res://assets/sprites/hero_ronin.png") as Texture2D
	_tex_enemy = load("res://assets/sprites/enemy_samurai.png") as Texture2D
	_tex_boss = load("res://assets/sprites/boss_shogun.png") as Texture2D
	_seed_petals()
	_setup_layers()
	_build_hud()
	_seed_world()
	_show_intro_modal()

func _seed_petals() -> void:
	_petals.clear()
	for _i in range(28):
		_petals.append({
			"x": randf_range(-HALF_W, HALF_W),
			"y": randf_range(-HALF_H, HALF_H),
			"vx": randf_range(-34.0, -14.0),
			"vy": randf_range(16.0, 38.0),
			"s": randf_range(2.5, 4.5),
			"ph": randf() * TAU,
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
	_world_node.add_child(_world_draw)

	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)
	_overlay_draw = _OverlayDraw.new(self)
	_hud_layer.add_child(_overlay_draw)
	AetherTheme.fill_parent(_overlay_draw)

func _seed_world() -> void:
	_enemies.clear(); _waves_proj.clear(); _slash_trails.clear()
	_fx.clear(); _orbs.clear(); _combo.reset(); _pulse.clear()
	_over = false; _hitstop_timer = 0.0
	_run_elapsed = 0.0; _last_wall_msec = 0
	_wave = 1; _best_wave_cleared = 0
	_kills = 0; _parries = 0; _blink_resets = 0

	_player = {
		"x": 0.0, "y": 0.0, "prev_x": 0.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "aim_x": 1.0, "aim_y": 0.0, "facing": 1.0,
		"hp": 100.0, "max_hp": 100.0,
		"slash_cd": 0.0, "slash_buffer": 0.0,
		"parry_timer": 0.0, "parry_cd": 0.0,
		"step_timer": 0.0, "step_cd": 0.0,
		"invuln": 0.0, "hit_flash": 0.0,
	}
	_cam.snap_to(0.0, 0.0)
	_begin_wave(1)
	_update_hud()

func _begin_wave(w: int) -> void:
	_wave = w
	_wave_banner_timer = 2.0
	_wave_spawn_left = 4 + w * 2
	_wave_spawn_cd = 0.45
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 52.0, ("WAVE %d — SHOGUN KUROGANE!" if w % 4 == 0 else "WAVE %d") % w, Color("#ec4899") if w % 4 == 0 else Color("#fde68a"), 1.35)
	if w % 4 == 0:
		_spawn_enemy("shogun")
		_wave_spawn_left = maxi(2, int(floor(float(w) / 2.0)))

func _spawn_enemy(forced_type: String = "") -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var ang := randf() * TAU
	var dist := randf_range(340.0, 520.0)
	var sx := clampf(px + cos(ang) * dist, -HALF_W + 64.0, HALF_W - 64.0)
	var sy := clampf(py + sin(ang) * dist, -HALF_H + 64.0, HALF_H - 64.0)
	var etype := forced_type
	if etype.is_empty():
		etype = "slicer" if (_wave >= 2 and randf() < 0.38) else "ashigaru"
	var scale_hp := 1.0 + float(_wave - 1) * 0.14
	match etype:
		"shogun":
			_enemies.append({
				"type": "shogun", "x": sx, "y": sy, "r": 46.0,
				"hp": roundf(290.0 * scale_hp), "max_hp": roundf(290.0 * scale_hp),
				"spd": 165.0, "state": "APPROACH", "timer": 0.9, "windup_max": 0.62,
				"atk_a": 0.0, "stun": 0.0, "hit_flash": 0.0, "facing": -1.0,
			})
		"slicer":
			_enemies.append({
				"type": "slicer", "x": sx, "y": sy, "r": 24.0,
				"hp": roundf(58.0 * scale_hp), "max_hp": roundf(58.0 * scale_hp),
				"spd": 135.0, "state": "APPROACH", "timer": 1.1, "windup_max": 0.55,
				"atk_a": 0.0, "stun": 0.0, "hit_flash": 0.0, "facing": -1.0,
			})
		_:
			_enemies.append({
				"type": "ashigaru", "x": sx, "y": sy, "r": 24.0,
				"hp": roundf(48.0 * scale_hp), "max_hp": roundf(48.0 * scale_hp),
				"spd": 185.0, "state": "APPROACH", "timer": 0.7, "windup_max": 0.52,
				"atk_a": 0.0, "stun": 0.0, "hit_flash": 0.0, "facing": -1.0,
			})

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true

func set_shell_paused(p: bool) -> void:
	_shell_paused = p

func is_gameplay_active() -> bool:
	return _started and not _over and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if not is_gameplay_active() or not pressed:
		return
	match action_name:
		"shoot":
			_apply_touch_auto_aim()
			_player["slash_buffer"] = 0.14
		"parry":
			_trigger_parry()
		"step":
			_trigger_shadow_step()

func _apply_touch_auto_aim() -> void:
	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x
		_player["aim_y"] = SettingsStore.touch_aim.y
		return
	if not SettingsStore.aim_assist:
		return
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), _enemies, 360.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x; _player["aim_y"] = dv.y

func _trigger_shadow_step() -> void:
	if float(_player["step_cd"]) > 0.0:
		return
	var mv := SettingsStore.get_move_vector("rift-blade")
	var dir := mv.normalized() if mv.length() > 0.15 else Vector2(float(_player["aim_x"]), float(_player["aim_y"])).normalized()
	_player["vx"] = dir.x * 680.0; _player["vy"] = dir.y * 680.0
	_player["step_timer"] = 0.16; _player["step_cd"] = 0.85
	_player["invuln"] = maxf(float(_player["invuln"]), 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#a855f7"), 10, 170.0)
	CombatJuice.trigger_haptic("dash")

func _trigger_parry() -> void:
	if float(_player["parry_cd"]) > 0.0:
		return
	_player["parry_timer"] = 0.30
	_player["parry_cd"] = 0.62
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 56.0, Color("#fde047"), 0.26, 3.0)
	CombatJuice.trigger_haptic("light")

func _execute_blink_slash() -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	var dir := Vector2(float(_player["aim_x"]), float(_player["aim_y"])).normalized()
	var dash_len := 215.0
	var nx := clampf(px + dir.x * dash_len, -HALF_W + 32.0, HALF_W - 32.0)
	var ny := clampf(py + dir.y * dash_len, -HALF_H + 32.0, HALF_H - 32.0)
	_player["x"] = nx; _player["y"] = ny
	_player["prev_x"] = nx; _player["prev_y"] = ny
	_player["facing"] = 1.0 if dir.x >= 0.0 else -1.0
	_player["invuln"] = maxf(float(_player["invuln"]), 0.22)
	_player["slash_cd"] = 0.72
	_player["slash_buffer"] = 0.0

	_slash_trails.append({"x1": px, "y1": py, "x2": nx, "y2": ny, "life": 0.22, "max_life": 0.22})
	var killed := 0
	var hit_any := false
	for e in _enemies.duplicate():
		var d := AetherPhysics.dist_to_segment(float(e["x"]), float(e["y"]), px, py, nx, ny)
		if d <= float(e["r"]) + 34.0:
			hit_any = true
			var crit := float(e["stun"]) > 0.0
			var dmg := roundf((115.0 if crit else 56.0) * _combo.get_damage_mult())
			if _damage_enemy(e, dmg, crit):
				killed += 1

	if killed > 0:
		_player["slash_cd"] = 0.0 # Instant cooldown reset on kill!
		_blink_resets += killed
		_hitstop_timer = 0.042
		_cam.add_shake(9.5)
		_pulse.trigger(Color("#ec4899"), 0.22, 0.18)
		_fx.spawn_text(nx, ny - 36.0, "✦ SLASH RESET! x%d" % killed if killed > 1 else "✦ SLASH RESET!", Color("#fde047"), 1.15)
		CombatJuice.trigger_haptic("crit")
	elif hit_any:
		_hitstop_timer = 0.025
		_cam.add_shake(5.5)
		CombatJuice.trigger_haptic("hit")
	else:
		CombatJuice.trigger_haptic("dash")

func _damage_enemy(e: Dictionary, dmg: float, is_crit: bool = false) -> bool:
	if not _enemies.has(e):
		return false
	e["hp"] = float(e["hp"]) - dmg
	e["hit_flash"] = 0.14
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 12.0, ("CRIT %d!" if is_crit else "%d") % int(roundf(dmg)), Color("#fde047") if is_crit else Color("#f9a8d4"), 1.2 if is_crit else 1.0)
	_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#ec4899"), 10, 190.0)
	if float(e["hp"]) <= 0.0:
		var ex := float(e["x"]); var ey := float(e["y"]); var is_boss := str(e["type"]) == "shogun"
		_enemies.erase(e)
		_kills += 1
		_combo.register_kill()
		_fx.spawn_burst(ex, ey, Color("#a855f7"), 28 if is_boss else 16, 260.0)
		_orbs.spawn(ex, ey, "hp", 18 if is_boss else 7)
		if is_boss:
			_fx.spawn_ring(ex, ey, 160.0, Color("#ec4899"), 0.50, 5.0)
			_fx.spawn_text(ex, ey - 46.0, "SHOGUN DEFEATED!", Color("#fde047"), 1.35)
		return true
	return false

func _damage_player(dmg: float) -> void:
	if _over or float(_player["invuln"]) > 0.0:
		return
	_player["hp"] = maxf(0.0, float(_player["hp"]) - dmg)
	_player["invuln"] = 0.58; _player["hit_flash"] = 0.14
	_cam.add_shake(11.0); _pulse.trigger(Color("#ef4444"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 28.0, "-%d" % int(roundf(dmg)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if float(_player["hp"]) <= 0.0:
		_over = true
		var score_wave := maxi(1, maxi(_best_wave_cleared, _wave))
		victory_triggered.emit(score_wave, "Reached Wave %d • %d Kills • %d Parries • %d Resets" % [score_wave, _kills, _parries, _blink_resets])

func _input(event: InputEvent) -> void:
	if not is_gameplay_active():
		return
	if event is InputEventMouseButton and event.pressed:
		if SettingsStore.should_show_touch_controls():
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_player["slash_buffer"] = 0.14
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_trigger_parry()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ks := SettingsStore.keycode_to_key_string((event as InputEventKey).keycode)
		if ks == SettingsStore.get_keybind("rift-blade", "step") or (event as InputEventKey).keycode == KEY_SPACE:
			_trigger_shadow_step()
		elif ks == SettingsStore.get_keybind("rift-blade", "parry"):
			_trigger_parry()

func _process(_delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	if _last_wall_msec == 0:
		_last_wall_msec = now_ms
	var wall_dt := clampf(float(now_ms - _last_wall_msec) / 1000.0, 0.0, 0.5)
	_last_wall_msec = now_ms
	_now_sec += wall_dt
	if _shell_paused:
		return
	if _started and not _over:
		_run_elapsed += wall_dt
	_bg_canvas.queue_redraw()
	_world_draw.queue_redraw()
	_overlay_draw.queue_redraw()

func _physics_process(raw_dt: float) -> void:
	if _shell_paused or not _started or _over:
		return
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - raw_dt)
		return
	_step(raw_dt)

func _step(dt: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
	_player["slash_cd"] = maxf(0.0, float(_player["slash_cd"]) - dt)
	_player["slash_buffer"] = maxf(0.0, float(_player["slash_buffer"]) - dt)
	_player["parry_timer"] = maxf(0.0, float(_player["parry_timer"]) - dt)
	_player["parry_cd"] = maxf(0.0, float(_player["parry_cd"]) - dt)
	_player["step_cd"] = maxf(0.0, float(_player["step_cd"]) - dt)
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_wave_banner_timer = maxf(0.0, _wave_banner_timer - dt)

	# Aim
	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x; _player["aim_y"] = SettingsStore.touch_aim.y
	elif not SettingsStore.should_show_touch_controls():
		var mw := _cam.screen_to_world(get_viewport().get_mouse_position(), vs)
		var av := Vector2(mw.x - float(_player["x"]), mw.y - float(_player["y"]))
		if av.length() > 4.0:
			var an := av.normalized()
			_player["aim_x"] = an.x; _player["aim_y"] = an.y
	_player["facing"] = 1.0 if float(_player["aim_x"]) >= 0.0 else -1.0

	# Buffered Blink-Slash
	if float(_player["slash_buffer"]) > 0.0 and float(_player["slash_cd"]) <= 0.0:
		_execute_blink_slash()

	# Movement
	var mv := SettingsStore.get_move_vector("rift-blade")
	if float(_player["step_timer"]) > 0.0:
		_player["step_timer"] = float(_player["step_timer"]) - dt
	else:
		var spd := 335.0 * _combo.get_speed_mult()
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * 14.0))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * 14.0))
	_player["x"] = clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 30.0, HALF_W - 30.0)
	_player["y"] = clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 30.0, HALF_H - 30.0)

	# Wave spawner & progression
	if _wave_spawn_left > 0:
		_wave_spawn_cd -= dt
		if _wave_spawn_cd <= 0.0:
			_wave_spawn_left -= 1
			_wave_spawn_cd = maxf(0.45, 1.35 - float(_wave) * 0.06)
			_spawn_enemy()
	elif _enemies.is_empty():
		_best_wave_cleared = _wave
		_player["hp"] = minf(100.0, float(_player["hp"]) + 20.0)
		_begin_wave(_wave + 1)

	# Update enemies
	var px := float(_player["x"]); var py := float(_player["y"])
	var parrying := float(_player["parry_timer"]) > 0.0
	for e in _enemies:
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		if float(e["stun"]) > 0.0:
			e["stun"] = maxf(0.0, float(e["stun"]) - dt)
			continue
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var dist := sqrt(dx * dx + dy * dy)
		var ta := atan2(dy, dx)
		e["facing"] = 1.0 if dx >= 0.0 else -1.0
		var st := str(e["state"])
		var etype := str(e["type"])
		e["timer"] = float(e["timer"]) - dt
		if st == "APPROACH":
			var desired := 240.0 if etype == "slicer" else 56.0
			if dist > desired:
				e["x"] = float(e["x"]) + cos(ta) * float(e["spd"]) * dt
				e["y"] = float(e["y"]) + sin(ta) * float(e["spd"]) * dt
			if float(e["timer"]) <= 0.0 and dist <= (360.0 if etype != "ashigaru" else 135.0):
				e["state"] = "WINDUP"
				e["timer"] = float(e["windup_max"])
				e["atk_a"] = ta
		elif st == "WINDUP":
			if float(e["timer"]) <= 0.0:
				e["state"] = "APPROACH"
				e["timer"] = 1.25 if etype == "shogun" else 1.45
				var aa := float(e["atk_a"])
				if etype == "slicer":
					_waves_proj.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(aa) * 380.0, "vy": sin(aa) * 380.0, "r": 12.0, "friendly": false, "dmg": 18.0, "life": 2.4})
				elif etype == "shogun":
					for k in [-1, 0, 1]:
						var ba := aa + float(k) * 0.24
						_waves_proj.append({"x": float(e["x"]), "y": float(e["y"]), "vx": cos(ba) * 360.0, "vy": sin(ba) * 360.0, "r": 14.0, "friendly": false, "dmg": 22.0, "life": 2.6})
					# Iaijutsu lunge
					e["x"] = clampf(float(e["x"]) + cos(aa) * 140.0, -HALF_W + 48.0, HALF_W - 48.0)
					e["y"] = clampf(float(e["y"]) + sin(aa) * 140.0, -HALF_H + 48.0, HALF_H - 48.0)
					if Vector2(float(e["x"]) - px, float(e["y"]) - py).length() <= 84.0:
						if parrying:
							_trigger_parry_success(e, px, py)
						else:
							_damage_player(24.0)
				else:
					e["x"] = clampf(float(e["x"]) + cos(aa) * 68.0, -HALF_W + 40.0, HALF_W - 40.0)
					e["y"] = clampf(float(e["y"]) + sin(aa) * 68.0, -HALF_H + 40.0, HALF_H - 40.0)
					if Vector2(float(e["x"]) - px, float(e["y"]) - py).length() <= 68.0:
						if parrying:
							_trigger_parry_success(e, px, py)
						else:
							_damage_player(16.0)

	# Update neon energy slash waves (parryable!)
	var i := _waves_proj.size() - 1
	while i >= 0:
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
				if Vector2(wx - float(e["x"]), wy - float(e["y"])).length_squared() <= pow(float(e["r"]) + float(wp["r"]) + 8.0, 2.0):
					_damage_enemy(e, 140.0, true)
					hit = true; break
			if hit:
				_waves_proj.remove_at(i)
		else:
			var dp := Vector2(wx - px, wy - py).length()
			if parrying and dp <= 62.0:
				wp["friendly"] = true
				wp["vx"] = -float(wp["vx"]) * 2.2
				wp["vy"] = -float(wp["vy"]) * 2.2
				_parries += 1
				_player["slash_cd"] = 0.0
				_player["parry_cd"] = 0.12
				_hitstop_timer = 0.06
				_cam.add_shake(11.0)
				_pulse.trigger(Color("#fde047"), 0.28, 0.22)
				_fx.spawn_ring(wx, wy, 90.0, Color("#fde047"), 0.30, 4.0)
				_fx.spawn_text(wx, wy - 30.0, "⚡ DEFLECTED!", Color("#fde047"), 1.25)
				CombatJuice.trigger_haptic("crit")
			elif dp <= float(wp["r"]) + 16.0:
				_damage_player(float(wp["dmg"]))
				_waves_proj.remove_at(i)
		i -= 1

	# Slash ribbon decay & petals
	var j := _slash_trails.size() - 1
	while j >= 0:
		_slash_trails[j]["life"] = float(_slash_trails[j]["life"]) - dt
		if float(_slash_trails[j]["life"]) <= 0.0:
			_slash_trails.remove_at(j)
		j -= 1
	for pt in _petals:
		pt["x"] = fposmod(float(pt["x"]) + float(pt["vx"]) * dt + HALF_W, ARENA_W) - HALF_W
		pt["y"] = fposmod(float(pt["y"]) + float(pt["vy"]) * dt + HALF_H, ARENA_H) - HALF_H

	_combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_orbs.update(dt, px, py, 165.0, 28.0, func(k: String, v: int) -> void:
		if k == "hp":
			_player["hp"] = minf(100.0, float(_player["hp"]) + float(v))
			_fx.spawn_text(px, py - 24.0, "+%d HP" % v, Color("#f472b6"), 0.9)
	)
	_cam.follow(px, py, float(_player["aim_x"]), float(_player["aim_y"]), 48.0, dt, 9.0)
	_update_hud()

func _trigger_parry_success(e: Dictionary, px: float, py: float) -> void:
	e["stun"] = 1.85
	_parries += 1
	_player["slash_cd"] = 0.0
	_player["parry_cd"] = 0.12
	_hitstop_timer = 0.065
	_cam.add_shake(12.0)
	_pulse.trigger(Color("#fde047"), 0.30, 0.24)
	_fx.spawn_ring(px, py, 96.0, Color("#fde047"), 0.32, 4.5)
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["r"]) - 20.0, "⚡ PARRY STAGGER!", Color("#fde047"), 1.25)
	CombatJuice.trigger_haptic("crit")

func _build_hud() -> void:
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12); vit.custom_minimum_size = Vector2(188, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 6.0/255.0, 22.0/255.0, 0.85), Color(236.0/255.0, 72.0/255.0, 153.0/255.0, 0.35), 1, 12, 12, 9))
	var vvb := VBoxContainer.new(); vvb.add_theme_constant_override("separation", 5)
	_hp_bar = _make_bar(vvb, "HP", Color("#ec4899"))
	_slash_bar = _make_bar(vvb, "SLASH", Color("#38bdf8"))
	_parry_bar = _make_bar(vvb, "PARRY", Color("#fbbf24"))
	vit.add_child(vvb); _hud_layer.add_child(vit)

	var top_c := CenterContainer.new(); top_c.set_anchors_preset(Control.PRESET_TOP_WIDE); top_c.offset_top = 12; top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var op := PanelContainer.new(); op.add_theme_stylebox_override("panel", AetherTheme.box(Color(12.0/255.0, 6.0/255.0, 24.0/255.0, 0.88), Color("#ec4899"), 1, 12, 16, 6))
	var ovb := VBoxContainer.new(); ovb.alignment = BoxContainer.ALIGNMENT_CENTER; ovb.add_theme_constant_override("separation", 1)
	_wave_lbl = AetherTheme.make_label("WAVE 1", 13, Color("#fde68a"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_hud_lbl = AetherTheme.make_label("0 Kills • 0 Parries • 0 Resets", 10, Color("#f9a8d4"), "bold", HORIZONTAL_ALIGNMENT_CENTER)
	ovb.add_child(_wave_lbl); ovb.add_child(_sub_hud_lbl); op.add_child(ovb); top_c.add_child(op); _hud_layer.add_child(top_c)

	_modal_root = ColorRect.new(); _modal_root.color = Color(5.0/255.0, 4.0/255.0, 14.0/255.0, 0.80); _modal_root.visible = false
	AetherTheme.fill_parent(_modal_root)
	var mc := CenterContainer.new(); AetherTheme.fill_parent(mc)
	_modal_card = PanelContainer.new(); _modal_card.custom_minimum_size = Vector2(460, 0)
	var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 12)
	_modal_title = AetherTheme.make_label("RIFT-BLADE: NEON RONIN", 22, Color("#ec4899"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	cvb.add_child(_modal_title)
	_modal_sub = AetherTheme.make_label("", 12, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER)
	_modal_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cvb.add_child(_modal_sub)
	var brow := HBoxContainer.new(); brow.alignment = BoxContainer.ALIGNMENT_CENTER; brow.add_theme_constant_override("separation", 10)
	_modal_cta = AetherTheme.make_button("UNSHEATHE KATANA", "primary", "md"); _modal_cta.pressed.connect(restart_run)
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
	_modal_root.visible = true
	_modal_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, Color("#ec4899"), 1, 20, 26, 22, 0.85, 28))
	_modal_sub.text = "Pure melee reflex combat! Chain Blink-Slashes (kills reset cooldown instantly!) and parry red-glint strikes & energy waves back at enemies. Survive endless waves & Shogun Kurogane every 4th wave!"

func _update_hud() -> void:
	if _hp_bar == null: return
	_hp_bar.value = clampf(float(_player["hp"]), 0.0, 100.0)
	_slash_bar.value = clampf((1.0 - float(_player["slash_cd"]) / 0.72) * 100.0, 0.0, 100.0)
	_parry_bar.value = clampf((1.0 - float(_player["parry_cd"]) / 0.62) * 100.0, 0.0, 100.0)
	_wave_lbl.text = "WAVE %d  •  %d LEFT" % [_wave, _enemies.size() + _wave_spawn_left]
	_sub_hud_lbl.text = "%d Kills • %d Parries • %d Resets" % [_kills, _parries, _blink_resets]

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		SpriteAtlas.draw_parallax_backdrop(self, size, game._cam.x, game._cam.y, "riftblade", game._now_sec, Color("#0d081c"))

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

		# Neon courtyard tatami frame & center emblem
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(24.0/255.0, 12.0/255.0, 42.0/255.0, 0.36))
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.93, 0.28, 0.60, 0.55), false, 4.0)
		draw_arc(Vector2.ZERO, 120.0, 0.0, TAU, 48, Color(0.66, 0.33, 0.97, 0.24), 3.0)

		# Slash ribbons
		for st in game._slash_trails:
			var a := clampf(float(st["life"]) / float(st["max_life"]), 0.0, 1.0)
			var p1 := Vector2(float(st["x1"]), float(st["y1"]))
			var p2 := Vector2(float(st["x2"]), float(st["y2"]))
			draw_line(p1, p2, Color(0.93, 0.28, 0.60, 0.55 * a), 16.0 * a)
			draw_line(p1, p2, Color(0.22, 0.74, 0.97, 0.90 * a), 6.0 * a)
			draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.95 * a), 2.0 * a)

		game._orbs.render(self, now, bounds)

		# Enemies + red-glint telegraphs
		for e in game._enemies:
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if not bounds.has_point(ep): continue
			var is_boss := str(e["type"]) == "shogun"
			var st := str(e["state"])
			if st == "WINDUP":
				var prog := clampf(1.0 - float(e["timer"]) / float(e["windup_max"]), 0.0, 1.0)
				SpriteRenderer.draw_telegraph_ring(self, ep.x, ep.y, float(e["r"]) + 28.0, prog, Color("#ef4444"))
				draw_circle(ep + Vector2(0, -float(e["r"])), 6.0 + prog * 6.0, Color("#fde047"))
			var mod := Color(2.0, 2.0, 2.0, 1.0) if float(e["hit_flash"]) > 0.0 else (Color("#fde047") if float(e["stun"]) > 0.0 else Color.WHITE)
			var tex: Texture2D = game._tex_boss if is_boss else game._tex_enemy
			var sz := Vector2(118, 114) if is_boss else Vector2(68, 66)
			if tex != null:
				draw_texture_rect(tex, Rect2(ep - sz * 0.5, sz), false, mod)
			var bw := 82.0 if is_boss else 40.0
			var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
			draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 14.0, bw, 4.0), Color(0.06, 0.09, 0.16, 0.85))
			draw_rect(Rect2(ep.x - bw * 0.5, ep.y - float(e["r"]) - 14.0, bw * ratio, 4.0), Color("#ec4899") if is_boss else Color("#f43f5e"))

		# Player Neon Ronin
		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		if float(p["parry_timer"]) > 0.0:
			draw_arc(ppos, 46.0, 0.0, TAU, 32, Color("#fde047"), 3.8)
			draw_circle(ppos, 44.0, Color(0.98, 0.88, 0.28, 0.14))
		if game._tex_hero != null:
			var hmod := Color(2.0, 2.0, 2.0, 1.0) if float(p["hit_flash"]) > 0.0 else (Color(1, 1, 1, 0.55) if float(p["invuln"]) > 0.0 else Color.WHITE)
			draw_set_transform(ppos, 0.0, Vector2(float(p["facing"]), 1.0))
			draw_texture_rect(game._tex_hero, Rect2(Vector2(-38, -37), Vector2(76, 74)), false, hmod)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Energy slash waves
		for wp in game._waves_proj:
			var pos := Vector2(float(wp["x"]), float(wp["y"]))
			var ang := atan2(float(wp["vy"]), float(wp["vx"]))
			var fr := bool(wp["friendly"])
			draw_set_transform(pos, ang, Vector2.ONE)
			draw_arc(Vector2.ZERO, 16.0, -1.1, 1.1, 12, Color("#38bdf8") if fr else Color("#ec4899"), 6.0)
			draw_arc(Vector2.ZERO, 16.0, -1.0, 1.0, 10, Color.WHITE, 2.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Drifting sakura petals
		for pt in game._petals:
			var s := float(pt["s"])
			draw_rect(Rect2(float(pt["x"]), float(pt["y"]), s, s * 0.7), Color(0.98, 0.65, 0.82, 0.58))

		game._fx.render(self, bounds)

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec, 62.0)
