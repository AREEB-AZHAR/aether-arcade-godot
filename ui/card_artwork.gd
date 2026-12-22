class_name CardArtwork
extends Control
## Live animated procedural preview scenes inside each Realm Selection card
## matching src/ui/CardArtwork.ts (312x176 logical space) 1:1.

@export var game_id: String = "runeslinger"
var _t: float = 0.0
var _tex_bg_sf: Texture2D
var _tex_bg_av: Texture2D
var _tex_bg_cr: Texture2D
var _tex_bg_rb: Texture2D
var _tex_bg_as: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	match game_id:
		"sky-forge":
			_tex_bg_sf = load("res://assets/art/bg_skyforge_far.png") as Texture2D
		"abyssal-vault":
			_tex_bg_av = load("res://assets/art/bg_abyssal_far.png") as Texture2D
		"cinder-rail":
			_tex_bg_cr = load("res://assets/art/bg_cinder_far.png") as Texture2D
		"rift-blade":
			_tex_bg_rb = load("res://assets/art/bg_riftblade_far.png") as Texture2D
		"astral-survivor":
			_tex_bg_as = load("res://assets/art/bg_astral_far.png") as Texture2D

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	queue_redraw()

func _draw() -> void:
	var w := 312.0
	var h := 176.0
	var sx := size.x / w
	var sy := size.y / h
	var sc := maxf(sx, sy)
	var ox := (size.x - w * sc) * 0.5
	var oy := (size.y - h * sc) * 0.5
	var base_xf := Transform2D(0.0, Vector2(sc, sc), 0.0, Vector2(ox, oy))
	draw_set_transform_matrix(base_xf)
	match game_id:
		"runeslinger": _draw_runeslinger(w, h, _t)
		"aether-clock": _draw_aether_clock(w, h, _t)
		"sky-forge": _draw_sky_forge(w, h, _t, base_xf)
		"abyssal-vault": _draw_abyssal_vault(w, h, _t, base_xf)
		"cinder-rail": _draw_cinder_rail(w, h, _t, base_xf)
		"rift-blade": _draw_rift_blade(w, h, _t, base_xf)
		"astral-survivor": _draw_astral_survivor(w, h, _t, base_xf)
		"gauntlet": _draw_gauntlet(w, h, _t)
		_: _draw_chrono_siege(w, h, _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _showcase_frame(t: float, phase: float = 0.0, period: float = 2.6) -> int:
	# Smoothly cycles all 6 real sheet frames: idle(0,1) -> stride(2,3,2,3) -> attack(4) -> dash/pose(5)
	var u := fposmod(t + phase, period)
	if u < 0.52:
		return posmod(int(floorf(u * 3.8)), 2)
	if u < 1.38:
		return 2 + posmod(int(floorf((u - 0.52) * 10.0)), 2)
	if u < 1.72:
		return SpriteAtlas.pick_sheet_frame(u, false, 1.72 - u, 0.34, false)
	if u < 2.08:
		return 5
	return posmod(int(floorf((u - 2.08) * 3.8)), 2)

func _showcase_burst_prog(t: float, phase: float = 0.0, period: float = 2.6, trigger_u: float = 1.38, dur: float = 0.24) -> float:
	var u := fposmod(t + phase, period)
	if u >= trigger_u and u < trigger_u + dur:
		return 1.0 - (u - trigger_u) / dur
	return 0.0

func _draw_gauntlet(w: float, h: float, t: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color("#0c091a"))
	var c := Vector2(w * 0.5, h * 0.52)
	var cols: Array[Color] = [Color("#38bdf8"), Color("#fbbf24"), Color("#34d399"), Color("#f43f5e"), Color("#14b8a6"), Color("#f97316")]
	for i in range(6):
		var a := t * 0.8 + float(i) * (TAU / 6.0)
		var p := c + Vector2(cos(a) * 68.0, sin(a) * 42.0)
		draw_line(c, p, Color(cols[i].r, cols[i].g, cols[i].b, 0.35), 2.0)
		draw_circle(p, 8.0 + sin(t * 4.0 + float(i)) * 1.6, cols[i])
		draw_circle(p, 3.2, Color.WHITE)
	draw_arc(c, 36.0, t * 2.0, t * 2.0 + PI * 1.4, 28, Color("#fbbf24"), 3.2)
	draw_arc(c, 24.0, -t * 2.8, -t * 2.8 + PI * 1.3, 22, Color("#38bdf8"), 2.4)
	draw_circle(c, 10.0, Color.WHITE)

func _draw_rift_blade(w: float, h: float, t: float, base_xf: Transform2D) -> void:
	if _tex_bg_rb != null:
		draw_texture_rect(_tex_bg_rb, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#0d081c"))
	var rf := _showcase_frame(t, 0.0, 2.4)
	var sf := _showcase_frame(t, 0.9, 2.6)
	var rp := _showcase_burst_prog(t, 0.0, 2.4, 1.38, 0.24)
	var sp := _showcase_burst_prog(t, 0.9, 2.6, 1.38, 0.22)
	var r_bob := absf(sin(t * 10.0)) * 2.5 if (rf == 2 or rf == 3) else 0.0
	var s_bob := absf(sin(t * 8.5)) * 2.0 if (sf == 2 or sf == 3) else 0.0
	SpriteAtlas.draw_sheet_frame_ex(self, "boss_shogun", Vector2(226.0 - sp * 8.0, 146.0 - s_bob), 102.0, sf, true, 0.0, Vector2(1.0 + sp * 0.06, 1.0 - sp * 0.04), Color.WHITE, true, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "hero_ronin", Vector2(82.0 + rp * 10.0, 146.0 - r_bob), 86.0, rf, false, 0.0, Vector2(1.0 + rp * 0.07, 1.0 - rp * 0.05), Color.WHITE, true, base_xf)
	if rp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, Vector2(126.0, 108.0), 0.0, rp, 0.95, Color("#ec4899"), Color("#38bdf8"), Color.WHITE, "solar", base_xf)
	if sp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, Vector2(178.0, 104.0), PI, sp, 0.95, Color("#ec4899"), Color("#fde047"), Color.WHITE, "solar", base_xf)
	for i in range(6):
		var px := fposmod(w - t * (28.0 + float(i) * 5.0) + float(i) * 58.0, w)
		var py := fposmod(t * (18.0 + float(i % 3) * 6.0) + float(i) * 33.0, h)
		draw_rect(Rect2(px, py, 3.6, 2.4), Color(0.98, 0.65, 0.82, 0.55))

