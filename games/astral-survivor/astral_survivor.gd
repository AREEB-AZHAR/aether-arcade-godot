extends Node2D
## Astral Survivor: Solar Vanguard — Standalone Endless Auto-Battler Horde Wave Survival.
## Spatial hash grid + distance-squared optimization for 120+ smooth enemies on mobile.
## Auto-firing Orbital Solar Blades, Arc Lightning & Solar Nova + 1-tap 3-card Relic level-ups.
## Leaderboard ranks by Highest Wave Reached.

signal victory_triggered(score_val: int, subtitle: String)
signal exit_requested

const ARENA_W: float = 2200.0
const ARENA_H: float = 1480.0
const HALF_W: float = ARENA_W * 0.5
const HALF_H: float = ARENA_H * 0.5
const CELL_SIZE: float = 192.0
const WAVE_DURATION: float = 18.0

var _cam := AetherCamera.new(720.0)
var _fx := ParticleSystem.new()
var _combo := CombatJuice.ComboTracker.new()
var _pulse := CombatJuice.ScreenPulse.new()

var _player: Dictionary = {}
var _enemies: Array[Dictionary] = []
var _solar_flares: Array[Dictionary] = []
var _gems: Array[Dictionary] = []
var _arcs: Array[Dictionary] = []
var _spatial: Dictionary = {}

var _started: bool = false
var _over: bool = false
var _leveling: bool = false
var _shell_paused: bool = false
var _run_elapsed: float = 0.0
var _now_sec: float = 0.0
var _last_wall_msec: int = 0

var _wave: int = 1
var _wave_timer: float = WAVE_DURATION
var _spawn_cd: float = 0.0
var _kills: int = 0
var _level: int = 1
var _xp: float = 0.0
var _xp_next: float = 35.0
var _orbit_angle: float = 0.0
var _lightning_cd: float = 0.8
var _nova_cd: float = 3.2

# Relic Upgrade Stats
var _blade_count: int = 2
var _lightning_chains: int = 2
var _dmg_mult: float = 1.0
var _nova_radius: float = 135.0
var _move_mult: float = 1.0
var _magnet_r: float = 145.0

var _bg_canvas: _BgDraw
var _world_node: Node2D
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _modal_root: ColorRect
var _relic_root: ColorRect
var _relic_row: HBoxContainer
var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _dash_bar: ProgressBar
var _wave_lbl: Label
var _sub_hud_lbl: Label

const RELIC_POOL: Array[Dictionary] = [
	{"id": "blade", "title": "Solar Blade", "desc": "+1 Orbital Blade", "col": "#eab308"},
	{"id": "chain", "title": "Arc Conduit", "desc": "+2 Lightning Chains", "col": "#06b6d4"},
	{"id": "nova", "title": "Radiant Pulse", "desc": "+35% Nova Radius & DMG", "col": "#f59e0b"},
	{"id": "haste", "title": "Astral Stride", "desc": "+15% Speed & Magnet", "col": "#34d399"},
	{"id": "heal", "title": "Solar Aegis", "desc": "+25 Max HP & Full Heal", "col": "#fb7185"},
	{"id": "power", "title": "Vanguard Wrath", "desc": "+25% All Weapon DMG", "col": "#c084fc"},
]

func _ready() -> void:
	_setup_layers()
	_build_hud()
	_seed_world()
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
	_enemies.clear(); _gems.clear(); _arcs.clear(); _spatial.clear(); _solar_flares.clear()
	_fx.clear(); _combo.reset(); _pulse.clear()
	_over = false; _leveling = false
	_run_elapsed = 0.0; _last_wall_msec = 0
	_wave = 1; _wave_timer = WAVE_DURATION; _spawn_cd = 0.3
	_kills = 0; _level = 1; _xp = 0.0; _xp_next = 35.0
	_blade_count = 2; _lightning_chains = 2; _dmg_mult = 1.0
	_nova_radius = 135.0; _move_mult = 1.0; _magnet_r = 145.0
	_lightning_cd = 0.7; _nova_cd = 3.0
	if _relic_root != null:
		_relic_root.visible = false

	_player = {
		"x": 0.0, "y": 0.0, "prev_x": 0.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "facing": 1.0,
		"hp": 110.0, "max_hp": 110.0,
		"dash_timer": 0.0, "dash_cd": 0.0,
		"invuln": 0.0, "hit_flash": 0.0,
		"anim_t": 0.0, "atk_anim": 0.0, "atk_dur": 0.24,
	}
	_cam.snap_to(0.0, 0.0)
	_update_hud()

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true

