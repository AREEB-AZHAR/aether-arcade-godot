class_name SpriteRenderer
extends RefCounted
## Unified pixel-art hero, enemy, weapon, shadow, telegraph, and detection-range renderer
## matching src/engine/SpriteRenderer.ts 1:1.

static func draw_ellipse_filled(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, segments: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a := float(i) * TAU / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)

static func draw_ellipse_stroke(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 2.0, segments: int = 28) -> void:
	var pts := PackedVector2Array()
	for i in range(segments + 1):
		var a := float(i) * TAU / float(segments)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, color, width)

static func draw_dashed_circle(ci: CanvasItem, center: Vector2, radius: float, color: Color, width: float = 2.0, dashes: int = 16) -> void:
	var step := TAU / float(dashes)
	for i in range(dashes):
		var a0 := float(i) * step
		var a1 := a0 + step * 0.56
		ci.draw_arc(center, radius, a0, a1, 4, color, width)

static func draw_dashed_segment(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float = 2.0, dash: float = 8.0, gap: float = 6.0, phase: float = 0.0) -> void:
	var diff := b - a
	var total := diff.length()
	if total < 1.0:
		return
	var dir := diff / total
	var cycle := dash + gap
	var pos := fposmod(phase, cycle) - cycle
	while pos < total:
		var s0 := maxf(0.0, pos)
		var s1 := minf(total, pos + dash)
		if s1 > s0:
			ci.draw_line(a + dir * s0, a + dir * s1, color, width)
		pos += cycle

static func draw_drop_shadow(ci: CanvasItem, x: float, y: float, rx: float, ry: float = -1.0) -> void:
	var r_y := rx * 0.55 if ry < 0.0 else ry
	draw_ellipse_filled(ci, Vector2(x, y), rx, r_y, Color(3.0/255.0, 6.0/255.0, 14.0/255.0, 0.52), 20)

static func draw_telegraph_ring(ci: CanvasItem, x: float, y: float, radius: float, progress: float, color: Color) -> void:
	var p := clampf(progress, 0.0, 1.0)
	draw_dashed_circle(ci, Vector2(x, y), radius * (0.45 + 0.55 * p), Color(color.r, color.g, color.b, 0.25 + p * 0.65), 2.5, 18)

static func draw_detection_range(ci: CanvasItem, x: float, y: float, rng: float, alerted: bool, idle_color: Color = Color("#94a3b8")) -> void:
	var c := Vector2(x, y)
	if SettingsStore.get_effective_tier() != "low":
		var fill_c := Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.045) if alerted else Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.02)
		ci.draw_circle(c, rng, fill_c)
	var stroke_c := Color(251.0/255.0, 113.0/255.0, 133.0/255.0, 0.42 * 0.68) if alerted else Color(idle_color.r, idle_color.g, idle_color.b, 0.22)
	var lw := 1.6 if alerted else 1.15
	ci.draw_arc(c, rng, 0.0, TAU, 48, stroke_c, lw)

	var tick_in := clampf(rng * 0.045, 4.0, 8.0)
	var tick_out := 3.0
	var tc := Color(251.0/255.0, 113.0/255.0, 133.0/255.0, 0.82) if alerted else Color(idle_color.r, idle_color.g, idle_color.b, 0.34)
	ci.draw_line(Vector2(x, y - rng - tick_out), Vector2(x, y - rng + tick_in), tc, lw)
	ci.draw_line(Vector2(x, y + rng - tick_in), Vector2(x, y + rng + tick_out), tc, lw)
	ci.draw_line(Vector2(x - rng - tick_out, y), Vector2(x - rng + tick_in, y), tc, lw)
	ci.draw_line(Vector2(x + rng - tick_in, y), Vector2(x + rng + tick_out, y), tc, lw)

