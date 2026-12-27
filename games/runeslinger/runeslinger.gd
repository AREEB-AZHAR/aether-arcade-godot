extends Node2D
## Runeslinger: Shattered Isles — 1:1 Godot 4.8 recreation of RuneslingerGame.ts.

signal victory_triggered(elapsed_ms: int, subtitle: String)
signal run_failed(stats: Dictionary)
signal portal_entered(elapsed_ms: int)
signal exit_requested

var gauntlet_mode: bool = false
var auto_start: bool = false
var _portal_active: bool = false
var _portal_pos: Vector2 = Vector2.ZERO
var _portal_entered_flag: bool = false

const MAX_PROJ_DIST: float = 460.0
const BOSS_WINDUP_SEC: float = 0.35
const BOSS_ELEMENTS: Array[String] = ["FIRE", "FROST", "STONE"]

const ELEMENTS := {
	"FIRE": {"name": "FIRE", "color": Color("#f97316"), "glow": Color("#fdba74"), "ring_a": Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.38), "strong_vs": "FROST", "obelisk": Vector2i(5, 0)},
	"FROST": {"name": "FROST", "color": Color("#38bdf8"), "glow": Color("#bae6fd"), "ring_a": Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.38), "strong_vs": "FIRE", "obelisk": Vector2i(6, 0)},
	"ARC": {"name": "ARC", "color": Color("#d946ef"), "glow": Color("#f5d0fe"), "ring_a": Color(217.0/255.0, 70.0/255.0, 239.0/255.0, 0.38), "strong_vs": "STONE", "obelisk": Vector2i(4, 0)},
	"STONE": {"name": "STONE", "color": Color("#a8a29e"), "glow": Color("#e7e5e4"), "ring_a": Color(168.0/255.0, 162.0/255.0, 158.0/255.0, 0.38), "strong_vs": "ARC", "obelisk": Vector2i(7, 0)},
}

const CORES: Array[Dictionary] = [
	{"id": "ember", "name": "Ember", "element": "FIRE", "dmg": 22.0, "speed": 650.0, "radius": 7.0, "mana": 4.0, "desc": "2x vs Frost Foes"},
	{"id": "frost", "name": "Frostbite", "element": "FROST", "dmg": 20.0, "speed": 610.0, "radius": 7.0, "mana": 4.0, "desc": "Chills & 2x vs Fire"},
	{"id": "volt", "name": "Volt", "element": "ARC", "dmg": 18.0, "speed": 850.0, "radius": 6.0, "mana": 4.0, "desc": "Fast & 2x vs Stone"},
	{"id": "stone", "name": "Boulder", "element": "STONE", "dmg": 30.0, "speed": 510.0, "radius": 10.0, "mana": 6.0, "desc": "Heavy Stagger"},
]

const FORMS: Array[Dictionary] = [
	{"id": "volley", "name": "Split Volley", "count": 3, "spread": 0.34, "mana": 5.0, "cooldown": 0.28, "desc": "3-Way Spread"},
	{"id": "bolt", "name": "Focused Lance", "count": 1, "spread": 0.0, "mana": 0.0, "cooldown": 0.17, "desc": "Rapid Bolt"},
	{"id": "nova", "name": "Arcane Nova", "count": 6, "spread": TAU, "mana": 10.0, "cooldown": 0.44, "desc": "6-Way Ring"},
]

const CATALYSTS: Array[Dictionary] = [
	{"id": "seeker", "name": "Seeker", "mana": 4.0, "desc": "Homing Curve"},
	{"id": "ricochet", "name": "Ricochet", "mana": 3.0, "desc": "3 Pillar Bounces"},
	{"id": "shatter", "name": "Cluster Split", "mana": 6.0, "desc": "Splits on Hit"},
]

var _cam := AetherCamera.new(740.0)
var _fx := ParticleSystem.new()
var _ghosts := CombatJuice.GhostTrail.new()
var _orbs := CombatJuice.MagneticOrbPool.new()
var _combo := CombatJuice.ComboTracker.new()
var _pulse := CombatJuice.ScreenPulse.new()

var _stars: Array[Dictionary] = []
var _islands: Array[Dictionary] = []
var _bridges: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _arcs: Array[Dictionary] = []
var _next_enemy_id: int = 1
var _world_bounds := Rect2(-1200, -1350, 2600, 2550)

var _equipped := {"core": 0, "form": 0, "catalyst": 0}
var _player := {}
var _shrines_destroyed: int = 0
var _boss_unlock_flash: float = 0.0
var _run_elapsed: float = 0.0
var _started: bool = false
var _over: bool = false
var _shell_paused: bool = false
var _victory_slow_mo: bool = false
var _slow_mo_timer: float = 0.0
var _slow_mo_scale: float = 1.0
var _hitstop_timer: float = 0.0
var _dash_buf: float = 0.0
var _now_sec: float = 0.0
var _out_of_range_cd: float = 0.0
var _mouse_firing: bool = false
var _ghost_cd: float = 0.0
var _boons := BoonEngine.new()
var _relics := RelicEngine.new()
var _events := RunEvents.new()
var _drafting: bool = false
var _kills: int = 0
var _sparks: int = 0
var _boon_modal: BoonDraftModal

# Layers
var _bg_canvas: _BgDraw
var _world_node: Node2D
var _world_draw: _WorldDraw
var _hud_layer: CanvasLayer
var _overlay_draw: _OverlayDraw
var _radar_draw: _RadarDraw
var _modal_root: Control

# HUD refs
var _hp_bar: ProgressBar
var _mana_bar: ProgressBar
var _dash_bar: ProgressBar
var _obj_lbl: Label
var _pips: Array[Panel] = []
var _chrono_pill: PanelContainer
var _slot_btns: Array[Button] = []
var _slot_descs: Array[Label] = []
var _slot_dots: Array[ColorRect] = []
var _legend_lbl: Label

func _ready() -> void:
	_setup_layers()
	_seed_stars()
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
	_boon_modal = BoonDraftModal.create()
	_boon_modal.boon_picked.connect(_on_boon_picked)
	_hud_layer.add_child(_boon_modal)

func _seed_stars() -> void:
	var pal: Array[Color] = [Color("#bae6fd"), Color("#fde68a"), Color("#f5d0fe"), Color("#ffffff")]
	_stars.clear()
	for i in range(140):
		_stars.append({
			"x": randf_range(-1600.0, 1600.0),
			"y": randf_range(-1600.0, 1600.0),
			"size": 1.0 + randf() * 2.0,
			"twinkle": randf() * TAU,
			"color": pal[i % pal.size()],
		})

func _make_poly(cx: float, cy: float, rx: float, ry: float, pts: int, seed_v: float) -> PackedVector2Array:
	var arr := PackedVector2Array()
	for p in range(pts):
		var a := float(p) * TAU / float(pts)
		var j := 0.93 + sin(float(p) * 3.7 + seed_v) * 0.06
		arr.append(Vector2(cx + cos(a) * rx * j, cy + sin(a) * ry * j))
	return arr

func _build_island_props(ix: float, iy: float, rx: float, ry: float, count: int, seed_v: int, obelisks: Array[Dictionary]) -> Array[Dictionary]:
	var cands := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var out: Array[Dictionary] = []
	for k in range(count):
		var a := (float(k) / float(count)) * TAU + float(seed_v) * 0.85 + 0.35
		var px := ix + cos(a) * rx * 0.72
		var py := iy + sin(a) * ry * 0.72
		var ok := true
		for ob in obelisks:
			if Vector2(px - float(ob["x"]), py - float(ob["y"])).length() < float(ob["r"]) + 34.0:
				ok = false
				break
		if ok:
			var tile: Vector2i = cands[(k + seed_v) % cands.size()]
			out.append({"x": px, "y": py, "tile": tile, "size": 34.0 if tile == Vector2i(3, 1) else 30.0})
	return out

