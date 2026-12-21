class_name WorldArtRenderer
extends RefCounted
## Scaling 3-layer pixel-art parallax backdrops, clockwork gears, and atmospheric overlays
## matching src/engine/WorldArt.ts & src/engine/BackgroundRenderer.ts 1:1.

const PARALLAX_X_FACTORS := [0.08, 0.22, 0.42]
const PARALLAX_Y_FACTORS := [0.025, 0.055, 0.09]
const PARALLAX_DRIFT := {
	"runeslinger": [1.8, 3.6, 6.2],
	"citadel": [0.0, 0.0, 0.0],
	"siege": [0.6, 1.8, 3.4],
}

static func draw_scaling_parallax(ci: CanvasItem, theme_key: String, view_size: Vector2, cam_x: float, cam_y: float, now_sec: float = 0.0) -> bool:
	var layers: Array = SpriteAtlas.parallax_textures.get(theme_key, [])
	if layers.is_empty() or layers[0] == null or view_size.x <= 0.0 or view_size.y <= 0.0:
		return false
	var far_tex: Texture2D = layers[0]
	var src_w := float(far_tex.get_width())
	var src_h := float(far_tex.get_height())
	var sc := maxf(1.0, (view_size.y + 18.0) / src_h)
	var draw_w := ceilf(src_w * sc)
	var draw_h := ceilf(src_h * sc)
	var slack_y := maxf(0.0, draw_h - view_size.y)
	var half_slack := slack_y * 0.5
	var drifts: Array = PARALLAX_DRIFT.get(theme_key, [0.0, 0.0, 0.0])
	var layer_count := mini(3, SettingsStore.get_parallax_layer_count())

	for i in range(layer_count):
		var tex: Texture2D = layers[i]
		if tex == null:
			continue
		var scroll_x := floorf(cam_x * float(PARALLAX_X_FACTORS[i]) + now_sec * float(drifts[i]))
		var wrapped_x := fposmod(scroll_x, draw_w)
		var start_x := -wrapped_x
		var draw_y := 0.0
		if half_slack > 0.5:
			var offset_y := tanh((-cam_y * float(PARALLAX_Y_FACTORS[i])) / half_slack) * half_slack
			draw_y = floorf(clampf(-half_slack + offset_y, -slack_y, 0.0))
		var crop_src_y := (-draw_y / draw_h) * src_h
		var vis_h := minf(ceilf(view_size.y), draw_h + draw_y)
		if vis_h <= 0.0:
			continue
		var crop_src_h := (vis_h / draw_h) * src_h
		var x := start_x
		var max_w := ceilf(view_size.x)
		while x < max_w:
			var clip_left := -x if x < 0.0 else 0.0
			var dest_x := x + clip_left
			var clip_right := minf(draw_w, max_w - x)
			var vis_w := clip_right - clip_left
			if vis_w > 0.0:
				var sx := (clip_left / draw_w) * src_w
				var sw := (vis_w / draw_w) * src_w
				ci.draw_texture_rect_region(tex, Rect2(dest_x, 0.0, vis_w, vis_h), Rect2(sx, crop_src_y, sw, crop_src_h))
			x += draw_w
	return true

static func draw_clockwork_gear(ci: CanvasItem, cx: float, cy: float, r: float, teeth: int, angle: float, stroke_col: Color, fill_col: Color = Color.TRANSPARENT) -> void:
	var inner_r := r * 0.78
	var step := TAU / float(teeth)
	var pts := PackedVector2Array()
	for i in range(teeth):
		var a0 := float(i) * step
		var a1 := a0 + step * 0.28
		var a2 := a0 + step * 0.45
		var a3 := a0 + step * 0.73
		var a4 := a0 + step * 0.90
		if i == 0:
			pts.append(Vector2(cos(a0), sin(a0)) * inner_r)
		pts.append(Vector2(cos(a1), sin(a1)) * r)
		pts.append(Vector2(cos(a2), sin(a2)) * r)
		pts.append(Vector2(cos(a3), sin(a3)) * inner_r)
		pts.append(Vector2(cos(a4), sin(a4)) * inner_r)

	ci.draw_set_transform(Vector2(cx, cy), angle, Vector2.ONE)
	if fill_col.a > 0.001:
		ci.draw_colored_polygon(pts, fill_col)
	var lw := maxf(1.5, r * 0.045)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, stroke_col, lw)
	ci.draw_arc(Vector2.ZERO, r * 0.56, 0.0, TAU, 36, stroke_col, lw)
	ci.draw_arc(Vector2.ZERO, r * 0.22, 0.0, TAU, 24, stroke_col, lw)
	var spokes := mini(6, maxi(4, int(floor(float(teeth) / 2.0))))
	for i in range(spokes):
		var a := float(i) * TAU / float(spokes)
		ci.draw_line(Vector2(cos(a), sin(a)) * (r * 0.22), Vector2(cos(a), sin(a)) * (r * 0.56), stroke_col, lw)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func draw_citadel_backdrop(ci: CanvasItem, view_size: Vector2, cam_x: float, cam_y: float, gears: Array[Dictionary], now_sec: float) -> void:
	var drew := draw_scaling_parallax(ci, "citadel", view_size, cam_x, cam_y, now_sec)
	if not drew:
		ci.draw_rect(Rect2(Vector2.ZERO, view_size), Color("#120d22"))
	if drew and not SettingsStore.allow_ambient_vectors():
		return
	var wrap_span := view_size.x + 500.0
	for i in range(3):
		var bx := fposmod(float(i) * 460.0 - cam_x * 0.14, wrap_span) - 200.0
		var col := Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.028) if i % 2 == 0 else Color(168.0/255.0, 85.0/255.0, 247.0/255.0, 0.025)
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(bx, 0), Vector2(bx + 115, 0),
			Vector2(bx + 245, view_size.y), Vector2(bx + 85, view_size.y),
		]), col)
	var fill_a := 0.016 if drew else 0.025
	for g in gears:
		var gx := float(g["x"]) - cam_x * float(g["depth"]) + view_size.x * 0.5
		var gy := float(g["y"]) - cam_y * float(g["depth"]) + view_size.y * 0.5
		var r := float(g["r"])
		if gx + r < -80.0 or gx - r > view_size.x + 80.0 or gy + r < -80.0 or gy - r > view_size.y + 80.0:
			continue
		draw_clockwork_gear(ci, gx, gy, r, int(g["teeth"]), float(g["angle"]) + now_sec * float(g["speed"]), g["color"], Color(217.0/255.0, 119.0/255.0, 6.0/255.0, fill_a))

