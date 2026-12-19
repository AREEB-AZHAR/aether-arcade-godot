extends Node
## Root scene router for Aether Arcade (Godot 4.8).

var _hub_layer: CanvasLayer
var _hub_bg: HubBackground
var _screen_host: Control
var _current_screen: Node = null
var _settings_overlay: SettingsModal = null

func _ready() -> void:
	_hub_layer = CanvasLayer.new()
	_hub_layer.layer = 1
	add_child(_hub_layer)

	_hub_bg = HubBackground.new()
	_hub_layer.add_child(_hub_bg)

	_screen_host = Control.new()
	_screen_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hub_layer.add_child(_screen_host)
	AetherTheme.fill_parent(_screen_host)
	get_viewport().size_changed.connect(_sync_root_size)
	_sync_root_size()

	show_home()

func _sync_root_size() -> void:
	var vs := get_viewport().get_visible_rect().size
	if _hub_bg != null:
		_hub_bg.set_position(Vector2.ZERO)
		_hub_bg.size = vs
	if _screen_host != null:
		_screen_host.set_position(Vector2.ZERO)
		_screen_host.size = vs

func _clear_current() -> void:
	if _settings_overlay != null:
		_settings_overlay.queue_free()
		_settings_overlay = null
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null

func show_home() -> void:
	_clear_current()
	_hub_layer.visible = true
	_hub_bg.visible = true
	var scr := HomeScreen.new()
	scr.play_pressed.connect(show_menu)
	scr.leaderboard_pressed.connect(func() -> void: show_leaderboard("runeslinger"))
	scr.settings_pressed.connect(func() -> void: _open_hub_settings("runeslinger"))
	_current_screen = scr
	_screen_host.add_child(scr)

func show_menu() -> void:
	_clear_current()
	_hub_layer.visible = true
	_hub_bg.visible = true
	var scr := MenuScreen.new()
	scr.back_home.connect(show_home)
	scr.open_leaderboard.connect(func() -> void: show_leaderboard("runeslinger"))
	scr.open_settings.connect(func() -> void: _open_hub_settings("runeslinger"))
	scr.launch_game.connect(launch_game)
	_current_screen = scr
	_screen_host.add_child(scr)

func show_leaderboard(initial_game_id: String = "runeslinger") -> void:
	_clear_current()
	_hub_layer.visible = true
	_hub_bg.visible = true
	var scr := LeaderboardScreen.new()
	scr.active_game = initial_game_id
	scr.back_home.connect(show_home)
	scr.open_menu.connect(show_menu)
	scr.open_settings.connect(func() -> void: _open_hub_settings(initial_game_id))
	_current_screen = scr
	_screen_host.add_child(scr)

func launch_game(game_id: String) -> void:
	_clear_current()
	_hub_bg.visible = false
	_hub_layer.visible = false
	var shell := GameShell.new()
	shell.game_id = game_id
	shell.exit_to_menu.connect(show_menu)
	shell.open_leaderboard.connect(show_leaderboard)
	_current_screen = shell
	add_child(shell)

func _open_hub_settings(initial_game_id: String) -> void:
	if _settings_overlay != null:
		return
	var st := SettingsModal.new()
	st.initial_game_id = initial_game_id
	st.closed.connect(func() -> void: _settings_overlay = null)
	_settings_overlay = st
	_screen_host.add_child(st)
