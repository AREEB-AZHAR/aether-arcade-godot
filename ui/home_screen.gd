class_name HomeScreen
extends Control
## Minimalist Home Screen + First-Launch "Choose Your Game ID" modal.
## Layout & styling live in res://ui/home_screen.tscn; logic binds via %UniqueName.

signal play_pressed
signal leaderboard_pressed
signal settings_pressed

@onready var _player_pill: PanelContainer = %PlayerPill
@onready var _player_pill_label: Label = %PlayerPillLabel
@onready var _play_btn: Button = %PlayButton
@onready var _lb_btn: Button = %LeaderboardButton
@onready var _settings_btn: Button = %SettingsButton
@onready var _name_modal: ColorRect = %NameModal
@onready var _name_input: LineEdit = %NameInput
@onready var _rand_btn: Button = %RandomButton
@onready var _err_lbl: Label = %ErrorLabel
@onready var _save_btn: Button = %SaveButton

func _ready() -> void:
	AetherTheme.fill_parent(self)
	_play_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		play_pressed.emit()
	)
	_lb_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		leaderboard_pressed.emit()
	)
	_settings_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		settings_pressed.emit()
	)
	_rand_btn.pressed.connect(func() -> void:
		_name_input.text = GameRegistry.pick_random_game_id()
		_err_lbl.text = ""
	)
	_save_btn.pressed.connect(_commit_name)
	_name_input.text_submitted.connect(func(_t: String) -> void: _commit_name())

	SettingsStore.settings_changed.connect(_refresh_player_pill)
	_refresh_player_pill()
	_name_modal.visible = not SettingsStore.has_player_name()
	if _name_modal.visible:
		_name_input.call_deferred("grab_focus")

func _refresh_player_pill() -> void:
	if _player_pill == null:
		return
	var n := SettingsStore.player_name
	_player_pill.visible = not n.is_empty()
	_player_pill_label.text = n

func _commit_name() -> void:
	var clean := SettingsStore.sanitize_player_name(_name_input.text)
	if clean.length() < 2:
		_err_lbl.text = "Please enter at least 2 characters (or tap Random)."
		return
	SettingsStore.set_player_name(clean)
	LeaderboardService.sync_player_name(clean)
	_name_modal.visible = false