func set_shell_paused(p: bool) -> void:
	_shell_paused = p

func is_gameplay_active() -> bool:
	return _started and not _over and not _leveling and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if is_gameplay_active() and pressed and action_name == "dash":
		_trigger_dash()

func _trigger_dash() -> void:
	if float(_player["dash_cd"]) > 0.0:
		return
	var mv := SettingsStore.get_move_vector("astral-survivor")
	var dir := mv.normalized() if mv.length() > 0.15 else Vector2(float(_player["facing"]), 0.0)
	_player["vx"] = dir.x * 680.0; _player["vy"] = dir.y * 680.0
	_player["dash_timer"] = 0.18; _player["dash_cd"] = 1.15
	_player["invuln"] = maxf(float(_player["invuln"]), 0.28)
	_solar_flares.append({
		"x": float(_player["x"]), "y": float(_player["y"]),
		"a": atan2(dir.y, dir.x) + PI, "life": 0.20, "max": 0.20, "s": 0.92,
		"outer": Color("#f59e0b"), "mid": Color("#fde047"), "style": "solar",
	})
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 52.0, Color("#eab308"), 0.24, 3.0)
	CombatJuice.trigger_haptic("dash")

func _input(event: InputEvent) -> void:
	if not _started or _over or _shell_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if _leveling:
			if ke.keycode == KEY_1: _pick_relic_idx(0)
			elif ke.keycode == KEY_2: _pick_relic_idx(1)
			elif ke.keycode == KEY_3: _pick_relic_idx(2)
			return
		var ks := SettingsStore.keycode_to_key_string(ke.keycode)
		if ks == SettingsStore.get_keybind("astral-survivor", "dash") or ke.keycode == KEY_SPACE:
			_trigger_dash()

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
	_overlay_draw.queue_redraw()

func _physics_process(raw_dt: float) -> void:
	if _shell_paused or _leveling or not _started or _over:
		return
	_step(raw_dt)

func _rebuild_spatial() -> void:
	_spatial.clear()
	for i in range(_enemies.size()):
		var e := _enemies[i]
		var cx := int(floor(float(e["x"]) / CELL_SIZE))
		var cy := int(floor(float(e["y"]) / CELL_SIZE))
		var key := Vector2i(cx, cy)
		if not _spatial.has(key):
			_spatial[key] = []
		(_spatial[key] as Array).append(i)

func _spawn_wave_enemy(forced_type: String = "") -> void:
	if _enemies.size() >= 110 and forced_type != "boss":
		return
	var px := float(_player["x"]); var py := float(_player["y"])
	var a := randf() * TAU
	var d := randf_range(410.0, 560.0)
	var sx := clampf(px + cos(a) * d, -HALF_W + 48.0, HALF_W - 48.0)
	var sy := clampf(py + sin(a) * d, -HALF_H + 48.0, HALF_H - 48.0)
	var etype := forced_type
	if etype.is_empty():
		etype = "charger" if (_wave >= 2 and randf() < 0.28) else "wraith"
	var sc := 1.0 + float(_wave - 1) * 0.22
	if etype == "boss":
		_enemies.append({
			"type": "boss", "x": sx, "y": sy, "r": 62.5,
			"hp": roundf(360.0 * sc), "max_hp": roundf(360.0 * sc),
			"spd": 110.0, "dmg": 22.0, "xp": 35, "hit_flash": 0.0, "blade_cd": 0.0,
			"anim_t": randf() * 8.0, "phase_t": randf() * TAU,
		})
	elif etype == "charger":
		_enemies.append({
			"type": "charger", "x": sx, "y": sy, "r": 27.5,
			"hp": roundf(42.0 * sc), "max_hp": roundf(42.0 * sc),
			"spd": 148.0, "dmg": 12.0, "xp": 12, "hit_flash": 0.0, "blade_cd": 0.0,
			"anim_t": randf() * 8.0, "phase_t": randf() * TAU,
		})
	else:
		_enemies.append({
			"type": "wraith", "x": sx, "y": sy, "r": 22.5,
			"hp": roundf(24.0 * sc), "max_hp": roundf(24.0 * sc),
			"spd": 102.0, "dmg": 8.0, "xp": 8, "hit_flash": 0.0, "blade_cd": 0.0,
			"anim_t": randf() * 8.0, "phase_t": randf() * TAU,
		})

