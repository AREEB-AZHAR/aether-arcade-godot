class_name AetherPhysics
extends RefCounted
## Exact 2D physics, slab-method ray-AABB LOS, circle resolution, and platformer solver
## matching src/engine/Physics.ts 1:1.

static func angle_diff(a: float, b: float) -> float:
	var d := a - b
	while d > PI:
		d -= TAU
	while d < -PI:
		d += TAU
	return absf(d)

static func rotate_towards(cur: float, target: float, max_step: float) -> float:
	var d := target - cur
	while d > PI:
		d -= TAU
	while d < -PI:
		d += TAU
	return cur + clampf(d, -max_step, max_step)

static func dist_to_segment(px: float, py: float, x1: float, y1: float, x2: float, y2: float) -> float:
	var vx := x2 - x1
	var vy := y2 - y1
	var wx := px - x1
	var wy := py - y1
	var len_sq := vx * vx + vy * vy
	var t := 0.0 if len_sq == 0.0 else clampf((wx * vx + wy * vy) / len_sq, 0.0, 1.0)
	return Vector2(px - (x1 + t * vx), py - (y1 + t * vy)).length()

static func segment_intersects_rect(x1: float, y1: float, x2: float, y2: float, rect: Rect2) -> bool:
	var dx := x2 - x1
	var dy := y2 - y1
	var t_min := 0.0
	var t_max := 1.0
	var rx := rect.position.x
	var ry := rect.position.y
	var rw := rect.size.x
	var rh := rect.size.y

	if absf(dx) < 1e-8:
		if x1 < rx or x1 > rx + rw:
			return false
	else:
		var inv_x := 1.0 / dx
		var t1 := (rx - x1) * inv_x
		var t2 := (rx + rw - x1) * inv_x
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		t_min = maxf(t_min, t1)
		t_max = minf(t_max, t2)
		if t_min > t_max:
			return false

	if absf(dy) < 1e-8:
		if y1 < ry or y1 > ry + rh:
			return false
	else:
		var inv_y := 1.0 / dy
		var t1y := (ry - y1) * inv_y
		var t2y := (ry + rh - y1) * inv_y
		if t1y > t2y:
			var tmpy := t1y
			t1y = t2y
			t2y = tmpy
		t_min = maxf(t_min, t1y)
		t_max = minf(t_max, t2y)
		if t_min > t_max:
			return false

	return t_max >= 0.0 and t_min <= 1.0

static func segment_rect_hit_t(x1: float, y1: float, x2: float, y2: float, rect: Rect2) -> float:
	var dx := x2 - x1
	var dy := y2 - y1
	var t_min := 0.0
	var t_max := 1.0
	var rx := rect.position.x
	var ry := rect.position.y
	var rw := rect.size.x
	var rh := rect.size.y

	if absf(dx) < 1e-8:
		if x1 < rx or x1 > rx + rw:
			return -1.0
	else:
		var inv_x := 1.0 / dx
		var t1 := (rx - x1) * inv_x
		var t2 := (rx + rw - x1) * inv_x
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		t_min = maxf(t_min, t1)
		t_max = minf(t_max, t2)
		if t_min > t_max:
			return -1.0

	if absf(dy) < 1e-8:
		if y1 < ry or y1 > ry + rh:
			return -1.0
	else:
		var inv_y := 1.0 / dy
		var t1y := (ry - y1) * inv_y
		var t2y := (ry + rh - y1) * inv_y
		if t1y > t2y:
			var tmpy := t1y
			t1y = t2y
			t2y = tmpy
		t_min = maxf(t_min, t1y)
		t_max = minf(t_max, t2y)
		if t_min > t_max:
			return -1.0

	if t_max >= 0.0 and t_min <= 1.0:
		return maxf(0.0, t_min)
	return -1.0

static func has_line_of_sight(x1: float, y1: float, x2: float, y2: float, solid_rects: Array[Rect2]) -> bool:
	for r in solid_rects:
		if segment_intersects_rect(x1, y1, x2, y2, r):
			return false
	return true

