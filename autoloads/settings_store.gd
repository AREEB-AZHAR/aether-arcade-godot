extends Node
## Persistent user settings, per-game keybinds, graphics quality profile, and HUD layout.

signal settings_changed

const SETTINGS_PATH: String = "user://settings.json"

const GAME_KEYBIND_DEFS: Dictionary = {
	"runeslinger": [
		{"action": "moveUp", "label": "Move Up", "default_key": "w"},
		{"action": "moveDown", "label": "Move Down", "default_key": "s"},
		{"action": "moveLeft", "label": "Move Left", "default_key": "a"},
		{"action": "moveRight", "label": "Move Right", "default_key": "d"},
		{"action": "dash", "label": "Aether Dash", "default_key": " "},
		{"action": "coreSwap", "label": "Swap Core Rune", "default_key": "1"},
		{"action": "formSwap", "label": "Swap Form Rune", "default_key": "2"},
		{"action": "catalystSwap", "label": "Swap Catalyst Rune", "default_key": "3"},
	],
	"aether-clock": [
		{"action": "moveLeft", "label": "Run Left", "default_key": "a"},
		{"action": "moveRight", "label": "Run Right", "default_key": "d"},
		{"action": "jump", "label": "Jump / Wall-Jump", "default_key": "w"},
		{"action": "drop", "label": "Drop Through Grate", "default_key": "s"},
		{"action": "rapier", "label": "Rapier Cleave", "default_key": "e"},
		{"action": "dash", "label": "Air-Dash / Phase-Shift", "default_key": "shift"},
		{"action": "rewind", "label": "Rewind Time Loop", "default_key": "r"},
	],
	"chrono-siege": [
		{"action": "moveUp", "label": "Move Up", "default_key": "w"},
		{"action": "moveDown", "label": "Move Down", "default_key": "s"},
		{"action": "moveLeft", "label": "Move Left", "default_key": "a"},
		{"action": "moveRight", "label": "Move Right", "default_key": "d"},
		{"action": "roll", "label": "Ranger Dodge-Roll", "default_key": " "},
		{"action": "recall", "label": "Yank Recall Bolt", "default_key": "e"},
		{"action": "trap", "label": "Place Spike Trap", "default_key": "q"},
	],
	"sky-forge": [
		{"action": "moveUp", "label": "Fly Up", "default_key": "w"},
		{"action": "moveDown", "label": "Fly Down", "default_key": "s"},
		{"action": "moveLeft", "label": "Fly Left", "default_key": "a"},
		{"action": "moveRight", "label": "Fly Right", "default_key": "d"},
		{"action": "boost", "label": "Afterburner Boost", "default_key": " "},
		{"action": "nova", "label": "Aether Nova", "default_key": "e"},
	],
	"abyssal-vault": [
		{"action": "moveUp", "label": "Swim Up", "default_key": "w"},
		{"action": "moveDown", "label": "Swim Down", "default_key": "s"},
		{"action": "moveLeft", "label": "Swim Left", "default_key": "a"},
		{"action": "moveRight", "label": "Swim Right", "default_key": "d"},
		{"action": "jet", "label": "Hydro-Jet Dash", "default_key": " "},
		{"action": "sonar", "label": "Sonar Depth-Charge", "default_key": "e"},
	],
	"cinder-rail": [
		{"action": "moveUp", "label": "March Up", "default_key": "w"},
		{"action": "moveDown", "label": "March Down", "default_key": "s"},
		{"action": "moveLeft", "label": "March Left", "default_key": "a"},
		{"action": "moveRight", "label": "March Right", "default_key": "d"},
		{"action": "charge", "label": "Piston Charge", "default_key": " "},
		{"action": "quake", "label": "Anvil Quake", "default_key": "e"},
	],
	"rift-blade": [
		{"action": "moveUp", "label": "Move Up", "default_key": "w"},
		{"action": "moveDown", "label": "Move Down", "default_key": "s"},
		{"action": "moveLeft", "label": "Move Left", "default_key": "a"},
		{"action": "moveRight", "label": "Move Right", "default_key": "d"},
		{"action": "step", "label": "Shadow Step", "default_key": " "},
		{"action": "parry", "label": "Katana Parry", "default_key": "e"},
	],
	"astral-survivor": [
		{"action": "moveUp", "label": "Move Up", "default_key": "w"},
		{"action": "moveDown", "label": "Move Down", "default_key": "s"},
		{"action": "moveLeft", "label": "Move Left", "default_key": "a"},
		{"action": "moveRight", "label": "Move Right", "default_key": "d"},
		{"action": "dash", "label": "Astral Dash", "default_key": " "},
	],
}

