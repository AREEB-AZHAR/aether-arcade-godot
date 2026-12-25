extends Node
## Root scene router for Aether Arcade (Godot 4.8).
## Instantiates editable .tscn Hub UI screens and GameShell scenes.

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

	show_home()
	_play_startup_splash()

func _play_startup_splash() -> void:
	var splash_layer := CanvasLayer.new()
	splash_layer.layer = 50
	add_child(splash_layer)
	var sp := SplashScreen.new()
	sp.finished.connect(func() -> void:
		get_tree().create_timer(0.45).timeout.connect(func() -> void:
			if is_instance_valid(splash_layer):
				splash_layer.queue_free()
		)
	)
	splash_layer.add_child(sp)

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
	AudioFX.play_for_realm("hub")
	var scr := (load("res://ui/home_screen.tscn") as PackedScene).instantiate() as HomeScreen
	scr.play_pressed.connect(show_menu)
	scr.leaderboard_pressed.connect(func() -> void: show_leaderboard("runeslinger"))
	scr.settings_pressed.connect(func() -> void: _open_hub_settings("runeslinger"))
	_current_screen = scr
	_screen_host.add_child(scr)

func show_menu() -> void:
	_clear_current()
	_hub_layer.visible = true
	_hub_bg.visible = true
	AudioFX.play_for_realm("hub")
	var scr := (load("res://ui/menu_screen.tscn") as PackedScene).instantiate() as MenuScreen
	scr.back_home.connect(show_home)
	scr.open_leaderboard.connect(func() -> void: show_leaderboard("runeslinger"))
	scr.open_settings.connect(func() -> void: _open_hub_settings("runeslinger"))
	scr.launch_game.connect(launch_game)
	scr.launch_gauntlet.connect(launch_gauntlet)
	scr.launch_daily_rift.connect(launch_daily_rift)
	_current_screen = scr
	_screen_host.add_child(scr)

func show_leaderboard(initial_game_id: String = "runeslinger") -> void:
	_clear_current()
	_hub_layer.visible = true
	_hub_bg.visible = true
	var scr := (load("res://ui/leaderboard_screen.tscn") as PackedScene).instantiate() as LeaderboardScreen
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
	var shell := (load("res://ui/game_shell.tscn") as PackedScene).instantiate() as GameShell
	shell.game_id = game_id
	shell.exit_to_menu.connect(show_menu)
	shell.open_leaderboard.connect(show_leaderboard)
	_current_screen = shell
	add_child(shell)

func launch_gauntlet() -> void:
	_clear_current()
	_hub_bg.visible = false
	_hub_layer.visible = false
	var shell := (load("res://ui/game_shell.tscn") as PackedScene).instantiate() as GameShell
	shell.gauntlet_mode = true
	shell.game_id = GameRegistry.GAUNTLET_ORDER[0]
	shell.exit_to_menu.connect(show_menu)
	shell.open_leaderboard.connect(show_leaderboard)
	_current_screen = shell
	add_child(shell)

func launch_daily_rift() -> void:
	_clear_current()
	_hub_bg.visible = false
	_hub_layer.visible = false
	var di := EndgameDirector.start_daily()
	var shell := (load("res://ui/game_shell.tscn") as PackedScene).instantiate() as GameShell
	shell.daily_mode = true
	shell.game_id = str(di["realm_id"])
	shell.exit_to_menu.connect(show_menu)
	shell.open_leaderboard.connect(show_leaderboard)
	_current_screen = shell
	add_child(shell)

func _open_hub_settings(initial_game_id: String) -> void:
	if _settings_overlay != null:
		return
	var st := (load("res://ui/settings_modal.tscn") as PackedScene).instantiate() as SettingsModal
	st.initial_game_id = initial_game_id
	st.closed.connect(func() -> void: _settings_overlay = null)
	_settings_overlay = st
	_screen_host.add_child(st)