static func draw_vaelen(ci: CanvasItem, x: float, y: float, aim_x: float, aim_y: float, core_color: Color, now_sec: float, opts: Dictionary = {}) -> void:
	var aim_angle := atan2(aim_y, aim_x)
	var dashing := bool(opts.get("dashing", false))
	var attacking := bool(opts.get("attacking", false))
	var invuln := float(opts.get("invuln", 0.0))
	var hit_flash := bool(opts.get("hit_flash", false))
	var moving := float(opts.get("move_speed", 0.0)) > 25.0
	var bob := 0.0 if dashing else sin(now_sec * 9.0) * (1.8 if moving else 0.7)
	var flip_x := aim_x < -0.02

	draw_drop_shadow(ci, x, y + 14.0, 16.0, 8.0)

	var base_pos := Vector2(x, y + bob)
	var blink_flash := hit_flash or (invuln > 0.0 and int(floorf(invuln * 20.0)) % 2 == 0)
	var alpha := 0.62 if (invuln > 0.0 and int(floorf(invuln * 22.0)) % 2 == 0) else 1.0

	# Diegetic Aim Sightline
	ci.draw_line(base_pos + Vector2(aim_x * 16.0, aim_y * 16.0), base_pos + Vector2(aim_x * 102.0, aim_y * 102.0), Color(core_color.r, core_color.g, core_color.b, 0.28 * alpha), 1.6)
	ci.draw_circle(base_pos + Vector2(aim_x * 102.0, aim_y * 102.0), 2.6, Color(core_color.r, core_color.g, core_color.b, 0.72 * alpha))

	var f_idx := 0
	if dashing:
		f_idx = 5
	elif attacking:
		f_idx = 4
	elif moving:
		f_idx = 2 if (int(floorf(now_sec * 9.5)) % 2 == 0) else 3
	else:
		f_idx = 0 if (int(floorf(now_sec * 2.6)) % 2 == 0) else 1

	var base_sx := 1.14 if dashing else (1.07 if attacking else 1.0)
	var base_sy := 0.88 if dashing else (0.94 if attacking else 1.0)
	var sx := float(opts.get("scale_x", 1.0)) * base_sx
	var sy := float(opts.get("scale_y", 1.0)) * base_sy
	SpriteAtlas.draw_hero(ci, "vaelen", base_pos + Vector2(0, -3), 48.0, f_idx, flip_x, Vector2(sx, sy), alpha, "flash" if blink_flash else "normal")

	# Active Core Crystal Cue
	var tip_x := 26.0 if attacking else 22.0
	var tip_dir := Vector2(cos(aim_angle), sin(aim_angle))
	var tip_pos := base_pos + tip_dir * tip_x
	ci.draw_circle(tip_pos, 10.5 if attacking else 7.5, Color(core_color.r, core_color.g, core_color.b, (0.42 if attacking else 0.26) * alpha))
	var perp := Vector2(-tip_dir.y, tip_dir.x)
	var crystal := PackedVector2Array([
		tip_pos + tip_dir * 5.0,
		tip_pos - tip_dir * 2.0 - perp * 3.5,
		tip_pos - tip_dir * 2.0 + perp * 3.5,
	])
	ci.draw_colored_polygon(crystal, Color(core_color.r, core_color.g, core_color.b, alpha))
	ci.draw_circle(tip_pos, 2.0, Color(1.0, 1.0, 1.0, alpha))

	# Orbiting Grimoire Orb
	var oa := now_sec * 2.8
	var opos := base_pos + Vector2(cos(oa), sin(oa)) * 24.0
	ci.draw_circle(opos, 7.0, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.28 * alpha))
	ci.draw_circle(opos, 3.2, Color(254.0/255.0, 243.0/255.0, 199.0/255.0, alpha))

