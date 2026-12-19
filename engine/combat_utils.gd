class_name CombatUtils
extends RefCounted
## Shared visibility-gated combat rules, aim-assist, 8-way dash snapping, and target reticle
## matching src/engine/CombatUtils.ts 1:1.

const DIAG: float = 0.7071067811865476
const CARDINAL_HALF_RAD: float = deg_to_rad(25.0)
const DIAG_END_RAD: float = deg_to_rad(65.0)
const LEFT_START_RAD: float = deg_to_rad(155.0)
const DOWN_END_RAD: float = deg_to_rad(115.0)

static func is_enemy_engageable(px: float, py: float, ex: float, ey: float, detect_range: float, alerted: bool, bounds: Rect2, range_mult: float = 1.2) -> bool:
	if ex < bounds.position.x or ex > bounds.position.x + bounds.size.x or ey < bounds.position.y or ey > bounds.position.y + bounds.size.y:
		return false
	if alerted:
		return true
	var max_dist := maxf(detect_range * range_mult, 340.0)
	var dx := ex - px
	var dy := ey - py
	return dx * dx + dy * dy <= max_dist * max_dist

static func find_nearest_target(px: float, py: float, candidates: Array[Dictionary], max_range: float = INF) -> Dictionary:
	var best: Dictionary = {}
	var best_dist_sq := max_range * max_range if is_finite(max_range) else INF
	var best_dx := 0.0
	var best_dy := 0.0
	for c in candidates:
		var dx := float(c["x"]) - px
		var dy := float(c["y"]) - py
		var d_sq := dx * dx + dy * dy
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = c
			best_dx = dx
			best_dy = dy
	if best.is_empty():
		return {}
	var dist := sqrt(best_dist_sq)
	if dist < 0.001:
		return {"aim": Vector2(1.0, 0.0), "target": best}
	return {"aim": Vector2(best_dx / dist, best_dy / dist), "target": best}

static func resolve_aim_assist(px: float, py: float, current_aim: Vector2, manual_active: bool, stick: Vector2, candidates: Array[Dictionary], assist_enabled: bool, max_cone_rad: float = 0.4) -> Dictionary:
	var cur := current_aim.normalized() if current_aim.length() > 0.0001 else Vector2(1.0, 0.0)
	var has_stick := manual_active and stick.length() > 0.0001
	var s := stick.normalized() if has_stick else cur
	if not assist_enabled:
		return {"aim": s if has_stick else cur, "target": {}}

	if has_stick:
		var best: Dictionary = {}
		var best_score := INF
		var best_t := s
		var best_angle := max_cone_rad
		var safe_cone := maxf(0.05, max_cone_rad)
		for c in candidates:
			var dx := float(c["x"]) - px
			var dy := float(c["y"]) - py
			var dist := Vector2(dx, dy).length()
			if dist < 0.001:
				continue
			var t := Vector2(dx / dist, dy / dist)
			var dot := clampf(s.dot(t), -1.0, 1.0)
			var angle := acos(dot)
			if angle > max_cone_rad:
				continue
			var prio := maxf(0.1, float(c.get("priority", 1.0)))
			var score := ((angle / safe_cone) * 0.65 + minf(1.5, dist / 420.0) * 0.35) / prio
			if score < best_score:
				best_score = score
				best = c
				best_t = t
				best_angle = angle
		if best.is_empty():
			return {"aim": s, "target": {}}
		var edge_t := best_angle / safe_cone
		var magnet := 0.92 if edge_t <= 0.6 else (0.92 - ((edge_t - 0.6) / 0.4) * 0.47)
		var blended := s * (1.0 - magnet) + best_t * magnet
		return {"aim": blended.normalized() if blended.length() > 0.0001 else s, "target": best}

	var best_idle: Dictionary = {}
	var best_idle_score := INF
	var best_vec := cur
	for c in candidates:
		var dx := float(c["x"]) - px
		var dy := float(c["y"]) - py
		var dist := Vector2(dx, dy).length()
		var prio := maxf(0.1, float(c.get("priority", 1.0)))
		var score := dist / prio
		if score < best_idle_score:
			best_idle_score = score
			best_idle = c
			if dist > 0.001:
				best_vec = Vector2(dx / dist, dy / dist)
	return {"aim": best_vec, "target": best_idle}

static func snap_8_dir(dx: float, dy: float) -> Vector2:
	if Vector2(dx, dy).length() < 0.0001:
		return Vector2.ZERO
	var angle := atan2(dy, dx)
	var abs_a := absf(angle)
	if abs_a <= CARDINAL_HALF_RAD:
		return Vector2(1.0, 0.0)
	if abs_a >= LEFT_START_RAD:
		return Vector2(-1.0, 0.0)
	if abs_a >= DIAG_END_RAD and abs_a <= DOWN_END_RAD:
		return Vector2(0.0, 1.0 if angle > 0.0 else -1.0)
	if abs_a < DIAG_END_RAD:
		return Vector2(DIAG, DIAG if angle > 0.0 else -DIAG)
	return Vector2(-DIAG, DIAG if angle > 0.0 else -DIAG)

static func draw_target_lock_reticle(ci: CanvasItem, pos: Vector2, radius: float, color: Color, now_sec: float) -> void:
	var pulse := 1.0 + sin(now_sec * 6.5) * 0.08
	var r := maxf(14.0, radius + 8.0) * pulse
	var arm := clampf(r * 0.36, 6.0, 12.0)

	ci.draw_arc(pos, r * 0.88, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.28), 1.2)
	var bg := Color(6.0/255.0, 10.0/255.0, 20.0/255.0, 0.82)
	var fg := Color(color.r, color.g, color.b, 0.96)
	var corners := [
		[pos + Vector2(-r, -r + arm), pos + Vector2(-r, -r), pos + Vector2(-r + arm, -r)],
		[pos + Vector2(r - arm, -r), pos + Vector2(r, -r), pos + Vector2(r, -r + arm)],
		[pos + Vector2(r, r - arm), pos + Vector2(r, r), pos + Vector2(r - arm, r)],
		[pos + Vector2(-r + arm, r), pos + Vector2(-r, r), pos + Vector2(-r, r - arm)],
	]
	for c in corners:
		var pts := PackedVector2Array([c[0], c[1], c[2]])
		ci.draw_polyline(pts, bg, 4.0)
	for c in corners:
		var pts := PackedVector2Array([c[0], c[1], c[2]])
		ci.draw_polyline(pts, fg, 2.0)

	ci.draw_set_transform(pos, now_sec * 1.8, Vector2.ONE)
	ci.draw_rect(Rect2(-3.5, -3.5, 7.0, 7.0), Color("#060a14"))
	ci.draw_rect(Rect2(-2.2, -2.2, 4.4, 4.4), color)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
