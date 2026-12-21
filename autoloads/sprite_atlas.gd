extends Node
## Centralized nearest-neighbor pixel-art atlas, pre-baked tint sheet generator,
## and bundled Cinzel/Inter font loader matching HeroTileset, EnemyTileset & WorldArt 1:1.

const TILE_SIZE: int = 32
const HERO_FRAMES_PER_ROW: int = 6
const ENEMY_FRAMES_PER_ROW: int = 4

const HERO_FRAMES := {
	"IDLE_0": 0,
	"IDLE_1": 1,
	"RUN_0": 2,
	"RUN_1": 3,
	"ATTACK": 4,
	"DASH": 5,
}

const HERO_ROWS := {
	"vaelen": 0,
	"seraphina": 1,
	"kaelen": 2,
}

const ENEMY_ROWS := {
	"swarmer": 0,
	"cinder_knight": 1,
	"aegis_construct": 2,
	"shrine_warden": 3,
	"arch_runesmith": 4,
	"sentinel": 5,
	"automaton": 6,
	"raider": 7,
	"bulwark": 8,
	"siege_golem": 9,
}

# Fonts
var font_cinzel_bold: Font
var font_cinzel_black: Font
var font_inter_regular: Font
var font_inter_semibold: Font
var font_inter_bold: Font
var font_inter_extrabold: Font
var font_inter_black: Font

# UI textures
var icon_tex: Texture2D
var victory_conquered_tex: Texture2D

# Hero & Enemy sheets + pre-baked variants
var hero_variants: Dictionary = {}
var enemy_variants: Dictionary = {}

# Parallax layers: theme -> [far, mid, near]
var parallax_textures: Dictionary = {}

# Tile atlases: theme -> Texture2D & cached sub-tile ImageTextures
var atlas_textures: Dictionary = {}
var tile_cache: Dictionary = {}

# Horizontal 6-frame character/enemy/boss sprite sheets: sheet_key -> Texture2D
const SHEET_FRAME_COUNT: int = 6
const SHEET_KEYS: Array[String] = [
	"hero_skyship", "enemy_skydrone", "boss_dreadnought",
	"hero_bathysphere", "enemy_kraken_drone", "boss_leviathan",
	"hero_mech", "enemy_forge_spider", "boss_colossus",
	"hero_ronin", "enemy_samurai", "boss_shogun",
	"hero_paladin", "enemy_void_wraith", "boss_eclipse_warden",
]
var sheet_textures: Dictionary = {}

func _ready() -> void:
	_load_fonts()
	_load_ui_textures()
	_load_and_bake_heroes()
	_load_and_bake_enemies()
	_load_world_art()
	_load_character_sheets()

func _load_character_sheets() -> void:
	for key in SHEET_KEYS:
		var sheet_path := "res://assets/sprites/%s_sheet.png" % key
		if ResourceLoader.exists(sheet_path):
			sheet_textures[key] = load(sheet_path) as Texture2D

func get_sheet_tex(sheet_key: String) -> Texture2D:
	return sheet_textures.get(sheet_key, null) as Texture2D

func draw_sheet_frame(ci: CanvasItem, sheet_key: String, pos: Vector2, dest_size: Vector2, frame_idx: int = 0, flip_x: bool = false, modulate: Color = Color.WHITE) -> bool:
	var tex := sheet_textures.get(sheet_key, null) as Texture2D
	if tex == null:
		return false
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var is_strip := tw > th * 3.0
	var src := Rect2(0.0, 0.0, tw, th)
	if is_strip:
		var fw := tw / float(SHEET_FRAME_COUNT)
		var f := posmod(frame_idx, SHEET_FRAME_COUNT)
		src = Rect2(fw * float(f), 0.0, fw, th)
	var sx := -1.0 if flip_x else 1.0
	ci.draw_set_transform(Vector2(roundf(pos.x), roundf(pos.y)), 0.0, Vector2(sx, 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-dest_size * 0.5, dest_size), src, modulate)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

