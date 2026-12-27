class_name GameShell
extends Node
## Unified In-Game Shell hosting the active realm scene, top-right controls bar,
## live FPS badge, Pause modal, Settings modal, LoadingScreen, and VictoryOverlay.
## Layout & styling live in res://ui/game_shell.tscn; binds via %UniqueName.

signal exit_to_menu
signal open_leaderboard(game_id: String)

var game_id: String = "runeslinger"
var gauntlet_mode: bool = false
var daily_mode: bool = false
var _gauntlet_idx: int = 0
var _gauntlet_elapsed_ms: float = 0.0
var _gauntlet_splits: Array[String] = []
var _gauntlet_last_msec: int = 0
var _gauntlet_pill: PanelContainer = null
var _gauntlet_lbl: Label = null
var _endgame_pill: PanelContainer = null
var _endgame_lbl: Label = null
var _meta: Dictionary = {}
var _realm_node: Node = null
var _paused: bool = false
var _active_overlay: Control = null
var _touch_controls: TouchControls = null
var _story_hud: StoryHud = null
var _story_poll_t: float = 0.0
var _build_poll_t: float = 0.0
var _last_build_sig: String = ""
var _fps_accum: float = 0.0
var _fps_frames: int = 0

@onready var _ui_layer: CanvasLayer = %UILayer
@onready var _build_dock: HBoxContainer = get_node_or_null("%BuildDock") as HBoxContainer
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
	if gauntlet_mode:
		_mount_gauntlet_pill()
	elif daily_mode or SaveStore.get_heat_level() > 0:
		_mount_endgame_pill()
	_mount_realm(false)
	_mount_touch_controls()
	_mount_story_hud()
	_show_loading_screen()
	SettingsStore.settings_changed.connect(_sync_fps_visibility)

func _mount_story_hud() -> void:
	_story_hud = StoryHud.new()
	_ui_layer.add_child(_story_hud)
	_ui_layer.move_child(_story_hud, 1 if _touch_controls != null else 0)
	_story_hud.setup_realm(game_id, _meta.get("accent_color", AetherTheme.CYAN))

func _mount_gauntlet_pill() -> void:
	var pill_wrap := CenterContainer.new()
	pill_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	pill_wrap.offset_top = 48
	pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauntlet_pill = PanelContainer.new()
	_gauntlet_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 22.0/255.0, 0.88), AetherTheme.GOLD, 1, 999, 14, 4))
	_gauntlet_lbl = AetherTheme.make_label("GAUNTLET 1/4 • 0.00s", 11, AetherTheme.GOLD, "black", HORIZONTAL_ALIGNMENT_CENTER)
	_gauntlet_pill.add_child(_gauntlet_lbl)
	pill_wrap.add_child(_gauntlet_pill)
	_ui_layer.add_child(pill_wrap)

func _mount_endgame_pill() -> void:
	var pill_wrap := CenterContainer.new()
	pill_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	pill_wrap.offset_top = 48
	pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_endgame_pill = PanelContainer.new()
	var is_d := daily_mode
	var bcol := Color("#c084fc") if is_d else Color("#f97316")
	_endgame_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(10.0/255.0, 8.0/255.0, 24.0/255.0, 0.88), bcol, 1, 999, 14, 4))
	var txt := ""
	if is_d:
		txt = "☄ DAILY RIFT  •  %s  •  %.1f× ✦" % [str(EndgameDirector.daily_info.get("banner", "")), EndgameDirector.get_spark_mult()]
	else:
		txt = "🔥 HEAT %d  •  %.2f× ✦ SPARKS" % [SaveStore.get_heat_level(), EndgameDirector.get_spark_mult()]
	_endgame_lbl = AetherTheme.make_label(txt, 10, Color("#f5d0fe") if is_d else Color("#fed7aa"), "black", HORIZONTAL_ALIGNMENT_CENTER)
	_endgame_pill.add_child(_endgame_lbl)
	pill_wrap.add_child(_endgame_pill)
	_ui_layer.add_child(pill_wrap)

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
	for b_ctrl: Button in [_pause_btn, _shell_settings_btn, _menu_btn, _resume_btn, _pause_settings_btn, _restart_btn, _exit_btn]:
		if b_ctrl != null:
			b_ctrl.focus_mode = Control.FOCUS_NONE
	if _controls_bar != null:
		_controls_bar.visible = false
	_shell_settings_btn.pressed.connect(_open_settings)
	_pause_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_set_paused(not _paused)
	)
	_menu_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		exit_to_menu.emit()
	)
	_resume_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_set_paused(false)
	)
	_pause_settings_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_open_settings()
	)
	_restart_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		_set_paused(false)
		if daily_mode:
			EndgameDirector.start_daily()
		if _story_hud != null:
			_story_hud.clear_transmissions()
		if _realm_node != null and _realm_node.has_method("restart_run"):
			_realm_node.call("restart_run")
	)
	_exit_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		exit_to_menu.emit()
	)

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