func _draw_astral_survivor(w: float, h: float, t: float, base_xf: Transform2D) -> void:
	if _tex_bg_as != null:
		draw_texture_rect(_tex_bg_as, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#0a0a22"))
	var pc := Vector2(102.0, 92.0 + sin(t * 2.8) * 3.5)
	for k in range(3):
		var a := t * 2.4 + float(k) * (TAU / 3.0)
		draw_circle(pc + Vector2(cos(a) * 34.0, sin(a) * 24.0), 4.5, Color("#fde047"))
	var pf := _showcase_frame(t, 0.2, 2.6)
	var bf := _showcase_frame(t, 1.3, 2.8)
	var np := _showcase_burst_prog(t, 0.2, 2.6, 1.38, 0.30)
	SpriteAtlas.draw_sheet_frame_ex(self, "boss_eclipse_warden", Vector2(236.0, 86.0 + sin(t * 1.9) * 4.5), 104.0, bf, false, 0.0, Vector2.ONE, Color.WHITE, false, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "hero_paladin", pc, 70.0, pf, false, 0.0, Vector2(1.0 + np * 0.06, 1.0 - np * 0.04), Color.WHITE, false, base_xf)
	if np > 0.0:
		draw_arc(pc, 24.0 + (1.0 - np) * 58.0, 0.0, TAU, 28, Color(0.98, 0.80, 0.14, 0.72 * np), 3.0)
		SpriteAtlas.draw_muzzle_plume(self, pc, t * 2.0, np, 1.05, Color("#f59e0b"), Color("#fde047"), Color.WHITE, "solar", base_xf)
	if fposmod(t, 1.5) < 0.14:
		var mid := Vector2(168.0 + sin(t * 50.0) * 6.0, 88.0 + cos(t * 42.0) * 10.0)
		draw_line(pc, mid, Color(0.02, 0.71, 0.83, 0.85), 3.5)
		draw_line(mid, Vector2(226.0, 86.0), Color(0.02, 0.71, 0.83, 0.85), 3.5)
		draw_line(pc, mid, Color.WHITE, 1.5)
		draw_line(mid, Vector2(226.0, 86.0), Color.WHITE, 1.5)

func _draw_abyssal_vault(w: float, h: float, t: float, base_xf: Transform2D) -> void:
	if _tex_bg_av != null:
		draw_texture_rect(_tex_bg_av, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#04121e"))
	var hf := _showcase_frame(t, 0.0, 2.2)
	var bf := _showcase_frame(t, 1.0, 2.8)
	var hp := _showcase_burst_prog(t, 0.0, 2.2, 1.38, 0.22)
	var bp := _showcase_burst_prog(t, 1.0, 2.8, 1.38, 0.26)
	var sub_pos := Vector2(66.0 - hp * 4.0, 88.0 + sin(t * 2.5 + 1.0) * 5.0)
	var boss_pos := Vector2(228.0 + bp * 5.0, 82.0 + sin(t * 1.9) * 5.5)
	SpriteAtlas.draw_thruster_flare(self, sub_pos + Vector2(-24.0, 0.0), PI, 18.0, 5.5, t, Color("#0d9488"), Color("#ccfbf1"), 0.0, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "boss_leviathan", boss_pos, 86.0, bf, false, sin(t * 1.9) * 0.04, Vector2.ONE, Color.WHITE, false, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "hero_bathysphere", sub_pos, 48.0, hf, false, 0.0, Vector2.ONE, Color.WHITE, false, base_xf)
	if hp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, sub_pos + Vector2(26.0, 0.0), 0.0, hp, 0.78, Color("#0d9488"), Color("#5eead4"), Color.WHITE, "harpoon", base_xf)
	if bp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, boss_pos + Vector2(-42.0, -2.0), PI, bp, 0.92, Color("#a855f7"), Color("#5eead4"), Color.WHITE, "harpoon", base_xf)
	for i in range(3):
		var p := fposmod(t * 1.0 + float(i) * 0.33, 1.0)
		draw_circle(Vector2(106.0 + p * 74.0, 86.0 + float(i - 1) * 9.0), 3.4, Color("#5eead4"))