func _seed_world(keep_build: bool = false) -> void:
	_islands.clear()
	_bridges.clear()
	_enemies.clear()
	_projectiles.clear()
	_arcs.clear()
	_fx.clear()
	_ghosts.clear()
	_orbs.clear()
	_pulse.clear()
	if not keep_build:
		_combo.reset(); _boons.reset(); _relics.reset(); _events.reset_full()
		_kills = 0; _sparks = 0; _run_elapsed = 0.0
	_shrines_destroyed = 0
	_boss_unlock_flash = 0.0
	_over = false
	_drafting = false
	if _boon_modal != null: _boon_modal.visible = false
	_victory_slow_mo = false
	_slow_mo_timer = 0.0
	_hitstop_timer = 0.0
	_next_enemy_id = 1

	var prev_hp := float(_player.get("hp", 100.0))
	var prev_max := float(_player.get("max_hp", 100.0))
	_player = {
		"x": 0.0, "y": 0.0, "prev_x": 0.0, "prev_y": 0.0,
		"vx": 0.0, "vy": 0.0, "r": 16.0,
		"hp": minf(prev_max, prev_hp + prev_max * 0.40) if keep_build else 100.0, "max_hp": prev_max if keep_build else 100.0,
		"mana": 100.0, "max_mana": 100.0,
		"aim_x": 1.0, "aim_y": 0.0,
		"fire_cd": 0.0, "dash_cd": 0.0, "dash_time": 0.0,
		"invuln": 0.6 if keep_build else 0.0, "hit_flash": 0.0, "attack_anim": 0.0,
		"dash_dx": 1.0, "dash_dy": 0.0,
	}
	_cam.snap_to(0.0, 0.0)

	# Island 0 — SPAWN
	var obs0: Array[Dictionary] = [
		{"x": -110.0, "y": -80.0, "r": 24.0}, {"x": 110.0, "y": -80.0, "r": 24.0},
		{"x": -110.0, "y": 80.0, "r": 24.0}, {"x": 110.0, "y": 80.0, "r": 24.0},
	]
	_islands.append({
		"id": 0, "role": "SPAWN", "x": 0.0, "y": 0.0, "rx": 250.0, "ry": 210.0,
		"poly": _make_poly(0, 0, 250, 210, 18, 0), "element": "ARC",
		"floor_tile": Vector2i(4, 1), "cleared": true, "obelisks": obs0,
		"props": _build_island_props(0, 0, 250, 210, 3, 0, obs0),
	})

	# Ring Islands 1..6
	var ring_roles := ["SHRINE", "ARENA", "SHRINE", "ARENA", "SHRINE", "ARENA"]
	var ring_elems := ["FIRE", "FROST", "FROST", "FIRE", "STONE", "ARC"]
	var ring_floors := [Vector2i(5, 1), Vector2i(6, 1), Vector2i(6, 1), Vector2i(5, 1), Vector2i(0, 0), Vector2i(3, 0)]
	for i in range(6):
		var angle := (float(i) * TAU / 6.0) + randf_range(-0.11, 0.11)
		var dist := 740.0 + randf_range(-45.0, 45.0)
		var ix := cos(angle) * dist
		var iy := sin(angle) * dist
		var is_shrine: bool = ring_roles[i] == "SHRINE"
		var rx := 290.0 if is_shrine else 230.0
		var ry := 250.0 if is_shrine else 200.0
		var obs: Array[Dictionary] = []
		if is_shrine:
			obs = [
				{"x": ix - 115.0, "y": iy - 85.0, "r": 26.0}, {"x": ix + 115.0, "y": iy - 85.0, "r": 26.0},
				{"x": ix - 115.0, "y": iy + 85.0, "r": 26.0}, {"x": ix + 115.0, "y": iy + 85.0, "r": 26.0},
			]
		else:
			obs = [{"x": ix, "y": iy, "r": 30.0}]
		var isl_id := i + 1
		var elem: String = ring_elems[i]
		_islands.append({
			"id": isl_id, "role": ring_roles[i], "x": ix, "y": iy, "rx": rx, "ry": ry,
			"poly": _make_poly(ix, iy, rx, ry, 18, float(isl_id)), "element": elem,
			"floor_tile": ring_floors[i], "cleared": false, "obelisks": obs,
			"props": _build_island_props(ix, iy, rx, ry, 4 if is_shrine else 3, isl_id, obs),
		})
		if is_shrine:
			_spawn_enemy("WARDEN", isl_id, ix, iy, elem)
			for k in range(2):
				var ka := float(k) * PI + 0.5
				_spawn_enemy("KNIGHT", isl_id, ix + cos(ka) * 95.0, iy + sin(ka) * 95.0, elem)
		else:
			_spawn_enemy("AEGIS", isl_id, ix + 85.0, iy, elem)
			for k in range(1, 3):
				var sa := float(k) * TAU / 3.0
				_spawn_enemy("SWARMER", isl_id, ix + cos(sa) * 85.0, iy + sin(sa) * 85.0, elem)

	# Island 7 — BOSS
	var ba := -PI * 0.25
	var bx := cos(ba) * 1360.0
	var by := sin(ba) * 1360.0
	var obs_b: Array[Dictionary] = [
		{"x": bx - 140.0, "y": by - 110.0, "r": 28.0}, {"x": bx + 140.0, "y": by - 110.0, "r": 28.0},
		{"x": bx - 140.0, "y": by + 110.0, "r": 28.0}, {"x": bx + 140.0, "y": by + 110.0, "r": 28.0},
	]
	_islands.append({
		"id": 7, "role": "BOSS", "x": bx, "y": by, "rx": 340.0, "ry": 290.0,
		"poly": _make_poly(bx, by, 340, 290, 22, 9), "element": "ARC",
		"floor_tile": Vector2i(7, 1), "cleared": false, "obelisks": obs_b,
		"props": _build_island_props(bx, by, 340, 290, 6, 9, obs_b),
	})
	_spawn_enemy("BOSS", 7, bx, by, "FIRE")

	# Bridges (6 spokes + 6 ring + 1 boss)
	for i in range(1, 7):
		_add_bridge(0, i, 94.0, true, false)
	for i in range(1, 7):
		_add_bridge(i, (i % 6) + 1, 94.0, true, false)
	_add_bridge(6, 7, 96.0, false, true)

	# Compute world bounds
	var min_x := INF; var max_x := -INF; var min_y := INF; var max_y := -INF
	for isl in _islands:
		min_x = minf(min_x, float(isl["x"]) - float(isl["rx"]))
		max_x = maxf(max_x, float(isl["x"]) + float(isl["rx"]))
		min_y = minf(min_y, float(isl["y"]) - float(isl["ry"]))
		max_y = maxf(max_y, float(isl["y"]) + float(isl["ry"]))
	_world_bounds = Rect2(min_x - 80.0, min_y - 80.0, (max_x - min_x) + 160.0, (max_y - min_y) + 160.0)
	var spd_m := _events.get_enemy_spd_mult()
	for e in _enemies:
		var is_b: bool = str(e["type"]) == "BOSS" or str(e["type"]) == "WARDEN"
		var hp_m := _events.get_enemy_hp_mult(is_b)
		if hp_m != 1.0:
			e["hp"] = roundf(float(e["hp"]) * hp_m)
			e["max_hp"] = float(e["hp"])
		if spd_m != 1.0 and e.has("speed"):
			e["speed"] = float(e["speed"]) * spd_m
	_update_hud()

func _add_bridge(a_id: int, b_id: int, width: float, active: bool, is_boss: bool) -> void:
	var a := _islands[a_id]
	var b := _islands[b_id]
	var x1 := float(a["x"]); var y1 := float(a["y"])
	var x2 := float(b["x"]); var y2 := float(b["y"])
	_bridges.append({
		"from": a_id, "to": b_id, "x1": x1, "y1": y1, "x2": x2, "y2": y2,
		"angle": atan2(y2 - y1, x2 - x1), "length": Vector2(x2 - x1, y2 - y1).length(),
		"width": width, "active": active, "is_boss": is_boss,
	})

func _spawn_enemy(etype: String, island_id: int, x: float, y: float, element: String) -> void:
	var rad := 16.0; var hp := 85.0; var spd := 148.0; var dr := 270.0; var cd := 1.35
	match etype:
		"SWARMER": rad = 13.0; hp = 55.0; spd = 190.0; dr = 250.0; cd = 1.35
		"KNIGHT": rad = 16.0; hp = 85.0; spd = 148.0; dr = 270.0; cd = 1.35
		"AEGIS": rad = 18.0; hp = 105.0; spd = 108.0; dr = 280.0; cd = 1.35
		"WARDEN": rad = 26.0; hp = 260.0; spd = 98.0; dr = 340.0; cd = 1.22
		"BOSS": rad = 36.0; hp = 650.0; spd = 118.0; dr = 420.0; cd = 0.96
	_enemies.append({
		"id": _next_enemy_id, "type": etype, "island_id": island_id,
		"x": x, "y": y, "kb_x": 0.0, "kb_y": 0.0, "radius": rad,
		"hp": hp, "max_hp": hp, "element": element, "speed": spd,
		"facing": PI * 0.5, "attack_cd": cd, "windup_active": false,
		"windup_angle": 0.0, "pattern_step": 0, "phase_timer": 6.5,
		"chill_timer": 0.0, "burn_timer": 0.0, "burn_spark_cd": 0.12,
		"shield_broken": 0.0, "hit_flash": 0.0, "detect_range": dr, "alerted": false,
	})
	_next_enemy_id += 1

func _is_walkable(px: float, py: float) -> bool:
	for isl in _islands:
		var dx := (px - float(isl["x"])) / (float(isl["rx"]) * 0.91)
		var dy := (py - float(isl["y"])) / (float(isl["ry"]) * 0.91)
		if dx * dx + dy * dy <= 1.0:
			return true
	for b in _bridges:
		if not bool(b["active"]):
			continue
		if AetherPhysics.dist_to_segment(px, py, float(b["x1"]), float(b["y1"]), float(b["x2"]), float(b["y2"])) <= float(b["width"]) * 0.5:
			return true
	return false

func _move_walkable(ent: Dictionary, dx: float, dy: float) -> void:
	var px := float(ent["x"]); var py := float(ent["y"])
	var r := float(ent["r"]) if ent.has("r") else float(ent["radius"])
	var nx := px; var ny := py
	if _is_walkable(px + dx, py + dy):
		nx = px + dx; ny = py + dy
	elif _is_walkable(px + dx, py):
		nx = px + dx
	elif _is_walkable(px, py + dy):
		ny = py + dy
	else:
		for b in _bridges:
			if not bool(b["active"]):
				continue
			if AetherPhysics.dist_to_segment(px, py, float(b["x1"]), float(b["y1"]), float(b["x2"]), float(b["y2"])) <= float(b["width"]) * 0.55:
				var tang := Vector2(cos(float(b["angle"])), sin(float(b["angle"])))
				var proj := Vector2(dx, dy).dot(tang)
				var tx := px + tang.x * proj
				var ty := py + tang.y * proj
				if _is_walkable(tx, ty):
					nx = tx; ny = ty
				break
	var resolved := Vector2(nx, ny)
	for isl in _islands:
		resolved = AetherPhysics.resolve_circle_obstacles(resolved, r, isl["obelisks"])
	if _is_walkable(resolved.x, resolved.y):
		ent["x"] = resolved.x
		ent["y"] = resolved.y
	else:
		ent["x"] = px
		ent["y"] = py

func _swap_slot(slot_name: String) -> void:
	if not _started or _over or _shell_paused:
		return
	match slot_name:
		"core": _equipped["core"] = (int(_equipped["core"]) + 1) % CORES.size()
		"form": _equipped["form"] = (int(_equipped["form"]) + 1) % FORMS.size()
		"catalyst": _equipped["catalyst"] = (int(_equipped["catalyst"]) + 1) % CATALYSTS.size()
	_slow_mo_timer = maxf(_slow_mo_timer, 1.1)
	_slow_mo_scale = 0.25
	_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 64.0, Color("#38bdf8"), 0.30, 3.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 34.0, "CHRONO-FORGE!", Color("#38bdf8"), 1.05)
	_relics.on_ability(Vector2(float(_player["x"]), float(_player["y"])), _enemies, _fx)
	_update_hud()

