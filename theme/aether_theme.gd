class_name AetherTheme
extends RefCounted
## Programmatic StyleBoxFlat & Control styling factory mirroring Aether Arcade's styles.css tokens 1:1.

const BG_DEEP := Color("#070914")
const BG_PANEL := Color(15.0/255.0, 20.0/255.0, 38.0/255.0, 0.84)
const BG_HUD := Color(10.0/255.0, 15.0/255.0, 28.0/255.0, 0.92)
const BG_GLASS := Color(16.0/255.0, 22.0/255.0, 42.0/255.0, 0.90)
const BG_GLASS_HOVER := Color(28.0/255.0, 38.0/255.0, 68.0/255.0, 0.92)
const BG_MODAL := Color("#0d1224")
const BG_CARD := Color(16.0/255.0, 21.0/255.0, 40.0/255.0, 0.96)
const BG_SECTION := Color(18.0/255.0, 26.0/255.0, 46.0/255.0, 0.72)

const BORDER_SUBTLE := Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.24)
const BORDER_GLASS := Color(148.0/255.0, 163.0/255.0, 184.0/255.0, 0.30)
const BORDER_GOLD := Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.42)

const GOLD := Color("#fbbf24")
const GOLD_BRIGHT := Color("#fef08a")
const CREAM := Color("#fef3c7")
const AMBER := Color("#f59e0b")
const CYAN := Color("#38bdf8")
const EMERALD := Color("#34d399")
const VIOLET := Color("#c084fc")
const CRIMSON := Color("#fb7185")
const TEXT_MAIN := Color("#f1f5f9")
const TEXT_SEC := Color("#cbd5e1")
const TEXT_MUTED := Color("#94a3b8")

static func fill_parent(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0

static func box(bg: Color, border: Color = Color.TRANSPARENT, border_w: int = 1, radius: int = 14, pad_h: int = 14, pad_v: int = 10, shadow_a: float = 0.0, shadow_sz: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w if border.a > 0.001 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow_a > 0.001 and shadow_sz > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, shadow_a)
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0, 6)
	return sb