func _step(dt: float) -> void:
	_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
	_player["dash_cd"] = maxf(0.0, float(_player["dash_cd"]) - dt)
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - dt)
	_player["atk_anim"] = maxf(0.0, float(_player["atk_anim"]) - dt)
	_player["anim_t"] = float(_player["anim_t"]) + dt

	var mv := SettingsStore.get_move_vector("astral-survivor")
	if absf(mv.x) > 0.1:
		_player["facing"] = 1.0 if mv.x >= 0.0 else -1.0
	if float(_player["dash_timer"]) > 0.0:
		_player["dash_timer"] = float(_player["dash_timer"]) - dt
	else:
		var spd := 275.0 * _move_mult
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, minf(1.0, dt * 12.0))
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, minf(1.0, dt * 12.0))
	var px := clampf(float(_player["x"]) + float(_player["vx"]) * dt, -HALF_W + 30.0, HALF_W - 30.0)
	var py := clampf(float(_player["y"]) + float(_player["vy"]) * dt, -HALF_H + 30.0, HALF_H - 30.0)
	_player["x"] = px; _player["y"] = py

	# Wave timer & spawner
	_wave_timer -= dt
	if _wave_timer <= 0.0:
		_wave += 1
		_wave_timer = WAVE_DURATION
		var msg := ("WAVE %d — ECLIPSE WARDEN!" if _wave % 4 == 0 else "WAVE %d") % _wave
		_fx.spawn_text(px, py - 48.0, msg, Color("#eab308"), 1.3)
		if _wave % 4 == 0:
			_spawn_wave_enemy("boss")
	_spawn_cd -= dt
	if _spawn_cd <= 0.0:
		_spawn_cd = maxf(0.28, 1.05 - float(_wave) * 0.05)
		var burst_n := mini(4, 1 + int(floor(float(_wave) / 3.0)))
		for _b in range(burst_n):
			_spawn_wave_enemy()

	_rebuild_spatial()

	# 1. Auto-Weapon: Orbital Solar Blades
	_orbit_angle += dt * (2.6 + float(_blade_count) * 0.25)
	var blade_r := 86.0
	for k in range(_blade_count):
		var a := _orbit_angle + float(k) * (TAU / float(_blade_count))
		var bx := px + cos(a) * blade_r
		var by := py + sin(a) * blade_r
		var bcx := int(floor(bx / CELL_SIZE))
		var bcy := int(floor(by / CELL_SIZE))
		for oy in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				var list: Variant = _spatial.get(Vector2i(bcx + ox, bcy + oy), null)
				if list == null: continue
				for idx: int in list:
					if idx >= _enemies.size(): continue
					var e := _enemies[idx]
					if float(e["blade_cd"]) > 0.0: continue
					var dx := float(e["x"]) - bx; var dy := float(e["y"]) - by
					var hit_r := float(e["r"]) + 20.0
					if dx * dx + dy * dy <= hit_r * hit_r:
						e["blade_cd"] = 0.35
						_solar_flares.append({
							"x": float(e["x"]), "y": float(e["y"]), "a": a,
							"life": 0.13, "max": 0.13, "s": 0.54,
							"outer": Color("#f59e0b"), "mid": Color("#fde047"), "style": "solar",
						})
						_damage_enemy(e, roundf(28.0 * _dmg_mult), Color("#eab308"))

	# 2. Auto-Weapon: Arc Lightning
	_lightning_cd -= dt
	if _lightning_cd <= 0.0 and not _enemies.is_empty():
		_lightning_cd = 1.15
		_fire_arc_lightning(px, py)

	# 3. Auto-Weapon: Solar Nova Ring (separate radiant starburst flare!)
	_nova_cd -= dt
	if _nova_cd <= 0.0:
		_nova_cd = 3.8
		_player["atk_anim"] = 0.26
		_player["atk_dur"] = 0.26
		_fx.spawn_ring(px, py, _nova_radius, Color("#eab308"), 0.36, 4.5)
		_fx.spawn_ring(px, py, _nova_radius * 0.62, Color("#fde047"), 0.28, 3.0)
		_solar_flares.append({
			"x": px, "y": py, "a": _now_sec * 1.3,
			"life": 0.30, "max": 0.30, "s": 1.65,
			"outer": Color("#f59e0b"), "mid": Color("#fde047"), "style": "solar",
		})
		for fk in range(6):
			var fa := float(fk) * (TAU / 6.0) + _now_sec * 0.4
			_solar_flares.append({
				"x": px + cos(fa) * 44.0, "y": py + sin(fa) * 44.0, "a": fa,
				"life": 0.22, "max": 0.22, "s": 0.90,
				"outer": Color("#fb923c"), "mid": Color("#fef08a"), "style": "solar",
			})
		var nr2 := _nova_radius * _nova_radius
		for e in _enemies.duplicate():
			var dx := float(e["x"]) - px; var dy := float(e["y"]) - py
			if dx * dx + dy * dy <= nr2:
				_damage_enemy(e, roundf(36.0 * _dmg_mult), Color("#fde047"))
				var d := maxf(1.0, sqrt(dx * dx + dy * dy))
				e["x"] = float(e["x"]) + (dx / d) * 32.0
				e["y"] = float(e["y"]) + (dy / d) * 32.0

	# Move enemies & contact damage (distance-squared!)
	var i := _enemies.size() - 1
	while i >= 0:
		var e := _enemies[i]
		if float(e["hp"]) <= 0.0:
			_enemies.remove_at(i); i -= 1; continue
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - dt)
		e["blade_cd"] = maxf(0.0, float(e["blade_cd"]) - dt)
		e["anim_t"] = float(e["anim_t"]) + dt
		var dx := px - float(e["x"]); var dy := py - float(e["y"])
		var d2 := dx * dx + dy * dy
		if d2 > 4.0:
			var d := sqrt(d2)
			e["x"] = float(e["x"]) + (dx / d) * float(e["spd"]) * dt
			e["y"] = float(e["y"]) + (dy / d) * float(e["spd"]) * dt
		var cr := float(e["r"]) + 18.0
		if d2 <= cr * cr:
			_damage_player(float(e["dmg"]))
			if _over: return
		i -= 1

	# Vacuum XP Gems
	var g := _gems.size() - 1
	var mr2 := _magnet_r * _magnet_r
	while g >= 0:
		var gm := _gems[g]
		var dx := px - float(gm["x"]); var dy := py - float(gm["y"])
		var d2 := dx * dx + dy * dy
		if d2 <= mr2 and d2 > 1.0:
			var d := sqrt(d2)
			gm["x"] = float(gm["x"]) + (dx / d) * 440.0 * dt
			gm["y"] = float(gm["y"]) + (dy / d) * 440.0 * dt
		if d2 <= 28.0 * 28.0:
			_gain_xp(float(gm["xp"]))
			_gems.remove_at(g)
		g -= 1

	# Decay arcs & solar burst flares
	var a_i := _arcs.size() - 1
	while a_i >= 0:
		_arcs[a_i]["life"] = float(_arcs[a_i]["life"]) - dt
		if float(_arcs[a_i]["life"]) <= 0.0:
			_arcs.remove_at(a_i)
		a_i -= 1
	var sf_i := _solar_flares.size() - 1
	while sf_i >= 0:
		_solar_flares[sf_i]["life"] = float(_solar_flares[sf_i]["life"]) - dt
		if float(_solar_flares[sf_i]["life"]) <= 0.0:
			_solar_flares.remove_at(sf_i)
		sf_i -= 1

	_combo.update(dt); _pulse.update(dt); _fx.update(dt)
	_cam.follow(px, py, 0.0, 0.0, 0.0, dt, 8.0)
	_update_hud()