static func draw_seraphina(ci: CanvasItem, x: float, y: float, _w: float, _h: float, facing: float, aim_x: float, aim_y: float, now_sec: float, opts: Dictionary = {}) -> void:
	var vx := float(opts.get("vx", 0.0))
	var vy := float(opts.get("vy", 0.0))
	var on_ground := bool(opts.get("on_ground", false))
	var invuln := float(opts.get("invuln", 0.0))
	var phase_t := float(opts.get("phase_timer", 0.0))
	var slash_t := float(opts.get("slash_timer", 0.0))
	var dash_t := float(opts.get("dash_timer", 0.0))
	var attacking := bool(opts.get("attacking", false))
	var hit_flash := bool(opts.get("hit_flash", false))

	var sx := float(opts.get("scale_x", 1.0))
	var sy := float(opts.get("scale_y", 1.0))
	if dash_t > 0.0:
		sx *= 1.14
		sy *= 0.88
	elif not on_ground:
		var st := minf(0.14, absf(vy) * 0.00022)
		sx *= (1.0 - st)
		sy *= (1.0 + st)

	var base_pos := Vector2(x, y)
	var blink_flash := hit_flash or (invuln > 0.0 and int(floorf(invuln * 20.0)) % 2 == 0)
	var alpha := 1.0
	if invuln > 0.0 and int(floorf(invuln * 22.0)) % 2 == 0:
		alpha *= 0.56
	if phase_t > 0.0:
		alpha *= 0.68

	# Diegetic Aim Sightline
	ci.draw_line(base_pos + Vector2(aim_x * 14.0, -2.0 + aim_y * 14.0), base_pos + Vector2(aim_x * 92.0, -2.0 + aim_y * 92.0), Color(253.0/255.0, 224.0/255.0, 71.0/255.0, 0.28 * alpha), 1.5)
	ci.draw_circle(base_pos + Vector2(aim_x * 92.0, -2.0 + aim_y * 92.0), 2.4, Color(254.0/255.0, 240.0/255.0, 138.0/255.0, 0.72 * alpha))

	var running := on_ground and absf(vx) > 20.0
	var f_idx := 0
	if dash_t > 0.0 or phase_t > 0.0:
		f_idx = 5
	elif slash_t > 0.0 or attacking:
		f_idx = 4
	elif running:
		f_idx = 2 if (int(floorf(now_sec * 10.5)) % 2 == 0) else 3
	elif not on_ground:
		f_idx = 5 if absf(vx) > 150.0 else 2
	else:
		f_idx = 0 if (int(floorf(now_sec * 2.6)) % 2 == 0) else 1

	var variant := "flash" if blink_flash else ("phase" if phase_t > 0.0 else "normal")
	SpriteAtlas.draw_hero(ci, "seraphina", base_pos + Vector2(0, -2), 50.0, f_idx, facing < 0.0, Vector2(sx, sy), alpha, variant)

	# Ornate Brass Flintlock rotated along exact 360° aim
	var aim_angle := atan2(aim_y, aim_x)
	ci.draw_set_transform(base_pos + Vector2(0, -2), aim_angle, Vector2.ONE)
	ci.draw_rect(Rect2(6, -2, 8, 4), Color("#78350f"))
	ci.draw_rect(Rect2(13, -1.5, 13, 3), Color("#fbbf24"))
	ci.draw_rect(Rect2(24, -2, 3, 4), Color("#fef08a"))
	if attacking and slash_t <= 0.0:
		ci.draw_circle(Vector2(29, 0), 7.0, Color(254.0/255.0, 240.0/255.0, 138.0/255.0, 0.5))
		ci.draw_circle(Vector2(28, 0), 3.2, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Wide Multi-Arc Silver & Gold Rapier Cleave Smear
	if slash_t > 0.0:
		var prog := clampf(1.0 - slash_t / 0.16, 0.0, 1.0)
		var fade := 1.0 - prog * 0.45
		var s_a := -1.15 if facing > 0.0 else (PI - 1.15)
		var e_a := 1.10 if facing > 0.0 else (PI + 1.10)
		var center := base_pos + Vector2(facing * 16.0, 0.0)
		ci.draw_arc(center, 48.0, s_a, e_a, 24, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.34 * fade), 17.0 * fade)
		ci.draw_arc(center, 48.0, s_a + 0.08, e_a - 0.08, 24, Color(254.0/255.0, 240.0/255.0, 138.0/255.0, 0.92 * fade), 7.0 * fade)
		ci.draw_arc(center, 40.0, s_a + 0.18, e_a - 0.16, 20, Color(248.0/255.0, 250.0/255.0, 252.0/255.0, 0.95 * fade), 3.0 * fade)