func _draw_cinder_rail(w: float, h: float, t: float, base_xf: Transform2D) -> void:
	if _tex_bg_cr != null:
		draw_texture_rect(_tex_bg_cr, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#16090a"))
	var mf := _showcase_frame(t, 0.0, 2.3)
	var bf := _showcase_frame(t, 1.1, 2.7)
	var mp := _showcase_burst_prog(t, 0.0, 2.3, 1.38, 0.24)
	var bp := _showcase_burst_prog(t, 1.1, 2.7, 1.38, 0.26)
	var mech_pos := Vector2(68.0 - mp * 5.0, 92.0 + sin(t * 2.8) * 3.0)
	var boss_pos := Vector2(232.0 + bp * 6.0, 84.0 + sin(t * 1.6) * 3.5)
	SpriteAtlas.draw_sheet_frame_ex(self, "boss_colossus", boss_pos, 112.0, bf, false, 0.0, Vector2(1.0 + bp * 0.04, 1.0 - bp * 0.03), Color.WHITE, false, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "hero_mech", mech_pos, 76.0, mf, false, 0.0, Vector2(1.0 - mp * 0.05, 1.0 + mp * 0.04), Color.WHITE, false, base_xf)
	if mp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, mech_pos + Vector2(30.0, -2.0), 0.0, mp, 0.96, Color("#f97316"), Color("#fde047"), Color.WHITE, "fire", base_xf)
		SpriteAtlas.draw_shell_spark(self, mech_pos + Vector2(8.0 - (1.0 - mp) * 18.0, -14.0 - sin(mp * PI) * 16.0), t * 18.0, mp, Color("#fbbf24"), base_xf)
	if bp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, boss_pos + Vector2(-42.0, -16.0), PI, bp, 1.05, Color("#ef4444"), Color("#fde047"), Color.WHITE, "fire", base_xf)
	for i in range(3):
		var p := fposmod(t * 1.15 + float(i) * 0.33, 1.0)
		draw_circle(Vector2(106.0 + p * 72.0, 92.0 + float(i - 1) * 10.0), 3.6, Color("#fde047"))

