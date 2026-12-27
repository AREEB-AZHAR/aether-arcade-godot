class_name TouchScroller
extends Node
## Buttery-smooth 1-finger touch & inertial momentum scroller for Godot 4 ScrollContainers.
## Fixes mobile double-tap-hold-drag by intercepting ScreenTouch/ScreenDrag before child Buttons
## eat the gesture, cancelling accidental button taps once dragged > 8px, and gliding with inertia.

var scroll: ScrollContainer = null
var horizontal: bool = false

var _touch_id: int = -1
var _start_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _last_time_ms: int = 0
var _dragging: bool = false
var _vel: float = 0.0
var _accum: float = 0.0
var _mouse_down: bool = false
var _suppress_emu_until_ms: int = 0

const DRAG_THRESHOLD: float = 8.0

static func attach(target: ScrollContainer, is_horizontal: bool = false) -> TouchScroller:
	if target == null:
		return null
	if target.has_meta("_touch_scroller"):
		var prev := target.get_meta("_touch_scroller") as TouchScroller
		if is_instance_valid(prev):
			prev.horizontal = is_horizontal
			return prev
	var ts := TouchScroller.new()
	ts.scroll = target
	ts.horizontal = is_horizontal
	target.scroll_deadzone = 12
	target.follow_focus = false
	target.set_meta("_touch_scroller", ts)
	var parent_n := target.get_parent()
	if parent_n != null:
		parent_n.add_child(ts)
		target.tree_exiting.connect(func() -> void:
			if is_instance_valid(ts):
				ts.queue_free()
		)
	else:
		target.add_child(ts)
	return ts

func _ready() -> void:
	set_process(false)

func _is_point_inside(pos: Vector2) -> bool:
	if scroll == null or not scroll.is_visible_in_tree():
		return false
	var local_p := scroll.get_global_transform_with_canvas().affine_inverse() * pos
	return Rect2(Vector2.ZERO, scroll.size).has_point(local_p)

func _cancel_pressed_buttons(node: Node) -> void:
	if node is BaseButton:
		var bb := node as BaseButton
		if bb.is_pressed() and not bb.toggle_mode:
			bb.button_pressed = false
		bb.release_focus()
	for ch in node.get_children():
		_cancel_pressed_buttons(ch)

func _apply_scroll_delta(delta_px: float) -> void:
	if scroll == null:
		return
	var max_v := 0.0
	if horizontal:
		var hbar := scroll.get_h_scroll_bar()
		if hbar != null and hbar.max_value > hbar.page:
			max_v = hbar.max_value - hbar.page
		for ch in scroll.get_children():
			if ch is Control:
				var cc := ch as Control
				max_v = maxf(max_v, maxf(cc.size.x, cc.get_combined_minimum_size().x) - scroll.size.x)
		scroll.scroll_horizontal = int(clampf(float(scroll.scroll_horizontal) + delta_px, 0.0, maxf(0.0, max_v)))
	else:
		var vbar := scroll.get_v_scroll_bar()
		if vbar != null and vbar.max_value > vbar.page:
			max_v = vbar.max_value - vbar.page
		for ch in scroll.get_children():
			if ch is Control:
				var cc := ch as Control
				max_v = maxf(max_v, maxf(cc.size.y, cc.get_combined_minimum_size().y) - scroll.size.y)
		scroll.scroll_vertical = int(clampf(float(scroll.scroll_vertical) + delta_px, 0.0, maxf(0.0, max_v)))

func _input(event: InputEvent) -> void:
	if scroll == null or not scroll.is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if _touch_id == -1 and _is_point_inside(te.position):
				_touch_id = te.index
				_start_pos = te.position
				_last_pos = te.position
				_last_time_ms = Time.get_ticks_msec()
				_dragging = false
				_vel = 0.0
				_accum = 0.0
				set_process(false)
		elif te.index == _touch_id:
			var was_dragging := _dragging
			_touch_id = -1
			_dragging = false
			if was_dragging:
				_suppress_emu_until_ms = Time.get_ticks_msec() + 200
				get_viewport().set_input_as_handled()
				if absf(_vel) > 25.0:
					set_process(true)

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index != _touch_id:
			return
		var total := de.position - _start_pos
		var axis_total := absf(total.x) if horizontal else absf(total.y)
		var cross_total := absf(total.y) if horizontal else absf(total.x)
		if not _dragging:
			if axis_total >= DRAG_THRESHOLD and axis_total >= cross_total * 0.65:
				_dragging = true
				_suppress_emu_until_ms = Time.get_ticks_msec() + 250
				_cancel_pressed_buttons(scroll)
			else:
				return
		var step := (de.position.x - _last_pos.x) if horizontal else (de.position.y - _last_pos.y)
		var now_ms := Time.get_ticks_msec()
		var dt := maxf(0.008, float(now_ms - _last_time_ms) / 1000.0)
		_last_pos = de.position
		_last_time_ms = now_ms
		_suppress_emu_until_ms = now_ms + 200
		_apply_scroll_delta(-step)
		_vel = lerpf(_vel, clampf(-step / dt, -2600.0, 2600.0), 0.45)
		get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			if _dragging or Time.get_ticks_msec() < _suppress_emu_until_ms:
				get_viewport().set_input_as_handled()
			return
		if horizontal and mb.pressed and _is_point_inside(mb.position):
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
				_vel = clampf(_vel + 620.0, -1800.0, 1800.0)
				set_process(true)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT:
				_vel = clampf(_vel - 620.0, -1800.0, 1800.0)
				set_process(true)
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _is_point_inside(mb.position):
				_mouse_down = true
				_start_pos = mb.position
				_last_pos = mb.position
				_last_time_ms = Time.get_ticks_msec()
				_dragging = false
				_vel = 0.0
				set_process(false)
			elif not mb.pressed and _mouse_down:
				var was_drag := _dragging
				_mouse_down = false
				_dragging = false
				if was_drag:
					get_viewport().set_input_as_handled()
					if absf(_vel) > 25.0:
						set_process(true)

	elif event is InputEventMouseMotion and _mouse_down:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			if _dragging or Time.get_ticks_msec() < _suppress_emu_until_ms:
				get_viewport().set_input_as_handled()
			return
		var total := mm.position - _start_pos
		var axis_total := absf(total.x) if horizontal else absf(total.y)
		if not _dragging:
			if axis_total >= DRAG_THRESHOLD + 2.0:
				_dragging = true
				_cancel_pressed_buttons(scroll)
			else:
				return
		var step := (mm.position.x - _last_pos.x) if horizontal else (mm.position.y - _last_pos.y)
		var now_ms := Time.get_ticks_msec()
		var dt := maxf(0.008, float(now_ms - _last_time_ms) / 1000.0)
		_last_pos = mm.position
		_last_time_ms = now_ms
		_apply_scroll_delta(-step)
		_vel = lerpf(_vel, clampf(-step / dt, -2400.0, 2400.0), 0.4)
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if scroll == null or not scroll.is_visible_in_tree():
		_vel = 0.0
		set_process(false)
		return
	var step := _vel * delta
	_accum += step
	var whole := int(roundf(_accum))
	if whole != 0:
		_accum -= float(whole)
		var prev := scroll.scroll_horizontal if horizontal else scroll.scroll_vertical
		_apply_scroll_delta(float(whole))
		var curr := scroll.scroll_horizontal if horizontal else scroll.scroll_vertical
		if curr == prev:
			_vel = 0.0
			_accum = 0.0
			set_process(false)
			return
	_vel *= exp(-7.5 * delta)
	if absf(_vel) < 10.0:
		_vel = 0.0
		_accum = 0.0
		set_process(false)