func _mount_realm(auto_start_realm: bool = false) -> void:
	if _realm_node != null:
		_realm_node.queue_free()
		_realm_node = null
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
	SpriteAtlas.load_realm_sheets(game_id)
	AudioFX.play_for_realm(game_id)
	if _story_hud != null:
		_story_hud.clear_transmissions()
		_story_hud.setup_realm(game_id, _meta.get("accent_color", AetherTheme.CYAN))
	var is_last_gauntlet := _gauntlet_idx >= GameRegistry.GAUNTLET_ORDER.size() - 1
	if gauntlet_mode and not is_last_gauntlet:
		_realm_node.set("gauntlet_mode", true)
	if auto_start_realm:
		_realm_node.set("auto_start", true)
	add_child(_realm_node)
	move_child(_realm_node, 0)
	if _realm_node.has_signal("victory_triggered"):
		_realm_node.connect("victory_triggered", _on_realm_victory)
	if _realm_node.has_signal("run_failed"):
		_realm_node.connect("run_failed", _on_realm_failed)
	if _realm_node.has_signal("portal_entered"):
		_realm_node.connect("portal_entered", _on_gauntlet_portal_entered)
	if _realm_node.has_signal("exit_requested"):
		_realm_node.connect("exit_requested", func() -> void: exit_to_menu.emit())

func _on_gauntlet_portal_entered(realm_elapsed_ms: int) -> void:
	if not gauntlet_mode:
		return
	var short_tag: String = str({"runeslinger": "RS", "aether-clock": "AC", "chrono-siege": "CS", "sky-forge": "SF"}.get(game_id, game_id))
	_gauntlet_splits.append("%s %s" % [short_tag, LeaderboardService.format_duration_ms(realm_elapsed_ms)])
	_gauntlet_idx += 1
	if _gauntlet_idx >= GameRegistry.GAUNTLET_ORDER.size():
		_on_realm_victory(realm_elapsed_ms, "All %d Realms Conquered!" % GameRegistry.GAUNTLET_ORDER.size())
		return
	game_id = GameRegistry.GAUNTLET_ORDER[_gauntlet_idx]
	_meta = GameRegistry.find_game_by_id(game_id)
	SaveStore.mark_played(game_id)
	if _touch_controls != null:
		_touch_controls.reset_inputs()
		_touch_controls.game_id = game_id
		_touch_controls.queue_redraw()
	_mount_realm(true)
	_show_loading_screen()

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