const GAME_TOUCH_DEFS: Dictionary = {
	"runeslinger": [
		{"id": "moveStick", "label": "Move Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Shoot Button", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.0},
		{"id": "dash", "label": "Dash Button", "x_pct": 0.75, "y_pct": 0.60, "scale": 1.0},
		{"id": "minimap", "label": "Island Radar Map", "x_pct": 0.08, "y_pct": 0.87, "scale": 1.0},
	],
	"aether-clock": [
		{"id": "moveStick", "label": "8-Way Move Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Shoot Button", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.0},
		{"id": "jump", "label": "Jump", "x_pct": 0.74, "y_pct": 0.82, "scale": 1.02},
		{"id": "dash", "label": "Dash / Phase", "x_pct": 0.74, "y_pct": 0.56, "scale": 0.96},
		{"id": "slash", "label": "Rapier", "x_pct": 0.625, "y_pct": 0.76, "scale": 0.92},
		{"id": "rewind", "label": "Rewind", "x_pct": 0.86, "y_pct": 0.44, "scale": 0.85},
		{"id": "minimap", "label": "Citadel Map", "x_pct": 0.11, "y_pct": 0.86, "scale": 1.0},
	],
	"chrono-siege": [
		{"id": "moveStick", "label": "Move Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Shoot Button", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.0},
		{"id": "yank", "label": "Yank Recall", "x_pct": 0.725, "y_pct": 0.77, "scale": 1.0},
		{"id": "roll", "label": "Dodge Roll", "x_pct": 0.735, "y_pct": 0.50, "scale": 0.95},
		{"id": "trap", "label": "Spike Trap", "x_pct": 0.62, "y_pct": 0.80, "scale": 0.90},
		{"id": "minimap", "label": "Valley Radar Map", "x_pct": 0.08, "y_pct": 0.87, "scale": 1.0},
	],
	"sky-forge": [
		{"id": "moveStick", "label": "Flight Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Fire Cannons", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.0},
		{"id": "boost", "label": "Afterburner", "x_pct": 0.74, "y_pct": 0.54, "scale": 0.98},
		{"id": "nova", "label": "Aether Nova", "x_pct": 0.72, "y_pct": 0.78, "scale": 1.0},
	],
	"abyssal-vault": [
		{"id": "moveStick", "label": "Dive Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Harpoon Fire", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.0},
		{"id": "jet", "label": "Hydro-Jet", "x_pct": 0.74, "y_pct": 0.54, "scale": 0.98},
		{"id": "sonar", "label": "Sonar Pulse", "x_pct": 0.72, "y_pct": 0.78, "scale": 1.0},
	],
	"cinder-rail": [
		{"id": "moveStick", "label": "Mech Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Slag Cannon", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.0},
		{"id": "charge", "label": "Piston Dash", "x_pct": 0.74, "y_pct": 0.54, "scale": 0.98},
		{"id": "quake", "label": "Anvil Quake", "x_pct": 0.72, "y_pct": 0.78, "scale": 1.0},
	],
	"rift-blade": [
		{"id": "moveStick", "label": "Move Stick", "x_pct": 0.13, "y_pct": 0.72, "scale": 1.0},
		{"id": "aimStick", "label": "Blink-Slash", "x_pct": 0.87, "y_pct": 0.72, "scale": 1.04},
		{"id": "parry", "label": "Katana Parry", "x_pct": 0.73, "y_pct": 0.78, "scale": 1.0},
		{"id": "step", "label": "Shadow Step", "x_pct": 0.74, "y_pct": 0.54, "scale": 0.94},
	],
	"astral-survivor": [
		{"id": "moveStick", "label": "Move Stick", "x_pct": 0.14, "y_pct": 0.72, "scale": 1.05},
		{"id": "dash", "label": "Astral Dash", "x_pct": 0.86, "y_pct": 0.72, "scale": 1.08},
	],
}

