class_name RelicEngine
extends RefCounted
## Cross-Realm Signature Relic Engine — "Beat One Realm, Break Another!"
## Manages all 8 permanent Cross-Realm Relics (equip any 2 across all 8 realms),
## real-time combat effects (Solar Orbit, Ronin Afterimage, Arcane Conduit, Chrono Rewind,
## Tether Snare, Graze Capacitor, Sonar Pulse, Slag Detonator), and clean VFX rendering.

const RELICS: Array[Dictionary] = [
	{
		"id": "arcane_conduit", "realm": "runeslinger", "realm_name": "Runeslinger",
		"name": "Arcane Conduit", "icon": "⚡", "col": "#38bdf8", "cost": 160,
		"unlock_note": "Clear Runeslinger",
		"desc": "Crits arc chain lightning to 2 nearby foes (45% DMG).",
	},
	{
		"id": "chrono_rewind", "realm": "aether-clock", "realm_name": "Aether-Clock",
		"name": "Chrono Rewind", "icon": "⏳", "col": "#fbbf24", "cost": 180,
		"unlock_note": "Clear Aether-Clock",
		"desc": "Once per run, a lethal hit rewinds you 2s with 45% HP + invuln.",
	},
	{
		"id": "tether_snare", "realm": "chrono-siege", "realm_name": "Chrono-Siege",
		"name": "Tether Snare", "icon": "🪝", "col": "#34d399", "cost": 160,
		"unlock_note": "Clear Chrono-Siege",
		"desc": "Abilities & finishers yank nearby enemies together before impact.",
	},
	{
		"id": "graze_capacitor", "realm": "sky-forge", "realm_name": "Sky-Forge",
		"name": "Graze Capacitor", "icon": "🛡", "col": "#f43f5e", "cost": 170,
		"unlock_note": "Clear Sky-Forge",
		"desc": "Abilities recharge +45% faster & grazes spark back at attackers.",
	},
	{
		"id": "sonar_pulse", "realm": "abyssal-vault", "realm_name": "Abyssal Vault",
		"name": "Sonar Pulse", "icon": "📡", "col": "#14b8a6", "cost": 170,
		"unlock_note": "Clear Abyssal Vault",
		"desc": "Every 5th hit emits a stun ring (+40% DMG vs stunned foes).",
	},
	{
		"id": "slag_detonator", "realm": "cinder-rail", "realm_name": "Cinder-Rail",
		"name": "Slag Detonator", "icon": "🔥", "col": "#f97316", "cost": 180,
		"unlock_note": "Clear Cinder-Rail",
		"desc": "Kills at 4x+ combo explode in chain-detonating molten shrapnel.",
	},
	{
		"id": "ronin_afterimage", "realm": "rift-blade", "realm_name": "Rift-Blade",
		"name": "Ronin Afterimage", "icon": "⚔", "col": "#ec4899", "cost": 180,
		"unlock_note": "Reach Wave 4 in Rift-Blade",
		"desc": "Every dash slices foes along your path with a neon katana arc.",
	},
	{
		"id": "solar_orbit", "realm": "astral-survivor", "realm_name": "Astral Survivor",
		"name": "Solar Orbit", "icon": "☀", "col": "#eab308", "cost": 200,
		"unlock_note": "Reach Wave 4 in Astral Survivor",
		"desc": "2 permanent spinning solar blades orbit your hero.",
	},
]

var rewind_used: bool = false
var hit_counter: int = 0
var orbit_angle: float = 0.0
var _pos_hist: Array[Vector2] = []
var _hist_accum: float = 0.0
var _blade_cds: Dictionary = {} # enemy instance/id hash -> cd
var _arcs: Array[Dictionary] = []
var _slashes: Array[Dictionary] = []
var _tethers: Array[Dictionary] = []
var _blast_depth: int = 0
var _blade_pts := PackedVector2Array([Vector2(11.0, 0.0), Vector2(-6.0, -5.0), Vector2(-3.5, 0.0), Vector2(-6.0, 5.0)])

