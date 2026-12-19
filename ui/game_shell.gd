class_name GameShell
extends Node
## Unified In-Game Shell hosting the active realm scene, top-right controls bar,
## live FPS badge, Pause modal, Settings modal, LoadingScreen, and VictoryOverlay.
## Layout & styling live in res://ui/game_shell.tscn; binds via %UniqueName.

signal exit_to_menu
signal open_leaderboard(game_id: String)

var game_id: String = "runeslinger"
var _meta: Dictionary = {}
var _realm_node: Node = null
var _paused: bool = false
var _active_overlay: Control = null
var _touch_controls: TouchControls = null
var _fps_accum: float = 0.0
var _fps_frames: int = 0

@onready var _ui_layer: CanvasLayer = %UILayer
@onready var _controls_bar: HBoxContainer = get_node_or_null("UILayer/ControlsBar") as HBoxContainer
@onready var _shell_settings_btn: Button = %ShellSettingsButton
@onready var _pause_btn: Button = %PauseButton
@onready var _menu_btn: Button = %MenuButton
@onready var _fps_badge: PanelContainer = %FpsBadge
@onready var _fps_label: Label = %FpsLabel
@onready var _pause_modal: ColorRect = %PauseModal
@onready var _pause_card: PanelContainer = %PauseCard
@onready var _pause_title: Label = %PauseTitle
@onready var _pause_subtitle: Label = %PauseSubtitle
@onready var _controls_grid: GridContainer = %ControlsGrid
@onready var _resume_btn: Button = %ResumeButton
@onready var _pause_settings_btn: Button = %PauseSettingsButton
@onready var _restart_btn: Button = %RestartButton
@onready var _exit_btn: Button = %ExitButton

func _ready() -> void:
	_meta = GameRegistry.find_game_by_id(game_id)
	SaveStore.mark_played(game_id)
	_wire_shell_ui()
	_mount_realm()
	_mount_touch_controls()
	_show_loading_screen()
	SettingsStore.settings_changed.connect(_sync_fps_visibility)

func _mount_touch_controls() -> void:
	_touch_controls = TouchControls.new()
	_touch_controls.game_id = game_id
	_touch_controls.visible = false
	_touch_controls.action_triggered.connect(func(act: String, pressed: bool) -> void:
		if _realm_node != null and _realm_node.has_method("handle_touch_action"):
			_realm_node.call("handle_touch_action", act, pressed)
	)
	_ui_layer.add_child(_touch_controls)
	_ui_layer.move_child(_touch_controls, 0)

func _wire_shell_ui() -> void:
	var accent: Color = _meta.get("accent_color", AetherTheme.GOLD)
	# Settings and Menu live inside the Pause modal — keep only a clean Pause button during active gameplay
	_shell_settings_btn.visible = false
	_menu_btn.visible = false
	if _controls_bar != null:
		_controls_bar.visible = false
	_shell_settings_btn.pressed.connect(_open_settings)
	_pause_btn.pressed.connect(func() -> void: _set_paused(not _paused))
	_menu_btn.pressed.connect(func() -> void: exit_to_menu.emit())
	_resume_btn.pressed.connect(func() -> void: _set_paused(false))
	_pause_settings_btn.pressed.connect(_open_settings)
	_restart_btn.pressed.connect(func() -> void:
		_set_paused(false)
		if _realm_node != null and _realm_node.has_method("restart_run"):
			_realm_node.call("restart_run")
	)
	_exit_btn.pressed.connect(func() -> void: exit_to_menu.emit())

	_pause_card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, accent, 1, 22, 28, 24, 0.85, 32))
	_pause_title.add_theme_color_override("font_color", accent)
	_pause_subtitle.text = "%s — %s (%s)" % [str(_meta.get("title", "")), str(_meta.get("hero_name", "")), str(_meta.get("hero_role", ""))]

	for c in _controls_grid.get_children():
		c.queue_free()
	if SettingsStore.is_mobile_platform():
		_controls_grid.visible = false
	else:
		_controls_grid.visible = true
		var defs: Array = SettingsStore.GAME_KEYBIND_DEFS.get(game_id, [])
		for i in range(mini(6, defs.size())):
			var d: Dictionary = defs[i]
			var item := PanelContainer.new()
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			item.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_SECTION, Color(1, 1, 1, 0.08), 1, 10, 10, 8))
			var iv := VBoxContainer.new()
			iv.add_child(AetherTheme.make_label(SettingsStore.format_key_label(SettingsStore.get_keybind(game_id, str(d["action"]))), 12, accent, "black", HORIZONTAL_ALIGNMENT_CENTER))
			iv.add_child(AetherTheme.make_label(str(d["label"]), 11, AetherTheme.TEXT_SEC, "regular", HORIZONTAL_ALIGNMENT_CENTER))
			item.add_child(iv)
			_controls_grid.add_child(item)

	_sync_fps_visibility()