var player_name: String = ""
var show_enemy_range: bool = true
var show_fps_counter: bool = true
var aim_assist: bool = true
var haptics_enabled: bool = true
var sfx_enabled: bool = true
var music_enabled: bool = true
var graphics_quality: String = "auto" # auto | low | balanced | high
var parallax_motion: String = "full" # full | reduced | static
var effects_level: String = "full" # full | reduced | minimal
var screen_shake: bool = true
var ui_animations: String = "full" # full | reduced | off
var target_fps: String = "auto" # auto | 30 | 60
var mobile_control_style: String = "joystick" # joystick | dpad
var touch_controls_mode: String = "auto" # auto | on | off
var ui_scale_mode: String = "auto" # auto | 100 | 120 | 135
var touch_opacity: float = 0.86
var keybinds: Dictionary = {}
var touch_layouts: Dictionary = {}

# Runtime touch input state written by TouchControls
var touch_move: Vector2 = Vector2.ZERO
var touch_aim: Vector2 = Vector2(1, 0)
var touch_aiming: bool = false
var touch_shoot_held: bool = false

func _ready() -> void:
	_load_settings()
	call_deferred("apply_ui_scale")
	apply_target_fps()

func apply_target_fps() -> void:
	match target_fps:
		"30": Engine.max_fps = 30
		"60": Engine.max_fps = 60
		_: Engine.max_fps = 0

func should_show_touch_controls() -> bool:
	if touch_controls_mode == "on":
		return true
	if touch_controls_mode == "off":
		return false
	return is_mobile_platform()

func is_emulated_mouse(ev: InputEventMouseButton) -> bool:
	return ev.device == InputEvent.DEVICE_ID_EMULATION or is_mobile_platform()

func get_effective_ui_scale() -> float:
	match ui_scale_mode:
		"100": return 1.0
		"120": return 1.20
		"135": return 1.35
		_: return 1.30 if is_mobile_platform() else 1.0

func apply_ui_scale() -> void:
	var win := get_window()
	if win == null:
		return
	var target := get_effective_ui_scale()
	if not is_equal_approx(win.content_scale_factor, target):
		win.content_scale_factor = target

func set_touch_controls_mode(mode: String) -> void:
	var norm := mode if ["auto", "on", "off"].has(mode) else "auto"
	if touch_controls_mode == norm:
		return
	touch_controls_mode = norm
	_save_settings()

func set_ui_scale_mode(mode: String) -> void:
	var norm := mode if ["auto", "100", "120", "135"].has(mode) else "auto"
	if ui_scale_mode == norm:
		return
	ui_scale_mode = norm
	apply_ui_scale()
	_save_settings()

func is_mobile_platform() -> bool:
	var os_name := OS.get_name()
	return os_name == "Android" or os_name == "iOS"

func get_effective_tier() -> String:
	if graphics_quality == "auto":
		return "low" if is_mobile_platform() else "high"
	return graphics_quality

func get_parallax_layer_count() -> int:
	if parallax_motion == "static":
		return 0
	var tier := get_effective_tier()
	var base := 1 if tier == "low" else (2 if tier == "balanced" else 3)
	if parallax_motion == "reduced":
		return mini(base, 1)
	return base

func get_parallax_factor() -> float:
	if parallax_motion == "static":
		return 0.0
	if parallax_motion == "reduced":
		return 0.45
	return 1.0

func get_max_particles() -> int:
	var tier := get_effective_tier()
	var base := 55 if tier == "low" else (140 if tier == "balanced" else 260)
	if effects_level == "minimal":
		return mini(base, 28)
	elif effects_level == "reduced":
		return int(roundf(float(base) * 0.6))
	return base

func get_particle_scale() -> float:
	var tier := get_effective_tier()
	var base := 0.45 if tier == "low" else (0.75 if tier == "balanced" else 1.0)
	if effects_level == "minimal":
		return minf(base, 0.30)
	elif effects_level == "reduced":
		return base * 0.65
	return base