func _trigger_dash() -> void:
	if not _started or _over or _shell_paused:
		return
	if float(_player["dash_cd"]) > 0.0:
		_dash_buf = 0.14
		return
	_dash_buf = 0.0
	var mv := SettingsStore.get_move_vector("runeslinger")
	var dvec := mv.normalized() if mv.length() > 0.05 else Vector2(float(_player["aim_x"]), float(_player["aim_y"]))
	_player["dash_dx"] = dvec.x
	_player["dash_dy"] = dvec.y
	_player["dash_time"] = 0.16
	_player["dash_cd"] = 1.12
	_player["invuln"] = maxf(float(_player["invuln"]), 0.28)
	_ghosts.spawn("vaelen", float(_player["x"]), float(_player["y"]) - 3.0, 48.0, 5, float(_player["aim_x"]) < -0.02, "ghost_gold" if _combo.count >= 4 else "ghost_cyan", 0.22)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#34d399"), 14, 180.0)
	var p1 := Vector2(float(_player["x"]), float(_player["y"]))
	_boons.trigger_dash_nova(p1, _enemies, _projectiles, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, Color("#c084fc"), 0.0, 0.0, true)
	)
	_relics.on_dash(p1, p1 + dvec * 155.0, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, Color("#ec4899"), 0.0, 0.0, true)
	)
	CombatJuice.trigger_haptic("dash")

func _fire_spell() -> void:
	var core: Dictionary = CORES[int(_equipped["core"])]
	var form: Dictionary = FORMS[int(_equipped["form"])]
	var cat: Dictionary = CATALYSTS[int(_equipped["catalyst"])]
	var cost := float(core["mana"]) + float(form["mana"]) + float(cat["mana"])
	if float(_player["mana"]) < cost:
		return
	_player["mana"] = float(_player["mana"]) - cost
	_player["fire_cd"] = float(form["cooldown"])
	_player["attack_anim"] = 0.18
	var base_a := atan2(float(_player["aim_y"]), float(_player["aim_x"]))
	var count := int(form["count"])
	for i in range(count):
		var a := base_a
		if str(form["id"]) == "volley":
			a = base_a + float(i - 1) * 0.17
		elif str(form["id"]) == "nova":
			a = base_a + float(i) * (TAU / float(count))
		var dx := cos(a); var dy := sin(a)
		var sx := float(_player["x"]) + dx * 22.0
		var sy := float(_player["y"]) + dy * 22.0
		_projectiles.append({
			"from_player": true, "start_x": sx, "start_y": sy, "prev_x": sx, "prev_y": sy,
			"x": sx, "y": sy, "vx": dx * float(core["speed"]), "vy": dy * float(core["speed"]),
			"speed": float(core["speed"]), "radius": float(core["radius"]), "dmg": float(core["dmg"]),
			"element": str(core["element"]), "catalyst": str(cat["id"]),
			"bounces": 3 if str(cat["id"]) == "ricochet" else 0, "life": 1.65, "is_child": false,
		})

func restart_run() -> void:
	if _modal_root != null:
		_modal_root.visible = false
	_seed_world()
	_started = true
	if not auto_start and not gauntlet_mode and _boon_modal != null:
		_open_boon_draft("ISLES BLESSING", "Pick your starting Boon — pair tags for a Duo Evolution!")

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
		_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 200.0, Color(str(evo["col"])), 0.45, 5.0)
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 52.0, "%s DUO: %s!" % [str(evo["icon"]), str(evo["name"])], Color("#fde047"), 1.40)
	else:
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 42.0, "✦ %s" % str(b["name"]).to_upper(), Color(str(b["col"])), 1.2)

func is_gameplay_active() -> bool:
	return _started and not _over and not _drafting and not _shell_paused

func handle_touch_action(action_name: String, pressed: bool) -> void:
	if not is_gameplay_active():
		return
	match action_name:
		"dash":
			if pressed:
				_trigger_dash()
		"shoot":
			if pressed:
				_apply_touch_auto_aim()
				if float(_player["fire_cd"]) <= 0.0:
					_fire_spell()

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
	var res := CombatUtils.find_nearest_target(float(_player["x"]), float(_player["y"]), cands, 540.0)
	if not res.is_empty():
		var dv: Vector2 = res["aim"]
		_player["aim_x"] = dv.x
		_player["aim_y"] = dv.y

func set_shell_paused(p: bool) -> void:
	_shell_paused = p
	if p:
		_mouse_firing = false

func _input(event: InputEvent) -> void:
	if _drafting and event is InputEventKey and event.pressed and not event.echo:
		if _boon_modal != null and _boon_modal.handle_key((event as InputEventKey).keycode):
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if SettingsStore.is_emulated_mouse(event as InputEventMouseButton):
			return
		_mouse_firing = event.pressed and _started and not _over and not _drafting and not _shell_paused
	if not _started or _over or _drafting or _shell_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ks := SettingsStore.keycode_to_key_string(event.keycode)
		if ks == SettingsStore.get_keybind("runeslinger", "dash"):
			_trigger_dash()
		elif ks == SettingsStore.get_keybind("runeslinger", "coreSwap"):
			_swap_slot("core")
		elif ks == SettingsStore.get_keybind("runeslinger", "formSwap"):
			_swap_slot("form")
		elif ks == SettingsStore.get_keybind("runeslinger", "catalystSwap"):
			_swap_slot("catalyst")

var _last_wall_msec: int = 0
var _radar_frame_tick: int = 0
var _hud_last_shrines: int = -1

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
	var dt := raw_dt * ts
	_step(dt, raw_dt)

func _step(dt: float, raw_dt: float) -> void:
	var view_size := get_viewport().get_visible_rect().size
	var engage_bounds := _cam.get_visible_bounds(view_size, 24.0)
	_out_of_range_cd = maxf(0.0, _out_of_range_cd - raw_dt)
	_boss_unlock_flash = maxf(0.0, _boss_unlock_flash - raw_dt)

	# Player updates on raw_dt (full speed during Chrono-Forge!)
	_player["prev_x"] = float(_player["x"])
	_player["prev_y"] = float(_player["y"])
	_player["invuln"] = maxf(0.0, float(_player["invuln"]) - raw_dt)
	_player["hit_flash"] = maxf(0.0, float(_player["hit_flash"]) - raw_dt)
	_player["attack_anim"] = maxf(0.0, float(_player["attack_anim"]) - raw_dt)
	_player["dash_cd"] = maxf(0.0, float(_player["dash_cd"]) - raw_dt * _relics.get_cd_rate_mult())
	_dash_buf = maxf(0.0, _dash_buf - raw_dt)
	if _dash_buf > 0.0 and float(_player["dash_cd"]) <= 0.0:
		_trigger_dash()
	_player["fire_cd"] = maxf(0.0, float(_player["fire_cd"]) - dt)
	_player["mana"] = minf(float(_player["max_mana"]), float(_player["mana"]) + 26.0 * raw_dt * _relics.get_cd_rate_mult())

	if SettingsStore.touch_aiming:
		_player["aim_x"] = SettingsStore.touch_aim.x
		_player["aim_y"] = SettingsStore.touch_aim.y
	elif not SettingsStore.should_show_touch_controls():
		var m_world := _cam.screen_to_world(get_viewport().get_mouse_position(), view_size)
		var aim_vec := Vector2(m_world.x - float(_player["x"]), m_world.y - float(_player["y"]))
		if aim_vec.length() > 2.0:
			var an := aim_vec.normalized()
			_player["aim_x"] = an.x
			_player["aim_y"] = an.y
	elif SettingsStore.touch_shoot_held and SettingsStore.aim_assist:
		_apply_touch_auto_aim()

	if float(_player["dash_time"]) > 0.0:
		_player["dash_time"] = float(_player["dash_time"]) - raw_dt
		_player["vx"] = float(_player["dash_dx"]) * 770.0
		_player["vy"] = float(_player["dash_dy"]) * 770.0
		_ghost_cd -= raw_dt
		if _ghost_cd <= 0.0:
			_ghost_cd = 0.038
			_ghosts.spawn("vaelen", float(_player["x"]), float(_player["y"]) - 3.0, 48.0, 5, float(_player["aim_x"]) < -0.02, "ghost_gold" if _combo.count >= 4 else "ghost_cyan", 0.22)
		_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#34d399"), 1, 45.0)
	else:
		var mv := SettingsStore.get_move_vector("runeslinger")
		var spd := 280.0 * _combo.get_speed_mult() * _boons.get_speed_mult()
		var blend := minf(1.0, raw_dt * 14.0)
		_player["vx"] = lerpf(float(_player["vx"]), mv.x * spd, blend)
		_player["vy"] = lerpf(float(_player["vy"]), mv.y * spd, blend)

	if not _victory_slow_mo:
		_move_walkable(_player, float(_player["vx"]) * raw_dt, float(_player["vy"]) * raw_dt)
		if (_mouse_firing or SettingsStore.touch_shoot_held) and float(_player["fire_cd"]) <= 0.0 and not _over:
			_fire_spell()
		_cam.follow(float(_player["x"]), float(_player["y"]), float(_player["aim_x"]), float(_player["aim_y"]), 64.0, raw_dt, 8.0)
	else:
		_cam.follow(float(_player["x"]), float(_player["y"]), 0.0, 0.0, 0.0, dt, 5.0)

	# Clamp camera to world bounds
	_cam.x = clampf(_cam.x, _world_bounds.position.x, _world_bounds.position.x + _world_bounds.size.x)
	_cam.y = clampf(_cam.y, _world_bounds.position.y, _world_bounds.position.y + _world_bounds.size.y)

	# Enemies (run on dt)
	_update_enemies(dt, raw_dt)
	# Projectiles (run on dt)
	_update_projectiles(dt, engage_bounds)
	# Arcs, Juice & FX (raw_dt)
	var ai := _arcs.size() - 1
	while ai >= 0:
		_arcs[ai]["life"] = float(_arcs[ai]["life"]) - raw_dt
		if float(_arcs[ai]["life"]) <= 0.0:
			_arcs.remove_at(ai)
		ai -= 1
	_ghosts.update(raw_dt)
	_combo.update(raw_dt)
	_pulse.update(raw_dt)
	_fx.update(raw_dt)
	var p_vec := Vector2(float(_player["x"]), float(_player["y"]))
	_relics.update(raw_dt, p_vec, _enemies, _fx, func(te: Dictionary, td: float) -> void:
		_damage_enemy(te, td, Color("#eab308"), 0.0, 0.0, true)
	)
	if not gauntlet_mode and not _over:
		var dp := _events.update_dual_portals(raw_dt, p_vec)
		if dp == "extract":
			_over = true; _victory_slow_mo = true; _slow_mo_timer = 1.1; _slow_mo_scale = 0.25
			var ltxt := (" (Loop %d Cleared!)" % _events.loop_level) if _events.loop_level > 0 else ""
			victory_triggered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))), "Arch-Runesmith defeated across the Shattered Isles" + ltxt)
			return
		elif dp == "loop":
			_events.reset_for_loop(maxi(65, _sparks + _shrines_destroyed * 18))
			_sparks = 0
			_seed_world(true)
			_pulse.trigger(Color("#38bdf8"), 0.42, 0.35)
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 50.0, "☠ LOOP %d (%dx SPARKS) — BUILD KEPT!" % [_events.loop_level, _events.get_loop_mult()], Color("#fde047"), 1.38)
			if not auto_start and _boon_modal != null:
				_open_boon_draft("☠ LOOP %d ASCENSION" % _events.loop_level, "Build kept! Draft another Boon for %dx Sparks!" % _events.get_loop_mult())
			return
	var mag_r := 160.0 if _victory_slow_mo else 145.0
	if _portal_active and not _portal_entered_flag:
		if Vector2(float(_player["x"]) - _portal_pos.x, float(_player["y"]) - _portal_pos.y).length() <= 48.0:
			_portal_entered_flag = true
			_over = true
			_pulse.trigger(Color("#fbbf24"), 0.45, 0.35)
			portal_entered.emit(maxi(3000, int(roundf(_run_elapsed * 1000.0))))
			return

	var pick_r := 32.0 if _victory_slow_mo else 30.0
	_orbs.update(raw_dt, float(_player["x"]), float(_player["y"]), mag_r, pick_r, _on_orb_collect)
	_update_hud()

