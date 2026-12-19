class_name SplashScreen
extends Control
## Animated full-bleed startup loading screen (no static icon splash).
## Renders a sleek cosmic observatory backdrop, rotating arcane gears,
## rising starlight sparks, and a live loading progress bar before entering the Hub.
## Tap/click/press any key after 0.35s to skip.

signal finished

const DURATION: float = 2.0

var _elapsed: float = 0.0
var _done: bool = false
var _fx_layer: _SplashFx
var _title_lbl: Label
var _sub_lbl: Label
var _bar_bg: ColorRect
var _bar_fill: ColorRect
var _status_lbl: Label
var _pct_lbl: Label
var _sparks: Array[Dictionary] = []

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_seed_sparks()
	_build_ui()

func _seed_sparks() -> void:
	var pal: Array[Color] = [Color("#fbbf24"), Color("#38bdf8"), Color("#34d399"), Color("#fde68a"), Color("#c084fc")]
	var count := 28 if SettingsStore.is_mobile_platform() else 44
	for i in range(count):
		_sparks.append({
			"nx": randf(),
			"ny": randf(),
			"spd": randf_range(0.04, 0.12),
			"r": randf_range(1.4, 3.4),
			"phase": randf() * TAU,
			"col": pal[i % pal.size()],
		})

func _build_ui() -> void:
	var base := ColorRect.new()
	base.color = Color("#070914")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	AetherTheme.fill_parent(base)

	_fx_layer = _SplashFx.new(self)
	add_child(_fx_layer)
	AetherTheme.fill_parent(_fx_layer)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	AetherTheme.fill_parent(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	var pill_wrap := CenterContainer.new()
	pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.85), Color(0.98, 0.75, 0.14, 0.55), 1, 999, 14, 4))
	pill.add_child(AetherTheme.make_label("ARCANE STEAMPUNK COLLECTION", 10, Color("#fde68a"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER))
	pill_wrap.add_child(pill)
	col.add_child(pill_wrap)

	_title_lbl = AetherTheme.make_label("AETHER ARCADE", 42, AetherTheme.GOLD, "cinzel_black", HORIZONTAL_ALIGNMENT_CENTER)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.96, 0.62, 0.04, 0.45))
	_title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	_title_lbl.modulate.a = 0.0
	col.add_child(_title_lbl)

	_sub_lbl = AetherTheme.make_label("CHRONICLES OF THE SHATTERED REALMS", 12, Color("#7dd3fc"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_lbl.modulate.a = 0.0
	col.add_child(_sub_lbl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	var bar_wrap := CenterContainer.new()
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_host := Control.new()
	bar_host.custom_minimum_size = Vector2(340, 8)
	bar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.90)
	_bar_bg.size = Vector2(340, 8)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_host.add_child(_bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color("#38bdf8")
	_bar_fill.size = Vector2(0, 8)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_host.add_child(_bar_fill)
	bar_wrap.add_child(bar_host)
	col.add_child(bar_wrap)

	var status_row := HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_theme_constant_override("separation", 12)
	_status_lbl = AetherTheme.make_label("AWAKENING THE REALMS...", 10, Color("#cbd5e1"), "extrabold", HORIZONTAL_ALIGNMENT_CENTER)
	_pct_lbl = AetherTheme.make_label("0%", 10, AetherTheme.GOLD, "black", HORIZONTAL_ALIGNMENT_CENTER)
	status_row.add_child(_status_lbl)
	status_row.add_child(_pct_lbl)
	col.add_child(status_row)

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
	tw.tween_property(self, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(queue_free)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	var t := clampf(_elapsed / DURATION, 0.0, 1.0)
	var ease_t := 1.0 - pow(1.0 - t, 3.0)

	_title_lbl.modulate.a = clampf((_elapsed - 0.08) / 0.45, 0.0, 1.0)
	_sub_lbl.modulate.a = clampf((_elapsed - 0.25) / 0.45, 0.0, 1.0)

	_bar_fill.size = Vector2(roundf(340.0 * ease_t), 8.0)
	_pct_lbl.text = "%d%%" % int(roundf(ease_t * 100.0))
	if t < 0.42:
		_bar_fill.color = Color("#38bdf8").lerp(Color("#fbbf24"), t / 0.42)
		_status_lbl.text = "AWAKENING THE REALMS..."
	elif t < 0.84:
		_bar_fill.color = Color("#fbbf24").lerp(Color("#34d399"), (t - 0.42) / 0.42)
		_status_lbl.text = "SYNCHRONIZING THE AETHER-CLOCK..."
	else:
		_bar_fill.color = Color("#fde68a")
		_status_lbl.text = "READY"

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
		var base_r := minf(size.x, size.y) * 0.36
		var pulse := 0.55 + 0.45 * sin(t * 3.4)

		# Deep cosmic nebula halos
		draw_circle(Vector2(size.x * 0.22, size.y * 0.25), base_r * 1.15, Color(0.96, 0.62, 0.04, 0.055))
		draw_circle(Vector2(size.x * 0.78, size.y * 0.30), base_r * 1.25, Color(0.22, 0.74, 0.97, 0.065))
		draw_circle(Vector2(size.x * 0.50, size.y * 0.85), base_r * 1.10, Color(0.06, 0.73, 0.51, 0.055))

		# Subtle rotating clockwork gears in the backdrop
		WorldArtRenderer.draw_clockwork_gear(self, size.x * 0.14, size.y * 0.22, 110.0, 14, t * 0.14, Color(0.96, 0.62, 0.04, 0.10))
		WorldArtRenderer.draw_clockwork_gear(self, size.x * 0.86, size.y * 0.76, 128.0, 16, -t * 0.11, Color(0.22, 0.74, 0.97, 0.09))

		# Concentric arcane astrolabe rings behind the title
		draw_arc(c, base_r * 0.92, t * 0.7, t * 0.7 + PI * 1.35, 44, Color(0.22, 0.74, 0.97, 0.24 * pulse), 2.0)
		draw_arc(c, base_r * 1.06, -t * 0.5, -t * 0.5 + PI * 1.2, 48, Color(0.98, 0.75, 0.14, 0.22 * pulse), 1.8)
		draw_arc(c, base_r * 1.20, t * 0.35 + 1.0, t * 0.35 + 3.2, 52, Color(0.20, 0.83, 0.60, 0.18 * pulse), 1.5)

		# Floating arcane starlight embers
		for s in owner_splash._sparks:
			var col: Color = s["col"]
			var a := (0.45 + 0.55 * sin(t * 4.0 + float(s["phase"]))) * 0.85
			var pos := Vector2(float(s["nx"]) * size.x + sin(t * 1.5 + float(s["phase"])) * 10.0, float(s["ny"]) * size.y)
			var r := float(s["r"])
			draw_circle(pos, r * 2.0, Color(col.r, col.g, col.b, a * 0.22))
			draw_circle(pos, r, Color(col.r, col.g, col.b, a))