func allow_ambient_vectors() -> bool:
	if ui_animations == "off" or effects_level == "minimal":
		return false
	var tier := get_effective_tier()
	if tier == "low":
		return false
	if tier == "balanced":
		return not is_mobile_platform()
	return true

func allow_ui_animations() -> bool:
	return ui_animations != "off"

func get_minimap_interval() -> int:
	var tier := get_effective_tier()
	if tier == "low":
		return 12
	elif tier == "balanced":
		return 6
	return 3

func sanitize_player_name(raw: String) -> String:
	var s := raw.strip_edges()
	var regex := RegEx.new()
	regex.compile("[^A-Za-z0-9 _.!#()\\[\\]{}+=@$%^*:;,?/~|-]")
	s = regex.sub(s, "", true)
	var ws := RegEx.new()
	ws.compile("\\s+")
	s = ws.sub(s, " ", true).strip_edges().substr(0, 20)
	if s.length() < 2:
		return ""
	var alnum := RegEx.new()
	alnum.compile("[A-Za-z0-9]")
	if alnum.search(s) == null:
		return ""
	return s

func has_player_name() -> bool:
	return player_name.strip_edges().length() >= 2

func set_player_name(raw: String) -> String:
	var clean := sanitize_player_name(raw)
	if clean.length() < 2:
		return ""
	if player_name != clean:
		player_name = clean
		_save_settings()
	return clean

func set_show_enemy_range(val: bool) -> void:
	if show_enemy_range == val:
		return
	show_enemy_range = val
	_save_settings()

func set_show_fps_counter(val: bool) -> void:
	if show_fps_counter == val:
		return
	show_fps_counter = val
	_save_settings()

func set_aim_assist(val: bool) -> void:
	if aim_assist == val:
		return
	aim_assist = val
	_save_settings()

func set_haptics_enabled(val: bool) -> void:
	if haptics_enabled == val:
		return
	haptics_enabled = val
	_save_settings()

func set_sfx_enabled(val: bool) -> void:
	if sfx_enabled == val:
		return
	sfx_enabled = val
	_save_settings()

func set_music_enabled(val: bool) -> void:
	if music_enabled == val:
		return
	music_enabled = val
	_save_settings()

func set_graphics_quality(mode: String) -> void:
	if not ["auto", "low", "balanced", "high"].has(mode):
		return
	if graphics_quality == mode:
		return
	graphics_quality = mode
	_save_settings()

func set_parallax_motion(mode: String) -> void:
	var norm := mode if ["full", "reduced", "static"].has(mode) else "full"
	if parallax_motion == norm:
		return
	parallax_motion = norm
	_save_settings()

func set_effects_level(mode: String) -> void:
	var norm := mode if ["full", "reduced", "minimal"].has(mode) else "full"
	if effects_level == norm:
		return
	effects_level = norm
	_save_settings()

func set_screen_shake(val: bool) -> void:
	if screen_shake == val:
		return
	screen_shake = val
	_save_settings()

func set_ui_animations(mode: String) -> void:
	var norm := mode if ["full", "reduced", "off"].has(mode) else "full"
	if ui_animations == norm:
		return
	ui_animations = norm
	_save_settings()

func set_target_fps(mode: String) -> void:
	var norm := mode if ["auto", "30", "60"].has(mode) else "auto"
	if target_fps == norm:
		return
	target_fps = norm
	apply_target_fps()
	_save_settings()

func set_mobile_control_style(style: String) -> void:
	var normalized := "dpad" if style == "dpad" else "joystick"
	if mobile_control_style == normalized:
		return
	mobile_control_style = normalized
	_save_settings()

func set_touch_opacity(opacity: float) -> void:
	touch_opacity = clampf(opacity, 0.35, 1.0)
	_save_settings()

func get_keybind(game_id: String, action: String) -> String:
	if keybinds.has(game_id) and (keybinds[game_id] as Dictionary).has(action):
		return str(keybinds[game_id][action])
	var defs: Array = GAME_KEYBIND_DEFS.get(game_id, [])
	for d in defs:
		if d["action"] == action:
			return str(d["default_key"])
	return ""