static func draw_archipelago_backdrop(ci: CanvasItem, view_size: Vector2, cam_x: float, cam_y: float, stars: Array[Dictionary], now_sec: float) -> void:
	var drew := draw_scaling_parallax(ci, "runeslinger", view_size, cam_x, cam_y, now_sec)
	if not drew:
		ci.draw_rect(Rect2(Vector2.ZERO, view_size), Color("#070c1b"))
	var tier := SettingsStore.get_effective_tier()
	if drew and tier == "low":
		return
	var span := 2200.0
	var step := 2 if tier == "balanced" else 1
	var alpha_base := 0.55 if drew else 0.85
	var i := 0
	while i < stars.size():
		var s := stars[i]
		if sin(now_sec * 2.2 + float(s["twinkle"])) >= -0.35:
			var sx := fposmod(float(s["x"]) - cam_x * 0.22, span) - 300.0
			var sy := fposmod(float(s["y"]) - cam_y * 0.22, span) - 300.0
			if sx >= -10.0 and sx <= view_size.x + 10.0 and sy >= -10.0 and sy <= view_size.y + 10.0:
				var sz := maxf(2.0, roundf(float(s["size"]) * 1.3))
				var col: Color = s["color"]
				ci.draw_rect(Rect2(roundf(sx), roundf(sy), sz, sz), Color(col.r, col.g, col.b, alpha_base))
		i += step

static func draw_valley_backdrop(ci: CanvasItem, view_size: Vector2, cam_x: float, cam_y: float, now_sec: float) -> void:
	var drew := draw_scaling_parallax(ci, "siege", view_size, cam_x, cam_y, now_sec)
	if not drew:
		ci.draw_rect(Rect2(Vector2.ZERO, view_size), Color("#0e1a13"))
		return
	var tier := SettingsStore.get_effective_tier()
	if tier != "low":
		# Subtle dusk edge vignette strips (fast zero-shader equivalent)
		var ec := Color(5.0/255.0, 10.0/255.0, 8.0/255.0, 0.22)
		var vw := view_size.x
		var vh := view_size.y
		var m := 64.0
		ci.draw_rect(Rect2(0, 0, vw, m * 0.6), ec)
		ci.draw_rect(Rect2(0, vh - m * 0.6, vw, m * 0.6), ec)
		ci.draw_rect(Rect2(0, 0, m * 0.6, vh), ec)
		ci.draw_rect(Rect2(vw - m * 0.6, 0, m * 0.6, vh), ec)

	var count := 12 if SettingsStore.allow_ambient_vectors() else (4 if tier == "low" else 6)
	var w_span := maxf(1.0, view_size.x + 40.0)
	var h_span := maxf(1.0, view_size.y + 40.0)
	var firefly_col := Color(253.0/255.0, 230.0/255.0, 138.0/255.0, 0.58)
	for i in range(count):
		if sin(now_sec * 2.8 + float(i) * 2.3) < -0.25:
			continue
		var seed_x := fmod(float(i) * 197.3, w_span)
		var seed_y := fmod(float(i) * 113.7, h_span)
		var fx := fposmod(seed_x - cam_x * 0.16 + now_sec * (8.0 + float(i % 4) * 3.0), w_span) - 20.0
		var fy := fposmod(seed_y - cam_y * 0.12 + sin(now_sec * 1.4 + float(i) * 1.7) * 14.0, h_span) - 20.0
		ci.draw_rect(Rect2(roundf(fx), roundf(fy), 2.0, 2.0), firefly_col)