func _on_realm_failed(stats: Dictionary) -> void:
	if _active_overlay != null:
		return
	SaveStore.record_result(game_id, false)
	AudioFX.set_music_energy(1.0)
	if _touch_controls != null:
		_touch_controls.reset_inputs()
		_touch_controls.visible = false
	var we := WaveEndOverlay.new()
	we.is_defeat_run = true
	we.game_id = "daily-rift" if daily_mode else game_id
	we.source_realm_id = game_id
	we.heat_level = EndgameDirector.get_active_heat_level()
	we.is_daily = daily_mode
	we.realm_title = ("DAILY RIFT: " + str(_meta.get("title", ""))) if daily_mode else str(_meta.get("title", ""))
	we.accent_color = Color("#c084fc") if daily_mode else _meta.get("accent_color", AetherTheme.GOLD)
	we.run_stats = stats
	we.sparks_earned = maxi(15, int(stats.get("sparks", 25)))
	we.near_miss = str(stats.get("near_miss", ""))
	var b_v: Variant = stats.get("build", [])
	we.build_items = b_v if typeof(b_v) == TYPE_ARRAY else []
	we.play_again.connect(func() -> void:
		AudioFX.play("ui_click")
		we.queue_free()
		_active_overlay = null
		if daily_mode:
			EndgameDirector.start_daily()
		if _story_hud != null:
			_story_hud.clear_transmissions()
		if _realm_node != null and _realm_node.has_method("restart_run"):
			_realm_node.call("restart_run")
	)
	we.open_leaderboard.connect(func(gid: String) -> void:
		we.queue_free()
		_active_overlay = null
		open_leaderboard.emit(gid)
	)
	we.exit_to_menu.connect(func() -> void:
		we.queue_free()
		_active_overlay = null
		exit_to_menu.emit()
	)
	_active_overlay = we
	_ui_layer.add_child(we)

