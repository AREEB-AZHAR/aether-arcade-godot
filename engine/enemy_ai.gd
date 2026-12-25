class_name EnemyAI
extends RefCounted
## Shared lightweight AI steering, Combat Director attack slots, predictive lead-aim,
## cover pillar physics, and high-contrast telegraph rendering primitives.

static func compute_separation(e: Dictionary, neighbors: Array, min_dist: float, weight: float = 1.0, self_y_scale: float = 1.0) -> Vector2:
	var ex := float(e["x"])
	var ey := float(e["y"])
	var md2 := min_dist * min_dist
	var sx := 0.0
	var sy := 0.0
	var count := 0
	for other in neighbors:
		if other == e:
			continue
		var dx := ex - float(other["x"])
		var dy := (ey - float(other["y"])) * self_y_scale
		var d2 := dx * dx + dy * dy
		if d2 > 0.01 and d2 < md2:
			var d := sqrt(d2)
			var push := (1.0 - d / min_dist)
			sx += (dx / d) * push
			sy += (dy / d) * push
			count += 1
	if count == 0:
		return Vector2.ZERO
	return Vector2(sx / float(count), (sy / float(count)) / maxf(0.1, self_y_scale)) * weight

static func lead_aim_dir(origin: Vector2, target_pos: Vector2, target_vel: Vector2, proj_spd: float, lead_scale: float = 0.55) -> Vector2:
	var to_t := target_pos - origin
	var dist := to_t.length()
	if dist < 1.0:
		return Vector2.RIGHT
	var t_flight := clampf((dist / maxf(60.0, proj_spd)) * lead_scale, 0.0, 0.72)
	var predicted := target_pos + target_vel * t_flight
	var pv := predicted - origin
	if pv.length_squared() < 1.0:
		return to_t / dist
	return pv.normalized()

static func assign_attack_slots(enemies: Array, px: float, py: float, max_slots: int = 3) -> void:
	## Combat Director: limits simultaneous active melee/ranged attackers so crowds feel fair.
	var cands: Array[Dictionary] = []
	for e in enemies:
		if str(e.get("type", "")) in ["shogun", "boss", "frigate", "relay", "crucible"]:
			e["has_slot"] = true
			continue
		if str(e.get("state", "")) == "WINDUP":
			e["has_slot"] = true
			max_slots -= 1
			continue
		cands.append(e)
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := (float(a["x"]) - px) * (float(a["x"]) - px) + (float(a["y"]) - py) * (float(a["y"]) - py)
		var db := (float(b["x"]) - px) * (float(b["x"]) - px) + (float(b["y"]) - py) * (float(b["y"]) - py)
		return da < db
	)
	for i in range(cands.size()):
		cands[i]["has_slot"] = i < maxi(1, max_slots)

static func resolve_circle_pillar(x: float, y: float, r: float, px: float, py: float, pr: float) -> Vector2:
	var dx := x - px
	var dy := y - py
	var min_r := r + pr
	var d2 := dx * dx + dy * dy
	if d2 < min_r * min_r:
		if d2 < 0.001:
			return Vector2(px + min_r, py)
		var d := sqrt(d2)
		return Vector2(px + (dx / d) * min_r, py + (dy / d) * min_r)
	return Vector2(x, y)

static func point_hits_pillar(x: float, y: float, r: float, pillars: Array) -> bool:
	for pl in pillars:
		var dx := x - float(pl["x"])
		var dy := y - float(pl["y"])
		var rr := r + float(pl["r"])
		if dx * dx + dy * dy <= rr * rr:
			return true
	return false

static func draw_danger_line(ci: CanvasItem, p1: Vector2, p2: Vector2, prog: float, col: Color = Color("#ef4444"), width: float = 3.0) -> void:
	var p := clampf(prog, 0.0, 1.0)
	var a := 0.35 + p * 0.65
	var blink := 1.0 if (p < 0.65 or sin(p * 34.0) > -0.2) else 0.45
	ci.draw_line(p1, p2, Color(col.r, col.g, col.b, a * 0.28 * blink), width * 3.8)
	ci.draw_line(p1, p2, Color(col.r, col.g, col.b, a * blink), lerpf(1.2, width, p))
	if p > 0.72:
		ci.draw_line(p1, p2, Color(1.0, 1.0, 1.0, (p - 0.72) * 3.2 * blink), 1.4)