static func find_relic(rid: String) -> Dictionary:
	for r in RELICS:
		if str(r["id"]) == rid:
			return r
	return {}

static func relic_for_realm(game_id: String) -> Dictionary:
	for r in RELICS:
		if str(r["realm"]) == game_id:
			return r
	return {}

static func unlock_for_realm(game_id: String) -> Dictionary:
	var r := relic_for_realm(game_id)
	if r.is_empty():
		return {}
	if SaveStore.unlock_relic(str(r["id"])):
		return r
	return {}

static func get_next_unlock_hint() -> String:
	var best_r: Dictionary = {}
	var best_need: int = 999999
	for r in RELICS:
		var rid := str(r["id"])
		if SaveStore.is_relic_unlocked(rid):
			continue
		var cost := int(r["cost"])
		var need := maxi(0, cost - SaveStore.sparks)
		if need < best_need:
			best_need = need
			best_r = r
	if best_r.is_empty():
		return ""
	if best_need == 0:
		return "Enough Sparks to unlock %s %s in ⚡ Relics!" % [str(best_r["icon"]), str(best_r["name"])]
	return "%d Sparks away from unlocking %s %s!" % [best_need, str(best_r["icon"]), str(best_r["name"])]

func reset() -> void:
	rewind_used = false
	hit_counter = 0
	orbit_angle = 0.0
	_pos_hist.clear()
	_hist_accum = 0.0
	_blade_cds.clear()
	_arcs.clear()
	_slashes.clear()
	_tethers.clear()
	_blast_depth = 0

func has(rid: String) -> bool:
	return SaveStore.has_equipped_relic(rid)

func get_cd_rate_mult() -> float:
	return 1.45 if has("graze_capacitor") else 1.0

func get_stun_bonus_mult(e: Dictionary) -> float:
	if not has("sonar_pulse"):
		return 1.0
	var stunned := float(e.get("stun", 0.0)) > 0.0 or float(e.get("stun_timer", 0.0)) > 0.0 or float(e.get("relic_stun", 0.0)) > 0.0
	return 1.40 if stunned else 1.0

func update(dt: float, ppos: Vector2, enemies: Array, fx: ParticleSystem, hit_cb: Callable, y_off: float = 0.0) -> void:
	# 1. Record 2-second position trail for Chrono Rewind
	if has("chrono_rewind") and not rewind_used:
		_hist_accum += dt
		if _hist_accum >= 0.20:
			_hist_accum = 0.0
			_pos_hist.append(ppos)
			if _pos_hist.size() > 11:
				_pos_hist.pop_front()
	# 2. Permanent Solar Orbit blades (2 blades orbiting player)
	if has("solar_orbit"):
		orbit_angle += dt * 3.4
		for k in _blade_cds.keys():
			var nv := float(_blade_cds[k]) - dt
			if nv <= 0.0:
				_blade_cds.erase(k)
			else:
				_blade_cds[k] = nv
		var center := ppos + Vector2(0.0, y_off)
		for bi in range(2):
			var a := orbit_angle + float(bi) * PI
			var bp := center + Vector2(cos(a) * 68.0, sin(a) * 68.0)
			for e in enemies.duplicate():
				if not enemies.has(e) or float(e.get("hp", 0.0)) <= 0.0:
					continue
				var eid: int = hash(e)
				if _blade_cds.has(eid):
					continue
				var ep := Vector2(float(e["x"]), float(e["y"]) + y_off)
				var hr := float(e.get("r", 22.0)) + 16.0
				if bp.distance_squared_to(ep) <= hr * hr:
					_blade_cds[eid] = 0.42
					fx.spawn_burst(ep.x, ep.y, Color("#eab308"), 5, 130.0)
					hit_cb.call(e, 24.0)
	# 3. Decay relic visual arcs, slashes & tethers + tick relic_stun
	for e in enemies:
		if float(e.get("relic_stun", 0.0)) > 0.0:
			e["relic_stun"] = maxf(0.0, float(e["relic_stun"]) - dt)
	_decay_list(_arcs, dt)
	_decay_list(_slashes, dt)
	_decay_list(_tethers, dt)

