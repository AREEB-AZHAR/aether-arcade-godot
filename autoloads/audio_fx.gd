extends Node
## Studio Audio Manager — loads real .wav SFX & seamless looping music tracks
## from res://assets/audio/, routes them through Master -> Music / SFX / UI buses,
## supports combo-escalating hit pitch, pentatonic XP chimes, and smooth music ducking.

const SFX_KEYS: Array[String] = [
	"shoot_cannon", "shoot_harpoon", "shoot_scatter", "slash_swing", "dash_whoosh",
	"hit_thud", "crit_shatter", "parry_clang", "graze_spark", "barrel_boom", "player_hurt",
	"xp_chime", "level_up", "overdrive_pop", "shrine_done", "boss_warn", "portal_open",
	"victory_fanfare", "ui_click", "ui_hover", "story_radio",
]
const UI_KEYS: Dictionary = {"ui_click": true, "ui_hover": true, "story_radio": true}
const DUCK_KEYS: Dictionary = {"boss_warn": true, "victory_fanfare": true, "portal_open": true}

const MUSIC_KEYS: Array[String] = [
	"bgm_hub", "bgm_arcane", "bgm_clockwork", "bgm_abyss", "bgm_neon_ronin",
]
const REALM_MUSIC: Dictionary = {
	"hub": "bgm_hub",
	"runeslinger": "bgm_arcane",
	"astral-survivor": "bgm_arcane",
	"aether-clock": "bgm_clockwork",
	"sky-forge": "bgm_clockwork",
	"cinder-rail": "bgm_clockwork",
	"chrono-siege": "bgm_abyss",
	"abyssal-vault": "bgm_abyss",
	"rift-blade": "bgm_neon_ronin",
	"gauntlet": "bgm_clockwork",
}

const POOL_SIZE: int = 12
const PENTATONIC: Array[float] = [1.0, 1.122, 1.26, 1.498, 1.682, 2.0, 2.245, 2.52]
const MUSIC_BASE_DB: float = -10.5

var _streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music_key: String = ""
var _music_on_a: bool = true
var _music_tween: Tween = null
var _duck_tween: Tween = null
var _cursor: int = 0
var _last_play_ms: Dictionary = {}
var _xp_chain_idx: int = 0
var _xp_last_ms: int = 0

func _ready() -> void:
	var sfx_bus := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var mus_bus := "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	for _i in range(POOL_SIZE):
		var ap := AudioStreamPlayer.new()
		ap.bus = sfx_bus
		ap.volume_db = -3.0
		add_child(ap)
		_players.append(ap)

	_music_a = AudioStreamPlayer.new()
	_music_a.bus = mus_bus
	_music_a.volume_db = -40.0
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = mus_bus
	_music_b.volume_db = -40.0
	add_child(_music_b)

	_load_assets()
	if SettingsStore != null:
		SettingsStore.settings_changed.connect(_sync_music_mute)
		_sync_music_mute()

func _load_assets() -> void:
	for k in SFX_KEYS:
		var path := "res://assets/audio/sfx/%s.wav" % k
		if ResourceLoader.exists(path):
			var st := load(path) as AudioStream
			if st != null:
				_streams[k] = st
	for mk in MUSIC_KEYS:
		var mpath := "res://assets/audio/music/%s.wav" % mk
		if ResourceLoader.exists(mpath):
			var mst := load(mpath) as AudioStream
			if mst != null:
				if mst is AudioStreamWAV:
					(mst as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
				_music_streams[mk] = mst

func _sync_music_mute() -> void:
	var mus_idx := AudioServer.get_bus_index("Music")
	if mus_idx >= 0:
		AudioServer.set_bus_mute(mus_idx, not SettingsStore.music_enabled)
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, not SettingsStore.sfx_enabled)
	var ui_idx := AudioServer.get_bus_index("UI")
	if ui_idx >= 0:
		AudioServer.set_bus_mute(ui_idx, not SettingsStore.sfx_enabled)

func play(key: String, pitch: float = 1.0, vol_db_offset: float = 0.0, min_gap_ms: int = 28) -> void:
	if not SettingsStore.sfx_enabled or not _streams.has(key) or _players.is_empty():
		return
	var now_ms := Time.get_ticks_msec()
	var prev_ms := int(_last_play_ms.get(key, -9999))
	if now_ms - prev_ms < min_gap_ms:
		return
	_last_play_ms[key] = now_ms
	var p: AudioStreamPlayer = _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	var target_bus := "UI" if UI_KEYS.has(key) else "SFX"
	p.bus = target_bus if AudioServer.get_bus_index(target_bus) >= 0 else "Master"
	p.stream = _streams[key] as AudioStream
	p.pitch_scale = clampf(pitch, 0.5, 2.2)
	p.volume_db = -3.0 + vol_db_offset
	p.play()
	if DUCK_KEYS.has(key):
		duck_music(0.55 if key == "story_radio" else 1.15)

func play_hit(combo_count: int = 1) -> void:
	var p := clampf(0.95 + float(combo_count) * 0.032 + randf_range(-0.04, 0.04), 0.85, 1.65)
	play("hit_thud", p, 0.0, 32)

func play_xp() -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms - _xp_last_ms > 900:
		_xp_chain_idx = 0
	else:
		_xp_chain_idx = mini(_xp_chain_idx + 1, PENTATONIC.size() - 1)
	_xp_last_ms = now_ms
	play("xp_chime", PENTATONIC[_xp_chain_idx], -2.0, 42)

func play_for_realm(realm_id: String) -> void:
	var key := str(REALM_MUSIC.get(realm_id, "bgm_hub"))
	play_music(key)

func play_music(track_key: String, fade_s: float = 0.75) -> void:
	if not _music_streams.has(track_key):
		return
	if _active_music_key == track_key:
		var cur_p := _music_a if _music_on_a else _music_b
		if not cur_p.playing:
			cur_p.play()
		return
	_active_music_key = track_key
	var incoming := _music_b if _music_on_a else _music_a
	var outgoing := _music_a if _music_on_a else _music_b
	_music_on_a = not _music_on_a
	incoming.stream = _music_streams[track_key] as AudioStream
	incoming.volume_db = -36.0
	incoming.play()
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", 0.0, fade_s)
	if outgoing.playing:
		_music_tween.tween_property(outgoing, "volume_db", -40.0, fade_s)
		var out_ref := outgoing
		_music_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(out_ref) and out_ref != (_music_a if _music_on_a else _music_b):
				out_ref.stop()
		)

func duck_music(hold_s: float = 0.9) -> void:
	var mus_idx := AudioServer.get_bus_index("Music")
	if mus_idx < 0:
		return
	if _duck_tween != null:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(mus_idx, db), AudioServer.get_bus_volume_db(mus_idx), MUSIC_BASE_DB - 6.0, 0.12)
	_duck_tween.tween_interval(hold_s)
	_duck_tween.tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(mus_idx, db), MUSIC_BASE_DB - 6.0, MUSIC_BASE_DB, 0.45)

func set_music_energy(pitch: float = 1.0) -> void:
	var target := clampf(pitch, 0.92, 1.12)
	if _music_a != null:
		_music_a.pitch_scale = target
	if _music_b != null:
		_music_b.pitch_scale = target

func get_loaded_counts() -> Dictionary:
	return {"sfx": _streams.size(), "music": _music_streams.size()}