func _on_orb_collect(kind: String, value: int) -> void:
	if kind == "hp":
		_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + float(value))
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 22.0, "+%d HP" % value, Color("#fb7185"), 0.92)
	elif kind == "mana":
		_player["mana"] = minf(float(_player["max_mana"]), float(_player["mana"]) + float(value))
		_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 22.0, "+%d MANA" % value, Color("#38bdf8"), 0.92)

func _damage_player(dmg: float) -> void:
	if _over or _victory_slow_mo or float(_player["invuln"]) > 0.0:
		return
	var taken := roundf(dmg * _boons.get_damage_taken_mult())
	_player["hp"] = maxf(0.0, float(_player["hp"]) - taken)
	_player["invuln"] = 0.58
	_player["hit_flash"] = 0.14
	_cam.add_shake(11.0)
	_pulse.trigger(Color("#ef4444"), 0.34, 0.24)
	_fx.spawn_burst(float(_player["x"]), float(_player["y"]), Color("#ef4444"), 14, 180.0)
	_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 26.0, "-%d" % int(roundf(taken)), Color("#fb7185"), 1.1)
	CombatJuice.trigger_haptic("damage")
	if float(_player["hp"]) <= 0.0:
		if _relics.try_chrono_rewind(_player, _fx, _pulse, _cam):
			return
		_end_run(false)

func _update_enemies(dt: float, raw_dt: float) -> void:
	var px := float(_player["x"]); var py := float(_player["y"])
	for e in _enemies.duplicate():
		if _over or not _enemies.has(e):
			continue
		e["hit_flash"] = maxf(0.0, float(e["hit_flash"]) - raw_dt)
		e["shield_broken"] = maxf(0.0, float(e["shield_broken"]) - dt)
		if float(e["burn_timer"]) > 0.0:
			e["burn_timer"] = maxf(0.0, float(e["burn_timer"]) - dt)
			e["burn_spark_cd"] = float(e["burn_spark_cd"]) - dt
			if float(e["burn_spark_cd"]) <= 0.0:
				e["burn_spark_cd"] = 0.22
				_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#fb923c"), 2, 55.0)
		var chilled := float(e["chill_timer"]) > 0.0
		if chilled:
			e["chill_timer"] = maxf(0.0, float(e["chill_timer"]) - dt)

		# Knockback decay
		var kbx := float(e["kb_x"]); var kby := float(e["kb_y"])
		if kbx * kbx + kby * kby > 9.0:
			_move_walkable(e, kbx * dt, kby * dt)
			var d := exp(-12.0 * dt)
			e["kb_x"] = kbx * d
			e["kb_y"] = kby * d
		else:
			e["kb_x"] = 0.0; e["kb_y"] = 0.0

		var dx := px - float(e["x"])
		var dy := py - float(e["y"])
		var dist_sq := dx * dx + dy * dy
		var dr := float(e["detect_range"])
		if not bool(e["alerted"]) and dist_sq > pow(maxf(dr * 1.45, 460.0), 2.0):
			continue
		var dist := sqrt(dist_sq)
		if not bool(e["alerted"]) and dist <= dr:
			e["alerted"] = true
			e["attack_cd"] = maxf(float(e["attack_cd"]), 0.52)
			_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["radius"]) - 24.0, "!", Color("#fde047"), 1.15)
		elif bool(e["alerted"]) and dist > maxf(dr * 1.4, 420.0):
			e["alerted"] = false
			e["windup_active"] = false
			continue
		if not bool(e["alerted"]):
			continue

		var etype: String = str(e["type"])
		var is_major := etype == "WARDEN" or etype == "BOSS"
		var spd_mult := 0.55 if chilled else 1.0
		var aim_a := atan2(dy, dx)
		e["facing"] = aim_a

		if etype == "BOSS":
			e["phase_timer"] = float(e["phase_timer"]) - dt
			if float(e["phase_timer"]) <= 0.0:
				e["phase_timer"] = 6.5
				var idx := BOSS_ELEMENTS.find(str(e["element"]))
				var next_el := BOSS_ELEMENTS[(idx + 1) % BOSS_ELEMENTS.size()]
				e["element"] = next_el
				var ec: Color = ELEMENTS[next_el]["color"]
				_fx.spawn_ring(float(e["x"]), float(e["y"]), 110.0, ec, 0.45, 4.0)
				_fx.spawn_text(float(e["x"]), float(e["y"]) - 48.0, "SHIFTED: %s!" % next_el, ec, 1.1)

		var stop_d := 190.0 if is_major else 38.0
		if dist > stop_d:
			var move_spd := float(e["speed"]) * spd_mult * (0.35 if (is_major and bool(e["windup_active"])) else 1.0)
			_move_walkable(e, cos(aim_a) * move_spd * dt, sin(aim_a) * move_spd * dt)

		var fire_range := maxf(dr * 1.18, 360.0)
		if dist > fire_range:
			e["attack_cd"] = maxf(0.40, float(e["attack_cd"]) - dt * spd_mult)
			e["windup_active"] = false
		else:
			e["attack_cd"] = float(e["attack_cd"]) - dt * spd_mult
			if is_major and float(e["attack_cd"]) > 0.0 and float(e["attack_cd"]) <= BOSS_WINDUP_SEC:
				e["windup_active"] = true
				var prog := 1.0 - float(e["attack_cd"]) / BOSS_WINDUP_SEC
				if prog < 0.65:
					e["windup_angle"] = aim_a
			if float(e["attack_cd"]) <= 0.0:
				e["windup_active"] = false
				_fire_enemy_pattern(e)

		if not _over and dist < float(e["radius"]) + float(_player["r"]):
			_damage_player(30.0 if etype == "BOSS" else (28.0 if etype == "WARDEN" else 22.0))

func _fire_enemy_pattern(e: Dictionary) -> void:
	var etype: String = str(e["type"])
	var ex := float(e["x"]); var ey := float(e["y"])
	var elem: String = str(e["element"])
	var ec: Color = ELEMENTS[elem]["color"]
	var step: int = int(e["pattern_step"]) + 1
	e["pattern_step"] = step
	var ang := float(e["windup_angle"]) if (etype == "WARDEN" or etype == "BOSS") else float(e["facing"])
	if etype == "WARDEN":
		e["attack_cd"] = 1.22
		_fx.spawn_ring(ex, ey, float(e["radius"]) + 36.0, ec, 0.22, 3.0)
		if step % 2 == 1:
			for k in range(-1, 2):
				var a := ang + float(k) * 0.24
				_spawn_enemy_bolt(ex, ey, a, 350.0, 7.0, 26.0, elem, 2.2)
		else:
			for k in range(8):
				var a := float(k) * TAU / 8.0 + float(step) * 0.35
				_spawn_enemy_bolt(ex, ey, a, 285.0, 7.0, 24.0, elem, 2.5)
	elif etype == "BOSS":
		e["attack_cd"] = 0.96
		_fx.spawn_ring(ex, ey, float(e["radius"]) + 36.0, ec, 0.22, 3.0)
		if step % 2 == 1:
			for k in range(-2, 3):
				var a := ang + float(k) * 0.17
				_spawn_enemy_bolt(ex, ey, a, 350.0, 7.0, 28.0, elem, 2.2)
		else:
			for k in range(12):
				var a := float(k) * TAU / 12.0 + float(step) * 0.35
				_spawn_enemy_bolt(ex, ey, a, 295.0, 7.0, 26.0, elem, 2.5)
	else:
		e["attack_cd"] = 1.35
		_spawn_enemy_bolt(ex, ey, ang, 315.0, 6.0, 20.0, elem, 2.0)