func _fire_arc_lightning(px: float, py: float) -> void:
	var best_e: Variant = null
	var best_d2 := 360.0 * 360.0
	for e in _enemies:
		var dx := float(e["x"]) - px; var dy := float(e["y"]) - py
		var d2 := dx * dx + dy * dy
		if d2 < best_d2:
			best_d2 = d2; best_e = e
	if best_e == null: return
	var prev_pos := Vector2(px, py)
	var hit_set: Array = []
	var cur: Variant = best_e
	_player["atk_anim"] = maxf(float(_player["atk_anim"]), 0.22)
	_player["atk_dur"] = 0.22
	_solar_flares.append({
		"x": px, "y": py, "a": _now_sec, "life": 0.16, "max": 0.16, "s": 0.72,
		"outer": Color("#06b6d4"), "mid": Color("#a5f3fc"), "style": "solar",
	})
	for _c in range(_lightning_chains):
		if cur == null: break
		var ce: Dictionary = cur
		hit_set.append(ce)
		var cp := Vector2(float(ce["x"]), float(ce["y"]))
		_arcs.append({"p1": prev_pos, "p2": cp, "life": 0.16, "max": 0.16})
		_solar_flares.append({
			"x": cp.x, "y": cp.y, "a": atan2(cp.y - prev_pos.y, cp.x - prev_pos.x),
			"life": 0.15, "max": 0.15, "s": 0.66,
			"outer": Color("#06b6d4"), "mid": Color("#e0f2fe"), "style": "plasma",
		})
		_damage_enemy(ce, roundf(32.0 * _dmg_mult), Color("#06b6d4"))
		prev_pos = cp
		cur = null
		var nd2 := 210.0 * 210.0
		for nxt in _enemies:
			if hit_set.has(nxt) or float(nxt["hp"]) <= 0.0: continue
			var ddx := float(nxt["x"]) - cp.x; var ddy := float(nxt["y"]) - cp.y
			var dd2 := ddx * ddx + ddy * ddy
			if dd2 < nd2:
				nd2 = dd2; cur = nxt