func set_keybind(game_id: String, action: String, key_str: String) -> void:
	var norm := key_str.to_lower()
	var prev := get_keybind(game_id, action)
	if not keybinds.has(game_id):
		keybinds[game_id] = {}
	var gm: Dictionary = keybinds[game_id]
	var defs: Array = GAME_KEYBIND_DEFS.get(game_id, [])
	for d in defs:
		var act: String = str(d["action"])
		if act != action and get_keybind(game_id, act) == norm:
			gm[act] = prev
	gm[action] = norm
	keybinds[game_id] = gm
	_save_settings()

func reset_keybinds(game_id: String) -> void:
	keybinds.erase(game_id)
	_save_settings()

func format_key_label(key_str: String) -> String:
	var k := key_str.to_lower()
	match k:
		" ": return "SPACE"
		"shift": return "SHIFT"
		"control", "ctrl": return "CTRL"
		"alt": return "ALT"
		"arrowup", "up": return "↑"
		"arrowdown", "down": return "↓"
		"arrowleft", "left": return "←"
		"arrowright", "right": return "→"
		"enter": return "ENTER"
		"tab": return "TAB"
		_: return k.to_upper()

func key_string_to_keycode(key_str: String) -> int:
	var k := key_str.to_lower()
	match k:
		" ": return KEY_SPACE
		"shift": return KEY_SHIFT
		"control", "ctrl": return KEY_CTRL
		"alt": return KEY_ALT
		"arrowup", "up": return KEY_UP
		"arrowdown", "down": return KEY_DOWN
		"arrowleft", "left": return KEY_LEFT
		"arrowright", "right": return KEY_RIGHT
		"enter": return KEY_ENTER
		"tab": return KEY_TAB
		"escape", "esc": return KEY_ESCAPE
		_:
			if k.length() == 1:
				return OS.find_keycode_from_string(k.to_upper())
			return OS.find_keycode_from_string(k)

func keycode_to_key_string(keycode: int) -> String:
	match keycode:
		KEY_SPACE: return " "
		KEY_SHIFT: return "shift"
		KEY_CTRL: return "control"
		KEY_ALT: return "alt"
		KEY_UP: return "arrowup"
		KEY_DOWN: return "arrowdown"
		KEY_LEFT: return "arrowleft"
		KEY_RIGHT: return "arrowright"
		KEY_ENTER, KEY_KP_ENTER: return "enter"
		KEY_TAB: return "tab"
		KEY_ESCAPE: return "escape"
		_:
			return OS.get_keycode_string(keycode).to_lower()

func is_bind_pressed(game_id: String, action: String) -> bool:
	var kc := key_string_to_keycode(get_keybind(game_id, action))
	if kc != 0 and Input.is_physical_key_pressed(kc):
		return true
	return false

func get_move_vector(game_id: String) -> Vector2:
	var vx := 0.0
	var vy := 0.0
	if is_bind_pressed(game_id, "moveLeft") or Input.is_physical_key_pressed(KEY_LEFT):
		vx -= 1.0
	if is_bind_pressed(game_id, "moveRight") or Input.is_physical_key_pressed(KEY_RIGHT):
		vx += 1.0
	if game_id != "aether-clock":
		if is_bind_pressed(game_id, "moveUp") or Input.is_physical_key_pressed(KEY_UP):
			vy -= 1.0
		if is_bind_pressed(game_id, "moveDown") or Input.is_physical_key_pressed(KEY_DOWN):
			vy += 1.0
	else:
		if is_bind_pressed(game_id, "jump") or Input.is_physical_key_pressed(KEY_UP):
			vy -= 1.0
		if is_bind_pressed(game_id, "drop") or Input.is_physical_key_pressed(KEY_DOWN):
			vy += 1.0
	vx += touch_move.x
	vy += touch_move.y
	# Gamepad 0 left stick
	var joy_x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var joy_y := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if Vector2(joy_x, joy_y).length() > 0.18:
		vx += joy_x
		vy += joy_y
	var v := Vector2(vx, vy)
	if v.length() > 1.0:
		v = v.normalized()
	return v