func draw_sheet_frame_h(ci: CanvasItem, sheet_key: String, pos: Vector2, target_h: float, frame_idx: int = 0, flip_x: bool = false, modulate: Color = Color.WHITE, anchor_bottom: bool = false) -> bool:
	var tex := sheet_textures.get(sheet_key, null) as Texture2D
	if tex == null:
		return false
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var is_strip := tw > th * 3.0
	var fw := (tw / float(SHEET_FRAME_COUNT)) if is_strip else tw
	var src := Rect2(fw * float(posmod(frame_idx, SHEET_FRAME_COUNT)), 0.0, fw, th) if is_strip else Rect2(0.0, 0.0, tw, th)
	var dw := roundf(target_h * (fw / maxf(1.0, th)))
	var dh := roundf(target_h)
	var top_y := -dh if anchor_bottom else -dh * 0.5
	var sx := -1.0 if flip_x else 1.0
	ci.draw_set_transform(Vector2(roundf(pos.x), roundf(pos.y)), 0.0, Vector2(sx, 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-dw * 0.5, top_y, dw, dh), src, modulate)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

func _load_fonts() -> void:
	font_cinzel_bold = load("res://assets/fonts/Cinzel-700.ttf") as Font
	font_cinzel_black = load("res://assets/fonts/Cinzel-900.ttf") as Font
	font_inter_regular = load("res://assets/fonts/Inter-400.ttf") as Font
	font_inter_semibold = load("res://assets/fonts/Inter-600.ttf") as Font
	font_inter_bold = load("res://assets/fonts/Inter-700.ttf") as Font
	font_inter_extrabold = load("res://assets/fonts/Inter-800.ttf") as Font
	font_inter_black = load("res://assets/fonts/Inter-900.ttf") as Font

func _load_ui_textures() -> void:
	icon_tex = load("res://assets/art/icon.svg") as Texture2D
	victory_conquered_tex = load("res://assets/art/victory-conquered.png") as Texture2D

func _load_raw_image(path: String) -> Image:
	var tex := load(path) as Texture2D
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			img.convert(Image.FORMAT_RGBA8)
			return img
	var raw := Image.load_from_file(ProjectSettings.globalize_path(path))
	if raw != null and not raw.is_empty():
		raw.convert(Image.FORMAT_RGBA8)
		return raw
	return null

func _bake_source_in(src: Image, color: Color) -> ImageTexture:
	var out := src.duplicate() as Image
	var w := out.get_width()
	var h := out.get_height()
	for y in range(h):
		for x in range(w):
			var px := out.get_pixel(x, y)
			if px.a > 0.004:
				out.set_pixel(x, y, Color(color.r, color.g, color.b, px.a))
	return ImageTexture.create_from_image(out)

func _bake_source_atop(src: Image, color: Color, alpha: float) -> ImageTexture:
	var out := src.duplicate() as Image
	var w := out.get_width()
	var h := out.get_height()
	for y in range(h):
		for x in range(w):
			var px := out.get_pixel(x, y)
			if px.a > 0.004:
				var r := lerpf(px.r, color.r, alpha)
				var g := lerpf(px.g, color.g, alpha)
				var b := lerpf(px.b, color.b, alpha)
				out.set_pixel(x, y, Color(r, g, b, px.a))
	return ImageTexture.create_from_image(out)

func _load_and_bake_heroes() -> void:
	var img := _load_raw_image("res://assets/art/heroes-tileset.png")
	if img == null:
		return
	hero_variants["normal"] = ImageTexture.create_from_image(img)
	hero_variants["flash"] = _bake_source_in(img, Color("#ffffff"))
	hero_variants["phase"] = _bake_source_atop(img, Color("#c084fc"), 0.62)
	hero_variants["ghost_cyan"] = _bake_source_in(img, Color("#38bdf8"))
	hero_variants["ghost_gold"] = _bake_source_in(img, Color("#fbbf24"))
	hero_variants["ghost_emerald"] = _bake_source_in(img, Color("#34d399"))
	hero_variants["ghost_violet"] = _bake_source_in(img, Color("#c084fc"))

func _load_and_bake_enemies() -> void:
	var img := _load_raw_image("res://assets/art/enemies-tileset.png")
	if img == null:
		return
	enemy_variants["normal"] = ImageTexture.create_from_image(img)
	enemy_variants["flash"] = _bake_source_in(img, Color("#ffffff"))
	enemy_variants["chill"] = _bake_source_atop(img, Color("#7dd3fc"), 0.55)

