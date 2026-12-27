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
const ANIM_FPS_IDLE: float = 3.8
const ANIM_FPS_MOVE: float = 10.0
const ANIM_FPS_ATTACK: float = 14.0
const _ATTACK_SEQ: Array[int] = [4, 4, 1, 0]
const SHEET_KEYS: Array[String] = [
	"hero_skyship", "enemy_skydrone", "boss_dreadnought",
	"hero_bathysphere", "enemy_kraken_drone", "enemy_angler_lurker", "boss_leviathan",
	"hero_mech", "enemy_forge_spider", "enemy_cinder_hound", "boss_colossus",
	"hero_ronin", "enemy_samurai", "enemy_slicer", "boss_shogun",
	"hero_paladin", "enemy_void_wraith", "enemy_void_charger", "enemy_void_caster", "boss_eclipse_warden",
	"subboss_crucible", "subboss_relay", "subboss_frigate",
]
var sheet_textures: Dictionary = {}

# Per-state high-res manifest & lazy per-realm cache (auto-falls back to *_sheet.png)
const STATE_MANIFEST_PATH: String = "res://assets/sprites/state_manifest.json"
const _STATE_FALLBACK_ORDER := {
	"attack2": ["attack", "idle"],
	"attack3": ["attack2", "attack", "idle"],
	"dash": ["move", "idle"],
	"hurt": ["idle"],
	"move": ["idle"],
	"attack": ["idle"],
	"idle": [],
	"death": [],
}
var state_manifest: Dictionary = {"entities": {}, "vfx": {}}
var _realm_tex_cache: Dictionary = {} # entity_key -> { state -> Texture2D }
var _vfx_tex_cache: Dictionary = {}   # vfx_key -> Texture2D
var _active_state_realm: String = ""

# Pre-allocated scratch buffers for zero-allocation live VFX rendering inside _draw()
var _vfx_flame := PackedVector2Array([
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
])
var _vfx_tri := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _vfx_diamond := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _vfx_star8 := PackedVector2Array([
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
])

func _ready() -> void:
	_load_fonts()
	_load_ui_textures()
	_load_and_bake_heroes()
	_load_and_bake_enemies()
	_load_world_art()
	_load_character_sheets()
	_load_state_manifest()
	_load_vfx_sheets()

func _load_character_sheets() -> void:
	for key in SHEET_KEYS:
		var sheet_path := "res://assets/sprites/%s_sheet.png" % key
		if ResourceLoader.exists(sheet_path):
			sheet_textures[key] = load(sheet_path) as Texture2D

func get_sheet_tex(sheet_key: String) -> Texture2D:
	return sheet_textures.get(sheet_key, null) as Texture2D

