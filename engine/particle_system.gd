class_name ParticleSystem
extends RefCounted
## Zero-GC-style pooled FX system (square pixel bursts, directional sparks, cubic shockwaves,
## and rising floating text callouts) matching src/engine/ParticleSystem.ts 1:1.

var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var texts: Array[Dictionary] = []

func clear() -> void:
	particles.clear()
	rings.clear()
	texts.clear()

func spawn_burst(x: float, y: float, color: Color, count: int, max_speed: float, gravity: float = 0.0) -> void:
	if count <= 0:
		return
	var scaled := maxi(1, int(roundf(float(count) * SettingsStore.get_particle_scale())))
	var cap := SettingsStore.get_max_particles()
	for _i in range(scaled):
		var a := randf() * TAU
		var spd := (0.25 + randf() * 0.75) * max_speed
		var life := 0.22 + randf() * 0.28
		var pt := {
			"x": x, "y": y,
			"vx": cos(a) * spd, "vy": sin(a) * spd,
			"life": life, "max_life": life,
			"color": color, "size": 2.2 + randf() * 3.4,
			"gravity": gravity,
		}
		if particles.size() < cap:
			particles.append(pt)
		else:
			particles[randi() % cap] = pt

func spawn_directional_sparks(x: float, y: float, dir_angle: float, spread: float, color: Color, count: int, speed: float) -> void:
	if count <= 0:
		return
	var scaled := maxi(1, int(roundf(float(count) * SettingsStore.get_particle_scale())))
	var cap := SettingsStore.get_max_particles()
	for _i in range(scaled):
		var a := dir_angle + (randf() - 0.5) * spread
		var spd := (0.45 + randf() * 0.55) * speed
		var life := 0.18 + randf() * 0.22
		var pt := {
			"x": x, "y": y,
			"vx": cos(a) * spd, "vy": sin(a) * spd,
			"life": life, "max_life": life,
			"color": color, "size": 2.0 + randf() * 2.8,
			"gravity": 160.0,
		}
		if particles.size() < cap:
			particles.append(pt)
		else:
			particles[randi() % cap] = pt

func spawn_ring(x: float, y: float, max_radius: float, color: Color, duration: float = 0.35, line_width: float = 4.0) -> void:
	var r := {
		"x": x, "y": y, "radius": 8.0, "max_radius": max_radius,
		"life": duration, "max_life": duration, "color": color, "line_width": line_width,
	}
	if rings.size() < 48:
		rings.append(r)
	else:
		rings[0] = r

func spawn_text(x: float, y: float, text: String, color: Color, scale: float = 1.0) -> void:
	var ft := {
		"x": x, "y": y, "text": text, "color": color,
		"life": 0.85, "max_life": 0.85, "scale": scale,
	}
	if texts.size() < 40:
		texts.append(ft)
	else:
		texts[0] = ft

func update(dt: float) -> void:
	var i := particles.size() - 1
	while i >= 0:
		var pt := particles[i]
		pt["life"] = float(pt["life"]) - dt
		if float(pt["life"]) <= 0.0:
			particles.remove_at(i)
		else:
			pt["vy"] = float(pt["vy"]) + float(pt["gravity"]) * dt
			pt["x"] = float(pt["x"]) + float(pt["vx"]) * dt
			pt["y"] = float(pt["y"]) + float(pt["vy"]) * dt
			pt["vx"] = float(pt["vx"]) * 0.96
			pt["vy"] = float(pt["vy"]) * 0.96
		i -= 1

	i = rings.size() - 1
	while i >= 0:
		var r := rings[i]
		r["life"] = float(r["life"]) - dt
		if float(r["life"]) <= 0.0:
			rings.remove_at(i)
		else:
			var p := 1.0 - float(r["life"]) / float(r["max_life"])
			var inv := 1.0 - p
			r["radius"] = 8.0 + (float(r["max_radius"]) - 8.0) * (1.0 - inv * inv * inv)
		i -= 1

	i = texts.size() - 1
	while i >= 0:
		var ft := texts[i]
		ft["life"] = float(ft["life"]) - dt
		if float(ft["life"]) <= 0.0:
			texts.remove_at(i)
		else:
			ft["y"] = float(ft["y"]) - 36.0 * dt
		i -= 1

func render(ci: CanvasItem, bounds: Rect2 = Rect2()) -> void:
	var cull := bounds.size.x > 0.0
	for r in rings:
		var rx := float(r["x"])
		var ry := float(r["y"])
		var rad := float(r["radius"])
		if cull and (rx + rad < bounds.position.x or rx - rad > bounds.position.x + bounds.size.x or ry + rad < bounds.position.y or ry - rad > bounds.position.y + bounds.size.y):
			continue
		var a := maxf(0.0, float(r["life"]) / float(r["max_life"]))
		var col: Color = r["color"]
		var lw := maxf(1.0, float(r["line_width"]) * a)
		ci.draw_arc(Vector2(roundf(rx), roundf(ry)), rad, 0.0, TAU, 36, Color(col.r, col.g, col.b, a * 0.88), lw)
		if float(r["max_radius"]) >= 100.0 and a > 0.35:
			ci.draw_arc(Vector2(roundf(rx), roundf(ry)), rad * 0.94, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, (a - 0.35) * 0.85), maxf(1.0, lw * 0.42))

	for pt in particles:
		var px := float(pt["x"])
		var py := float(pt["y"])
		if cull and not bounds.has_point(Vector2(px, py)):
			continue
		var a := maxf(0.0, float(pt["life"]) / float(pt["max_life"]))
		var col: Color = pt["color"]
		var sz := maxf(2.0, roundf(float(pt["size"]) * (0.45 + 0.55 * a) * 1.75))
		var half := floorf(sz * 0.5)
		ci.draw_rect(Rect2(roundf(px) - half, roundf(py) - half, sz, sz), Color(col.r, col.g, col.b, a))

	for ft in texts:
		var fx := float(ft["x"])
		var fy := float(ft["y"])
		if cull and not bounds.has_point(Vector2(fx, fy)):
			continue
		var life_v := float(ft["life"])
		var max_l := float(ft["max_life"])
		var elapsed := max_l - life_v
		var base_s := float(ft["scale"])
		var pop := 1.0
		if base_s >= 1.10 and elapsed < 0.14:
			var t_pop := clampf(elapsed / 0.14, 0.0, 1.0)
			pop = 1.0 + sin(t_pop * PI) * 0.36
		var a := minf(1.0, (life_v / max_l) * 1.65)
		var fsz := int(roundf(13.0 * base_s * pop))
		var t: String = str(ft["text"])
		var col: Color = ft["color"]
		var font := SpriteAtlas.font_inter_black
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var tx := roundf(fx - tw * 0.5)
		var ty := roundf(fy)
		var sh_col := Color(4.0/255.0, 7.0/255.0, 15.0/255.0, 0.90 * a)
		ci.draw_string(font, Vector2(tx + 1.5, ty + 1.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, sh_col)
		if base_s >= 1.15:
			ci.draw_string(font, Vector2(tx - 1.0, ty - 1.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(4.0/255.0, 7.0/255.0, 15.0/255.0, 0.55 * a))
		ci.draw_string(font, Vector2(tx, ty), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(col.r, col.g, col.b, a))