func _on_realm_victory(elapsed_ms: int, subtitle: String) -> void:
	if _active_overlay != null:
		return
	var target_id := "gauntlet" if gauntlet_mode else ("daily-rift" if daily_mode else game_id)
	var final_ms := maxi(3000, int(roundf(_gauntlet_elapsed_ms))) if gauntlet_mode else elapsed_ms
	var final_sub := subtitle
	if gauntlet_mode:
		var short_tag: String = str({"runeslinger": "RS", "aether-clock": "AC", "chrono-siege": "CS", "sky-forge": "SF", "abyssal-vault": "AV", "cinder-rail": "CR"}.get(game_id, game_id))
		_gauntlet_splits.append("%s %s" % [short_tag, LeaderboardService.format_duration_ms(elapsed_ms)])
		final_sub = "%d-Realm Gauntlet Cleared! (" % GameRegistry.GAUNTLET_ORDER.size() + " • ".join(_gauntlet_splits) + ")"
	elif daily_mode:
		var d_ban := str(EndgameDirector.daily_info.get("banner", ""))
		final_sub = (d_ban if final_sub.is_empty() else ("%s • %s" % [d_ban, final_sub]))
	var is_wave := LeaderboardService.is_wave_game(target_id)
	var record_label := LeaderboardService.format_wave(final_ms) if is_wave else LeaderboardService.format_duration_ms(final_ms)
	SaveStore.record_result(target_id, not is_wave, record_label, float(final_ms), not is_wave)
	if _touch_controls != null:
		_touch_controls.reset_inputs()
		_touch_controls.visible = false
	if is_wave:
		var we := WaveEndOverlay.new()
		we.game_id = target_id
		we.source_realm_id = game_id
		we.heat_level = EndgameDirector.get_active_heat_level()
		we.is_daily = daily_mode
		we.realm_title = ("DAILY RIFT: " + str(_meta.get("title", ""))) if daily_mode else str(_meta.get("title", ""))
		we.accent_color = Color("#c084fc") if daily_mode else _meta.get("accent_color", AetherTheme.GOLD)
		we.wave_reached = maxi(1, final_ms)
		we.subtitle = final_sub
		if _realm_node != null and _realm_node.has_method("get_run_stats"):
			var rstats: Dictionary = _realm_node.call("get_run_stats")
			we.run_stats = rstats
			we.sparks_earned = maxi(20, int(rstats.get("sparks", maxi(20, final_ms * 18))))
			we.near_miss = str(rstats.get("near_miss", ""))
			var bv: Variant = rstats.get("build", [])
			we.build_items = bv if typeof(bv) == TYPE_ARRAY else []
		we.play_again.connect(func() -> void:
			AudioFX.play("ui_click")
			we.queue_free()
			_active_overlay = null
			if daily_mode:
				EndgameDirector.start_daily()
			if _story_hud != null:
				_story_hud.clear_transmissions()
			if _realm_node != null and _realm_node.has_method("restart_run"):
				_realm_node.call("restart_run")
		)
		we.open_leaderboard.connect(func(gid: String) -> void:
			we.queue_free()
			_active_overlay = null
			open_leaderboard.emit(gid)
		)
		we.exit_to_menu.connect(func() -> void:
			we.queue_free()
			_active_overlay = null
			exit_to_menu.emit()
		)
		_active_overlay = we
		_ui_layer.add_child(we)
		return
	var packed := load("res://ui/victory_overlay.tscn") as PackedScene
	var vo := packed.instantiate() as VictoryOverlay
	vo.game_id = target_id
	vo.source_realm_id = game_id
	vo.heat_level = EndgameDirector.get_active_heat_level()
	vo.is_daily = daily_mode
	vo.realm_title = "SHATTERED REALMS GAUNTLET" if gauntlet_mode else (("DAILY RIFT: " + str(_meta.get("title", ""))) if daily_mode else str(_meta.get("title", "")))
	vo.accent_color = AetherTheme.GOLD if gauntlet_mode else (Color("#c084fc") if daily_mode else _meta.get("accent_color", AetherTheme.GOLD))
	vo.elapsed_ms = final_ms
	vo.subtitle = final_sub
	if _realm_node != null:
		var cb_obj: Variant = _realm_node.get("_combo")
		if cb_obj != null:
			vo.best_combo = int(cb_obj.best_combo)
		if _realm_node.has_method("get_run_stats"):
			var vstats: Dictionary = _realm_node.call("get_run_stats")
			vo.sparks_earned = maxi(60, int(vstats.get("sparks", 95)))
			vo.loop_level = int(vstats.get("loop_level", 0))
			var vbv: Variant = vstats.get("build", [])
			vo.build_items = vbv if typeof(vbv) == TYPE_ARRAY else []
		else:
			vo.sparks_earned = 90 + vo.best_combo * 6
	vo.play_again.connect(func() -> void:
		vo.queue_free()
		_active_overlay = null
		if gauntlet_mode:
			_gauntlet_idx = 0
			_gauntlet_elapsed_ms = 0.0
			_gauntlet_splits.clear()
			game_id = GameRegistry.GAUNTLET_ORDER[0]
			_meta = GameRegistry.find_game_by_id(game_id)
			if _touch_controls != null:
				_touch_controls.game_id = game_id
			_mount_realm(false)
		elif _realm_node != null and _realm_node.has_method("restart_run"):
			if daily_mode:
				EndgameDirector.start_daily()
			if _story_hud != null:
				_story_hud.clear_transmissions()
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

func _poll_story_objective() -> void:
	if _realm_node == null or _story_hud == null:
		return
	var bc := StoryDirector.get_boss_card(game_id)
	_story_hud.trigger_entry(game_id, str(_meta.get("title", game_id)))

	var portal_on := bool(_realm_node.get("_portal_active")) if _realm_node.get("_portal_active") != null else false
	if portal_on:
		_story_hud.set_objective("RIFT OPEN", "portal", true)
		return

	match game_id:
		"runeslinger":
			var sh := int(_realm_node.get("_shrines_destroyed"))
			if sh >= 3:
				_story_hud.set_objective("", "p2", false)
				_story_hud.trigger_boss("boss_" + game_id, str(bc["name"]), str(bc["epithet"]))
			else:
				_story_hud.set_objective("SHRINES  %d/3" % sh, "p1", true)
		"aether-clock":
			var prog_var: Variant = _realm_node.get("_progression")
			var got := 0
			if typeof(prog_var) == TYPE_DICTIONARY and typeof((prog_var as Dictionary).get("seals")) == TYPE_DICTIONARY:
				var smap: Dictionary = (prog_var as Dictionary)["seals"]
				for sk in ["dash", "wall", "phase", "kronos"]:
					if bool(smap.get(sk, false)):
						got += 1
			_story_hud.set_objective("SEALS  %d/4" % got, "p1", got < 4)
		"chrono-siege":
			var ops_var: Variant = _realm_node.get("_outposts")
			var freed := 0
			if typeof(ops_var) == TYPE_ARRAY:
				for op in (ops_var as Array):
					if bool((op as Dictionary).get("liberated", false)):
						freed += 1
			if freed >= 2:
				_story_hud.set_objective("", "p2", false)
				_story_hud.trigger_boss("boss_" + game_id, str(bc["name"]), str(bc["epithet"]))
			else:
				_story_hud.set_objective("OUTPOSTS  %d/3" % freed, "p1", true)
		"sky-forge":
			var fr := int(_realm_node.get("_frigates_destroyed"))
			if bool(_realm_node.get("_boss_exposed")):
				_story_hud.set_objective("", "p2", false)
				_story_hud.trigger_boss("boss_" + game_id, str(bc["name"]), str(bc["epithet"]))
			else:
				_story_hud.set_objective("FRIGATES  %d/3" % fr, "p1", true)
		"abyssal-vault":
			var rl := int(_realm_node.get("_relays_broken"))
			if bool(_realm_node.get("_boss_exposed")):
				_story_hud.set_objective("", "p2", false)
				_story_hud.trigger_boss("boss_" + game_id, str(bc["name"]), str(bc["epithet"]))
			else:
				_story_hud.set_objective("RELAYS  %d/3" % rl, "p1", true)
		"cinder-rail":
			var cr := int(_realm_node.get("_crucibles_broken"))
			if bool(_realm_node.get("_boss_exposed")):
				_story_hud.set_objective("", "p2", false)
				_story_hud.trigger_boss("boss_" + game_id, str(bc["name"]), str(bc["epithet"]))
			else:
				_story_hud.set_objective("CRUCIBLES  %d/3" % cr, "p1", true)
		"rift-blade", "astral-survivor":
			var w := int(_realm_node.get("_wave"))
			_story_hud.set_objective("", "w%d" % w, false)
			if w >= 4 and w % 4 == 0:
				_story_hud.trigger_boss("boss_%s_%d" % [game_id, w], str(bc["name"]), str(bc["epithet"]))

func _sync_fps_visibility() -> void:
	if _fps_badge != null:
		_fps_badge.visible = SettingsStore.show_fps_counter

func _sync_build_dock() -> void:
	if _build_dock == null or _realm_node == null:
		return
	var items: Array[Dictionary] = []
	for rid in SaveStore.equipped_relics:
		var r := RelicEngine.find_relic(rid)
		if not r.is_empty():
			items.append({"icon": str(r["icon"]), "col": str(r["col"]), "gold": false, "pip": ""})
	var b_obj: Variant = _realm_node.get("_boons")
	if b_obj != null:
		var evos: Dictionary = b_obj.get("evolutions") if typeof(b_obj.get("evolutions")) == TYPE_DICTIONARY else {}
		for ek in evos.keys():
			var ev: Dictionary = BoonEngine.EVOLUTIONS.get(str(ek), {})
			if not ev.is_empty():
				items.append({"icon": str(ev["icon"]), "col": "#fbbf24", "gold": true, "pip": "★"})
		var picks: Dictionary = b_obj.get("picks") if typeof(b_obj.get("picks")) == TYPE_DICTIONARY else {}
		for bid in picks.keys():
			var b: Dictionary = b_obj.call("find_boon", str(bid))
			if not b.is_empty():
				var cnt := int(picks[bid])
				var tag := str(b.get("tag", ""))
				var ic := str({"STORM": "⚡", "EMBER": "🔥", "PHANTOM": "💫", "BLOOD": "🩸", "FROST": "❄", "VOID": "🌀"}.get(tag, "✦"))
				items.append({"icon": ic, "col": str(b["col"]), "gold": false, "pip": ("×%d" % cnt) if cnt > 1 else ""})
	var sig := ""
	for it in items:
		sig += str(it["icon"]) + str(it["pip"]) + ("G" if bool(it["gold"]) else "") + "|"
	if sig == _last_build_sig:
		return
	_last_build_sig = sig
	for ch in _build_dock.get_children():
		ch.queue_free()
	var shown := mini(items.size(), 8)
	for i in range(shown):
		var it := items[i]
		var col := Color(str(it["col"]))
		var is_g := bool(it["gold"])
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", AetherTheme.box(
			Color(26.0/255.0, 18.0/255.0, 6.0/255.0, 0.88) if is_g else Color(8.0/255.0, 12.0/255.0, 24.0/255.0, 0.78),
			AetherTheme.GOLD if is_g else Color(col.r, col.g, col.b, 0.65),
			2 if is_g else 1, 999, 7, 2
		))
		var txt := str(it["icon"]) + str(it["pip"])
		var lbl := AetherTheme.make_label(txt, 10, AetherTheme.GOLD_BRIGHT if is_g else col.lightened(0.25), "black", HORIZONTAL_ALIGNMENT_CENTER)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(lbl)
		_build_dock.add_child(p)