static func draw_impact_circle(ci: CanvasItem, center: Vector2, radius: float, prog: float, col: Color = Color("#ef4444")) -> void:
	var p := clampf(prog, 0.0, 1.0)
	var fill_a := 0.08 + p * 0.24
	ci.draw_circle(center, radius, Color(col.r, col.g, col.b, fill_a))
	ci.draw_arc(center, radius, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.85), 2.5)
	var inner_r := maxf(4.0, radius * p)
	ci.draw_arc(center, inner_r, 0.0, TAU, 28, Color(1.0, 0.92, 0.62, 0.75 * p), 2.0)

static func draw_dash_corridor(ci: CanvasItem, p1: Vector2, p2: Vector2, half_w: float, prog: float, col: Color = Color("#f97316")) -> void:
	var p := clampf(prog, 0.0, 1.0)
	var dir := (p2 - p1)
	if dir.length_squared() < 1.0:
		return
	var n := dir.normalized()
	var perp := Vector2(-n.y, n.x) * half_w
	var pts := PackedVector2Array([p1 + perp, p2 + perp, p2 - perp, p1 - perp])
	ci.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.10 + 0.18 * p))
	ci.draw_line(p1 + perp, p2 + perp, Color(col.r, col.g, col.b, 0.75), 2.0)
	ci.draw_line(p1 - perp, p2 - perp, Color(col.r, col.g, col.b, 0.75), 2.0)
	var chev := p1.lerp(p2, fposmod(p * 2.2, 1.0))
	ci.draw_line(chev + perp * 0.72 - n * 12.0, chev, Color(1.0, 0.95, 0.75, 0.85), 2.5)
	ci.draw_line(chev - perp * 0.72 - n * 12.0, chev, Color(1.0, 0.95, 0.75, 0.85), 2.5)

static func draw_cover_pillar(ci: CanvasItem, pos: Vector2, r: float, body_col: Color, rim_col: Color, glow_col: Color) -> void:
	ci.draw_circle(pos + Vector2(0.0, 8.0), r * 1.08, Color(0.01, 0.02, 0.05, 0.52))
	ci.draw_circle(pos, r + 4.0, glow_col)
	ci.draw_circle(pos, r, body_col)
	ci.draw_circle(pos + Vector2(0.0, -5.0), r * 0.78, body_col.lightened(0.18))
	ci.draw_arc(pos + Vector2(0.0, -5.0), r * 0.78, 0.0, TAU, 20, rim_col, 2.2)
	ci.draw_arc(pos, r, 0.0, TAU, 24, rim_col.darkened(0.35), 2.0)

static func roll_elite(e: Dictionary, chance: float) -> String:
	var eff_chance := clampf(chance + EndgameDirector.get_elite_bonus(), 0.0, 0.95)
	if randf() >= eff_chance:
		e["elite"] = ""
		return ""
	var kinds: Array[String] = ["volatile", "swift", "shielded"]
	var pick := kinds[randi() % kinds.size()]
	e["elite"] = pick
	match pick:
		"volatile":
			e["hp"] = roundf(float(e["hp"]) * 1.25)
			e["max_hp"] = e["hp"]
		"swift":
			e["spd"] = float(e.get("spd", 150.0)) * 1.32
			if e.has("xp"):
				e["xp"] = float(e["xp"]) * 2.5
		"shielded":
			e["shield_hits"] = 2
	return pick

static func absorb_elite_shield(e: Dictionary, heavy: bool = false) -> bool:
	var sh := int(e.get("shield_hits", 0))
	if sh <= 0:
		return false
	e["shield_hits"] = 0 if heavy else (sh - 1)
	return not heavy

static func draw_elite_aura(ci: CanvasItem, pos: Vector2, r: float, e: Dictionary, now: float) -> void:
	var aff := str(e.get("elite", ""))
	if aff.is_empty():
		return
	match aff:
		"volatile":
			var p := 0.78 + sin(now * 9.0) * 0.22
			ci.draw_arc(pos, r + 9.0, 0.0, TAU, 20, Color(0.98, 0.28, 0.12, 0.60 * p), 2.2)
		"swift":
			ci.draw_arc(pos, r + 7.0, now * 6.0, now * 6.0 + PI * 1.2, 16, Color(0.99, 0.86, 0.22, 0.72), 2.0)
		"shielded":
			var sh := int(e.get("shield_hits", 0))
			if sh > 0:
				ci.draw_circle(pos, r + 10.0, Color(0.22, 0.74, 0.97, 0.11))
				ci.draw_arc(pos, r + 10.0, 0.0, TAU, 24, Color(0.49, 0.89, 0.99, 0.80), 2.4 if sh >= 2 else 1.4)
