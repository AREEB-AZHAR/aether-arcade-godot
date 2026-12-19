class_name HubBackground
extends Control
## Animated twilight observatory backdrop matching HubBackgroundRenderer in BackgroundRenderer.ts 1:1.

var _t: float = 0.0
var _draw_accum: float = 0.0
var _pointer := Vector2(0.5, 0.5)
var _motes: Array[Dictionary] = []
var _gears: Array[Dictionary] = []
var _sky_tex: ImageTexture = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	AetherTheme.fill_parent(self)
	_seed_decor()
	_bake_sky()

func _seed_decor() -> void:
	var palette: Array[Color] = [
		Color("#fbbf24"), Color("#38bdf8"), Color("#34d399"), Color("#c084fc"), Color("#f8fafc"),
	]
	_motes.clear()
	for i in range(72):
		_motes.append({
			"x": randf(), "y": randf(),
			"size": 1.0 + randf() * 2.2,
			"alpha": 0.22 + randf() * 0.62,
			"offset": randf() * TAU,
			"color": palette[i % palette.size()],
		})
	_gears = [
		{"x": 0.12, "y": 0.18, "r": 135.0, "teeth": 14, "speed": 0.08, "angle": 0.4, "depth": 0.50, "color": Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.10)},
		{"x": 0.21, "y": 0.31, "r": 78.0, "teeth": 10, "speed": -0.14, "angle": 1.1, "depth": 0.70, "color": Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.08)},
		{"x": 0.88, "y": 0.22, "r": 160.0, "teeth": 16, "speed": -0.06, "angle": 2.0, "depth": 0.40, "color": Color(192.0/255.0, 132.0/255.0, 252.0/255.0, 0.08)},
		{"x": 0.82, "y": 0.82, "r": 120.0, "teeth": 12, "speed": 0.10, "angle": 0.9, "depth": 0.60, "color": Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.09)},
		{"x": 0.14, "y": 0.84, "r": 95.0, "teeth": 10, "speed": -0.11, "angle": 0.2, "depth": 0.55, "color": Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.08)},
	]

func _bake_sky() -> void:
	# Bake twilight diagonal gradient + 3 soft nebula blooms into a compact 320x180 ImageTexture
	var w := 320
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c0 := Color("#070914")
	var c1 := Color("#111026")
	var c2 := Color("#08121a")
	var n1_col := Color(245.0/255.0, 158.0/255.0, 11.0/255.0)
	var n2_col := Color(56.0/255.0, 189.0/255.0, 248.0/255.0)
	var n3_col := Color(16.0/255.0, 185.0/255.0, 129.0/255.0)
	for y in range(h):
		var v := float(y) / float(h)
		for x in range(w):
			var u := float(x) / float(w)
			var gt := clampf(v * 0.82 + u * 0.18, 0.0, 1.0)
			var col := c0.lerp(c1, gt / 0.45) if gt < 0.45 else c1.lerp(c2, (gt - 0.45) / 0.55)
			var d1 := Vector2((u - 0.22) / 0.45, (v - 0.24) / 0.65).length()
			if d1 < 1.0:
				col = col.lerp(n1_col, (1.0 - d1) * (1.0 - d1) * 0.10)
			var d2 := Vector2((u - 0.78) / 0.48, (v - 0.30) / 0.68).length()
			if d2 < 1.0:
				col = col.lerp(n2_col, (1.0 - d2) * (1.0 - d2) * 0.11)
			var d3 := Vector2((u - 0.52) / 0.42, (v - 0.88) / 0.62).length()
			if d3 < 1.0:
				col = col.lerp(n3_col, (1.0 - d3) * (1.0 - d3) * 0.10)
			img.set_pixel(x, y, col)
	_sky_tex = ImageTexture.create_from_image(img)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and size.x > 1.0 and size.y > 1.0:
		_pointer = Vector2(clampf(event.position.x / size.x, 0.0, 1.0), clampf(event.position.y / size.y, 0.0, 1.0))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not SettingsStore.allow_ui_animations():
		return
	var anim_spd := 0.45 if SettingsStore.ui_animations == "reduced" else 1.0
	_t += delta * anim_spd
	if SettingsStore.is_mobile_platform() or SettingsStore.ui_animations == "reduced":
		_draw_accum += delta
		if _draw_accum < 0.033:
			return
		_draw_accum = 0.0
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if _sky_tex != null:
		draw_texture_rect(_sky_tex, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#070914"))

	# Subtle 64px observatory grid
	var grid_col := Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.035)
	var gx := 0.0
	while gx < w:
		draw_line(Vector2(gx, 0), Vector2(gx, h), grid_col, 1.0)
		gx += 64.0
	var gy := 0.0
	while gy < h:
		draw_line(Vector2(0, gy), Vector2(w, gy), grid_col, 1.0)
		gy += 64.0

	var mobile := SettingsStore.is_mobile_platform()
	var pfac := SettingsStore.get_parallax_factor()
	var px := 0.0 if mobile else (_pointer.x - 0.5) * 32.0 * pfac
	var py := 0.0 if mobile else (_pointer.y - 0.5) * 24.0 * pfac

	# Central Arcane Astrolabe Watermark
	var center := Vector2(w * 0.5 - px * 0.25, h * 0.5 - py * 0.25)
	var astro_r := minf(w, h) * 0.42
	draw_arc(center, astro_r, 0.0, TAU, 72, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.065), 1.5)
	var inner_r := astro_r * 0.78
	var dashes := 24
	var step := TAU / float(dashes)
	var rot := _t * 0.04
	for i in range(dashes):
		var a0 := rot + float(i) * step
		draw_arc(center, inner_r, a0, a0 + step * 0.44, 4, Color(125.0/255.0, 211.0/255.0, 252.0/255.0, 0.075), 1.5)

	# Parallax Clockwork Gears
	var g_count := 2 if mobile else _gears.size()
	for i in range(g_count):
		var g := _gears[i]
		var gpos_x := float(g["x"]) * w - px * float(g["depth"])
		var gpos_y := float(g["y"]) * h - py * float(g["depth"])
		WorldArtRenderer.draw_clockwork_gear(self, gpos_x, gpos_y, float(g["r"]), int(g["teeth"]), float(g["angle"]) + _t * float(g["speed"]), g["color"])

	# Drifting Starlight & Arcane Motes
	var m_step := 2 if mobile else 1
	var w_wrap := w + 40.0
	var h_wrap := h + 40.0
	var idx := 0
	while idx < _motes.size():
		var m := _motes[idx]
		var msz := float(m["size"])
		var mx := fposmod(float(m["x"]) * w + _t * 8.0 * msz - px * 0.35, w_wrap) - 20.0
		var my := fposmod(float(m["y"]) * h - _t * 6.0 * msz - py * 0.35, h_wrap) - 20.0
		var twinkle := 0.45 + 0.55 * sin(_t * 2.2 + float(m["offset"]))
		var sq := maxf(2.0, roundf(msz * 1.5))
		var c: Color = m["color"]
		draw_rect(Rect2(roundf(mx), roundf(my), sq, sq), Color(c.r, c.g, c.b, float(m["alpha"]) * twinkle))
		idx += m_step