func _load_world_art() -> void:
	for theme_name in ["runeslinger", "citadel", "siege"]:
		var far_tex := load("res://assets/art/bg-%s-far.png" % theme_name) as Texture2D
		var mid_tex := load("res://assets/art/bg-%s-mid.png" % theme_name) as Texture2D
		var near_tex := load("res://assets/art/bg-%s-near.png" % theme_name) as Texture2D
		parallax_textures[theme_name] = [far_tex, mid_tex, near_tex]

		var atlas_img := _load_raw_image("res://assets/art/tiles-%s.png" % theme_name)
		if atlas_img != null:
			atlas_textures[theme_name] = ImageTexture.create_from_image(atlas_img)
			for row in range(2):
				for col in range(8):
					var tile_img := atlas_img.get_region(Rect2i(col * TILE_SIZE, row * TILE_SIZE, TILE_SIZE, TILE_SIZE))
					var key := "%s:%d:%d" % [theme_name, col, row]
					tile_cache[key] = ImageTexture.create_from_image(tile_img)
	for extra_theme in ["skyforge", "abyssal", "cinder", "riftblade", "astral"]:
		var f_tex := load("res://assets/art/bg_%s_far.png" % extra_theme) as Texture2D
		var m_tex := load("res://assets/art/bg_%s_mid.png" % extra_theme) as Texture2D
		var n_tex := load("res://assets/art/bg_%s_near.png" % extra_theme) as Texture2D
		parallax_textures[extra_theme] = [f_tex, m_tex, n_tex]

func draw_parallax_backdrop(ci: CanvasItem, view_size: Vector2, cam_x: float, cam_y: float, theme_key: String, now_sec: float, fallback_col: Color) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, view_size), fallback_col)
	var layers_arr: Array = parallax_textures.get(theme_key, [])
	if layers_arr.is_empty():
		return
	var max_l := SettingsStore.get_parallax_layer_count()
	var pfac := SettingsStore.get_parallax_factor()
	var depths := [0.06, 0.16, 0.30]
	var drifts := [6.0, 14.0, 26.0]
	var count := 1 if max_l <= 0 else mini(max_l, layers_arr.size())
	for i in range(count):
		var tex: Texture2D = layers_arr[i] as Texture2D
		if tex == null:
			continue
		var d: float = float(depths[i]) * pfac
		var drift: float = float(drifts[i]) * pfac * now_sec
		var tw := maxf(view_size.x, 640.0)
		var th := view_size.y
		if i == 0:
			# Crisp mirror-wrapped ping-pong tile so AI pixel art has zero seam & zero blur!
			var span := tw * 2.0
			var ox := -fposmod(cam_x * d + drift * 0.5, span)
			var oy := clampf(-cam_y * d * 0.20, -24.0, 24.0)
			ci.draw_texture_rect(tex, Rect2(ox, oy, tw, th), false)
			ci.draw_set_transform(Vector2(ox + tw * 2.0, oy), 0.0, Vector2(-1.0, 1.0))
			ci.draw_texture_rect(tex, Rect2(0.0, 0.0, tw, th), false)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			ci.draw_texture_rect(tex, Rect2(ox + span, oy, tw, th), false)
		else:
			var ox := -fposmod(cam_x * d + drift, tw)
			var oy := clampf(-cam_y * d * 0.25, -36.0, 36.0)
			ci.draw_texture_rect(tex, Rect2(ox, oy, tw, th), false)
			ci.draw_texture_rect(tex, Rect2(ox + tw, oy, tw, th), false)

func get_tile_tex(atlas_key: String, col: int, row: int) -> Texture2D:
	return tile_cache.get("%s:%d:%d" % [atlas_key, col, row], null) as Texture2D

func get_loading_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	return load(path) as Texture2D