func _spawn_enemy_bolt(x: float, y: float, a: float, spd: float, r: float, dmg: float, elem: String, life: float) -> void:
	_projectiles.append({
		"from_player": false, "start_x": x, "start_y": y, "prev_x": x, "prev_y": y,
		"x": x, "y": y, "vx": cos(a) * spd, "vy": sin(a) * spd,
		"speed": spd, "radius": r, "dmg": dmg, "element": elem, "life": life,
	})

func _update_projectiles(dt: float, engage_bounds: Rect2) -> void:
	var i := _projectiles.size() - 1
	while i >= 0:
		if _over or _projectiles.is_empty():
			return
		if i >= _projectiles.size():
			i = _projectiles.size() - 1
			continue
		var pr := _projectiles[i]
		pr["life"] = float(pr["life"]) - dt
		if float(pr["life"]) <= 0.0:
			_projectiles.remove_at(i)
			i -= 1
			continue
		pr["prev_x"] = float(pr["x"])
		pr["prev_y"] = float(pr["y"])
		var from_p := bool(pr["from_player"])

		# Seeker homing
		if from_p and str(pr.get("catalyst", "")) == "seeker":
			var best_e: Dictionary = {}
			var best_d := 330.0
			for e in _enemies:
				if not CombatUtils.is_enemy_engageable(float(_player["x"]), float(_player["y"]), float(e["x"]), float(e["y"]), float(e["detect_range"]), bool(e["alerted"]), engage_bounds):
					continue
				var dd := Vector2(float(e["x"]) - float(pr["x"]), float(e["y"]) - float(pr["y"])).length()
				if dd < best_d:
					best_d = dd; best_e = e
			if not best_e.is_empty():
				var cur_a := atan2(float(pr["vy"]), float(pr["vx"]))
				var tgt_a := atan2(float(best_e["y"]) - float(pr["y"]), float(best_e["x"]) - float(pr["x"]))
				var na := AetherPhysics.rotate_towards(cur_a, tgt_a, 5.2 * dt)
				var spd := float(pr["speed"])
				pr["vx"] = cos(na) * spd
				pr["vy"] = sin(na) * spd

		pr["x"] = float(pr["x"]) + float(pr["vx"]) * dt
		pr["y"] = float(pr["y"]) + float(pr["vy"]) * dt
		var px := float(pr["x"]); var py := float(pr["y"])
		var pr_r := float(pr["radius"])

		if from_p:
			var dist_from_start := Vector2(px - float(pr["start_x"]), py - float(pr["start_y"])).length()
			if dist_from_start > MAX_PROJ_DIST or not engage_bounds.has_point(Vector2(px, py)):
				_fx.spawn_burst(px, py, ELEMENTS[str(pr["element"])]["glow"], 4, 65.0)
				_projectiles.remove_at(i)
				i -= 1
				continue

		# Obelisk bounce / destroy
		var hit_ob := false
		for isl in _islands:
			for ob in isl["obelisks"]:
				var ox := float(ob["x"]); var oy := float(ob["y"]); var obr := float(ob["r"])
				var dx := px - ox; var dy := py - oy
				var d := Vector2(dx, dy).length()
				if d < obr + pr_r and d > 0.001:
					if from_p and int(pr.get("bounces", 0)) > 0:
						var n := Vector2(dx / d, dy / d)
						var v := Vector2(float(pr["vx"]), float(pr["vy"]))
						var ref := v - 2.0 * v.dot(n) * n
						pr["vx"] = ref.x; pr["vy"] = ref.y
						pr["x"] = ox + n.x * (obr + pr_r + 2.0)
						pr["y"] = oy + n.y * (obr + pr_r + 2.0)
						pr["bounces"] = int(pr["bounces"]) - 1
						_fx.spawn_burst(float(pr["x"]), float(pr["y"]), Color("#e2e8f0"), 6, 100.0)
					else:
						_fx.spawn_burst(px, py, ELEMENTS[str(pr["element"])]["color"], 5, 85.0)
						hit_ob = true
					break
			if hit_ob:
				break
		if hit_ob:
			_projectiles.remove_at(i)
			i -= 1
			continue

		if not from_p:
			if Vector2(px - float(_player["x"]), py - float(_player["y"])).length() < pr_r + float(_player["r"]):
				_damage_player(float(pr["dmg"]))
				if _over or _projectiles.is_empty():
					return
				if i < _projectiles.size() and _projectiles[i] == pr:
					_projectiles.remove_at(i)
		else:
			var hit_e := false
			for e in _enemies.duplicate():
				if not _enemies.has(e):
					continue
				if Vector2(px - float(e["x"]), py - float(e["y"])).length() < pr_r + float(e["radius"]):
					if not CombatUtils.is_enemy_engageable(float(_player["x"]), float(_player["y"]), float(e["x"]), float(e["y"]), float(e["detect_range"]), bool(e["alerted"]), engage_bounds):
						_fx.spawn_burst(px, py, Color("#38bdf8"), 6, 75.0)
						_fx.spawn_ring(px, py, 18.0, Color("#38bdf8"), 0.22, 2.0)
						if _out_of_range_cd <= 0.0:
							_out_of_range_cd = 0.75
							_fx.spawn_text(px, py - 18.0, "OUT OF RANGE", Color("#38bdf8"), 0.95)
					else:
						_apply_spell_hit(e, pr, engage_bounds)
					hit_e = true
					break
			if _over or _projectiles.is_empty():
				return
			if hit_e and i < _projectiles.size() and _projectiles[i] == pr:
				_projectiles.remove_at(i)
		i -= 1

func _apply_spell_hit(e: Dictionary, pr: Dictionary, engage_bounds: Rect2) -> void:
	var p_el := str(pr["element"])
	var e_el := str(e["element"])
	var el_mult := 1.0
	if str(ELEMENTS[p_el]["strong_vs"]) == e_el:
		el_mult = 2.0
	elif p_el == e_el and p_el != "ARC":
		el_mult = 0.45

	var shield_mult := 1.0
	if str(e["type"]) == "AEGIS" and float(e["shield_broken"]) <= 0.0:
		var hit_a := atan2(float(pr["y"]) - float(e["y"]), float(pr["x"]) - float(e["x"]))
		if AetherPhysics.angle_diff(hit_a, float(e["facing"])) < 1.05:
			shield_mult = 0.25
			_fx.spawn_text(float(e["x"]), float(e["y"]) - 30.0, "SHIELDED!", Color("#94a3b8"), 0.95)

	var combo_m := _combo.get_damage_mult()
	var dmg := roundf(float(pr["dmg"]) * el_mult * shield_mult * combo_m)
	var label_col := Color("#fbbf24") if el_mult > 1.0 else (Color("#94a3b8") if el_mult < 1.0 else Color.WHITE)
	var trigger_shatter := float(e["chill_timer"]) > 0.0 and p_el == "FIRE"
	var trigger_overload := float(e["burn_timer"]) > 0.0 and p_el == "ARC"
	var trigger_super := float(e["chill_timer"]) > 0.0 and p_el == "ARC"

	if trigger_shatter:
		e["chill_timer"] = 0.0
		var bonus := roundf(65.0 * combo_m)
		dmg += bonus
		label_col = Color("#fb923c")
		_fx.spawn_ring(float(e["x"]), float(e["y"]), 115.0, Color("#38bdf8"), 0.34, 4.0)
		_fx.spawn_ring(float(e["x"]), float(e["y"]), 100.0, Color("#f97316"), 0.28, 3.0)
		_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#38bdf8"), 14, 210.0)
		_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#f97316"), 16, 220.0)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - 42.0, "THERMAL SHATTER!", Color("#fb923c"), 1.28)
		_cam.add_shake(11.0); _hitstop_timer = 0.038; _pulse.trigger(Color("#fbbf24"), 0.26, 0.22)
		for other in _enemies.duplicate():
			if int(other["id"]) == int(e["id"]):
				continue
			if Vector2(float(other["x"]) - float(e["x"]), float(other["y"]) - float(e["y"])).length() <= 115.0:
				_damage_enemy(other, bonus, Color("#fb923c"), 0.0, 0.0)
	elif trigger_overload:
		e["burn_timer"] = 0.0
		_fx.spawn_ring(float(e["x"]), float(e["y"]), 84.0, Color("#d946ef"), 0.28, 4.0)
		_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#e879f9"), 14, 210.0)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - 42.0, "OVERLOAD!", Color("#e879f9"), 1.24)
		_cam.add_shake(9.0); _hitstop_timer = 0.034; _pulse.trigger(Color("#d946ef"), 0.24, 0.20)
		var chained := 0
		var last_pos := Vector2(float(e["x"]), float(e["y"]))
		for other in _enemies.duplicate():
			if chained >= 2 or int(other["id"]) == int(e["id"]):
				continue
			if not CombatUtils.is_enemy_engageable(float(_player["x"]), float(_player["y"]), float(other["x"]), float(other["y"]), float(other["detect_range"]), bool(other["alerted"]), engage_bounds):
				continue
			var opos := Vector2(float(other["x"]), float(other["y"]))
			if opos.distance_to(Vector2(float(e["x"]), float(e["y"]))) <= 220.0:
				_arcs.append({"x1": last_pos.x, "y1": last_pos.y, "x2": opos.x, "y2": opos.y, "life": 0.18, "max_life": 0.18, "seed": randf() * 50.0})
				_damage_enemy(other, roundf(42.0 * combo_m), Color("#e879f9"), 0.0, 0.0)
				last_pos = opos
				chained += 1
	elif trigger_super:
		e["chill_timer"] = 0.0
		e["shield_broken"] = 4.0
		dmg += roundf(45.0 * combo_m)
		label_col = Color("#7dd3fc")
		_fx.spawn_ring(float(e["x"]), float(e["y"]), 94.0, Color("#7dd3fc"), 0.32, 4.0)
		_fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#7dd3fc"), 14, 210.0)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - 42.0, "SUPERCONDUCT!", Color("#7dd3fc"), 1.24)
		_cam.add_shake(8.0); _hitstop_timer = 0.032; _pulse.trigger(Color("#38bdf8"), 0.22, 0.20)
	else:
		if p_el == "FROST":
			e["chill_timer"] = 3.0
		elif p_el == "FIRE":
			e["burn_timer"] = 3.5

	# Cluster Split catalyst
	if str(pr.get("catalyst", "")) == "shatter" and not bool(pr.get("is_child", false)):
		for _c in range(3):
			var ca := randf() * TAU
			var cspd := float(pr["speed"]) * 0.85
			_projectiles.append({
				"from_player": true, "start_x": float(pr["x"]), "start_y": float(pr["y"]),
				"prev_x": float(pr["x"]), "prev_y": float(pr["y"]),
				"x": float(pr["x"]) + cos(ca) * 16.0, "y": float(pr["y"]) + sin(ca) * 16.0,
				"vx": cos(ca) * cspd, "vy": sin(ca) * cspd, "speed": cspd,
				"radius": 4.5, "dmg": float(pr["dmg"]) * 0.45, "element": p_el,
				"catalyst": "", "bounces": 0, "life": 0.45, "is_child": true,
			})

	var etype: String = str(e["type"])
	var kb_w := 0.42 if etype == "BOSS" else (0.65 if etype == "WARDEN" else 1.0)
	var kb_base := 275.0 if p_el == "STONE" else 175.0
	var kb_f := kb_base * kb_w * shield_mult * (2.1 if trigger_shatter else 1.0)
	var dir := Vector2(float(pr["vx"]), float(pr["vy"])).normalized()
	_damage_enemy(e, dmg, label_col, dir.x * kb_f, dir.y * kb_f)