static func resolve_circle_rects(pos: Vector2, r: float, walls: Array[Rect2]) -> Vector2:
	var out := pos
	for w in walls:
		var cx := clampf(out.x, w.position.x, w.position.x + w.size.x)
		var cy := clampf(out.y, w.position.y, w.position.y + w.size.y)
		var dx := out.x - cx
		var dy := out.y - cy
		var d := Vector2(dx, dy).length()
		if d < r:
			if d > 0.0001:
				out.x += (dx / d) * (r - d)
				out.y += (dy / d) * (r - d)
			else:
				# Center penetrated inside wall rect — push out cleanly along nearest face
				var dl := absf(out.x - w.position.x)
				var dr := absf((w.position.x + w.size.x) - out.x)
				var dt := absf(out.y - w.position.y)
				var db := absf((w.position.y + w.size.y) - out.y)
				var mn := minf(minf(dl, dr), minf(dt, db))
				if mn == dl: out.x = w.position.x - r
				elif mn == dr: out.x = w.position.x + w.size.x + r
				elif mn == dt: out.y = w.position.y - r
				else: out.y = w.position.y + w.size.y + r
	return out

static func resolve_circle_obstacles(pos: Vector2, r: float, obstacles: Array[Dictionary]) -> Vector2:
	var out := pos
	for ob in obstacles:
		var ox := float(ob["x"])
		var oy := float(ob["y"])
		var obr := float(ob["r"])
		var dx := out.x - ox
		var dy := out.y - oy
		var d := Vector2(dx, dy).length()
		var min_d := r + obr
		if d < min_d and d > 0.0001:
			out.x = ox + (dx / d) * min_d
			out.y = oy + (dy / d) * min_d
	return out

static func move_platformer_body(body: Dictionary, platforms: Array[Dictionary], dt: float) -> Dictionary:
	var hw := float(body["w"]) * 0.5
	var hh := float(body["h"]) * 0.5
	var was_grounded := bool(body["on_ground"])
	var prev_bottom := float(body["y"]) + hh
	var hit_locked_phase_gate := false

	body["x"] = float(body["x"]) + float(body["vx"]) * dt
	body["on_wall"] = 0
	for pl in platforms:
		var ptype: String = str(pl["type"])
		if ptype == "oneway":
			continue
		if ptype == "phaseGate" and float(body["phase_timer"]) > 0.0:
			continue
		var px := float(pl["x"])
		var py := float(pl["y"])
		var pw := float(pl["w"])
		var ph := float(pl["h"])
		if float(body["x"]) + hw > px and float(body["x"]) - hw < px + pw and float(body["y"]) + hh > py + 3.0 and float(body["y"]) - hh < py + ph - 3.0:
			if float(body["vx"]) > 0.0:
				body["x"] = px - hw
				body["vx"] = 0.0
				body["on_wall"] = 1
			elif float(body["vx"]) < 0.0:
				body["x"] = px + pw + hw
				body["vx"] = 0.0
				body["on_wall"] = -1
			if ptype == "phaseGate":
				hit_locked_phase_gate = true

	body["y"] = float(body["y"]) + float(body["vy"]) * dt
	body["on_ground"] = false
	for pl in platforms:
		var ptype: String = str(pl["type"])
		if ptype == "phaseGate" and float(body["phase_timer"]) > 0.0:
			continue
		var px := float(pl["x"])
		var py := float(pl["y"])
		var pw := float(pl["w"])
		var ph := float(pl["h"])
		if ptype == "oneway":
			if float(body["vy"]) < 0.0 or float(body["drop_through_timer"]) > 0.0 or prev_bottom > py + 7.0:
				continue
		if float(body["x"]) + hw > px + 2.0 and float(body["x"]) - hw < px + pw - 2.0 and float(body["y"]) + hh > py and float(body["y"]) - hh < py + ph:
			if float(body["vy"]) > 0.0:
				body["y"] = py - hh
				body["vy"] = 0.0
				body["on_ground"] = true
				body["coyote_timer"] = 0.12
			elif float(body["vy"]) < 0.0 and ptype != "oneway":
				body["y"] = py + ph + hh
				body["vy"] = 0.0

	return {
		"landed": (not was_grounded) and bool(body["on_ground"]),
		"hit_locked_phase_gate": hit_locked_phase_gate,
	}