func _draw_sky_forge(w: float, h: float, t: float, base_xf: Transform2D) -> void:
	if _tex_bg_sf != null:
		draw_texture_rect(_tex_bg_sf, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#0b0818"))
	var hf := _showcase_frame(t, 0.0, 2.2)
	var bf := _showcase_frame(t, 1.0, 2.8)
	var hp := _showcase_burst_prog(t, 0.0, 2.2, 1.38, 0.18)
	var bp := _showcase_burst_prog(t, 1.0, 2.8, 1.38, 0.24)
	var ship_pos := Vector2(58.0 - hp * 4.0, 94.0 + sin(t * 2.6 + 1.0) * 6.5)
	var boss_pos := Vector2(232.0 + bp * 5.0, 84.0 + sin(t * 1.8) * 6.5)
	SpriteAtlas.draw_thruster_flare(self, ship_pos + Vector2(-22.0, -6.0), PI, 17.0, 4.4, t, Color("#38bdf8"), Color("#e0f2fe"), 0.0, base_xf)
	SpriteAtlas.draw_thruster_flare(self, ship_pos + Vector2(-22.0, 6.0), PI, 17.0, 4.4, t, Color("#38bdf8"), Color("#e0f2fe"), 1.6, base_xf)
	SpriteAtlas.draw_thruster_flare(self, boss_pos + Vector2(46.0, 0.0), 0.0, 22.0, 7.0, t, Color("#f43f5e"), Color("#fde68a"), 0.7, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "boss_dreadnought", boss_pos, 72.0, bf, false, sin(t * 1.4) * 0.03, Vector2.ONE, Color.WHITE, false, base_xf)
	SpriteAtlas.draw_sheet_frame_ex(self, "hero_skyship", ship_pos, 50.0, hf, false, 0.0, Vector2.ONE, Color.WHITE, false, base_xf)
	if hp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, ship_pos + Vector2(24.0, -7.0), 0.0, hp, 0.58, Color("#0ea5e9"), Color("#7dd3fc"), Color.WHITE, "plasma", base_xf)
		SpriteAtlas.draw_muzzle_plume(self, ship_pos + Vector2(24.0, 7.0), 0.0, hp, 0.58, Color("#0ea5e9"), Color("#7dd3fc"), Color.WHITE, "plasma", base_xf)
	if bp > 0.0:
		SpriteAtlas.draw_muzzle_plume(self, boss_pos + Vector2(-46.0, -4.0), PI, bp, 0.88, Color("#f43f5e"), Color("#fde047"), Color.WHITE, "fire", base_xf)
	for i in range(3):
		var p := fposmod(t * 1.1 + float(i) * 0.33, 1.0)
		draw_circle(Vector2(86.0 + p * 98.0, 92.0 + float(i - 1) * 10.0), 3.6, Color("#38bdf8"))

func _draw_runeslinger(w: float, h: float, t: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color("#060a16"))
	draw_circle(Vector2(w * 0.5, h * 0.5), 110.0, Color(22.0/255.0, 36.0/255.0, 71.0/255.0, 0.65))
	draw_circle(Vector2(w * 0.5, h * 0.5), 68.0, Color(22.0/255.0, 36.0/255.0, 71.0/255.0, 0.55))

	for i in range(24):
		var px := float((i * 53 + 17) % int(w))
		var py := float((i * 37 + 13) % int(h))
		var a := 0.25 + 0.5 * absf(sin(t * 2.0 + float(i)))
		draw_circle(Vector2(px, py), 1.3, Color(186.0/255.0, 230.0/255.0, 253.0/255.0, a))

	draw_line(Vector2(95, 118), Vector2(245, 76), Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.28), 24.0)
	SpriteRenderer.draw_ellipse_filled(self, Vector2(98, 124), 68, 42, Color("#0d1526"))
	SpriteRenderer.draw_ellipse_filled(self, Vector2(98, 114), 68, 42, Color("#182542"))
	SpriteRenderer.draw_ellipse_stroke(self, Vector2(98, 114), 68, 42, Color("#38bdf8"), 2.5)
	SpriteRenderer.draw_ellipse_filled(self, Vector2(244, 76), 46, 30, Color("#1f152e"))
	SpriteRenderer.draw_ellipse_stroke(self, Vector2(244, 76), 46, 30, Color("#f97316"), 2.0)

	SpriteAtlas.draw_enemy(self, "shrine_warden", Vector2(244, 66), 46.0, t, 6.0, 0.0, true, false, false)

	var bolt_cols := [Color("#f97316"), Color("#38bdf8"), Color("#d946ef")]
	for i in range(3):
		var p := fposmod(t * 0.75 + float(i) * 0.33, 1.0)
		var bx := 115.0 + p * 125.0
		var by := 108.0 - p * 34.0 + sin(p * PI) * float(i - 1) * 18.0
		var col: Color = bolt_cols[i]
		draw_circle(Vector2(bx, by), 8.5, Color(col.r, col.g, col.b, 0.28))
		draw_circle(Vector2(bx, by), 4.5, col)

	var cycle_col: Color = bolt_cols[int(floorf(t * 0.7)) % 3]
	SpriteRenderer.draw_vaelen(self, 94.0, 108.0, 0.94, -0.34, cycle_col, t, {"move_speed": 40.0})