func _damage_enemy(e: Dictionary, dmg: float, col: Color) -> void:
	if float(e["hp"]) <= 0.0: return
	e["hp"] = float(e["hp"]) - dmg
	e["hit_flash"] = 0.10
	if float(e["hp"]) <= 0.0:
		var ex := float(e["x"]); var ey := float(e["y"])
		_kills += 1
		_combo.register_kill()
		_gems.append({"x": ex, "y": ey, "xp": float(e["xp"]), "col": Color("#fde047") if str(e["type"]) == "boss" else Color("#06b6d4")})
		_fx.spawn_burst(ex, ey, col, 14 if str(e["type"]) == "boss" else 5, 160.0)
		if str(e["type"]) == "boss":
			_cam.add_shake(14.0)
			_fx.spawn_text(ex, ey - 42.0, "ECLIPSE WARDEN BANISHED!", Color("#fde047"), 1.3)

func _gain_xp(amt: float) -> void:
	_xp += amt
	if _xp >= _xp_next:
		_xp -= _xp_next
		_level += 1
		_xp_next = roundf(_xp_next * 1.32 + 15.0)
		_open_relic_picker()

var _active_relics: Array[Dictionary] = []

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
		card.custom_minimum_size = Vector2(180, 140)
		var col := Color(str(r["col"]))
		card.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 14.0/255.0, 30.0/255.0, 0.96), col, 2, 14, 14, 12))
		var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 8)
		vb.add_child(AetherTheme.make_label("LEVEL %d RELIC" % _level, 9, col, "black", HORIZONTAL_ALIGNMENT_CENTER))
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
	if idx < 0 or idx >= _active_relics.size(): return
	var rid := str(_active_relics[idx]["id"])
	match rid:
		"blade": _blade_count = mini(8, _blade_count + 1)
		"chain": _lightning_chains += 2
		"nova": _nova_radius += 42.0; _dmg_mult += 0.15
		"haste": _move_mult += 0.15; _magnet_r += 48.0
		"heal": _player["max_hp"] = float(_player["max_hp"]) + 25.0; _player["hp"] = float(_player["max_hp"])
		"power": _dmg_mult += 0.25
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 36.0, "✦ %s" % str(_active_relics[idx]["title"]).to_upper(), Color("#fde047"), 1.2)
	_relic_root.visible = false
	_leveling = false

func _damage_player(dmg: float) -> void:
	if _over or float(_player["invuln"]) > 0.0: return
	_player["hp"] = maxf(0.0, float(_player["hp"]) - dmg)
	_player["invuln"] = 0.55; _player["hit_flash"] = 0.14
	_cam.add_shake(9.0); _pulse.trigger(Color("#ef4444"), 0.30, 0.20)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 26.0, "-%d" % int(roundf(dmg)), Color("#fb7185"), 1.05)
	CombatJuice.trigger_haptic("damage")
	if float(_player["hp"]) <= 0.0:
		_over = true
		_player["vx"] = 0.0; _player["vy"] = 0.0
		_player["prev_x"] = float(_player["x"]); _player["prev_y"] = float(_player["y"])
		_player["dash_timer"] = 0.0; _player["atk_anim"] = 0.0
		_update_hud()
		_bg_canvas.queue_redraw(); _world_draw.queue_redraw(); _overlay_draw.queue_redraw()
		victory_triggered.emit(_wave, "Survived to Wave %d • Lv.%d • %d Void Wraiths Banished" % [_wave, _level, _kills])

func get_run_stats() -> Dictionary:
	return {"level": _level, "kills": _kills, "blades": _blade_count, "elapsed_sec": _run_elapsed}

