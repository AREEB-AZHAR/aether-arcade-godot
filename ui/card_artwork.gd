class_name CardArtwork
extends Control
## Live animated procedural preview scenes inside each Realm Selection card
## matching src/ui/CardArtwork.ts (312x176 logical space) 1:1.

@export var game_id: String = "runeslinger"
var _t: float = 0.0
var _tex_hero_ship: Texture2D
var _tex_boss_ship: Texture2D
var _tex_sub: Texture2D
var _tex_lev: Texture2D
var _tex_mech: Texture2D
var _tex_col: Texture2D
var _tex_ronin: Texture2D
var _tex_shogun: Texture2D
var _tex_paladin: Texture2D
var _tex_eclipse: Texture2D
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
			_tex_hero_ship = load("res://assets/sprites/hero_skyship.png") as Texture2D
			_tex_boss_ship = load("res://assets/sprites/boss_dreadnought.png") as Texture2D
			_tex_bg_sf = load("res://assets/art/bg_skyforge_far.png") as Texture2D
		"abyssal-vault":
			_tex_sub = load("res://assets/sprites/hero_bathysphere.png") as Texture2D
			_tex_lev = load("res://assets/sprites/boss_leviathan.png") as Texture2D
			_tex_bg_av = load("res://assets/art/bg_abyssal_far.png") as Texture2D
		"cinder-rail":
			_tex_mech = load("res://assets/sprites/hero_mech.png") as Texture2D
			_tex_col = load("res://assets/sprites/boss_colossus.png") as Texture2D
			_tex_bg_cr = load("res://assets/art/bg_cinder_far.png") as Texture2D
		"rift-blade":
			_tex_ronin = load("res://assets/sprites/hero_ronin.png") as Texture2D
			_tex_shogun = load("res://assets/sprites/boss_shogun.png") as Texture2D
			_tex_bg_rb = load("res://assets/art/bg_riftblade_far.png") as Texture2D
		"astral-survivor":
			_tex_paladin = load("res://assets/sprites/hero_paladin.png") as Texture2D
			_tex_eclipse = load("res://assets/sprites/boss_eclipse_warden.png") as Texture2D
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
	draw_set_transform(Vector2(ox, oy), 0.0, Vector2(sc, sc))
	match game_id:
		"runeslinger": _draw_runeslinger(w, h, _t)
		"aether-clock": _draw_aether_clock(w, h, _t)
		"sky-forge": _draw_sky_forge(w, h, _t)
		"abyssal-vault": _draw_abyssal_vault(w, h, _t)
		"cinder-rail": _draw_cinder_rail(w, h, _t)
		"rift-blade": _draw_rift_blade(w, h, _t)
		"astral-survivor": _draw_astral_survivor(w, h, _t)
		"gauntlet": _draw_gauntlet(w, h, _t)
		_: _draw_chrono_siege(w, h, _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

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

func _draw_rift_blade(w: float, h: float, t: float) -> void:
	if _tex_bg_rb != null:
		draw_texture_rect(_tex_bg_rb, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#0d081c"))
	draw_line(Vector2(66, 98), Vector2(215, 76), Color(0.93, 0.28, 0.60, 0.55), 5.0)
	draw_line(Vector2(66, 98), Vector2(215, 76), Color.WHITE, 1.8)
	if _tex_shogun != null:
		draw_texture_rect(_tex_shogun, Rect2(182.0, 42.0 + sin(t * 2.0) * 5.0, 102.0, 100.0), false)
	if _tex_ronin != null:
		draw_texture_rect(_tex_ronin, Rect2(32.0, 56.0 + sin(t * 3.0) * 4.0, 82.0, 80.0), false)

func _draw_astral_survivor(w: float, h: float, t: float) -> void:
	if _tex_bg_as != null:
		draw_texture_rect(_tex_bg_as, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#0a0a22"))
	var pc := Vector2(102, 92)
	for k in range(3):
		var a := t * 2.4 + float(k) * (TAU / 3.0)
		draw_circle(pc + Vector2(cos(a) * 34.0, sin(a) * 24.0), 4.5, Color("#fde047"))
	if _tex_eclipse != null:
		draw_texture_rect(_tex_eclipse, Rect2(184.0, 34.0 + sin(t * 1.7) * 6.0, 108.0, 102.0), false)
	if _tex_paladin != null:
		draw_texture_rect(_tex_paladin, Rect2(68.0, 58.0 + sin(t * 2.5) * 4.0, 68.0, 66.0), false)

func _draw_abyssal_vault(w: float, h: float, t: float) -> void:
	if _tex_bg_av != null:
		draw_texture_rect(_tex_bg_av, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#04121e"))
	if _tex_lev != null:
		draw_texture_rect(_tex_lev, Rect2(162.0, 42.0 + sin(t * 1.9) * 7.0, 134.0, 81.0), false)
	if _tex_sub != null:
		draw_texture_rect(_tex_sub, Rect2(28.0, 68.0 + sin(t * 2.5 + 1.0) * 7.0, 76.0, 37.0), false)
	for i in range(3):
		var p := fposmod(t * 1.0 + float(i) * 0.33, 1.0)
		draw_circle(Vector2(106.0 + p * 74.0, 86.0 + float(i - 1) * 9.0), 3.4, Color("#5eead4"))

func _draw_cinder_rail(w: float, h: float, t: float) -> void:
	if _tex_bg_cr != null:
		draw_texture_rect(_tex_bg_cr, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#16090a"))
	if _tex_col != null:
		draw_texture_rect(_tex_col, Rect2(174.0, 26.0 + sin(t * 1.6) * 5.0, 118.0, 111.0), false)
	if _tex_mech != null:
		draw_texture_rect(_tex_mech, Rect2(28.0, 56.0 + sin(t * 2.8) * 5.0, 76.0, 74.0), false)
	for i in range(3):
		var p := fposmod(t * 1.15 + float(i) * 0.33, 1.0)
		draw_circle(Vector2(106.0 + p * 72.0, 92.0 + float(i - 1) * 10.0), 3.6, Color("#fde047"))

func _draw_sky_forge(w: float, h: float, t: float) -> void:
	if _tex_bg_sf != null:
		draw_texture_rect(_tex_bg_sf, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#0b0818"))
	if _tex_boss_ship != null:
		var by := 84.0 + sin(t * 1.8) * 9.0
		draw_texture_rect(_tex_boss_ship, Rect2(174.0, by - 36.0, 126.0, 65.0), false)
	if _tex_hero_ship != null:
		var hy := 96.0 + sin(t * 2.6 + 1.0) * 10.0
		draw_texture_rect(_tex_hero_ship, Rect2(34.0, hy - 22.0, 48.0, 43.0), false)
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