static func draw_kaelen(ci: CanvasItem, x: float, y: float, aim_x: float, aim_y: float, bolt_loaded: bool, now_sec: float, opts: Dictionary = {}) -> void:
	var aim_angle := atan2(aim_y, aim_x)
	var rolling := bool(opts.get("rolling", false))
	var attacking := bool(opts.get("attacking", false))
	var invuln := float(opts.get("invuln", 0.0))
	var hit_flash := bool(opts.get("hit_flash", false))
	var moving := float(opts.get("move_speed", 0.0)) > 25.0
	var bob := 0.0 if rolling else sin(now_sec * 10.0) * (1.7 if moving else 0.6)
	var flip_x := aim_x < -0.02

	draw_drop_shadow(ci, x, y + 14.0, 16.0, 8.0)
	var base_pos := Vector2(x, y + bob)
	var blink_flash := hit_flash or (invuln > 0.0 and int(floorf(invuln * 20.0)) % 2 == 0)
	var alpha := 0.62 if (invuln > 0.0 and int(floorf(invuln * 22.0)) % 2 == 0) else 1.0

	# Emerald Aim Sightline & Reticle
	var line_c := Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.34 * alpha) if bolt_loaded else Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.24 * alpha)
	ci.draw_line(base_pos + Vector2(aim_x * 16.0, aim_y * 16.0), base_pos + Vector2(aim_x * 110.0, aim_y * 110.0), line_c, 1.6)
	var rpos := base_pos + Vector2(aim_x * 110.0, aim_y * 110.0)
	ci.draw_arc(rpos, 5.0, 0.0, TAU, 16, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.78 * alpha) if bolt_loaded else Color(203.0/255.0, 213.0/255.0, 225.0/255.0, 0.45 * alpha), 1.4)
	if bolt_loaded:
		ci.draw_circle(rpos, 1.8, Color(167.0/255.0, 243.0/255.0, 208.0/255.0, alpha))

	var f_idx := 0
	if rolling:
		f_idx = 5
	elif attacking:
		f_idx = 4
	elif moving:
		f_idx = 2 if (int(floorf(now_sec * 9.5)) % 2 == 0) else 3
	else:
		f_idx = 0 if (int(floorf(now_sec * 2.6)) % 2 == 0) else 1

	var sx := float(opts.get("scale_x", 1.0)) * (1.15 if rolling else (1.07 if attacking else 1.0))
	var sy := float(opts.get("scale_y", 1.0)) * (0.86 if rolling else (0.94 if attacking else 1.0))
	SpriteAtlas.draw_hero(ci, "kaelen", base_pos + Vector2(0, -3), 48.0, f_idx, flip_x, Vector2(sx, sy), alpha, "flash" if blink_flash else "normal")

	# Tether-Crossbow Overlay
	ci.draw_set_transform(base_pos, aim_angle, Vector2.ONE)
	ci.draw_rect(Rect2(8, -2, 13, 4), Color("#92400e"))
	var prod := PackedVector2Array()
	for i in range(9):
		var t := float(i) / 8.0
		var u := 1.0 - t
		var px := u * u * 14.0 + 2.0 * u * t * 21.0 + t * t * 14.0
		var py := u * u * -9.0 + t * t * 9.0
		prod.append(Vector2(px, py))
	ci.draw_polyline(prod, Color("#cbd5e1"), 2.4)
	if bolt_loaded:
		ci.draw_circle(Vector2(23, 0), 6.5, Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.34))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(27, 0), Vector2(20, -3), Vector2(20, 3)]), Color("#34d399"))
		ci.draw_circle(Vector2(22.5, 0), 1.6, Color("#ecfdf5"))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func draw_runeslinger_enemy(ci: CanvasItem, e: Dictionary, el_color: Color, now_sec: float) -> void:
	var ex := float(e["x"])
	var ey := float(e["y"])
	var r := float(e["radius"])
	var etype: String = str(e["type"])
	var facing := float(e["facing"])
	var chill := float(e["chill_timer"])
	var hit_flash := float(e["hit_flash"]) > 0.0
	var attack_cd := float(e["attack_cd"])
	var detect_range := float(e["detect_range"])
	var alerted := bool(e["alerted"])

	if SettingsStore.show_enemy_range:
		draw_detection_range(ci, ex, ey, detect_range, alerted, el_color)
	draw_drop_shadow(ci, ex, ey + r * 0.88, r * 0.95, r * 0.45)
	if alerted and attack_cd > 0.0 and attack_cd < 0.42:
		draw_telegraph_ring(ci, ex, ey, r + 20.0, 1.0 - attack_cd / 0.42, el_color)

	var ring_c := Color("#7dd3fc") if chill > 0.0 else el_color
	draw_ellipse_stroke(ci, Vector2(ex, ey + r * 0.72), r * 0.95, r * 0.42, Color(ring_c.r, ring_c.g, ring_c.b, 0.65), 3.0 if (etype == "BOSS" or etype == "WARDEN") else 2.0)

	if etype == "AEGIS":
		ci.draw_arc(Vector2(ex, ey), r + 11.0, facing - 1.05, facing + 1.05, 18, Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.35), 11.0)
		ci.draw_arc(Vector2(ex, ey), r + 11.0, facing - 1.05, facing + 1.05, 18, Color("#e2e8f0"), 4.5)

	var key := "swarmer"
	var sz := 52.0
	match etype:
		"SWARMER":
			key = "swarmer"
			sz = 40.0
		"KNIGHT":
			key = "cinder_knight"
			sz = 52.0
		"AEGIS":
			key = "aegis_construct"
			sz = 52.0
		"WARDEN":
			key = "shrine_warden"
			sz = 68.0
		"BOSS":
			key = "arch_runesmith"
			sz = 86.0
	SpriteAtlas.draw_enemy(ci, key, Vector2(ex, ey - 3.0), sz, now_sec, 10.0 if etype == "SWARMER" else 6.0, (ex + ey) * 0.01, cos(facing) < 0.0, hit_flash, chill > 0.0)

	var bw := maxf(36.0, r * 2.2)
	var bar_y := ey - sz * 0.54 - 8.0
	ci.draw_rect(Rect2(ex - bw * 0.5, bar_y, bw, 5.0), Color(7.0/255.0, 11.0/255.0, 20.0/255.0, 0.90))
	ci.draw_rect(Rect2(ex - bw * 0.5, bar_y, bw * maxf(0.0, float(e["hp"]) / float(e["max_hp"])), 5.0), el_color)