func _damage_enemy(e: Dictionary, dmg: float, label_col: Color, kbx: float, kby: float, is_sub: bool = false) -> void:
	if not _enemies.has(e):
		return
	var hp_r := float(_player["hp"]) / maxf(1.0, float(_player["max_hp"]))
	var t_r := float(e["hp"]) / maxf(1.0, float(e["max_hp"]))
	var ev := _boons.eval_damage(dmg * _relics.get_stun_bonus_mult(e), hp_r, t_r, dmg >= 38.0, false)
	var final_d := float(ev["dmg"]); var crit := bool(ev["crit"])
	e["hp"] = float(e["hp"]) - final_d
	e["hit_flash"] = 0.14
	e["kb_x"] = float(e["kb_x"]) + kbx
	e["kb_y"] = float(e["kb_y"]) + kby
	if crit:
		var ch := _boons.get_heal_on_kill_or_crit(hp_r)
		if ch > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + ch)
	if not bool(e["alerted"]):
		e["alerted"] = true
		e["attack_cd"] = maxf(float(e["attack_cd"]), 0.48)
		_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["radius"]) - 26.0, "!", Color("#fde047"), 1.15)
	_fx.spawn_text(float(e["x"]), float(e["y"]) - float(e["radius"]) - 8.0, str(int(roundf(final_d))), Color("#fde047") if crit else label_col, 1.15 if (crit or final_d >= 35.0) else 1.0)
	if not is_sub:
		var segs := _boons.trigger_chain_arc(Vector2(float(e["x"]), float(e["y"])), e, _enemies, final_d, _fx, func(ce: Dictionary, cd: float) -> void:
			_damage_enemy(ce, cd, Color("#38bdf8"), 0.0, 0.0, true)
		)
		for sg in segs:
			_arcs.append({"x1": float(sg["x1"]), "y1": float(sg["y1"]), "x2": float(sg["x2"]), "y2": float(sg["y2"]), "life": 0.18, "max_life": 0.18, "seed": randf() * 9.0})
		_relics.on_hit(Vector2(float(e["x"]), float(e["y"])), e, final_d, crit, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
			_damage_enemy(re, rd, Color("#38bdf8"), 0.0, 0.0, true)
		)
	CombatJuice.trigger_haptic("hit")
	if float(e["hp"]) <= 0.0 and _enemies.has(e):
		_kill_enemy(e)

func _kill_enemy(e: Dictionary) -> void:
	var ex := float(e["x"]); var ey := float(e["y"])
	var etype: String = str(e["type"])
	var max_hp_e := float(e["max_hp"])
	var ec: Color = ELEMENTS[str(e["element"])]["color"]
	_enemies.erase(e)
	_kills += 1
	_sparks += 55 if etype == "BOSS" else (22 if etype == "WARDEN" else 8)
	_combo.register_kill()
	var cd_sh := _boons.get_cd_shave_on_kill()
	if cd_sh > 0.0:
		_player["dash_cd"] = float(_player["dash_cd"]) * (1.0 - cd_sh)
	var kh := _boons.get_heal_on_kill_or_crit(float(_player["hp"]) / maxf(1.0, float(_player["max_hp"])))
	if kh > 0.0: _player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + kh)
	_boons.trigger_corpse_blast(Vector2(ex, ey), max_hp_e, _enemies, _fx, func(be: Dictionary, bd: float) -> void:
		_damage_enemy(be, bd, Color("#f97316"), 0.0, 0.0, true)
	)
	_relics.on_kill(Vector2(ex, ey), max_hp_e, _combo.count, _enemies, _fx, func(re: Dictionary, rd: float) -> void:
		_damage_enemy(re, rd, Color("#f97316"), 0.0, 0.0, true)
	)
	var is_major := etype == "WARDEN" or etype == "BOSS"
	_cam.add_shake(15.0 if is_major else 5.0)
	_fx.spawn_burst(ex, ey, ec, 26, 260.0)
	if is_major:
		_hitstop_timer = 0.034
		_pulse.trigger(Color("#fbbf24"), 0.26, 0.24)
		_fx.spawn_ring(ex, ey, 130.0, ec, 0.45, 5.0)
	if etype == "WARDEN":
		_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + 4.0)
		_orbs.spawn(ex - 10.0, ey, "hp", 6); _orbs.spawn(ex + 10.0, ey, "hp", 6)
		_orbs.spawn(ex, ey - 10.0, "mana", 24); _orbs.spawn(ex, ey + 10.0, "mana", 24)
		_shrines_destroyed += 1
		_islands[int(e["island_id"])]["cleared"] = true
		_fx.spawn_text(ex, ey - 32.0, "SHRINE SHATTERED!", Color("#fbbf24"), 1.2)
		if _shrines_destroyed >= 3:
			for b in _bridges:
				if bool(b["is_boss"]):
					b["active"] = true
			_boss_unlock_flash = 2.8
			_fx.spawn_text(float(_player["x"]), float(_player["y"]) - 42.0, "NE BRIDGE OPEN!", Color("#fb7185"), 1.25)
		if not auto_start and not gauntlet_mode and _boon_modal != null:
			_open_boon_draft("SHRINE %d/3 SHATTERED" % _shrines_destroyed, "Draft a Synergy Boon before the Arch-Runesmith!")
	elif etype == "BOSS":
		_islands[7]["cleared"] = true
		_end_run(true, ex, ey)
	else:
		_player["hp"] = minf(float(_player["max_hp"]), float(_player["hp"]) + 2.0)
		_orbs.spawn(ex - 6.0, ey, "hp", 4)
		_orbs.spawn(ex + 6.0, ey, "mana", 18)

func _end_run(won: bool, bx: float = 0.0, by: float = 0.0) -> void:
	if _over:
		return
	_mouse_firing = false
	_projectiles.clear()
	if won:
		_cam.add_shake(18.0)
		_fx.spawn_ring(bx, by, 210.0, Color("#fbbf24"), 0.65, 6.0)
		_fx.spawn_ring(bx, by, 145.0, Color("#38bdf8"), 0.52, 5.0)
		_fx.spawn_ring(float(_player["x"]), float(_player["y"]), 130.0, Color("#34d399"), 0.45, 4.0)
		_fx.spawn_burst(bx, by, Color("#fbbf24"), 36, 300.0)
		_fx.spawn_burst(bx, by, Color("#38bdf8"), 28, 260.0)
		_fx.spawn_burst(bx, by, Color("#fef08a"), 20, 220.0)
		if gauntlet_mode:
			_portal_active = true
			_portal_entered_flag = false
			_portal_pos = Vector2(bx, by)
			_fx.spawn_text(bx, by - 54.0, "BOSS FALLEN — ENTER AETHER RIFT!", Color("#fde68a"), 1.25)
			return
		var ix := float(_islands[7]["x"]); var iy := float(_islands[7]["y"])
		_events.open_dual_portals(Vector2(ix, iy), 2600.0, 2600.0)
		_events.extract_pos = Vector2(ix - 74.0, iy)
		_events.loop_pos = Vector2(ix + 74.0, iy)
		_fx.spawn_text(ix, iy - 58.0, "BOSS FALLEN — EXTRACT OR LOOP +%d!" % (_events.loop_level + 1), Color("#fde047"), 1.32)
	else:
		_over = true
		_player["vx"] = 0.0; _player["vy"] = 0.0
		_update_hud()
		run_failed.emit(get_run_stats())

func get_run_stats() -> Dictionary:
	var nm := ""
	if _shrines_destroyed < 3:
		nm = "%d more Shrine(s) to open the NE Boss Bridge!" % (3 - _shrines_destroyed)
	var base_sp := maxi(20, _sparks + _shrines_destroyed * 18 + _combo.best_combo * 3)
	var sp_out := _events.compute_extract_sparks(base_sp) if float(_player.get("hp", 0.0)) > 0.0 else int(_events.compute_death_sparks(base_sp)["sparks"])
	if float(_player.get("hp", 0.0)) <= 0.0 and _events.loop_level > 0:
		nm = str(_events.compute_death_sparks(base_sp)["note"])
	return {
		"progress": ("Loop %d • %d/3" % [_events.loop_level, _shrines_destroyed]) if _events.loop_level > 0 else "%d/3 Shrines" % _shrines_destroyed,
		"kills": _kills, "elapsed_sec": _run_elapsed, "best_combo": _combo.best_combo,
		"overdrives": _combo.overdrive_count, "loop_level": _events.loop_level,
		"sparks": sp_out,
		"build": _relics.append_to_build_summary(_boons.get_build_summary()), "near_miss": nm,
	}

