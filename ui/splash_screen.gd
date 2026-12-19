class_name SplashScreen
extends Control
## Animated full-bleed startup splash screen transitioning seamlessly from boot_splash.png
## into the Aether Arcade Home Screen. Tap/click/press any key to skip.

signal finished

const DURATION: float = 2.4

var _elapsed: float = 0.0
var _done: bool = false
var _bg_tex: TextureRect
var _fx_layer: _SplashFx
var _title_lbl: Label
var _sub_lbl: Label
var _bar_bg: ColorRect
var _bar_fill: ColorRect
var _status_lbl: Label
var _sparks: Array[Dictionary] = []

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_seed_sparks()
	_build_ui()

func _seed_sparks() -> void:
	var pal: Array[Color] = [Color("#fbbf24"), Color("#38bdf8"), Color("#34d399"), Color("#fde68a"), Color("#c084fc")]
	for i in range(42):
		_sparks.append({
			"nx": randf(),
			"ny": randf(),
			"spd": randf_range(0.035, 0.11),
			"r": randf_range(1.4, 3.6),
			"phase": randf() * TAU,
			"col": pal[i % pal.size()],
		})

func _build_ui() -> void:
	var base := ColorRect.new()
	base.color = Color("#070914")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	AetherTheme.fill_parent(base)

	_bg_tex = TextureRect.new()
	var tex := load("res://assets/art/boot_splash.png") as Texture2D
	_bg_tex.texture = tex
	_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_tex)
	AetherTheme.fill_parent(_bg_tex)

	_fx_layer = _SplashFx.new(self)
	add_child(_fx_layer)
	AetherTheme.fill_parent(_fx_layer)

	# Bottom title + animated progress bar
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_bottom", 46)
	pad.add_theme_constant_override("margin_left", 40)
	pad.add_theme_constant_override("margin_right", 40)
	add_child(pad)
	AetherTheme.fill_parent(pad)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	pad.add_child(col)

	_title_lbl = AetherTheme.make_label("AETHER ARCADE", 38, AetherTheme.GOLD, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.96, 0.62, 0.04, 0.45))
	_title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	_title_lbl.modulate.a = 0.0
	col.add_child(_title_lbl)

	_sub_lbl = AetherTheme.make_label("CHRONICLES OF THE SHATTERED REALMS", 12, Color("#7dd3fc"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_lbl.modulate.a = 0.0
	col.add_child(_sub_lbl)

	var bar_wrap := CenterContainer.new()
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_host := Control.new()
	bar_host.custom_minimum_size = Vector2(360, 7)
	bar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.86)
	_bar_bg.size = Vector2(360, 7)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_host.add_child(_bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color("#fbbf24")
	_bar_fill.size = Vector2(0, 7)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_host.add_child(_bar_fill)
	bar_wrap.add_child(bar_host)
	col.add_child(bar_wrap)

	_status_lbl = AetherTheme.make_label("AWAKENING THE REALMS...", 10, Color("#cbd5e1"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	_status_lbl.modulate.a = 0.85
	col.add_child(_status_lbl)

func _input(event: InputEvent) -> void:
	if _done or _elapsed < 0.35:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed):
		_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(queue_free)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	var t := clampf(_elapsed / DURATION, 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - t, 3.0)

	# Seamless Ken Burns zoom starting at exact 1.0 from boot_splash.png
	if _bg_tex != null:
		_bg_tex.pivot_offset = _bg_tex.size * 0.5
		var z := lerpf(1.0, 1.08, ease_t)
		_bg_tex.scale = Vector2(z, z)

	# Smooth title & subtitle fade-in
	_title_lbl.modulate.a = clampf((_elapsed - 0.15) / 0.55, 0.0, 1.0)
	_sub_lbl.modulate.a = clampf((_elapsed - 0.38) / 0.55, 0.0, 1.0)

	# Animated progress bar + color shimmer (cyan -> gold -> emerald)
	_bar_fill.size = Vector2(roundf(360.0 * ease_t), 7.0)
	if t < 0.45:
		_bar_fill.color = Color("#38bdf8").lerp(Color("#fbbf24"), t / 0.45)
		_status_lbl.text = "AWAKENING THE REALMS..."
	elif t < 0.85:
		_bar_fill.color = Color("#fbbf24").lerp(Color("#34d399"), (t - 0.45) / 0.40)
		_status_lbl.text = "SYNCHRONIZING THE AETHER-CLOCK..."
	else:
		_bar_fill.color = Color("#fde68a")
		_status_lbl.text = "READY"

	# Drift rising sparks
	for s in _sparks:
		s["ny"] = float(s["ny"]) - float(s["spd"]) * dt
		if float(s["ny"]) < -0.04:
			s["ny"] = 1.04
			s["nx"] = randf()
	_fx_layer.queue_redraw()

	if _elapsed >= DURATION:
		_finish()

class _SplashFx extends Control:
	var owner_splash: SplashScreen
	func _init(s: SplashScreen) -> void:
		owner_splash = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var t := owner_splash._elapsed
		var c := size * 0.5
		var base_r := minf(size.x, size.y) * 0.27

		# Subtle dark bottom gradient vignette for crisp text readability
		draw_rect(Rect2(0.0, size.y * 0.66, size.x, size.y * 0.34), Color(7.0/255.0, 9.0/255.0, 20.0/255.0, 0.46))

		# Rotating glowing concentric arcane rings & ticks around center astrolabe
		var pulse := 0.55 + 0.45 * sin(t * 3.8)
		draw_arc(c, base_r * 1.18, t * 0.9, t * 0.9 + PI * 1.3, 40, Color(0.22, 0.74, 0.97, 0.28 * pulse), 2.2)
		draw_arc(c, base_r * 1.32, -t * 0.65, -t * 0.65 + PI * 1.15, 44, Color(0.98, 0.75, 0.14, 0.24 * pulse), 1.8)
		draw_arc(c, base_r * 1.46, t * 0.42 + 1.2, t * 0.42 + 3.4, 48, Color(0.20, 0.83, 0.60, 0.20 * pulse), 1.5)

		# Subtle pulsing core halo
		draw_circle(c, base_r * (0.45 + 0.08 * sin(t * 4.5)), Color(0.98, 0.82, 0.35, 0.11 * pulse))

		# Floating arcane starlight embers
		for s in owner_splash._sparks:
			var col: Color = s["col"]
			var a := (0.45 + 0.55 * sin(t * 4.2 + float(s["phase"]))) * 0.85
			var pos := Vector2(float(s["nx"]) * size.x + sin(t * 1.6 + float(s["phase"])) * 10.0, float(s["ny"]) * size.y)
			var r := float(s["r"])
			draw_circle(pos, r * 2.1, Color(col.r, col.g, col.b, a * 0.24))
			draw_circle(pos, r, Color(col.r, col.g, col.b, a))
