class_name AetherCamera
extends RefCounted
## Decoupled world-space camera matching src/engine/Camera.ts 1:1:
## virtual 720/740p scaling, aim-lead smooth follow, trauma shake, and pixel snapping.

var x: float = 0.0
var y: float = 0.0
var prev_x: float = 0.0
var prev_y: float = 0.0
var zoom: float = 1.0
var shake_trauma: float = 0.0
var offset_x: float = 0.0
var offset_y: float = 0.0
var reference_height: float = 720.0

func _init(ref_height: float = 720.0) -> void:
	reference_height = ref_height

func snap_to(nx: float, ny: float) -> void:
	x = nx
	y = ny
	prev_x = nx
	prev_y = ny
	shake_trauma = 0.0
	offset_x = 0.0
	offset_y = 0.0

func capture_prev() -> void:
	prev_x = x
	prev_y = y

func get_render_pos(alpha: float = 1.0) -> Vector2:
	return Vector2(lerpf(prev_x, x, alpha), lerpf(prev_y, y, alpha))

func add_shake(amount: float) -> void:
	if not SettingsStore.screen_shake:
		return
	shake_trauma = minf(24.0, maxf(shake_trauma, amount))

func follow(target_x: float, target_y: float, aim_x: float, aim_y: float, look_ahead: float, dt: float, damping: float = 8.0) -> void:
	prev_x = x
	prev_y = y
	var tx := target_x + aim_x * look_ahead
	var ty := target_y + aim_y * look_ahead
	var factor := minf(1.0, dt * damping)
	x += (tx - x) * factor
	y += (ty - y) * factor
	if shake_trauma > 0.05:
		offset_x = (randf() - 0.5) * 2.0 * shake_trauma
		offset_y = (randf() - 0.5) * 2.0 * shake_trauma
		shake_trauma *= pow(0.86, dt * 60.0)
	else:
		shake_trauma = 0.0
		offset_x = 0.0
		offset_y = 0.0

func compute_scale(view_size: Vector2) -> float:
	var raw := minf(view_size.y / reference_height, view_size.x / (reference_height * 1.15))
	return clampf(raw * 1.08, 0.52, 1.32) * zoom

func apply_to_transform(node: Node2D, view_size: Vector2, alpha: float = 1.0) -> float:
	var sc := compute_scale(view_size)
	var rpos := get_render_pos(alpha)
	var tx := roundf(view_size.x * 0.5 + offset_x - rpos.x * sc)
	var ty := roundf(view_size.y * 0.5 + offset_y - rpos.y * sc)
	node.position = Vector2(tx, ty)
	node.scale = Vector2(sc, sc)
	return sc

func get_visible_bounds(view_size: Vector2, padding: float = 120.0, alpha: float = 1.0) -> Rect2:
	var sc := compute_scale(view_size)
	var hw := view_size.x / (2.0 * sc) + padding
	var hh := view_size.y / (2.0 * sc) + padding
	var rpos := get_render_pos(alpha)
	return Rect2(rpos.x - hw, rpos.y - hh, hw * 2.0, hh * 2.0)

func screen_to_world(screen_pos: Vector2, view_size: Vector2) -> Vector2:
	var sc := compute_scale(view_size)
	return Vector2(
		(screen_pos.x - view_size.x * 0.5) / sc + x,
		(screen_pos.y - view_size.y * 0.5) / sc + y
	)

func world_to_screen(world_pos: Vector2, view_size: Vector2, alpha: float = 1.0) -> Vector2:
	var sc := compute_scale(view_size)
	var rpos := get_render_pos(alpha)
	return Vector2(
		(world_pos.x - rpos.x) * sc + view_size.x * 0.5 + offset_x,
		(world_pos.y - rpos.y) * sc + view_size.y * 0.5 + offset_y
	)