func get_default_touch_placement(game_id: String, control_id: String) -> Dictionary:
	var defs: Array = GAME_TOUCH_DEFS.get(game_id, [])
	for d in defs:
		if d["id"] == control_id:
			return {"x_pct": float(d["x_pct"]), "y_pct": float(d["y_pct"]), "scale": float(d["scale"])}
	return {"x_pct": 0.5, "y_pct": 0.75, "scale": 1.0}

func get_touch_placement(game_id: String, control_id: String) -> Dictionary:
	if touch_layouts.has(game_id) and (touch_layouts[game_id] as Dictionary).has(control_id):
		var c: Dictionary = touch_layouts[game_id][control_id]
		return {
			"x_pct": float(c.get("x_pct", 0.5)),
			"y_pct": float(c.get("y_pct", 0.75)),
			"scale": float(c.get("scale", 1.0)),
		}
	return get_default_touch_placement(game_id, control_id)

func set_touch_layout(game_id: String, layout: Dictionary) -> void:
	touch_layouts[game_id] = layout.duplicate(true)
	_save_settings()

func reset_touch_layout(game_id: String) -> void:
	touch_layouts.erase(game_id)
	_save_settings()

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	player_name = sanitize_player_name(str(d.get("player_name", "")))
	show_enemy_range = bool(d.get("show_enemy_range", true))
	show_fps_counter = bool(d.get("show_fps_counter", true))
	aim_assist = bool(d.get("aim_assist", true))
	haptics_enabled = bool(d.get("haptics_enabled", true))
	sfx_enabled = bool(d.get("sfx_enabled", true))
	music_enabled = bool(d.get("music_enabled", true))
	var q: String = str(d.get("graphics_quality", "auto"))
	graphics_quality = q if ["auto", "low", "balanced", "high"].has(q) else "auto"
	var pm: String = str(d.get("parallax_motion", "full"))
	parallax_motion = pm if ["full", "reduced", "static"].has(pm) else "full"
	var el: String = str(d.get("effects_level", "full"))
	effects_level = el if ["full", "reduced", "minimal"].has(el) else "full"
	screen_shake = bool(d.get("screen_shake", true))
	var ua: String = str(d.get("ui_animations", "full"))
	ui_animations = ua if ["full", "reduced", "off"].has(ua) else "full"
	var tf: String = str(d.get("target_fps", "auto"))
	target_fps = tf if ["auto", "30", "60"].has(tf) else "auto"
	var mcs: String = str(d.get("mobile_control_style", "joystick"))
	mobile_control_style = "dpad" if mcs == "dpad" else "joystick"
	var tcm: String = str(d.get("touch_controls_mode", "auto"))
	touch_controls_mode = tcm if ["auto", "on", "off"].has(tcm) else "auto"
	var usm: String = str(d.get("ui_scale_mode", "auto"))
	ui_scale_mode = usm if ["auto", "100", "120", "135"].has(usm) else "auto"
	touch_opacity = clampf(float(d.get("touch_opacity", 0.86)), 0.35, 1.0)
	if typeof(d.get("keybinds")) == TYPE_DICTIONARY:
		keybinds = d["keybinds"]
	if typeof(d.get("touch_layouts")) == TYPE_DICTIONARY:
		touch_layouts = d["touch_layouts"]

func _save_settings() -> void:
	var data := {
		"player_name": player_name,
		"show_enemy_range": show_enemy_range,
		"show_fps_counter": show_fps_counter,
		"aim_assist": aim_assist,
		"haptics_enabled": haptics_enabled,
		"sfx_enabled": sfx_enabled,
		"music_enabled": music_enabled,
		"graphics_quality": graphics_quality,
		"parallax_motion": parallax_motion,
		"effects_level": effects_level,
		"screen_shake": screen_shake,
		"ui_animations": ui_animations,
		"target_fps": target_fps,
		"mobile_control_style": mobile_control_style,
		"touch_controls_mode": touch_controls_mode,
		"ui_scale_mode": ui_scale_mode,
		"touch_opacity": touch_opacity,
		"keybinds": keybinds,
		"touch_layouts": touch_layouts,
	}
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))
	settings_changed.emit()