func _process(delta: float) -> void:
	var playing := false
	if not _paused and _active_overlay == null and _realm_node != null and _realm_node.has_method("is_gameplay_active"):
		playing = bool(_realm_node.call("is_gameplay_active"))
	if playing:
		var fo := get_viewport().gui_get_focus_owner()
		if fo is Button:
			fo.release_focus()
	if _controls_bar != null and _controls_bar.visible != playing:
		_controls_bar.visible = playing
	if gauntlet_mode and _gauntlet_pill != null:
		_gauntlet_pill.visible = playing
		var now_ms := Time.get_ticks_msec()
		if _gauntlet_last_msec == 0:
			_gauntlet_last_msec = now_ms
		var wdt := clampf(float(now_ms - _gauntlet_last_msec), 0.0, 500.0)
		_gauntlet_last_msec = now_ms
		if playing:
			_gauntlet_elapsed_ms += wdt
			_gauntlet_lbl.text = "✦ GAUNTLET %d/%d • %s" % [_gauntlet_idx + 1, GameRegistry.GAUNTLET_ORDER.size(), LeaderboardService.format_duration_ms(int(roundf(_gauntlet_elapsed_ms)))]
	if _endgame_pill != null:
		_endgame_pill.visible = playing
	if _story_hud != null:
		if playing:
			_story_poll_t += delta
			if _story_poll_t >= 0.16:
				_story_poll_t = 0.0
				_poll_story_objective()
		else:
			_story_hud.set_objective("", "", false)
	if _build_dock != null:
		_build_dock.visible = playing and _build_dock.get_child_count() > 0
		if playing:
			_build_poll_t += delta
			if _build_poll_t >= 0.25:
				_build_poll_t = 0.0
				_sync_build_dock()
	if _touch_controls != null:
		var want_vis := SettingsStore.should_show_touch_controls() and playing
		if _touch_controls.visible != want_vis:
			if not want_vis:
				_touch_controls.reset_inputs()
			_touch_controls.visible = want_vis
		if want_vis and _realm_node != null and _realm_node.has_method("get_touch_bolt_state"):
			_touch_controls.set_bolt_state(str(_realm_node.call("get_touch_bolt_state")))
		if want_vis and _realm_node != null and _realm_node.has_method("get_touch_dash_label"):
			_touch_controls.set_dash_label(str(_realm_node.call("get_touch_dash_label")))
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

func _exit_tree() -> void:
	SettingsStore.touch_move = Vector2.ZERO
	SettingsStore.touch_shoot_held = false
	SettingsStore.touch_aiming = false
	if daily_mode:
		EndgameDirector.stop_daily()
	AudioFX.set_music_energy(1.0)
	SpriteAtlas.unload_all_state_sheets()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_R and _active_overlay != null and _active_overlay.has_signal("play_again"):
			if _active_overlay.get("_relic_modal") != null:
				return
			get_viewport().set_input_as_handled()
			_active_overlay.emit_signal("play_again")
			return
		if kc == KEY_ESCAPE:
			if _active_overlay != null:
				return
			get_viewport().set_input_as_handled()
			_set_paused(not _paused)