static func make_button(text: String, variant: String = "glass", size_kind: String = "md", accent: Color = CYAN) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE

	var pad_h := 22
	var pad_v := 11
	var fsize := 13
	var radius := 14
	match size_kind:
		"sm":
			pad_h = 14
			pad_v = 7
			fsize = 11
			radius = 10
		"lg":
			pad_h = 28
			pad_v = 14
			fsize = 14
			radius = 16
		"play":
			pad_h = 14
			pad_v = 8
			fsize = 12
			radius = 10

	btn.add_theme_font_override("font", SpriteAtlas.font_inter_extrabold)
	btn.add_theme_font_size_override("font_size", fsize)

	match variant:
		"primary":
			var normal := box(Color("#f59e0b"), Color(254.0/255.0, 240.0/255.0, 138.0/255.0, 0.78), 1, radius, pad_h, pad_v, 0.36, 16)
			normal.shadow_color = Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.34)
			var hover := box(Color("#fbbf24"), Color("#fef08a"), 1, radius, pad_h, pad_v, 0.5, 20)
			hover.shadow_color = Color(245.0/255.0, 158.0/255.0, 11.0/255.0, 0.50)
			var pressed := box(Color("#d97706"), Color("#fde68a"), 1, radius, pad_h, pad_v)
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", hover)
			btn.add_theme_stylebox_override("pressed", pressed)
			btn.add_theme_color_override("font_color", Color("#09080f"))
			btn.add_theme_color_override("font_hover_color", Color("#09080f"))
			btn.add_theme_color_override("font_pressed_color", Color("#09080f"))
		"accent":
			var bright := accent.lightened(0.14)
			var dark := accent.darkened(0.14)
			var normal := box(accent, Color(1, 1, 1, 0.45), 1, radius, pad_h, pad_v, 0.36, 14)
			normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.32)
			var hover := box(bright, Color(1, 1, 1, 0.65), 1, radius, pad_h, pad_v, 0.5, 18)
			hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.48)
			var pressed := box(dark, Color(1, 1, 1, 0.5), 1, radius, pad_h, pad_v)
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", hover)
			btn.add_theme_stylebox_override("pressed", pressed)
			btn.add_theme_color_override("font_color", Color("#050a14"))
			btn.add_theme_color_override("font_hover_color", Color("#050a14"))
			btn.add_theme_color_override("font_pressed_color", Color("#050a14"))
		"danger":
			var normal := box(Color("#e11d48"), Color(254.0/255.0, 205.0/255.0, 211.0/255.0, 0.5), 1, radius, pad_h, pad_v)
			var hover := box(Color("#fb7185"), Color("#fecdd3"), 1, radius, pad_h, pad_v)
			var pressed := box(Color("#be123c"), Color("#fda4af"), 1, radius, pad_h, pad_v)
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", hover)
			btn.add_theme_stylebox_override("pressed", pressed)
			btn.add_theme_color_override("font_color", Color.WHITE)
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
		"chip":
			var normal := box(Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.78), BORDER_SUBTLE, 1, 999, 12, 6)
			var hover := box(Color(24.0/255.0, 34.0/255.0, 62.0/255.0, 0.90), Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.5), 1, 999, 12, 6)
			btn.add_theme_font_override("font", SpriteAtlas.font_inter_bold)
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", hover)
			btn.add_theme_stylebox_override("pressed", hover)
			btn.add_theme_color_override("font_color", TEXT_SEC)
			btn.add_theme_color_override("font_hover_color", CREAM)
		"chip_active":
			var normal := box(Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.18), GOLD, 1, 999, 12, 6)
			btn.add_theme_font_override("font", SpriteAtlas.font_inter_bold)
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", normal)
			btn.add_theme_stylebox_override("pressed", normal)
			btn.add_theme_color_override("font_color", GOLD_BRIGHT)
			btn.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
		_:
			var normal := box(BG_GLASS, BORDER_GLASS, 1, radius, pad_h, pad_v, 0.35, 10)
			var hover := box(BG_GLASS_HOVER, Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.55), 1, radius, pad_h, pad_v, 0.42, 12)
			var pressed := box(Color(12.0/255.0, 16.0/255.0, 32.0/255.0, 0.96), GOLD, 1, radius, pad_h, pad_v)
			btn.add_theme_stylebox_override("normal", normal)
			btn.add_theme_stylebox_override("hover", hover)
			btn.add_theme_stylebox_override("pressed", pressed)
			btn.add_theme_color_override("font_color", TEXT_MAIN)
			btn.add_theme_color_override("font_hover_color", CREAM)
	return btn

static func make_label(text: String, size: int = 13, color: Color = TEXT_MAIN, font_kind: String = "regular", align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	match font_kind:
		"cinzel_black": lbl.add_theme_font_override("font", SpriteAtlas.font_cinzel_black)
		"cinzel_bold": lbl.add_theme_font_override("font", SpriteAtlas.font_cinzel_bold)
		"black": lbl.add_theme_font_override("font", SpriteAtlas.font_inter_black)
		"extrabold": lbl.add_theme_font_override("font", SpriteAtlas.font_inter_extrabold)
		"bold": lbl.add_theme_font_override("font", SpriteAtlas.font_inter_bold)
		"semibold": lbl.add_theme_font_override("font", SpriteAtlas.font_inter_semibold)
		_: lbl.add_theme_font_override("font", SpriteAtlas.font_inter_regular)
	return lbl

static func make_stat_bar(label_text: String, label_color: Color, fill_color: Color, track_h: int = 9) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lbl := make_label(label_text, 10, label_color, "extrabold")
	lbl.custom_minimum_size = Vector2(46, 0)
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.custom_minimum_size = Vector2(120, track_h)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := box(Color(15.0/255.0, 23.0/255.0, 42.0/255.0, 0.95), Color(1, 1, 1, 0.08), 1, 999, 0, 0)
	var fg := box(fill_color, Color.TRANSPARENT, 0, 999, 0, 0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)
	return {"row": row, "bar": bar, "label": lbl}