func _build_hud() -> void:
	_hp_bar = %HpBar
	_mana_bar = %ManaBar
	_dash_bar = %DashBar
	_obj_lbl = %ObjLabel
	_pips = [%Pip0, %Pip1, %Pip2, %Pip3]
	_legend_lbl = %LegendLabel
	_legend_lbl.visible = not SettingsStore.should_show_touch_controls()
	_chrono_pill = %ChronoPill

	_slot_btns = [%SlotBtn0, %SlotBtn1, %SlotBtn2]
	_slot_btns[0].set_meta("name_lbl", %SlotName0)
	_slot_btns[1].set_meta("name_lbl", %SlotName1)
	_slot_btns[2].set_meta("name_lbl", %SlotName2)
	_slot_descs = [%SlotDesc0, %SlotDesc1, %SlotDesc2]
	_slot_dots = [%SlotDot0]
	var slot_keys := ["core", "form", "catalyst"]
	for i in range(3):
		var sk: String = slot_keys[i]
		_slot_btns[i].pressed.connect(func() -> void: _swap_slot(sk))

	var radar_card: PanelContainer = %RadarCard
	_radar_draw = _RadarDraw.new(self)
	_radar_draw.custom_minimum_size = Vector2(92, 92)
	radar_card.add_child(_radar_draw)

	_modal_root = %IntroModal
	(%ModalMenuButton as Button).pressed.connect(func() -> void: exit_requested.emit())
	(%ModalCtaButton as Button).pressed.connect(restart_run)

func _update_hud() -> void:
	if _hp_bar == null:
		return
	_hp_bar.value = clampf(float(_player["hp"]), 0.0, 100.0)
	_mana_bar.value = clampf(float(_player["mana"]), 0.0, 100.0)
	_dash_bar.value = clampf((1.0 - float(_player["dash_cd"]) / 1.12) * 100.0, 0.0, 100.0)
	_chrono_pill.visible = _slow_mo_timer > 0.0 and not _victory_slow_mo

	if _hud_last_shrines != _shrines_destroyed:
		_hud_last_shrines = _shrines_destroyed
		if _shrines_destroyed >= 3:
			_obj_lbl.text = "NE BRIDGE OPEN: SLAY ARCH-RUNESMITH!"
			_obj_lbl.add_theme_color_override("font_color", Color("#fb7185"))
		else:
			_obj_lbl.text = "SHATTER OUTER SHRINES (%d/3)" % _shrines_destroyed
			_obj_lbl.add_theme_color_override("font_color", Color("#fbbf24"))

		for i in range(4):
			var pip := _pips[i]
			if i < 3:
				if i < _shrines_destroyed:
					pip.add_theme_stylebox_override("panel", AetherTheme.box(Color("#fbbf24"), Color("#fef08a"), 2, 999, 0, 0))
				else:
					pip.add_theme_stylebox_override("panel", AetherTheme.box(Color.TRANSPARENT, Color("#64748b"), 2, 999, 0, 0))
			else:
				if _shrines_destroyed >= 3:
					pip.add_theme_stylebox_override("panel", AetherTheme.box(Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.35), Color("#fb7185"), 2, 999, 0, 0))
				else:
					pip.add_theme_stylebox_override("panel", AetherTheme.box(Color.TRANSPARENT, Color("#64748b"), 2, 999, 0, 0))

	var core: Dictionary = CORES[int(_equipped["core"])]
	var form: Dictionary = FORMS[int(_equipped["form"])]
	var cat: Dictionary = CATALYSTS[int(_equipped["catalyst"])]
	(_slot_btns[0].get_meta("name_lbl") as Label).text = str(core["name"])
	_slot_descs[0].text = str(core["desc"])
	_slot_dots[0].color = ELEMENTS[str(core["element"])]["color"]
	(_slot_btns[1].get_meta("name_lbl") as Label).text = str(form["name"])
	_slot_descs[1].text = str(form["desc"])
	(_slot_btns[2].get_meta("name_lbl") as Label).text = str(cat["name"])
	_slot_descs[2].text = str(cat["desc"])

func _show_intro_modal() -> void:
	_make_modal("RUNESLINGER: SHATTERED ISLES", Color("#38bdf8"), "Forge 3-slot elemental spells mid-fight with Chrono-Forge bullet-time.", "FORGE WAND & ENTER ISLES", true)

func _show_defeat_modal() -> void:
	_make_modal("CAST INTO THE AETHER VOID", Color("#fb7185"), "Tip: Press 1, 2, or 3 during danger to trigger 25% Chrono-Forge slow-motion and match elemental weaknesses for 2x damage.", "FORGE NEW ARCHIPELAGO", false)

func _make_modal(title_text: String, accent: Color, sub_text: String, cta_text: String, is_intro: bool) -> void:
	_modal_root.visible = true
	(%ModalCard as PanelContainer).add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent, 1, 22, 28, 24, 0.85, 32))
	var title_lbl: Label = %ModalTitle
	title_lbl.text = title_text
	title_lbl.add_theme_color_override("font_color", accent)
	(%ModalSub as Label).text = sub_text
	(%IntroGrid as GridContainer).visible = is_intro
	(%ModalCtaButton as Button).text = cta_text

# ---------------- DRAW HELPERS ----------------