func draw_hero(ci: CanvasItem, hero_key: String, pos: Vector2, size: float, frame: int, flip_x: bool = false, scale_xy: Vector2 = Vector2.ONE, alpha: float = 1.0, variant: String = "normal") -> bool:
	var tex: Texture2D = hero_variants.get(variant, hero_variants.get("normal", null))
	if tex == null or not HERO_ROWS.has(hero_key):
		return false
	var row: int = HERO_ROWS[hero_key]
	var f: int = posmod(frame, HERO_FRAMES_PER_ROW)
	var src := Rect2(f * TILE_SIZE, row * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	var sx: float = scale_xy.x * (-1.0 if flip_x else 1.0)
	var sy: float = scale_xy.y
	var draw_size := roundf(size)
	var half := floorf(draw_size * 0.5)
	ci.draw_set_transform(Vector2(roundf(pos.x), roundf(pos.y)), 0.0, Vector2(sx, sy))
	ci.draw_texture_rect_region(tex, Rect2(-half, -half, draw_size, draw_size), src, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

func draw_enemy(ci: CanvasItem, enemy_key: String, pos: Vector2, size: float, time_sec: float, fps: float = 6.5, phase_offset: float = 0.0, flip_x: bool = false, hit_flash: bool = false, chilled: bool = false) -> bool:
	var v_key := "flash" if hit_flash else ("chill" if chilled else "normal")
	var tex: Texture2D = enemy_variants.get(v_key, enemy_variants.get("normal", null))
	if tex == null or not ENEMY_ROWS.has(enemy_key):
		return false
	var row: int = ENEMY_ROWS[enemy_key]
	var f: int = posmod(int(floorf(time_sec * fps + phase_offset)), ENEMY_FRAMES_PER_ROW)
	var src := Rect2(f * TILE_SIZE, row * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	var draw_size := roundf(size)
	var half := floorf(draw_size * 0.5)
	ci.draw_set_transform(Vector2(roundf(pos.x), roundf(pos.y)), 0.0, Vector2(-1.0 if flip_x else 1.0, 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-half, -half, draw_size, draw_size), src, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

func draw_tile(ci: CanvasItem, atlas_key: String, col: int, row: int, dest: Rect2, modulate: Color = Color.WHITE) -> bool:
	var tex: Texture2D = atlas_textures.get(atlas_key, null)
	if tex == null:
		return false
	var src := Rect2(col * TILE_SIZE, row * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	ci.draw_texture_rect_region(tex, dest, src, modulate)
	return true

func draw_tiled_rect(ci: CanvasItem, atlas_key: String, col: int, row: int, rect: Rect2, tile_draw_size: float = 32.0, modulate: Color = Color.WHITE) -> bool:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var tile_tex := get_tile_tex(atlas_key, col, row)
	if tile_tex == null:
		return false
	var step := maxf(8.0, roundf(tile_draw_size))
	# Single GPU draw call using hardware UV repeat (TEXTURE_REPEAT_ENABLED on _WorldDraw)
	if is_equal_approx(step, float(TILE_SIZE)):
		ci.draw_texture_rect(tile_tex, rect, true, modulate)
		return true
	var u0 := 0.0
	var v0 := 0.0
	var u1 := rect.size.x / step
	var v1 := rect.size.y / step
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.position.x + rect.size.x, rect.position.y),
		rect.position + rect.size,
		Vector2(rect.position.x, rect.position.y + rect.size.y),
	])
	var uvs := PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
	var cols := PackedColorArray([modulate, modulate, modulate, modulate])
	ci.draw_polygon(pts, cols, uvs, tile_tex)
	return true

func draw_tiled_wall(ci: CanvasItem, atlas_key: String, rect: Rect2, body_tile: Vector2i, cap_tile: Vector2i = Vector2i(-1, -1), tile_draw_size: float = 32.0, modulate: Color = Color.WHITE) -> bool:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var step := maxf(8.0, roundf(tile_draw_size))
	if cap_tile.x >= 0:
		var cap_h := minf(step, rect.size.y)
		draw_tiled_rect(ci, atlas_key, cap_tile.x, cap_tile.y, Rect2(rect.position.x, rect.position.y, rect.size.x, cap_h), step, modulate)
		var body_h := rect.size.y - cap_h
		if body_h > 0.0:
			draw_tiled_rect(ci, atlas_key, body_tile.x, body_tile.y, Rect2(rect.position.x, rect.position.y + cap_h, rect.size.x, body_h), step, modulate)
		return true
	return draw_tiled_rect(ci, atlas_key, body_tile.x, body_tile.y, rect, step, modulate)