func _draw_aether_clock(w: float, h: float, t: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color("#110b20"))
	draw_rect(Rect2(0, h * 0.45, w, h * 0.55), Color("#1d122c"))
	WorldArtRenderer.draw_clockwork_gear(self, 245, 58, 56, 12, t * 0.45, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.26), Color(217.0/255.0, 119.0/255.0, 6.0/255.0, 0.08))
	WorldArtRenderer.draw_clockwork_gear(self, 74, 50, 42, 10, -t * 0.65, Color(192.0/255.0, 132.0/255.0, 252.0/255.0, 0.22))

	var arch_c := Color(1, 1, 1, 0.08)
	draw_line(Vector2(110, h), Vector2(110, 62), arch_c, 3.0)
	draw_arc(Vector2(156, 62), 46.0, PI, TAU, 24, arch_c, 3.0)
	draw_line(Vector2(202, 62), Vector2(202, h), arch_c, 3.0)

	draw_rect(Rect2(0, 144, w, 34), Color("#1e1b2e"))
	draw_rect(Rect2(0, 144, w, 34), Color("#64748b"), false, 2.0)
	draw_rect(Rect2(184, 96, 98, 12), Color(217.0/255.0, 119.0/255.0, 6.0/255.0, 0.35))
	draw_rect(Rect2(184, 96, 98, 12), Color("#fbbf24"), false, 1.5)

	var bob := sin(t * 3.4) * 5.0
	draw_set_transform(Vector2(232, 62 + bob), t, Vector2.ONE)
	draw_rect(Rect2(-10, -10, 20, 20), Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.30), false, 7.0)
	draw_rect(Rect2(-10, -10, 20, 20), Color("#fbbf24"), false, 2.5)
	draw_rect(Rect2(-5, -5, 10, 10), Color("#fef08a"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var patrol_x := 215.0 + sin(t * 1.4) * 28.0
	SpriteAtlas.draw_enemy(self, "sentinel", Vector2(patrol_x, 124), 44.0, t, 7.0, 0.0, cos(t * 1.4) < 0.0, false, false)

	var jump_y := 112.0 + sin(t * 2.4) * 8.0
	var slash_t := (0.16 - fposmod(t, 2.4)) if fposmod(t, 2.4) < 0.16 else 0.0
	SpriteRenderer.draw_seraphina(self, 110.0, jump_y, 26.0, 42.0, 1.0, 0.78, 0.62, t, {
		"vx": 110.0, "vy": cos(t * 2.4) * 180.0, "on_ground": false,
		"invuln": 0.0, "phase_timer": 0.0, "slash_timer": slash_t, "dash_timer": 0.0,
	})

func _draw_chrono_siege(w: float, h: float, t: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color("#08100b"))
	draw_circle(Vector2(w * 0.5, h * 0.5), 120.0, Color(20.0/255.0, 38.0/255.0, 28.0/255.0, 0.75))
	draw_line(Vector2(0, 112), Vector2(w, 86), Color("#1e2c24"), 46.0)
	draw_rect(Rect2(236, 36, 26, 100), Color("#1e293b"))
	draw_rect(Rect2(236, 36, 26, 100), Color("#64748b"), false, 2.0)

	var phase := fposmod(t * 0.9, 2.0)
	var bolt_t := phase if phase < 1.0 else (2.0 - phase)
	var bx := 94.0 + bolt_t * 140.0
	var by := 104.0 - bolt_t * 24.0
	var recalling := phase >= 1.0
	if recalling:
		draw_line(Vector2(88, 106), Vector2(bx, by), Color("#fbbf24"), 3.0)
	else:
		SpriteRenderer.draw_dashed_segment(self, Vector2(88, 106), Vector2(bx, by), Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.7), 2.0, 6.0, 5.0)

	draw_set_transform(Vector2(bx, by), (PI - 0.17) if recalling else -0.17, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(-9, -6), Vector2(-5, 0), Vector2(-9, 6)]), Color("#fbbf24") if recalling else Color("#6ee7b7"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	draw_circle(Vector2(178, 128), 11.0, Color("#dc2626"))
	draw_arc(Vector2(178, 128), 11.0, 0.0, TAU, 20, Color("#fca5a5"), 2.0)
	draw_circle(Vector2(32, 34), 24.0, Color(16.0/255.0, 48.0/255.0, 30.0/255.0, 0.8))
	draw_circle(Vector2(286, 148), 28.0, Color(16.0/255.0, 48.0/255.0, 30.0/255.0, 0.8))

	SpriteAtlas.draw_enemy(self, "bulwark", Vector2(196, 88), 46.0, t, 6.0, 0.0, true, false, false)
	SpriteRenderer.draw_kaelen(self, 84.0, 108.0, 0.98, -0.17, false, t, {"move_speed": 30.0})