func _load_state_manifest() -> void:
	if not FileAccess.file_exists(STATE_MANIFEST_PATH):
		return
	var f := FileAccess.open(STATE_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		state_manifest = parsed
		if not state_manifest.has("entities"):
			state_manifest["entities"] = {}
		if not state_manifest.has("vfx"):
			state_manifest["vfx"] = {}

func reload_state_manifest() -> void:
	_load_state_manifest()
	_load_vfx_sheets()
	if not _active_state_realm.is_empty():
		var rid := _active_state_realm
		_active_state_realm = ""
		load_realm_sheets(rid)

func _load_vfx_sheets() -> void:
	_vfx_tex_cache.clear()
	var vfx_map: Dictionary = state_manifest.get("vfx", {})
	for vk in vfx_map.keys():
		var meta: Dictionary = vfx_map[vk]
		var p := str(meta.get("path", ""))
		if not p.is_empty() and ResourceLoader.exists(p):
			var tex := load(p) as Texture2D
			if tex != null:
				_vfx_tex_cache[str(vk)] = tex

func load_realm_sheets(realm_id: String) -> void:
	if _active_state_realm == realm_id:
		return
	_realm_tex_cache.clear()
	_active_state_realm = realm_id
	var ents: Dictionary = state_manifest.get("entities", {})
	for ek in ents.keys():
		var emeta: Dictionary = ents[ek]
		if str(emeta.get("realm", "")) != realm_id:
			continue
		var states: Dictionary = emeta.get("states", {})
		var s_cache: Dictionary = {}
		for sk in states.keys():
			var sm: Dictionary = states[sk]
			var sp := str(sm.get("path", ""))
			if not sp.is_empty() and ResourceLoader.exists(sp):
				var tex := load(sp) as Texture2D
				if tex != null:
					s_cache[str(sk)] = tex
		if not s_cache.is_empty():
			_realm_tex_cache[str(ek)] = s_cache

func unload_all_state_sheets() -> void:
	_realm_tex_cache.clear()
	_active_state_realm = ""

func has_entity_state(entity_key: String, state: String) -> bool:
	var ents: Dictionary = state_manifest.get("entities", {})
	if not ents.has(entity_key):
		return false
	var states: Dictionary = (ents[entity_key] as Dictionary).get("states", {})
	return states.has(state)

func get_entity_state_meta(entity_key: String, state: String) -> Dictionary:
	var ents: Dictionary = state_manifest.get("entities", {})
	if not ents.has(entity_key):
		return {}
	var states: Dictionary = (ents[entity_key] as Dictionary).get("states", {})
	return states.get(state, {}) as Dictionary

func get_entity_filter(entity_key: String) -> String:
	var ents: Dictionary = state_manifest.get("entities", {})
	if ents.has(entity_key):
		return str((ents[entity_key] as Dictionary).get("filter", "linear_mip"))
	return "nearest" if entity_key in ["hero_ronin", "enemy_samurai"] else "linear_mip"

func get_entity_state_duration(entity_key: String, state: String, fallback_dur: float = 0.5) -> float:
	var m := get_entity_state_meta(entity_key, state)
	if m.is_empty():
		return fallback_dur
	return maxf(0.08, float(m.get("frames", 6)) / maxf(1.0, float(m.get("fps", 12.0))))

func has_vfx_sheet(vfx_key: String) -> bool:
	return _vfx_tex_cache.has(vfx_key)

func _resolve_state_entry(entity_key: String, state: String) -> Dictionary:
	var ents: Dictionary = state_manifest.get("entities", {})
	if not ents.has(entity_key):
		return {}
	var emeta: Dictionary = ents[entity_key]
	var states: Dictionary = emeta.get("states", {})
	var try_order: Array = [state]
	var fbs: Array = _STATE_FALLBACK_ORDER.get(state, [])
	for fb in fbs:
		try_order.append(fb)
	for st in try_order:
		if not states.has(st):
			continue
		var s_cache: Dictionary = _realm_tex_cache.get(entity_key, {})
		var tex: Texture2D = s_cache.get(st, null) as Texture2D
		if tex == null:
			var sp := str((states[st] as Dictionary).get("path", ""))
			if not sp.is_empty() and ResourceLoader.exists(sp):
				tex = load(sp) as Texture2D
				if tex != null:
					s_cache[st] = tex
					_realm_tex_cache[entity_key] = s_cache
		if tex != null:
			var meta: Dictionary = states[st]
			return {"tex": tex, "meta": meta, "state": st}
	return {}

func draw_entity_state(
	ci: CanvasItem,
	entity_key: String,
	state: String,
	state_t: float,
	pos: Vector2,
	target_h: float,
	flip_x: bool = false,
	rot: float = 0.0,
	scale_xy: Vector2 = Vector2.ONE,
	modulate: Color = Color.WHITE,
	anchor_bottom: bool = false,
	base_xf: Transform2D = Transform2D.IDENTITY,
	hold_last: bool = false
) -> bool:
	var resolved := _resolve_state_entry(entity_key, state)
	if not resolved.is_empty():
		var tex: Texture2D = resolved["tex"] as Texture2D
		var m: Dictionary = resolved["meta"]
		var frames := maxi(1, int(m.get("frames", 1)))
		var cols := maxi(1, int(m.get("cols", frames)))
		var fw := float(m.get("fw", tex.get_width()))
		var fh := float(m.get("fh", tex.get_height()))
		var pad := float(m.get("pad", 0))
		var fps := maxf(1.0, float(m.get("fps", 12.0)))
		var is_loop := bool(m.get("loop", true)) and not hold_last
		var raw_idx := int(floorf(maxf(0.0, state_t) * fps))
		var f := posmod(raw_idx, frames) if is_loop else mini(raw_idx, frames - 1)
		var c_col := f % cols
		var c_row := f / cols
		var full_w := fw + pad * 2.0
		var full_h := fh + pad * 2.0
		# Inset by 0.5px inside extruded bleed padding so linear+mipmaps never seam across cells
		var inset := 0.5 if pad >= 1.0 else 0.0
		var src := Rect2(float(c_col) * full_w + pad + inset, float(c_row) * full_h + pad + inset, fw - inset * 2.0, fh - inset * 2.0)
		var dw := roundf(target_h * (fw / maxf(1.0, fh)))
		var dh := roundf(target_h)
		var top_y := -dh if anchor_bottom else -dh * 0.5
		var sx := (-scale_xy.x) if flip_x else scale_xy.x
		var draw_pos := Vector2(roundf(pos.x), roundf(pos.y)) if (is_zero_approx(rot) and base_xf == Transform2D.IDENTITY) else pos
		var local_xf := Transform2D(rot, Vector2(sx, scale_xy.y), 0.0, draw_pos)
		ci.draw_set_transform_matrix(base_xf * local_xf)
		ci.draw_texture_rect_region(tex, Rect2(-dw * 0.5, top_y, dw, dh), src, modulate)
		ci.draw_set_transform_matrix(base_xf)
		return true

	# Fallback to legacy 6x1 *_sheet.png for any unit/state not yet upgraded
	if state == "death":
		return false
	var legacy_f := 0
	match state:
		"idle":
			legacy_f = posmod(int(floorf(state_t * ANIM_FPS_IDLE)), 2)
		"move":
			legacy_f = 2 + posmod(int(floorf(state_t * ANIM_FPS_MOVE)), 2)
		"attack", "attack2", "attack3":
			legacy_f = _ATTACK_SEQ[mini(int(floorf(maxf(0.0, state_t) * ANIM_FPS_ATTACK)), _ATTACK_SEQ.size() - 1)]
		"dash", "hurt":
			legacy_f = 5
	return draw_sheet_frame_ex(ci, entity_key, pos, target_h, legacy_f, flip_x, rot, scale_xy, modulate, anchor_bottom, base_xf)

func draw_vfx_anim(
	ci: CanvasItem,
	vfx_key: String,
	pos: Vector2,
	target_h: float,
	prog: float,
	rot: float = 0.0,
	flip_x: bool = false,
	modulate: Color = Color.WHITE,
	base_xf: Transform2D = Transform2D.IDENTITY,
	origin_left: bool = false
) -> bool:
	var tex := _vfx_tex_cache.get(vfx_key, null) as Texture2D
	if tex == null:
		return false
	var vfx_map: Dictionary = state_manifest.get("vfx", {})
	var m: Dictionary = vfx_map.get(vfx_key, {})
	if m.is_empty():
		return false
	var frames := maxi(1, int(m.get("frames", 1)))
	var cols := maxi(1, int(m.get("cols", frames)))
	var fw := float(m.get("fw", tex.get_width()))
	var fh := float(m.get("fh", tex.get_height()))
	var pad := float(m.get("pad", 0))
	var f := clampi(int(floorf(clampf(prog, 0.0, 0.9999) * float(frames))), 0, frames - 1)
	var c_col := f % cols
	var c_row := f / cols
	var full_w := fw + pad * 2.0
	var full_h := fh + pad * 2.0
	var inset := 0.5 if pad >= 1.0 else 0.0
	var src := Rect2(float(c_col) * full_w + pad + inset, float(c_row) * full_h + pad + inset, fw - inset * 2.0, fh - inset * 2.0)
	var dw := target_h * (fw / maxf(1.0, fh))
	var dh := target_h
	var left_x := -dw * 0.08 if origin_left else -dw * 0.5
	var sx := -1.0 if flip_x else 1.0
	var local_xf := Transform2D(rot, Vector2(sx, 1.0), 0.0, pos)
	ci.draw_set_transform_matrix(base_xf * local_xf)
	ci.draw_texture_rect_region(tex, Rect2(left_x, -dh * 0.5, dw, dh), src, modulate)
	ci.draw_set_transform_matrix(base_xf)
	return true

func draw_explosion_vfx(ci: CanvasItem, pos: Vector2, target_size: float, prog: float, rot: float = 0.0, tint: Color = Color.WHITE, base_xf: Transform2D = Transform2D.IDENTITY) -> bool:
	return draw_vfx_anim(ci, "vfx_explosion", pos, target_size, prog, rot, false, tint, base_xf, false)

func draw_slash_arc_vfx(ci: CanvasItem, pos: Vector2, target_size: float, prog: float, rot: float = 0.0, tint: Color = Color.WHITE, base_xf: Transform2D = Transform2D.IDENTITY) -> bool:
	return draw_vfx_anim(ci, "vfx_slash_arc", pos, target_size, prog, rot, false, tint, base_xf, false)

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

func pick_sheet_frame(anim_t: float, moving: bool, atk_timer: float = 0.0, atk_dur: float = 0.24, hurt_or_dash: bool = false, idle_fps: float = ANIM_FPS_IDLE, move_fps: float = ANIM_FPS_MOVE, atk_fps: float = ANIM_FPS_ATTACK) -> int:
	if hurt_or_dash:
		return 5
	if atk_timer > 0.0:
		var elapsed := maxf(0.0, atk_dur - atk_timer)
		var step_idx := mini(int(floorf(elapsed * atk_fps)), _ATTACK_SEQ.size() - 1)
		return _ATTACK_SEQ[step_idx]
	if moving:
		return 2 + posmod(int(floorf(anim_t * move_fps)), 2)
	return posmod(int(floorf(anim_t * idle_fps)), 2)

func draw_sheet_frame_ex(ci: CanvasItem, sheet_key: String, pos: Vector2, target_h: float, frame_idx: int = 0, flip_x: bool = false, rot: float = 0.0, scale_xy: Vector2 = Vector2.ONE, modulate: Color = Color.WHITE, anchor_bottom: bool = false, base_xf: Transform2D = Transform2D.IDENTITY) -> bool:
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
	var sx := (-scale_xy.x) if flip_x else scale_xy.x
	var draw_pos := Vector2(roundf(pos.x), roundf(pos.y)) if (is_zero_approx(rot) and base_xf == Transform2D.IDENTITY) else pos
	var local_xf := Transform2D(rot, Vector2(sx, scale_xy.y), 0.0, draw_pos)
	ci.draw_set_transform_matrix(base_xf * local_xf)
	ci.draw_texture_rect_region(tex, Rect2(-dw * 0.5, top_y, dw, dh), src, modulate)
	ci.draw_set_transform_matrix(base_xf)
	return true

func draw_muzzle_plume(ci: CanvasItem, pos: Vector2, angle: float, prog: float, vfx_scale: float, outer_col: Color, mid_col: Color, core_col: Color, style: String = "fire", base_xf: Transform2D = Transform2D.IDENTITY) -> void:
	var p := clampf(prog, 0.0, 1.0)
	if p <= 0.001:
		return
	var elapsed_frac := 1.0 - p
	var vfx_key := ""
	var origin_left := false
	var vfx_h := 56.0 * vfx_scale
	match style:
		"solar":
			vfx_key = "vfx_solar_nova"; vfx_h = 88.0 * vfx_scale
		"harpoon":
			vfx_key = "vfx_harpoon_splash"; vfx_h = 62.0 * vfx_scale; origin_left = true
		"plasma":
			vfx_key = "vfx_plasma_burst"; vfx_h = 64.0 * vfx_scale
		_:
			vfx_key = "vfx_muzzle_fire"; vfx_h = 62.0 * vfx_scale; origin_left = true
	if has_vfx_sheet(vfx_key):
		var tint := Color(1.0, 1.0, 1.0, clampf(0.45 + p * 0.75, 0.0, 1.0))
		if draw_vfx_anim(ci, vfx_key, pos, vfx_h, elapsed_frac, angle, false, tint, base_xf, origin_left):
			return
	var ignite := 1.0 - p
	var stretch := (0.65 + sin(minf(1.0, ignite * 2.2) * PI * 0.5) * 0.65) * (0.45 + 0.55 * p)
	var flare_w := (0.55 + 0.70 * p) * vfx_scale
	var local_xf := Transform2D(angle, Vector2(vfx_scale, vfx_scale), 0.0, pos)
	ci.draw_set_transform_matrix(base_xf * local_xf)
	var glow_a := p * p * 0.42
	if style == "solar":
		ci.draw_circle(Vector2.ZERO, 22.0 * (1.25 - 0.35 * p), Color(outer_col.r, outer_col.g, outer_col.b, glow_a))
		var r_out := 28.0 * (0.55 + 0.65 * sin(minf(1.0, ignite * 2.0) * PI * 0.5)) * (0.45 + 0.55 * p)
		var r_in := r_out * 0.32
		for idx in range(16):
			var ang := float(idx) * (TAU / 16.0) + ignite * 0.55
			var rad := r_out if (idx % 2 == 0) else r_in
			_vfx_star8[idx] = Vector2(cos(ang) * rad, sin(ang) * rad)
		ci.draw_colored_polygon(_vfx_star8, Color(outer_col.r, outer_col.g, outer_col.b, 0.86 * p))
		var mr := r_out * 0.62
		var mi := mr * 0.38
		for idx in range(16):
			var ang2 := float(idx) * (TAU / 16.0) + 0.20 + ignite * 0.55
			var rad2 := mr if (idx % 2 == 0) else mi
			_vfx_star8[idx] = Vector2(cos(ang2) * rad2, sin(ang2) * rad2)
		ci.draw_colored_polygon(_vfx_star8, Color(mid_col.r, mid_col.g, mid_col.b, 0.94 * p))
		if p > 0.35:
			ci.draw_circle(Vector2.ZERO, 8.5 * p, Color(core_col.r, core_col.g, core_col.b, clampf((p - 0.2) * 1.3, 0.0, 1.0)))
	elif style == "harpoon":
		ci.draw_circle(Vector2(6.0, 0.0), 16.0 * (1.15 - 0.3 * p), Color(outer_col.r, outer_col.g, outer_col.b, glow_a))
		# Expanding shock ring ellipse at muzzle
		var rx := (1.0 - p) * 20.0 + 4.0
		ci.draw_arc(Vector2(rx * 0.65, 0.0), 7.0 + (1.0 - p) * 11.0, -1.25, 1.25, 12, Color(mid_col.r, mid_col.g, mid_col.b, 0.72 * p), 2.4 * p)
		# Lance cone
		_vfx_diamond[0] = Vector2(-3.0, 0.0)
		_vfx_diamond[1] = Vector2(10.0 * stretch, -9.0 * p)
		_vfx_diamond[2] = Vector2(38.0 * stretch, 0.0)
		_vfx_diamond[3] = Vector2(10.0 * stretch, 9.0 * p)
		ci.draw_colored_polygon(_vfx_diamond, Color(outer_col.r, outer_col.g, outer_col.b, 0.85 * p))
		_vfx_diamond[0] = Vector2(0.0, 0.0)
		_vfx_diamond[1] = Vector2(10.0 * stretch, -4.5 * p)
		_vfx_diamond[2] = Vector2(28.0 * stretch, 0.0)
		_vfx_diamond[3] = Vector2(10.0 * stretch, 4.5 * p)
		ci.draw_colored_polygon(_vfx_diamond, Color(mid_col.r, mid_col.g, mid_col.b, 0.96 * p))
		if p > 0.45:
			_vfx_tri[0] = Vector2(0.0, -2.2 * p)
			_vfx_tri[1] = Vector2(18.0 * p, 0.0)
			_vfx_tri[2] = Vector2(0.0, 2.2 * p)
			ci.draw_colored_polygon(_vfx_tri, Color(core_col.r, core_col.g, core_col.b, p))
	elif style == "plasma":
		ci.draw_circle(Vector2(6.0, 0.0), 17.0 * (1.2 - 0.3 * p), Color(outer_col.r, outer_col.g, outer_col.b, glow_a))
		_vfx_diamond[0] = Vector2(-4.0, 0.0)
		_vfx_diamond[1] = Vector2(8.0 * stretch, -10.5 * p)
		_vfx_diamond[2] = Vector2(30.0 * stretch, 0.0)
		_vfx_diamond[3] = Vector2(8.0 * stretch, 10.5 * p)
		ci.draw_colored_polygon(_vfx_diamond, Color(outer_col.r, outer_col.g, outer_col.b, 0.88 * p))
		# Cross flare spike
		if p > 0.42:
			var spike := 14.0 * p
			ci.draw_line(Vector2(2.0, -spike), Vector2(2.0, spike), Color(mid_col.r, mid_col.g, mid_col.b, 0.85 * p), 2.2 * p)
		_vfx_tri[0] = Vector2(-1.0, -4.8 * p)
		_vfx_tri[1] = Vector2(20.0 * stretch, 0.0)
		_vfx_tri[2] = Vector2(-1.0, 4.8 * p)
		ci.draw_colored_polygon(_vfx_tri, Color(mid_col.r, mid_col.g, mid_col.b, 0.96 * p))
		if p > 0.50:
			ci.draw_circle(Vector2(3.5, 0.0), 4.6 * p, Color(core_col.r, core_col.g, core_col.b, p))
	else:
		# Multi-stage "fire" cannon blast plume
		ci.draw_circle(Vector2(10.0 * stretch, 0.0), 21.0 * (1.25 - 0.35 * p), Color(outer_col.r, outer_col.g, outer_col.b, glow_a))
		var wf := maxf(0.45, flare_w / maxf(0.01, vfx_scale))
		_vfx_flame[0] = Vector2(-4.0, -5.5 * p)
		_vfx_flame[1] = Vector2(11.0 * stretch, -12.0 * wf)
		_vfx_flame[2] = Vector2(20.0 * stretch, -4.4 * wf)
		_vfx_flame[3] = Vector2(38.0 * stretch, 0.0)
		_vfx_flame[4] = Vector2(20.0 * stretch, 4.4 * wf)
		_vfx_flame[5] = Vector2(11.0 * stretch, 12.0 * wf)
		_vfx_flame[6] = Vector2(-4.0, 5.5 * p)
		ci.draw_colored_polygon(_vfx_flame, Color(outer_col.r, outer_col.g, outer_col.b, 0.90 * p))
		# Mid bright tongue
		_vfx_flame[0] = Vector2(-2.0, -3.2 * p)
		_vfx_flame[1] = Vector2(8.0 * stretch, -6.8 * wf)
		_vfx_flame[2] = Vector2(15.0 * stretch, -2.5 * wf)
		_vfx_flame[3] = Vector2(26.0 * stretch, 0.0)
		_vfx_flame[4] = Vector2(15.0 * stretch, 2.5 * wf)
		_vfx_flame[5] = Vector2(8.0 * stretch, 6.8 * wf)
		_vfx_flame[6] = Vector2(-2.0, 3.2 * p)
		ci.draw_colored_polygon(_vfx_flame, Color(mid_col.r, mid_col.g, mid_col.b, 0.96 * p))
		# Cross ignition flash spikes
		if p > 0.52:
			var sp := 15.0 * (p - 0.25)
			ci.draw_line(Vector2(2.0, -sp), Vector2(2.0, sp), Color(mid_col.r, mid_col.g, mid_col.b, 0.92 * p), 2.5 * p)
			_vfx_tri[0] = Vector2(0.0, -3.0 * p)
			_vfx_tri[1] = Vector2(15.0 * p, 0.0)
			_vfx_tri[2] = Vector2(0.0, 3.0 * p)
			ci.draw_colored_polygon(_vfx_tri, Color(core_col.r, core_col.g, core_col.b, p))
		# Dissipating smoke puffs at tail end of blast
		if p < 0.65:
			var sa := (1.0 - p / 0.65) * 0.34
			var drift := (0.65 - p) * 28.0
			ci.draw_circle(Vector2(16.0 + drift, -5.0), 5.0 + (0.65 - p) * 9.0, Color(0.26, 0.22, 0.24, sa))
			ci.draw_circle(Vector2(14.0 + drift * 0.85, 5.5), 4.5 + (0.65 - p) * 8.0, Color(0.32, 0.25, 0.24, sa))
	ci.draw_set_transform_matrix(base_xf)

func draw_thruster_flare(ci: CanvasItem, pos: Vector2, angle: float, length: float, width: float, now_sec: float, outer_col: Color, inner_col: Color, phase: float = 0.0, base_xf: Transform2D = Transform2D.IDENTITY) -> void:
	var flicker := 0.82 + 0.26 * sin(now_sec * 38.0 + phase) + 0.12 * cos(now_sec * 67.0 + phase * 1.7)
	var fl := length * flicker
	var fw := width * (0.90 + 0.14 * sin(now_sec * 43.0 + phase))
	var local_xf := Transform2D(angle, Vector2.ONE, 0.0, pos)
	ci.draw_set_transform_matrix(base_xf * local_xf)
	ci.draw_circle(Vector2(2.0, 0.0), fw * 1.35, Color(outer_col.r, outer_col.g, outer_col.b, 0.28))
	_vfx_tri[0] = Vector2(0.0, -fw)
	_vfx_tri[1] = Vector2(fl, 0.0)
	_vfx_tri[2] = Vector2(0.0, fw)
	ci.draw_colored_polygon(_vfx_tri, Color(outer_col.r, outer_col.g, outer_col.b, 0.82))
	_vfx_tri[0] = Vector2(0.0, -fw * 0.52)
	_vfx_tri[1] = Vector2(fl * 0.62, 0.0)
	_vfx_tri[2] = Vector2(0.0, fw * 0.52)
	ci.draw_colored_polygon(_vfx_tri, Color(inner_col.r, inner_col.g, inner_col.b, 0.96))
	ci.draw_set_transform_matrix(base_xf)

func draw_shell_spark(ci: CanvasItem, pos: Vector2, angle: float, life_frac: float, col: Color, base_xf: Transform2D = Transform2D.IDENTITY) -> void:
	var a := clampf(life_frac, 0.0, 1.0)
	var local_xf := Transform2D(angle, Vector2.ONE, 0.0, pos)
	ci.draw_set_transform_matrix(base_xf * local_xf)
	ci.draw_rect(Rect2(-3.2, -1.3, 6.4, 2.6), Color(col.r, col.g, col.b, a))
	ci.draw_rect(Rect2(-1.4, -0.8, 2.8, 1.6), Color(1.0, 1.0, 1.0, a * 0.85))
	ci.draw_set_transform_matrix(base_xf)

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
	for tile_theme in ["skyforge", "abyssal", "cinder", "riftblade", "astral"]:
		var extra_atlas := _load_raw_image("res://assets/art/tiles-%s.png" % tile_theme)
		if extra_atlas != null:
			atlas_textures[tile_theme] = ImageTexture.create_from_image(extra_atlas)
			for row in range(2):
				for col in range(8):
					var t_img := extra_atlas.get_region(Rect2i(col * TILE_SIZE, row * TILE_SIZE, TILE_SIZE, TILE_SIZE))
					tile_cache["%s:%d:%d" % [tile_theme, col, row]] = ImageTexture.create_from_image(t_img)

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