func _build_hud() -> void:
	var vit := PanelContainer.new()
	vit.position = Vector2(12, 12); vit.custom_minimum_size = Vector2(190, 0)
	vit.add_theme_stylebox_override("panel", AetherTheme.box(Color(8.0/255.0, 12.0/255.0, 28.0/255.0, 0.85), Color(234.0/255.0, 179.0/255.0, 8.0/255.0, 0.35), 1, 12, 12, 9))
	var vvb := VBoxContainer.new(); vvb.add_theme_constant_override("separation", 5)
	_hp_bar = _make_bar(vvb, "HP", Color("#fb7185"))
	_xp_bar = _make_bar(vvb, "XP", Color("#06b6d4"))
	_dash_bar = _make_bar(vvb, "DASH", Color("#eab308"))
	vit.add_child(vvb); _hud_layer.add_child(vit)

	var top_c := CenterContainer.new(); top_c.set_anchors_preset(Control.PRESET_TOP_WIDE); top_c.offset_top = 12; top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var op := PanelContainer.new(); op.add_theme_stylebox_override("panel", AetherTheme.box(Color(8.0/255.0, 12.0/255.0, 28.0/255.0, 0.88), Color("#eab308"), 1, 12, 16, 6))
	var ovb := VBoxContainer.new(); ovb.alignment = BoxContainer.ALIGNMENT_CENTER; ovb.add_theme_constant_override("separation", 1)
	_wave_lbl = AetherTheme.make_label("WAVE 1 • 18s", 13, Color("#fde68a"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_hud_lbl = AetherTheme.make_label("Lv.1 • 0 Kills • 2 Blades", 10, Color("#67e8f9"), "bold", HORIZONTAL_ALIGNMENT_CENTER)
	ovb.add_child(_wave_lbl); ovb.add_child(_sub_hud_lbl); op.add_child(ovb); top_c.add_child(op); _hud_layer.add_child(top_c)

	# Relic Level-Up Modal
	_relic_root = ColorRect.new(); _relic_root.color = Color(4.0/255.0, 6.0/255.0, 18.0/255.0, 0.82); _relic_root.visible = false
	AetherTheme.fill_parent(_relic_root)
	var rc := CenterContainer.new(); AetherTheme.fill_parent(rc)
	var rvb := VBoxContainer.new(); rvb.add_theme_constant_override("separation", 14)
	rvb.add_child(AetherTheme.make_label("✦ CHOOSE AN ASTRAL RELIC ✦", 20, Color("#fde047"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	_relic_row = HBoxContainer.new(); _relic_row.alignment = BoxContainer.ALIGNMENT_CENTER; _relic_row.add_theme_constant_override("separation", 14)
	rvb.add_child(_relic_row); rc.add_child(rvb); _relic_root.add_child(rc); _hud_layer.add_child(_relic_root)

	# Intro Modal
	_modal_root = ColorRect.new(); _modal_root.color = Color(4.0/255.0, 6.0/255.0, 16.0/255.0, 0.80); _modal_root.visible = false
	AetherTheme.fill_parent(_modal_root)
	var mc := CenterContainer.new(); AetherTheme.fill_parent(mc)
	var card := PanelContainer.new(); card.custom_minimum_size = Vector2(460, 0)
	card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, Color("#eab308"), 1, 20, 26, 22, 0.85, 28))
	var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 12)
	cvb.add_child(AetherTheme.make_label("ASTRAL SURVIVOR: SOLAR VANGUARD", 21, Color("#eab308"), "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER))
	var sl := AetherTheme.make_label("Dodge escalating Void Wraith hordes & vacuum XP gems to unlock 1-tap Relic Upgrades. Your Orbital Blades, Arc Lightning & Solar Nova fire automatically — face the Eclipse Warden every 4th wave!", 12, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cvb.add_child(sl)
	var brow := HBoxContainer.new(); brow.alignment = BoxContainer.ALIGNMENT_CENTER; brow.add_theme_constant_override("separation", 10)
	var cta := AetherTheme.make_button("ENTER THE STARFIELD", "primary", "md"); cta.pressed.connect(restart_run)
	var mbtn := AetherTheme.make_button("← Menu", "glass", "md"); mbtn.pressed.connect(func() -> void: exit_requested.emit())
	brow.add_child(cta); brow.add_child(mbtn); cvb.add_child(brow)
	card.add_child(cvb); mc.add_child(card); _modal_root.add_child(mc); _hud_layer.add_child(_modal_root)

func _make_bar(parent: VBoxContainer, lbl: String, col: Color) -> ProgressBar:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
	var l := AetherTheme.make_label(lbl, 9, AetherTheme.TEXT_SEC, "extrabold"); l.custom_minimum_size = Vector2(36, 0); row.add_child(l)
	var bar := ProgressBar.new(); bar.show_percentage = false; bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("background", AetherTheme.box(Color("#0f172a"), Color.TRANSPARENT, 0, 999, 0, 0))
	bar.add_theme_stylebox_override("fill", AetherTheme.box(col, Color.TRANSPARENT, 0, 999, 0, 0))
	row.add_child(bar); parent.add_child(row); return bar

func _show_intro_modal() -> void:
	_modal_root.visible = true

func _update_hud() -> void:
	if _hp_bar == null: return
	_hp_bar.value = clampf((float(_player["hp"]) / float(_player["max_hp"])) * 100.0, 0.0, 100.0)
	_xp_bar.value = clampf((_xp / maxf(1.0, _xp_next)) * 100.0, 0.0, 100.0)
	_dash_bar.value = clampf((1.0 - float(_player["dash_cd"]) / 1.15) * 100.0, 0.0, 100.0)
	_wave_lbl.text = "WAVE %d  •  %ds" % [_wave, maxi(0, int(ceil(_wave_timer)))]
	_sub_hud_lbl.text = "Lv.%d • %d Kills • %d Blades" % [_level, _kills, _blade_count]

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		SpriteAtlas.draw_parallax_backdrop(self, size, game._cam.x, game._cam.y, "astral", game._now_sec, Color("#0a0a22"))

class _WorldDraw extends Node2D:
	const COL_FLASH := Color(2.0, 2.0, 2.0, 1.0)
	const COL_CHARGER := Color("#f472b6")
	const COL_CHARGER_RING := Color(0.96, 0.45, 0.71, 0.36)
	const COL_INVULN := Color(1.0, 1.0, 1.0, 0.58)
	const COL_HP_BG := Color(0.06, 0.09, 0.16, 0.85)
	const COL_GOLD := Color("#eab308")
	const COL_BLADE := Color("#fde047")
	const COL_BLADE_GLOW := Color(0.98, 0.75, 0.14, 0.28)
	const COL_ARC_RING := Color(0.92, 0.70, 0.03, 0.14)
	var _blade_pts := PackedVector2Array([Vector2(13, 0), Vector2(-7, -6), Vector2(-4, 0), Vector2(-7, 6)])
	var _arc_pts := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var game
	func _init(g) -> void:
		game = g
	func _draw() -> void:
		var vs: Vector2 = game.get_viewport().get_visible_rect().size
		var alpha := Engine.get_physics_interpolation_fraction()
		game._cam.apply_to_transform(game._world_node, vs, alpha)
		var bounds: Rect2 = game._cam.get_visible_bounds(vs, 140.0, alpha)
		var now: float = game._now_sec
		draw_rect(Rect2(-HALF_W, -HALF_H, ARENA_W, ARENA_H), Color(0.92, 0.70, 0.03, 0.25), false, 3.0)

		# XP Gems
		for gm in game._gems:
			var gp := Vector2(float(gm["x"]), float(gm["y"]))
			if not bounds.has_point(gp): continue
			draw_circle(gp, 5.2, gm["col"])
			draw_circle(gp, 2.2, Color.WHITE)

		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))

		# Enemies (6-frame animated sprite sheets with micro bob + upright flip_x!)
		for e in game._enemies:
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if not bounds.has_point(ep): continue
			var etype := str(e["type"])
			var is_boss := etype == "boss"
			var flash := float(e["hit_flash"]) > 0.0
			var eat := float(e["anim_t"])
			var ph := float(e["phase_t"])
			var mod := COL_FLASH if flash else (COL_CHARGER if etype == "charger" else Color.WHITE)
			if is_boss:
				var bst := "hurt" if flash else "move"
				var b_bob := sin(eat * 3.2 + ph) * 4.5
				var b_sc := Vector2(1.0 + sin(eat * 3.2) * 0.02, 1.0 - sin(eat * 3.2) * 0.018)
				# boss_eclipse_warden faces LEFT naturally -> flip horizontally when player is to its right
				SpriteAtlas.draw_entity_state(self, "boss_eclipse_warden", bst, eat, ep + Vector2(0.0, b_bob), 168.0, ep.x < ppos.x, 0.0, b_sc, mod)
				var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
				draw_rect(Rect2(ep.x - 56, ep.y - 78, 112, 6), COL_HP_BG)
				draw_rect(Rect2(ep.x - 56, ep.y - 78, 112 * ratio, 6), COL_GOLD)
			else:
				var is_charger := etype == "charger"
				var e_bob := sin(eat * (5.8 if is_charger else 4.6) + ph) * 3.5
				if is_charger:
					draw_arc(ep + Vector2(0.0, e_bob), 24.0, now * 3.0 + ph, now * 3.0 + ph + PI * 1.3, 14, COL_CHARGER_RING, 2.2)
				var est := "hurt" if flash else "move"
				var e_sc := Vector2(1.0 + sin(eat * 5.0 + ph) * 0.03, 1.0 - sin(eat * 5.0 + ph) * 0.03)
				SpriteAtlas.draw_entity_state(self, "enemy_void_wraith", est, eat, ep + Vector2(0.0, e_bob), 56.0, ep.x > ppos.x, 0.0, e_sc, mod)

		# Player + Orbital Solar Blades (zero per-frame array allocation!)
		draw_arc(ppos, 86.0, 0.0, TAU, 36, COL_ARC_RING, 1.5)
		for k in range(game._blade_count):
			var a: float = game._orbit_angle + float(k) * (TAU / float(game._blade_count))
			var bp := ppos + Vector2(cos(a) * 86.0, sin(a) * 86.0)
			draw_circle(bp, 14.0, COL_BLADE_GLOW)
			draw_set_transform(bp, a + PI * 0.5, Vector2.ONE)
			draw_colored_polygon(_blade_pts, COL_BLADE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var hmod := COL_FLASH if float(p["hit_flash"]) > 0.0 else (COL_INVULN if float(p["invuln"]) > 0.0 else Color.WHITE)
		var moving := absf(float(p["vx"])) > 24.0 or absf(float(p["vy"])) > 24.0
		var dashing := float(p["dash_timer"]) > 0.0
		var pat := float(p["anim_t"])
		var hst := "hurt" if float(p["hit_flash"]) > 0.0 else ("dash" if dashing else ("attack" if float(p["atk_anim"]) > 0.0 else ("move" if moving else "idle")))
		var ht := maxf(0.0, float(p["atk_dur"]) - float(p["atk_anim"])) if hst == "attack" else pat
		var p_bob := (absf(sin(pat * 10.0)) * 2.8) if (moving and not dashing) else sin(pat * 3.8) * 1.4
		var h_sc := Vector2(1.10, 0.92) if dashing else (Vector2(1.0 + 0.05 * clampf(float(p["atk_anim"]) / 0.24, 0.0, 1.0), 1.0 - 0.04 * clampf(float(p["atk_anim"]) / 0.24, 0.0, 1.0)) if float(p["atk_anim"]) > 0.0 else Vector2.ONE)
		SpriteAtlas.draw_entity_state(self, "hero_paladin", hst, ht, ppos + Vector2(0.0, -p_bob), 66.0, float(p["facing"]) < 0.0, 0.0, h_sc, hmod)

		# Separate live solar-burst & plasma discharge flare VFX
		for sf in game._solar_flares:
			var fp := clampf(float(sf["life"]) / float(sf["max"]), 0.0, 1.0)
			SpriteAtlas.draw_muzzle_plume(self, Vector2(float(sf["x"]), float(sf["y"])), float(sf["a"]), fp, float(sf["s"]), sf["outer"], sf["mid"], Color.WHITE, str(sf["style"]))

		# Arc Lightning (reusing scratch _arc_pts)
		for arc in game._arcs:
			var al := clampf(float(arc["life"]) / float(arc["max"]), 0.0, 1.0)
			var p1: Vector2 = arc["p1"]; var p2: Vector2 = arc["p2"]
			_arc_pts[0] = p1
			_arc_pts[1] = (p1 + p2) * 0.5 + Vector2(sin(now * 60.0 + p2.x) * 14.0, cos(now * 60.0 + p2.y) * 14.0)
			_arc_pts[2] = p2
			draw_polyline(_arc_pts, Color(0.02, 0.71, 0.83, 0.65 * al), 5.0)
			draw_polyline(_arc_pts, Color(1.0, 1.0, 1.0, 0.95 * al), 2.0)

		game._fx.render(self, bounds)

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec, 62.0)