func _mount_realm() -> void:
	var scene_path: String = str(_meta.get("scene_path", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		var err := AetherTheme.make_label("Realm scene not yet built: " + scene_path, 16, AetherTheme.CRIMSON, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		err.set_anchors_preset(Control.PRESET_CENTER)
		_ui_layer.add_child(err)
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	_realm_node = packed.instantiate()
	add_child(_realm_node)
	move_child(_realm_node, 0)
	if _realm_node.has_signal("victory_triggered"):
		_realm_node.connect("victory_triggered", _on_realm_victory)
	if _realm_node.has_signal("exit_requested"):
		_realm_node.connect("exit_requested", func() -> void: exit_to_menu.emit())

func _show_loading_screen() -> void:
	var packed := load("res://ui/loading_screen.tscn") as PackedScene
	var ls := packed.instantiate() as LoadingScreen
	ls.meta = _meta
	_ui_layer.add_child(ls)

func _set_paused(p: bool, show_card: bool = true) -> void:
	_paused = p
	_pause_modal.visible = p and show_card
	_pause_btn.text = "▶ Resume" if p else "⏸ Pause"
	if p and _touch_controls != null:
		_touch_controls.reset_inputs()
		_touch_controls.visible = false
	if _realm_node != null and _realm_node.has_method("set_shell_paused"):
		_realm_node.call("set_shell_paused", p)

func _open_settings() -> void:
	if _active_overlay != null:
		return
	_set_paused(true, false)
	var packed := load("res://ui/settings_modal.tscn") as PackedScene
	var st := packed.instantiate() as SettingsModal
	st.initial_game_id = game_id
	st.closed.connect(func() -> void:
		_active_overlay = null
		_set_paused(true, true)
	)
	_active_overlay = st
	_ui_layer.add_child(st)

func _on_realm_victory(elapsed_ms: int, subtitle: String) -> void:
	if _active_overlay != null:
		return
	SaveStore.record_result(game_id, true, LeaderboardService.format_duration_ms(elapsed_ms), float(elapsed_ms), true)
	var packed := load("res://ui/victory_overlay.tscn") as PackedScene
	var vo := packed.instantiate() as VictoryOverlay
	vo.game_id = game_id
	vo.realm_title = str(_meta.get("title", ""))
	vo.accent_color = _meta.get("accent_color", AetherTheme.GOLD)
	vo.elapsed_ms = elapsed_ms
	vo.subtitle = subtitle
	vo.play_again.connect(func() -> void:
		vo.queue_free()
		_active_overlay = null
		if _realm_node != null and _realm_node.has_method("restart_run"):
			_realm_node.call("restart_run")
	)
	vo.open_leaderboard.connect(func(gid: String) -> void:
		vo.queue_free()
		_active_overlay = null
		open_leaderboard.emit(gid)
	)
	vo.exit_to_menu.connect(func() -> void:
		vo.queue_free()
		_active_overlay = null
		exit_to_menu.emit()
	)
	_active_overlay = vo
	_ui_layer.add_child(vo)

func _sync_fps_visibility() -> void:
	if _fps_badge != null:
		_fps_badge.visible = SettingsStore.show_fps_counter

func _process(delta: float) -> void:
	var playing := false
	if not _paused and _active_overlay == null and _realm_node != null and _realm_node.has_method("is_gameplay_active"):
		playing = bool(_realm_node.call("is_gameplay_active"))
	if _controls_bar != null and _controls_bar.visible != playing:
		_controls_bar.visible = playing
	if _touch_controls != null:
		var want_vis := SettingsStore.should_show_touch_controls() and playing
		if _touch_controls.visible != want_vis:
			if not want_vis:
				_touch_controls.reset_inputs()
			_touch_controls.visible = want_vis
		if want_vis and _realm_node != null and _realm_node.has_method("get_touch_bolt_state"):
			_touch_controls.set_bolt_state(str(_realm_node.call("get_touch_bolt_state")))
	if not SettingsStore.show_fps_counter or _fps_label == null:
		return
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.5:
		var fps := int(roundf(float(_fps_frames) / _fps_accum))
		var ms := (_fps_accum / maxf(1.0, float(_fps_frames))) * 1000.0
		_fps_label.text = "%d FPS • %.1fms" % [fps, ms]
		var col := Color("#6ee7b7") if fps >= 48 else (Color("#fde047") if fps >= 30 else Color("#fb7185"))
		_fps_label.add_theme_color_override("font_color", col)
		_fps_accum = 0.0
		_fps_frames = 0

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _active_overlay != null:
			return
		get_viewport().set_input_as_handled()
		_set_paused(not _paused)