func _decay_list(arr: Array[Dictionary], dt: float) -> void:
	var i := arr.size() - 1
	while i >= 0:
		arr[i]["life"] = float(arr[i]["life"]) - dt
		if float(arr[i]["life"]) <= 0.0:
			arr.remove_at(i)
		i -= 1

func try_chrono_rewind(player: Dictionary, fx: ParticleSystem, pulse: CombatJuice.ScreenPulse, cam: AetherCamera) -> bool:
	if not has("chrono_rewind") or rewind_used:
		return false
	rewind_used = true
	var dest := _pos_hist[0] if not _pos_hist.is_empty() else Vector2(float(player["x"]), float(player["y"]))
	var old_p := Vector2(float(player["x"]), float(player["y"]))
	_tethers.append({"x1": old_p.x, "y1": old_p.y, "x2": dest.x, "y2": dest.y, "col": Color("#fbbf24"), "life": 0.45, "max": 0.45})
	player["x"] = dest.x
	player["y"] = dest.y
	if player.has("prev_x"):
		player["prev_x"] = dest.x
		player["prev_y"] = dest.y
	var max_hp := float(player.get("max_hp", 100.0))
	player["hp"] = maxf(25.0, roundf(max_hp * 0.45))
	if player.has("invuln"):
		player["invuln"] = maxf(float(player["invuln"]), 1.45)
	elif player.has("invuln_timer"):
		player["invuln_timer"] = maxf(float(player["invuln_timer"]), 1.45)
	AudioFX.play("level_up", 1.25, 1.0)
	CombatJuice.trigger_haptic("overdrive", true)
	if cam != null:
		cam.add_shake(12.0)
	if pulse != null:
		pulse.trigger(Color("#fbbf24"), 0.42, 0.34)
	fx.spawn_ring(dest.x, dest.y, 150.0, Color("#fbbf24"), 0.42, 4.5)
	fx.spawn_burst(dest.x, dest.y, Color("#fde047"), 20, 230.0)
	fx.spawn_text(dest.x, dest.y - 46.0, "⏳ CHRONO REWIND!", Color("#fde047"), 1.38)
	return true

func on_hit(origin: Vector2, target: Dictionary, dmg: float, is_crit: bool, enemies: Array, fx: ParticleSystem, hit_cb: Callable) -> void:
	# Arcane Conduit: crits arc chain lightning to 2 nearby foes
	if is_crit and has("arcane_conduit"):
		var cur := origin
		var visited := [target]
		for _j in range(2):
			var best: Dictionary = {}
			var best_d2 := 250.0 * 250.0
			for e in enemies:
				if visited.has(e) or float(e.get("hp", 0.0)) <= 0.0:
					continue
				var d2 := cur.distance_squared_to(Vector2(float(e["x"]), float(e["y"])))
				if d2 < best_d2:
					best_d2 = d2; best = e
			if best.is_empty():
				break
			visited.append(best)
			var bp := Vector2(float(best["x"]), float(best["y"]))
			_arcs.append({"x1": cur.x, "y1": cur.y, "x2": bp.x, "y2": bp.y, "col": Color("#38bdf8"), "life": 0.18, "max": 0.18})
			fx.spawn_burst(bp.x, bp.y, Color("#38bdf8"), 5, 140.0)
			hit_cb.call(best, roundf(maxf(12.0, dmg * 0.45)))
			cur = bp
	# Sonar Pulse: every 5th hit emits a 150px stun ring
	if has("sonar_pulse"):
		hit_counter += 1
		if hit_counter % 5 == 0:
			fx.spawn_ring(origin.x, origin.y, 150.0, Color("#14b8a6"), 0.30, 3.6)
			AudioFX.play("graze_spark", 0.90, -4.0, 90)
			var r2 := 150.0 * 150.0
			for e in enemies:
				if float(e.get("hp", 0.0)) <= 0.0:
					continue
				if origin.distance_squared_to(Vector2(float(e["x"]), float(e["y"]))) <= r2:
					var st_dur := 0.45 if str(e.get("type", "")) in ["boss", "shogun", "golem"] else 0.95
					e["relic_stun"] = maxf(float(e.get("relic_stun", 0.0)), st_dur)
					if e.has("stun"):
						e["stun"] = maxf(float(e["stun"]), st_dur)