class _BgDraw extends Control:
	var game
	func _init(g) -> void:
		game = g
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		WorldArtRenderer.draw_archipelago_backdrop(self, size, game._cam.x, game._cam.y, game._stars, game._now_sec)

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

		# 1. Bridges
		for b in game._bridges:
			var x1 := float(b["x1"]); var y1 := float(b["y1"])
			var x2 := float(b["x2"]); var y2 := float(b["y2"])
			if not bool(b["active"]):
				draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.28), 4.0)
				continue
			var ang := float(b["angle"]); var blen := float(b["length"]); var bw := float(b["width"])
			var is_boss := bool(b["is_boss"])
			var band_h := bw * 0.92
			draw_set_transform(Vector2(x1, y1), ang, Vector2.ONE)
			var bcol := Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.34) if is_boss else Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.28)
			draw_rect(Rect2(0.0, -band_h * 0.5, blen, band_h), bcol)
			if SettingsStore.get_effective_tier() != "low":
				var scroll := fposmod(now * (42.0 if is_boss else 24.0), 32.0)
				SpriteAtlas.draw_tiled_rect(self, "runeslinger", 2, 0, Rect2(-scroll, -band_h * 0.5, blen + scroll, band_h), 32.0, Color(1, 1, 1, 0.72))
			if is_boss:
				var surge := (0.25 + sin(now * 16.0) * 0.15) if float(game._boss_unlock_flash) > 0.0 else 0.0
				draw_rect(Rect2(0.0, -band_h * 0.5, blen, band_h), Color(244.0/255.0, 63.0/255.0, 94.0/255.0, minf(0.85, 0.45 + surge)))
			var rail_c := Color("#fb7185") if is_boss else Color("#7dd3fc")
			var rail_w := 3.0 if is_boss else 2.2
			var hw := bw * 0.5 - 3.0
			draw_line(Vector2(0, -hw), Vector2(blen, -hw), Color(rail_c.r, rail_c.g, rail_c.b, 0.85 if is_boss else 0.68), rail_w)
			draw_line(Vector2(0, hw), Vector2(blen, hw), Color(rail_c.r, rail_c.g, rail_c.b, 0.85 if is_boss else 0.68), rail_w)
			SpriteRenderer.draw_dashed_segment(self, Vector2(0, 0), Vector2(blen, 0), Color("#fde047") if is_boss else Color(224.0/255.0, 242.0/255.0, 254.0/255.0, 0.52), 3.0, 14.0, 14.0, now * (54.0 if is_boss else 36.0))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. Floating Islands
		for isl in game._islands:
			var ix := float(isl["x"]); var iy := float(isl["y"])
			var rx := float(isl["rx"]); var ry := float(isl["ry"])
			if ix + rx + 40.0 < bounds.position.x or ix - rx - 40.0 > bounds.position.x + bounds.size.x or iy + ry + 60.0 < bounds.position.y or iy - ry - 40.0 > bounds.position.y + bounds.size.y:
				continue
			var poly: PackedVector2Array = isl["poly"]
			var cliff_pts := PackedVector2Array()
			for p in poly:
				cliff_pts.append(p + Vector2(0, 30))
			draw_colored_polygon(cliff_pts, Color("#0a1120"))
			var f_tile: Vector2i = isl["floor_tile"]
			var f_tex := SpriteAtlas.get_tile_tex("runeslinger", f_tile.x, f_tile.y)
			if f_tex != null:
				var uvs := PackedVector2Array()
				var cols := PackedColorArray()
				for p in poly:
					uvs.append(p / 48.0)
					cols.append(Color.WHITE)
				draw_polygon(poly, cols, uvs, f_tex)
			else:
				draw_colored_polygon(poly, Color("#1f122b") if str(isl["role"]) == "BOSS" else Color("#152039"))
			var closed := poly.duplicate(); closed.append(poly[0])
			draw_polyline(closed, Color("#070b16"), 10.0)
			var el_d: Dictionary = game.ELEMENTS[str(isl["element"])]
			var rim_c := Color("#475569") if bool(isl["cleared"]) else (el_d["color"] as Color)
			draw_polyline(closed, rim_c, 2.8)

			if str(isl["role"]) == "SHRINE" or str(isl["role"]) == "BOSS":
				var is_b := str(isl["role"]) == "BOSS"
				var ps := 76.0 if is_b else 64.0
				SpriteAtlas.draw_tile(self, "runeslinger", 0, 1, Rect2(ix - ps * 0.5, iy - ps * 0.5, ps, ps))
				var rc: Color = Color(100.0/255.0, 116.0/255.0, 139.0/255.0, 0.24) if bool(isl["cleared"]) else (el_d["ring_a"] as Color)
				draw_arc(Vector2(ix, iy), 86.0 if is_b else 74.0, 0.0, TAU, 36, rc, 2.2)

			for pr in isl["props"]:
				var sz := float(pr["size"])
				var t: Vector2i = pr["tile"]
				SpriteAtlas.draw_tile(self, "runeslinger", t.x, t.y, Rect2(float(pr["x"]) - sz * 0.5, float(pr["y"]) - sz * 0.65, sz, sz))

			for ob in isl["obelisks"]:
				var ox := float(ob["x"]); var oy := float(ob["y"]); var obr := float(ob["r"])
				SpriteRenderer.draw_drop_shadow(self, ox, oy + obr * 0.45, obr * 1.05, obr * 0.58)
				var osz := roundf(obr * 2.55)
				var ot: Vector2i = el_d["obelisk"]
				SpriteAtlas.draw_tile(self, "runeslinger", ot.x, ot.y, Rect2(ox - osz * 0.5, oy - osz * 0.64, osz, osz))

		# 3. Enemies
		for e in game._enemies:
			var ex := float(e["x"]); var ey := float(e["y"])
			if not bounds.has_point(Vector2(ex, ey)):
				continue
			var el_d: Dictionary = game.ELEMENTS[str(e["element"])]
			var ec: Color = el_d["color"]
			var eg: Color = el_d["glow"]
			if (str(e["type"]) == "WARDEN" or str(e["type"]) == "BOSS") and bool(e["windup_active"]):
				var prog := clampf(1.0 - float(e["attack_cd"]) / BOSS_WINDUP_SEC, 0.0, 1.0)
				draw_circle(Vector2(ex, ey), float(e["radius"]) * (1.25 + prog * 0.65), Color(ec.r, ec.g, ec.b, 0.16 + prog * 0.28))
				draw_arc(Vector2(ex, ey), float(e["radius"]) * (1.05 + (1.0 - prog) * 0.7), 0.0, TAU, 32, Color(eg.r, eg.g, eg.b, 0.35 + prog * 0.55), 2.0 + prog * 2.0)
			SpriteRenderer.draw_runeslinger_enemy(self, e, ec, now)
			if float(e["burn_timer"]) > 0.0:
				draw_arc(Vector2(ex, ey), float(e["radius"]) + 5.0, 0.0, TAU, 24, Color(251.0/255.0, 146.0/255.0, 60.0/255.0, 0.45 + sin(now * 14.0 + float(e["id"])) * 0.2), 2.0)
			if float(e["shield_broken"]) > 0.0:
				SpriteRenderer.draw_dashed_circle(self, Vector2(ex, ey), float(e["radius"]) + 9.0, Color(125.0/255.0, 211.0/255.0, 252.0/255.0, 0.72), 2.2, 12)

		# 4. Orbs, Ghosts, Player
		game._orbs.render(self, now, bounds)
		game._ghosts.render(self)
		var p: Dictionary = game._player
		var ppos := Vector2(lerpf(float(p["prev_x"]), float(p["x"]), alpha), lerpf(float(p["prev_y"]), float(p["y"]), alpha))
		var core_col: Color = game.ELEMENTS[str(game.CORES[int(game._equipped["core"])]["element"])]["color"]
		SpriteRenderer.draw_vaelen(self, ppos.x, ppos.y, float(p["aim_x"]), float(p["aim_y"]), core_col, now, {
			"invuln": float(p["invuln"]), "dashing": float(p["dash_time"]) > 0.0,
			"move_speed": Vector2(float(p["vx"]), float(p["vy"])).length(),
			"attacking": float(p["attack_anim"]) > 0.0, "hit_flash": float(p["hit_flash"]) > 0.0,
		})

		# 5. Projectiles with tapered comet tails
		for pr in game._projectiles:
			var prx := lerpf(float(pr["prev_x"]), float(pr["x"]), alpha)
			var pry := lerpf(float(pr["prev_y"]), float(pr["y"]), alpha)
			if not bounds.has_point(Vector2(prx, pry)):
				continue
			var r := float(pr["radius"])
			if bool(pr["from_player"]):
				var ed: Dictionary = game.ELEMENTS[str(pr["element"])]
				var ec: Color = ed["color"]; var eg: Color = ed["glow"]
				var dir := Vector2(float(pr["vx"]), float(pr["vy"])).normalized()
				var dist_s := Vector2(prx - float(pr["start_x"]), pry - float(pr["start_y"])).length()
				var tail_l := minf(dist_s, clampf(float(pr["speed"]) * 0.045, 22.0, 38.0))
				var perp := Vector2(-dir.y, dir.x)
				var hp := Vector2(prx, pry)
				draw_colored_polygon(PackedVector2Array([hp + perp * r * 0.85, hp - dir * tail_l, hp - perp * r * 0.85]), Color(ec.r, ec.g, ec.b, 0.36))
				draw_line(hp, hp - dir * tail_l * 0.68, Color(eg.r, eg.g, eg.b, 0.82), maxf(1.8, r * 0.48))
				draw_circle(hp, r * 1.9, Color(ec.r, ec.g, ec.b, 0.28))
				draw_circle(hp, r, eg)
			else:
				draw_circle(Vector2(prx, pry), r * 1.9, Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.28))
				draw_circle(Vector2(prx, pry), r, Color("#fb7185"))

		# 6. Overload Chain Lightning Arcs
		for arc in game._arcs:
			var t := clampf(float(arc["life"]) / float(arc["max_life"]), 0.0, 1.0)
			var a1 := Vector2(float(arc["x1"]), float(arc["y1"]))
			var a2 := Vector2(float(arc["x2"]), float(arc["y2"]))
			var perp := (a2 - a1).normalized().orthogonal()
			var pts := PackedVector2Array([a1])
			for s in range(1, 5):
				var frac := float(s) / 5.0
				var jit := sin(float(arc["seed"]) + float(s) * 4.7 + now * 55.0) * 14.0 * (1.0 - absf(frac - 0.5))
				pts.append(a1.lerp(a2, frac) + perp * jit)
			pts.append(a2)
			draw_polyline(pts, Color(217.0/255.0, 70.0/255.0, 239.0/255.0, t * 0.55), 6.0 * t + 1.0)
			draw_polyline(pts, Color(224.0/255.0, 242.0/255.0, 254.0/255.0, t * 0.95), 2.2 * t + 0.6)

		if game._portal_active:
			CombatJuice.draw_rift_portal(self, game._portal_pos, now, "✦ PORTAL: AETHER-CLOCK ✦", Color("#fbbf24"))
		game._events.render(self, now)
		game._relics.render(self, Vector2(lerpf(float(game._player["prev_x"]), float(game._player["x"]), alpha), lerpf(float(game._player["prev_y"]), float(game._player["y"]), alpha)), now)
		# 7. Pooled FX
		game._fx.render(self, bounds)

class _OverlayDraw extends Control:
	var game
	func _init(g) -> void:
		game = g
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		game._pulse.render(self, size)
		game._combo.render_hud(self, size, game._now_sec)
		# Off-screen Boss Waypoint
		if game._shrines_destroyed >= 3 and not game._over and not bool(game._islands[7]["cleared"]):
			var bpos := Vector2(float(game._islands[7]["x"]), float(game._islands[7]["y"]))
			var sp: Vector2 = game._cam.world_to_screen(bpos, size)
			if sp.x < 40 or sp.x > size.x - 40 or sp.y < 40 or sp.y > size.y - 40:
				var c := size * 0.5
				var dir := (sp - c).normalized()
				var wp := Vector2(clampf(c.x + dir.x * (size.x * 0.45), 64.0, size.x - 64.0), clampf(c.y + dir.y * (size.y * 0.42), 84.0, size.y - 64.0))
				var pscale := 1.0 + sin(game._now_sec * 7.5) * 0.14
				draw_set_transform(wp, dir.angle(), Vector2(pscale, pscale))
				draw_circle(Vector2.ZERO, 18.0, Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.28))
				var chev := PackedVector2Array([Vector2(14, 0), Vector2(-9, -9), Vector2(-4, 0), Vector2(-9, 9)])
				draw_colored_polygon(chev, Color("#fb7185"))
				var cl := chev.duplicate(); cl.append(chev[0])
				draw_polyline(cl, Color("#fef08a"), 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class _RadarDraw extends Control:
	var game
	func _init(g) -> void:
		game = g
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Vector2(46.0, 46.0)
		var rr := 42.0
		var sc := rr / 1650.0
		var px := float(game._player["x"]); var py := float(game._player["y"])
		for b in game._bridges:
			var p1 := c + Vector2(float(b["x1"]) - px, float(b["y1"]) - py) * sc
			var p2 := c + Vector2(float(b["x2"]) - px, float(b["y2"]) - py) * sc
			if bool(b["is_boss"]):
				if bool(b["active"]):
					draw_line(p1, p2, Color("#fb7185") if int(floorf(game._now_sec * 5.0)) % 2 == 0 else Color("#fde047"), 2.0)
				else:
					draw_line(p1, p2, Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.25), 1.0)
			else:
				draw_line(p1, p2, Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.24), 1.0)
		for isl in game._islands:
			var ip := c + Vector2(float(isl["x"]) - px, float(isl["y"]) - py) * sc
			if ip.distance_to(c) > rr - 4.0:
				continue
			var is_big := str(isl["role"]) == "SHRINE" or str(isl["role"]) == "BOSS"
			var col := Color("#475569")
			if str(isl["role"]) == "BOSS":
				col = Color("#fb7185") if game._shrines_destroyed >= 3 else Color("#9f1239")
			elif str(isl["role"]) == "SHRINE" and not bool(isl["cleared"]):
				col = game.ELEMENTS[str(isl["element"])]["color"]
			draw_circle(ip, 4.5 if is_big else 2.5, col)
		draw_circle(c, 3.0, Color("#38bdf8"))