static func draw_citadel_enemy(ci: CanvasItem, e: Dictionary, now_sec: float) -> void:
	var ex := float(e["x"])
	var ey := float(e["y"])
	var is_heavy := str(e["type"]) == "automaton"
	var sz := 60.0 if is_heavy else 50.0
	var dir := 1.0 if float(e["facing"]) >= 0.0 else -1.0
	var detect_range := float(e["detect_range"])
	var alerted := bool(e["alerted"])
	var ai_state: String = str(e["ai_state"])
	var st_timer := float(e["state_timer"])

	if SettingsStore.show_enemy_range:
		draw_detection_range(ci, ex, ey, detect_range, alerted, Color("#f59e0b") if is_heavy else Color("#fb7185"))
		var cone_origin := Vector2(ex, ey - 6.0)
		var cone_angle := 0.0 if dir > 0.0 else PI
		var spread := 0.36
		var cone_r := detect_range * 0.85
		var a1 := cone_angle - spread
		var a2 := cone_angle + spread
		var wedge := PackedVector2Array([cone_origin])
		for k in range(13):
			var aa := lerpf(a1, a2, float(k) / 12.0)
			wedge.append(cone_origin + Vector2(cos(aa), sin(aa)) * cone_r)
		ci.draw_colored_polygon(wedge, Color(244.0/255.0, 63.0/255.0, 94.0/255.0, 0.14) if alerted else Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.08))
		var ray_c := Color(251.0/255.0, 113.0/255.0, 133.0/255.0, 0.38) if alerted else Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.24)
		ci.draw_line(cone_origin, cone_origin + Vector2(cos(a1), sin(a1)) * cone_r, ray_c, 1.15)
		ci.draw_line(cone_origin, cone_origin + Vector2(cos(a2), sin(a2)) * cone_r, ray_c, 1.15)

	var off_x := 0.0
	var off_y := 0.0
	if ai_state == "WINDUP":
		var prog := clampf(1.0 - st_timer / (0.48 if is_heavy else 0.36), 0.0, 1.0)
		draw_telegraph_ring(ci, ex, ey, 56.0 if is_heavy else 44.0, prog, Color("#f97316") if is_heavy else Color("#fb7185"))
		off_x = -dir * prog * 7.0
		off_y = (-prog * 6.0) if is_heavy else 0.0
	elif ai_state == "ATTACK":
		var prog := clampf(1.0 - st_timer / 0.2, 0.0, 1.0)
		off_x = dir * (1.0 - prog) * (12.0 if is_heavy else 16.0)

	var fps := 11.0 if ai_state == "CHASE" else (14.0 if ai_state == "ATTACK" else (5.5 if is_heavy else 7.5))
	SpriteAtlas.draw_enemy(ci, "automaton" if is_heavy else "sentinel", Vector2(ex + off_x, ey - 4.0 + off_y), sz, now_sec, fps, ex * 0.02, dir < 0.0, float(e["hit_flash"]) > 0.0, false)

	if ai_state == "ATTACK":
		var prog := clampf(1.0 - st_timer / 0.22, 0.0, 1.0)
		var base := Vector2(ex + off_x, ey)
		if is_heavy:
			var sc := base + Vector2(dir * 18.0, 12.0)
			ci.draw_arc(sc, 22.0 + prog * 42.0, PI, TAU, 20, Color(249.0/255.0, 115.0/255.0, 22.0/255.0, 0.32), 14.0 * (1.0 - prog * 0.5))
			ci.draw_arc(sc, 22.0 + prog * 42.0, PI, TAU, 20, Color("#fb923c"), 5.5 * (1.0 - prog * 0.5))
			draw_ellipse_filled(ci, base + Vector2(dir * 18.0, 18.0), 30.0 + prog * 36.0, 10.0, Color(251.0/255.0, 146.0/255.0, 60.0/255.0, 0.35 * (1.0 - prog)))
		else:
			var sa := -1.15 if dir > 0.0 else (PI - 1.15)
			var ea := 1.05 if dir > 0.0 else (PI + 1.05)
			var sc := base + Vector2(dir * 14.0, -2.0)
			ci.draw_arc(sc, 48.0, sa, ea, 18, Color(251.0/255.0, 113.0/255.0, 133.0/255.0, 0.35), 14.0 * (1.0 - prog * 0.45))
			ci.draw_arc(sc, 48.0, sa, ea, 18, Color("#fef08a"), 6.0 * (1.0 - prog * 0.45))
			ci.draw_arc(sc, 36.0, -0.95 if dir > 0.0 else (PI - 0.95), 0.90 if dir > 0.0 else (PI + 0.90), 16, Color("#fb7185"), 3.0)

	var bw := 46.0 if is_heavy else 36.0
	var bar_y := ey - sz * 0.56 - 6.0
	if alerted:
		var acol := Color("#fb7185") if (ai_state == "WINDUP" or ai_state == "ATTACK") else Color("#fde047")
		var tw := SpriteAtlas.font_inter_black.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		ci.draw_string(SpriteAtlas.font_inter_black, Vector2(ex - tw * 0.5, bar_y - 6.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, acol)
	ci.draw_rect(Rect2(ex - bw * 0.5, bar_y, bw, 4.5), Color(10.0/255.0, 8.0/255.0, 20.0/255.0, 0.90))
	ci.draw_rect(Rect2(ex - bw * 0.5, bar_y, bw * maxf(0.0, float(e["hp"]) / float(e["max_hp"])), 4.5), Color("#f59e0b") if is_heavy else Color("#ef4444"))

static func draw_siege_enemy(ci: CanvasItem, e: Dictionary, now_sec: float) -> void:
	var ex := float(e["x"])
	var ey := float(e["y"])
	var r := float(e["r"])
	var etype: String = str(e["type"])
	var facing := float(e["facing"])
	var attack_cd := float(e["attack_cd"])
	var flash := float(e["flash"]) > 0.0
	var detect_range := float(e["detect_range"])
	var alerted := bool(e["alerted"])

	if SettingsStore.show_enemy_range:
		draw_detection_range(ci, ex, ey, detect_range, alerted, Color("#f59e0b") if etype == "golem" else Color("#94a3b8"))
	draw_drop_shadow(ci, ex, ey + r * 0.85, r * 0.98, r * 0.48)
	if alerted and etype == "golem" and attack_cd > 0.0 and attack_cd < 0.45:
		draw_telegraph_ring(ci, ex, ey, r + 24.0, 1.0 - attack_cd / 0.45, Color("#f97316"))

	var key := "siege_golem" if etype == "golem" else ("bulwark" if etype == "bulwark" else "raider")
	var sz := 76.0 if etype == "golem" else (54.0 if etype == "bulwark" else 46.0)
	SpriteAtlas.draw_enemy(ci, key, Vector2(ex, ey - 3.0), sz, now_sec, 8.5 if etype == "raider" else 5.5, (ex - ey) * 0.015, cos(facing) < 0.0, flash, false)

	if etype == "bulwark":
		ci.draw_arc(Vector2(ex, ey), r + 9.0, facing - 1.0, facing + 1.0, 18, Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.32), 12.0)
		ci.draw_arc(Vector2(ex, ey), r + 9.0, facing - 1.0, facing + 1.0, 18, Color("#fbbf24"), 5.5)

	var bw := maxf(36.0, r * 2.2)
	var bar_y := ey - sz * 0.56 - 6.0
	ci.draw_rect(Rect2(ex - bw * 0.5, bar_y, bw, 4.5), Color(10.0/255.0, 16.0/255.0, 12.0/255.0, 0.90))
	ci.draw_rect(Rect2(ex - bw * 0.5, bar_y, bw * maxf(0.0, float(e["hp"]) / float(e["max_hp"])), 4.5), Color("#f59e0b") if etype == "golem" else Color("#ef4444"))