func on_kill(pos: Vector2, killed_max_hp: float, combo_count: int, enemies: Array, fx: ParticleSystem, hit_cb: Callable) -> void:
	if not has("slag_detonator") or combo_count < 4 or _blast_depth >= 2:
		return
	_blast_depth += 1
	var rad := 138.0
	var deal := roundf(maxf(34.0, killed_max_hp * 0.55))
	fx.spawn_ring(pos.x, pos.y, rad, Color("#f97316"), 0.32, 4.2)
	fx.spawn_burst(pos.x, pos.y, Color("#fb923c"), 12, 220.0)
	AudioFX.play("barrel_boom", 1.42, -3.5, 95)
	var r2 := rad * rad
	for e in enemies.duplicate():
		if not enemies.has(e) or float(e.get("hp", 0.0)) <= 0.0:
			continue
		if pos.distance_squared_to(Vector2(float(e["x"]), float(e["y"]))) <= r2:
			hit_cb.call(e, deal)
	_blast_depth -= 1

func on_dash(p1: Vector2, p2: Vector2, enemies: Array, fx: ParticleSystem, hit_cb: Callable) -> void:
	if not has("ronin_afterimage"):
		return
	var seg_end := p2
	if p1.distance_squared_to(p2) < 900.0:
		seg_end = p1 + (p2 - p1).normalized() * 140.0 if p1.distance_squared_to(p2) > 4.0 else p1 + Vector2(140.0, 0.0)
	_slashes.append({"x1": p1.x, "y1": p1.y, "x2": seg_end.x, "y2": seg_end.y, "life": 0.24, "max": 0.24})
	AudioFX.play("slash_swing", 1.35, -3.5, 80)
	for e in enemies.duplicate():
		if not enemies.has(e) or float(e.get("hp", 0.0)) <= 0.0:
			continue
		var d := AetherPhysics.dist_to_segment(float(e["x"]), float(e["y"]), p1.x, p1.y, seg_end.x, seg_end.y)
		if d <= float(e.get("r", 22.0)) + 44.0:
			fx.spawn_burst(float(e["x"]), float(e["y"]), Color("#ec4899"), 8, 175.0)
			hit_cb.call(e, 52.0)

func on_ability(center: Vector2, enemies: Array, fx: ParticleSystem) -> void:
	if not has("tether_snare"):
		return
	fx.spawn_ring(center.x, center.y, 195.0, Color("#34d399"), 0.28, 3.0)
	var pulled := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		if str(e.get("type", "")) in ["boss", "shogun", "golem", "relay", "crucible", "frigate"]:
			continue
		var ep := Vector2(float(e["x"]), float(e["y"]))
		var dv := center - ep
		var dist := dv.length()
		if dist > 48.0 and dist <= 210.0:
			var np := ep + dv.normalized() * minf(92.0, dist - 40.0)
			_tethers.append({"x1": ep.x, "y1": ep.y, "x2": np.x, "y2": np.y, "col": Color("#34d399"), "life": 0.28, "max": 0.28})
			e["x"] = np.x
			e["y"] = np.y
			pulled += 1
	if pulled > 0:
		fx.spawn_text(center.x, center.y - 42.0, "🪝 SNARED x%d" % pulled, Color("#6ee7b7"), 0.95)

func on_graze_spark(ppos: Vector2, enemies: Array, fx: ParticleSystem, hit_cb: Callable) -> void:
	if not has("graze_capacitor"):
		return
	var best: Dictionary = {}
	var best_d2 := 380.0 * 380.0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var d2 := ppos.distance_squared_to(Vector2(float(e["x"]), float(e["y"])))
		if d2 < best_d2:
			best_d2 = d2; best = e
	if not best.is_empty():
		var bp := Vector2(float(best["x"]), float(best["y"]))
		_arcs.append({"x1": ppos.x, "y1": ppos.y, "x2": bp.x, "y2": bp.y, "col": Color("#f43f5e"), "life": 0.20, "max": 0.20})
		fx.spawn_burst(bp.x, bp.y, Color("#fb7185"), 6, 150.0)
		hit_cb.call(best, 32.0)

func render(ci: CanvasItem, ppos: Vector2, _now: float, y_off: float = 0.0) -> void:
	if has("solar_orbit"):
		var center := ppos + Vector2(0.0, y_off)
		ci.draw_arc(center, 68.0, 0.0, TAU, 28, Color(0.92, 0.70, 0.03, 0.16), 1.3)
		for bi in range(2):
			var a := orbit_angle + float(bi) * PI
			var bp := center + Vector2(cos(a) * 68.0, sin(a) * 68.0)
			ci.draw_circle(bp, 11.5, Color(0.98, 0.75, 0.14, 0.28))
			ci.draw_set_transform(bp, a + PI * 0.5, Vector2.ONE)
			ci.draw_colored_polygon(_blade_pts, Color("#fde047"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for sl in _slashes:
		var a := clampf(float(sl["life"]) / float(sl["max"]), 0.0, 1.0)
		var p1 := Vector2(float(sl["x1"]), float(sl["y1"]) + y_off)
		var p2 := Vector2(float(sl["x2"]), float(sl["y2"]) + y_off)
		ci.draw_line(p1, p2, Color(0.93, 0.28, 0.60, 0.55 * a), 16.0 * a)
		ci.draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.92 * a), 3.0 * a)
	for tt in _tethers:
		var a := clampf(float(tt["life"]) / float(tt["max"]), 0.0, 1.0)
		var col: Color = tt["col"]
		ci.draw_line(Vector2(float(tt["x1"]), float(tt["y1"]) + y_off), Vector2(float(tt["x2"]), float(tt["y2"]) + y_off), Color(col.r, col.g, col.b, 0.85 * a), 3.0 * a)
	for ar in _arcs:
		var a := clampf(float(ar["life"]) / float(ar["max"]), 0.0, 1.0)
		var col: Color = ar["col"]
		var p1 := Vector2(float(ar["x1"]), float(ar["y1"]) + y_off)
		var p2 := Vector2(float(ar["x2"]), float(ar["y2"]) + y_off)
		var mid := p1.lerp(p2, 0.5) + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		ci.draw_line(p1, mid, Color(col.r, col.g, col.b, 0.90 * a), 3.4 * a)
		ci.draw_line(mid, p2, Color(col.r, col.g, col.b, 0.90 * a), 3.4 * a)
		ci.draw_line(p1, mid, Color(1, 1, 1, 0.95 * a), 1.3 * a)
		ci.draw_line(mid, p2, Color(1, 1, 1, 0.95 * a), 1.3 * a)

func append_to_build_summary(items: Array) -> Array:
	var out: Array = items.duplicate()
	for rid in SaveStore.equipped_relics:
		var r := find_relic(rid)
		if not r.is_empty():
			out.append({"label": "%s %s" % [str(r["icon"]), str(r["name"])], "col": str(r["col"]), "evo": false})
	return out
