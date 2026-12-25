extends Node
## Leaderboard Service: Live Cloud Firestore REST API sync (reads res://firebase_config.cfg)
## + local persistent standings cache (user://leaderboard_cache.json) + offline seeded rivals.
## Implements exact FLIP slice calculation matching src/firebase/LeaderboardService.ts.

signal leaderboard_updated(game_id: String)

const CACHE_PATH: String = "user://leaderboard_cache.json"
const AUTH_PATH: String = "user://auth.json"
const CONFIG_PATH: String = "res://firebase_config.cfg"
const MIN_TIME_MS: int = 3000
const MAX_TIME_MS: int = 3600000
const WAVE_GAMES: Array[String] = ["rift-blade", "astral-survivor"]

var _local_uid: String = ""
var _cache: Dictionary = {} # game_id -> Dictionary[uid -> entry]
var _cloud_cache: Dictionary = {} # game_id -> Dictionary[uid -> entry]
var _cloud_synced: Dictionary = {} # game_id -> bool
var _fetching: Dictionary = {} # game_id -> bool
var _api_key: String = ""
var _project_id: String = ""
var _id_token: String = ""
var _refresh_token: String = ""

const SEEDED_RIVALS: Dictionary = {
	"runeslinger": [
		["seed_rs_1", "ArchMageVaelen", 68420, 14],
		["seed_rs_2", "FrostWeaver", 79150, 9],
		["seed_rs_3", "AstralComet", 91800, 11],
		["seed_rs_4", "EmberSlinger", 104300, 7],
		["seed_rs_5", "VoltCatalyst", 118950, 5],
		["seed_rs_6", "SkyIslandSage", 136400, 4],
		["seed_rs_7", "RuneSeeker", 158200, 3],
		["seed_rs_8", "ShrineBreaker", 184600, 2],
	],
	"aether-clock": [
		["seed_ac_1", "ChronoSeraph", 58200, 16],
		["seed_ac_2", "BelfryPhantom", 71450, 10],
		["seed_ac_3", "ApexTemplar", 84900, 8],
		["seed_ac_4", "FoundryAce", 99600, 6],
		["seed_ac_5", "PhaseDuelist", 114300, 5],
		["seed_ac_6", "BrassClocksmith", 132750, 4],
		["seed_ac_7", "CryptRunner", 154100, 3],
		["seed_ac_8", "SealKeeper", 179800, 2],
	],
	"chrono-siege": [
		["seed_cs_1", "TetherRanger", 63800, 15],
		["seed_cs_2", "YankMaster", 76250, 11],
		["seed_cs_3", "BastionGhost", 89400, 8],
		["seed_cs_4", "OutpostSniper", 103100, 6],
		["seed_cs_5", "GolemSlayer", 119850, 5],
		["seed_cs_6", "ValleyWarden", 138500, 4],
		["seed_cs_7", "TrapTactician", 162900, 3],
		["seed_cs_8", "KeepRaider", 191200, 2],
	],
	"sky-forge": [
		["seed_sf_1", "CaptainLyra", 52400, 14],
		["seed_sf_2", "StormWingAce", 64800, 10],
		["seed_sf_3", "NovaStriker", 76150, 8],
		["seed_sf_4", "AetherPilot", 89300, 6],
		["seed_sf_5", "CloudCorsair", 104500, 5],
		["seed_sf_6", "BrassAvenger", 121900, 4],
		["seed_sf_7", "SkyVanguard", 142300, 3],
		["seed_sf_8", "DreadHunter", 168700, 2],
	],
	"abyssal-vault": [
		["seed_av_1", "CaptainOrin", 54100, 13],
		["seed_av_2", "TrenchDiver", 66200, 9],
		["seed_av_3", "SonarWarden", 78900, 7],
		["seed_av_4", "NautilusAce", 92400, 6],
		["seed_av_5", "AbyssWalker", 107600, 5],
		["seed_av_6", "KrakenBane", 125300, 4],
		["seed_av_7", "DeepHarpoon", 146800, 3],
		["seed_av_8", "TideBreaker", 172400, 2],
	],
	"cinder-rail": [
		["seed_cr_1", "ForgeKnightDrax", 51800, 15],
		["seed_cr_2", "VulcanPrime", 63400, 11],
		["seed_cr_3", "SlagBreaker", 75600, 8],
		["seed_cr_4", "AnvilCrusher", 88900, 6],
		["seed_cr_5", "MagmaWalker", 103200, 5],
		["seed_cr_6", "IronPiston", 119700, 4],
		["seed_cr_7", "CinderGuard", 139500, 3],
		["seed_cr_8", "FoundryAce", 165900, 2],
	],
	"rift-blade": [
		["seed_rb_1", "KuroBlade", 18, 194000, 9],
		["seed_rb_2", "NeonShogun", 15, 162000, 7],
		["seed_rb_3", "ParryGhost", 13, 141000, 6],
		["seed_rb_4", "BlinkRonin", 11, 118000, 5],
		["seed_rb_5", "SakuraEdge", 9, 96000, 4],
		["seed_rb_6", "VioletKatana", 7, 74000, 3],
		["seed_rb_7", "IaiMaster", 5, 52000, 2],
		["seed_rb_8", "RiftInitiate", 3, 31000, 1],
	],
	"astral-survivor": [
		["seed_as_1", "SolarArchon", 21, 315000, 10],
		["seed_as_2", "EclipseSlayer", 17, 255000, 8],
		["seed_as_3", "NovaPaladin", 14, 210000, 6],
		["seed_as_4", "OrbitalAce", 12, 180000, 5],
		["seed_as_5", "AstralKeeper", 10, 150000, 4],
		["seed_as_6", "StarVanguard", 8, 120000, 3],
		["seed_as_7", "DawnHerald", 6, 90000, 2],
		["seed_as_8", "VoidRunner", 4, 60000, 1],
	],
	"gauntlet": [
		["seed_gt_1", "RiftSovereign", 268400, 11],
		["seed_gt_2", "AetherLegend", 312900, 8],
		["seed_gt_3", "ChronoMaster", 358200, 6],
		["seed_gt_4", "FourRealmAce", 404700, 5],
		["seed_gt_5", "PortalRunner", 459100, 4],
		["seed_gt_6", "StarlightHero", 518600, 3],
		["seed_gt_7", "RealmBreaker", 584200, 2],
		["seed_gt_8", "ShatteredKing", 652800, 1],
	],
	"daily-rift": [
		["seed_dr_1", "RiftVanguard", 16, 61200, 9],
		["seed_dr_2", "DailyPhantom", 14, 73400, 7],
		["seed_dr_3", "MutatorAce", 12, 85900, 6],
		["seed_dr_4", "SeedRunner", 10, 99100, 5],
		["seed_dr_5", "VoidChallenger", 9, 114500, 4],
		["seed_dr_6", "HeatSeeker", 7, 132800, 3],
		["seed_dr_7", "AstralContender", 6, 154200, 2],
		["seed_dr_8", "RiftInitiate", 4, 179600, 1],
	],
}

func _ready() -> void:
	_load_config()
	_load_auth()
	_load_cache()
	_ensure_seeded_rivals()
	if is_firebase_configured():
		call_deferred("refresh_all_cloud")

func refresh_all_cloud() -> void:
	for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor", "gauntlet", "daily-rift"]:
		refresh_leaderboard_cloud(gid)

func _cloud_board_id(game_id: String) -> String:
	if game_id == "daily-rift":
		return "daily-rift-%s" % str(EndgameDirector.get_today_daily()["date_key"])
	return game_id

func is_wave_game(game_id: String) -> bool:
	if game_id == "daily-rift":
		return WAVE_GAMES.has(str(EndgameDirector.get_today_daily()["realm_id"]))
	return WAVE_GAMES.has(game_id)

func format_wave(wave: int) -> String:
	return "Wave %d" % maxi(1, wave)

func format_score(game_id: String, entry: Dictionary) -> String:
	if is_wave_game(game_id):
		return format_wave(int(entry.get("best_wave", 1)))
	return format_duration_ms(int(entry.get("best_time_ms", MAX_TIME_MS)))

func _ensure_seeded_rivals() -> void:
	var changed := false
	for gid in SEEDED_RIVALS.keys():
		if not _cache.has(gid) or typeof(_cache[gid]) != TYPE_DICTIONARY:
			_cache[gid] = {}
		var bucket: Dictionary = _cache[gid]
		if bucket.size() < 4:
			for row in SEEDED_RIVALS[gid]:
				var suid: String = str(row[0])
				if not bucket.has(suid):
					if gid == "daily-rift" or is_wave_game(gid):
						bucket[suid] = {
							"uid": suid,
							"player_name": str(row[1]),
							"game_id": gid,
							"best_wave": int(row[2]),
							"best_time_ms": int(row[3]),
							"runs_completed": int(row[4]),
							"updated_at_ms": 1700000000000,
						}
					else:
						bucket[suid] = {
							"uid": suid,
							"player_name": str(row[1]),
							"game_id": gid,
							"best_time_ms": int(row[2]),
							"runs_completed": int(row[3]),
							"updated_at_ms": 1700000000000,
						}
					changed = true
			_cache[gid] = bucket
	if changed:
		_save_cache()

func is_firebase_configured() -> bool:
	return not _api_key.is_empty() and not _project_id.is_empty()

func format_duration_ms(ms: int) -> String:
	var safe: int = maxi(0, ms)
	if safe >= 60000:
		var mins: int = int(floor(float(safe) / 60000.0))
		var rem_sec: float = float(safe % 60000) / 1000.0
		var sec_str: String = "%05.2f" % rem_sec
		return "%d:%s" % [mins, sec_str]
	return "%.2fs" % (float(safe) / 1000.0)

func format_rank_badge(rank: int) -> String:
	match rank:
		1: return "🥇"
		2: return "🥈"
		3: return "🥉"
		_: return "#%d" % rank

func _clamp_time_ms(ms: int) -> int:
	return clampi(ms, MIN_TIME_MS, MAX_TIME_MS)

func _resolve_name() -> String:
	var n := SettingsStore.player_name.strip_edges()
	return n.substr(0, 20) if n.length() >= 2 else "Wanderer"

func get_uid() -> String:
	if not _local_uid.is_empty():
		return _local_uid
	_local_uid = "local_%s%d" % [str(randi() % 1000000), int(Time.get_unix_time_from_system()) % 10000]
	_save_cache()
	return _local_uid

func fetch_leaderboard(game_id: String, max_entries: int = 50) -> Dictionary:
	return _get_snapshot(game_id, max_entries)

func refresh_leaderboard_cloud(game_id: String) -> void:
	if not is_firebase_configured():
		return
	if bool(_fetching.get(game_id, false)):
		return
	_fetching[game_id] = true
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var board_id := _cloud_board_id(game_id)
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/leaderboards/%s/entries?pageSize=50" % [_project_id, board_id]
	http.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		_fetching[game_id] = false
		if code != 200:
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY:
			return
		var docs: Array = (parsed as Dictionary).get("documents", [])
		var cloud_bucket: Dictionary = {}
		for doc in docs:
			if typeof(doc) != TYPE_DICTIONARY:
				continue
			var fields: Dictionary = (doc as Dictionary).get("fields", {})
			var doc_name: String = str((doc as Dictionary).get("name", ""))
			var fallback_uid := doc_name.get_file()
			var uid := str(_fs_val(fields, "uid", fallback_uid))
			var pname := str(_fs_val(fields, "playerName", "Wanderer"))
			var best_ms := int(_fs_val(fields, "bestTimeMs", MAX_TIME_MS))
			var best_wave := int(_fs_val(fields, "bestWave", 0))
			var runs := int(_fs_val(fields, "runsCompleted", 1))
			var upd_ms := _fs_time_ms(fields, "updatedAt")
			if uid.is_empty():
				continue
			cloud_bucket[uid] = {
				"uid": uid,
				"player_name": pname,
				"game_id": game_id,
				"best_wave": best_wave,
				"best_time_ms": _clamp_time_ms(best_ms),
				"runs_completed": maxi(1, runs),
				"updated_at_ms": upd_ms,
			}
		_cloud_cache[game_id] = cloud_bucket
		_cloud_synced[game_id] = true
		leaderboard_updated.emit(game_id)
	)
	var err := http.request(url, [], HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		_fetching[game_id] = false

static func _fs_val(fields: Dictionary, key: String, default_val: Variant) -> Variant:
	if not fields.has(key) or typeof(fields[key]) != TYPE_DICTIONARY:
		return default_val
	var f: Dictionary = fields[key]
	if f.has("stringValue"):
		return str(f["stringValue"])
	if f.has("integerValue"):
		return int(str(f["integerValue"]))
	if f.has("doubleValue"):
		return float(f["doubleValue"])
	return default_val

static func _fs_time_ms(fields: Dictionary, key: String) -> int:
	if not fields.has(key) or typeof(fields[key]) != TYPE_DICTIONARY:
		return 0
	var f: Dictionary = fields[key]
	if f.has("timestampValue"):
		var iso := str(f["timestampValue"])
		var unix := Time.get_unix_time_from_datetime_string(iso)
		return int(unix) * 1000
	if f.has("integerValue"):
		return int(str(f["integerValue"]))
	return 0

func _active_bucket(game_id: String) -> Dictionary:
	if bool(_cloud_synced.get(game_id, false)):
		var cb: Dictionary = _cloud_cache.get(game_id, {})
		if not cb.is_empty():
			return cb
	return _cache.get(game_id, {})

func submit_wave_run(game_id: String, waves_cleared: int, survival_ms: int) -> Dictionary:
	var uid := get_uid()
	var pname := _resolve_name()
	var w_score := maxi(1, waves_cleared)
	var clamped_ms := _clamp_time_ms(survival_ms)
	var now_ms := int(Time.get_unix_time_from_system() * 1000.0)

	if not _cache.has(game_id):
		_cache[game_id] = {}
	var bucket: Dictionary = _active_bucket(game_id).duplicate(true)

	var before_ranked := _rank_bucket(bucket, uid, game_id)
	var prev_entry: Dictionary = bucket.get(uid, {})
	var prev_rank: int = -1
	var prev_best_wave: int = -1
	var prev_best_ms: int = clamped_ms
	if not prev_entry.is_empty():
		prev_best_wave = int(prev_entry.get("best_wave", 0))
		prev_best_ms = int(prev_entry.get("best_time_ms", clamped_ms))
		for e in before_ranked:
			if e["uid"] == uid:
				prev_rank = int(e["rank"])
				break

	var is_new_best := prev_best_wave < 0 or w_score > prev_best_wave or (w_score == prev_best_wave and clamped_ms > prev_best_ms)
	var best_wave := w_score if is_new_best else prev_best_wave
	var best_time := clamped_ms if is_new_best else prev_best_ms
	var runs := int(prev_entry.get("runs_completed", 0)) + 1

	var entry := {
		"uid": uid,
		"player_name": pname,
		"game_id": game_id,
		"best_wave": best_wave,
		"best_time_ms": best_time,
		"runs_completed": runs,
		"updated_at_ms": now_ms,
	}
	bucket[uid] = entry
	_cache[game_id][uid] = entry
	if bool(_cloud_synced.get(game_id, false)):
		_cloud_cache[game_id][uid] = entry
	_save_cache()

	if is_firebase_configured():
		_sync_completion_cloud_async(game_id, pname, best_time, runs, best_wave)

	var after_ranked := _rank_bucket(bucket, uid, game_id)
	var new_rank := 1
	for e in after_ranked:
		if e["uid"] == uid:
			new_rank = int(e["rank"])
			break

	var slices := _build_flip_slices(after_ranked, uid, pname, prev_rank, prev_best_ms, new_rank, after_ranked.size())
	return {
		"game_id": game_id,
		"uid": uid,
		"player_name": pname,
		"score_mode": "wave",
		"wave_reached": w_score,
		"best_wave": best_wave,
		"elapsed_ms": clamped_ms,
		"best_time_ms": best_time,
		"is_new_best": is_new_best,
		"previous_rank": prev_rank,
		"new_rank": new_rank,
		"total_players": after_ranked.size(),
		"ranks_gained": slices["ranks_gained"],
		"surpassed_names": slices["surpassed_names"],
		"before_slice": slices["before_slice"],
		"after_slice": slices["after_slice"],
		"source": "cloud" if (is_firebase_configured() and bool(_cloud_synced.get(game_id, false))) else "local",
	}

func submit_stage_completion(game_id: String, elapsed_ms: int) -> Dictionary:
	if is_wave_game(game_id):
		return submit_wave_run(game_id, maxi(1, elapsed_ms), 3000)
	var uid := get_uid()
	var pname := _resolve_name()
	var clamped := _clamp_time_ms(elapsed_ms)
	var now_ms := int(Time.get_unix_time_from_system() * 1000.0)

	if not _cache.has(game_id):
		_cache[game_id] = {}
	var bucket: Dictionary = _active_bucket(game_id).duplicate(true)

	var before_ranked := _rank_bucket(bucket, uid, game_id)
	var prev_entry: Dictionary = bucket.get(uid, {})
	var prev_rank: int = -1
	var prev_best: int = -1
	if not prev_entry.is_empty():
		prev_best = int(prev_entry.get("best_time_ms", clamped))
		for e in before_ranked:
			if e["uid"] == uid:
				prev_rank = int(e["rank"])
				break

	var is_new_best := prev_best < 0 or clamped < prev_best
	var best_time := clamped if is_new_best else prev_best
	var runs := int(prev_entry.get("runs_completed", 0)) + 1

	var entry := {
		"uid": uid,
		"player_name": pname,
		"game_id": game_id,
		"best_time_ms": best_time,
		"runs_completed": runs,
		"updated_at_ms": now_ms,
	}
	bucket[uid] = entry
	_cache[game_id][uid] = entry
	if bool(_cloud_synced.get(game_id, false)):
		_cloud_cache[game_id][uid] = entry
	_save_cache()

	if is_firebase_configured():
		_sync_completion_cloud_async(game_id, pname, best_time, runs)

	var after_ranked := _rank_bucket(bucket, uid, game_id)
	var new_rank := 1
	for e in after_ranked:
		if e["uid"] == uid:
			new_rank = int(e["rank"])
			break

	var slices := _build_flip_slices(after_ranked, uid, pname, prev_rank, prev_best, new_rank, after_ranked.size())
	return {
		"game_id": game_id,
		"uid": uid,
		"player_name": pname,
		"elapsed_ms": clamped,
		"best_time_ms": best_time,
		"is_new_best": is_new_best,
		"previous_rank": prev_rank,
		"new_rank": new_rank,
		"total_players": after_ranked.size(),
		"ranks_gained": slices["ranks_gained"],
		"surpassed_names": slices["surpassed_names"],
		"before_slice": slices["before_slice"],
		"after_slice": slices["after_slice"],
		"source": "cloud" if (is_firebase_configured() and bool(_cloud_synced.get(game_id, false))) else "local",
	}

func sync_player_name(new_name: String) -> void:
	var uid := get_uid()
	for gid in _cache.keys():
		var bucket: Dictionary = _cache[gid]
		if bucket.has(uid):
			bucket[uid]["player_name"] = new_name
			if is_firebase_configured():
				_sync_completion_cloud_async(gid, new_name, int(bucket[uid]["best_time_ms"]), int(bucket[uid]["runs_completed"]))
	for gid in _cloud_cache.keys():
		var cb: Dictionary = _cloud_cache[gid]
		if cb.has(uid):
			cb[uid]["player_name"] = new_name
	_save_cache()

func _rank_bucket(bucket: Dictionary, current_uid: String, game_id: String = "") -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	var wave_mode := is_wave_game(game_id)
	for k in bucket.keys():
		var raw: Dictionary = bucket[k]
		arr.append({
			"uid": str(raw.get("uid", k)),
			"player_name": str(raw.get("player_name", "Wanderer")),
			"game_id": str(raw.get("game_id", game_id)),
			"best_wave": int(raw.get("best_wave", 0)),
			"best_time_ms": int(raw.get("best_time_ms", MAX_TIME_MS)),
			"runs_completed": int(raw.get("runs_completed", 1)),
			"updated_at_ms": int(raw.get("updated_at_ms", 0)),
			"is_current_user": str(raw.get("uid", k)) == current_uid,
		})
	if wave_mode:
		arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["best_wave"]) != int(b["best_wave"]):
				return int(a["best_wave"]) > int(b["best_wave"])
			return int(a["best_time_ms"]) > int(b["best_time_ms"])
		)
	else:
		arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["best_time_ms"]) != int(b["best_time_ms"]):
				return int(a["best_time_ms"]) < int(b["best_time_ms"])
			return int(a["updated_at_ms"]) < int(b["updated_at_ms"])
		)
	for i in range(arr.size()):
		arr[i]["rank"] = i + 1
	return arr

func _get_snapshot(game_id: String, max_entries: int) -> Dictionary:
	var uid := get_uid()
	var is_cloud := is_firebase_configured() and bool(_cloud_synced.get(game_id, false)) and not (_cloud_cache.get(game_id, {}) as Dictionary).is_empty()
	var bucket: Dictionary = _active_bucket(game_id)
	var ranked := _rank_bucket(bucket, uid, game_id)
	var my_entry: Variant = null
	var my_rank: int = -1
	for e in ranked:
		if e["uid"] == uid:
			my_entry = e
			my_rank = int(e["rank"])
			break
	var sliced := ranked.slice(0, mini(max_entries, ranked.size()))
	return {
		"game_id": game_id,
		"entries": sliced,
		"my_entry": my_entry,
		"my_rank": my_rank,
		"total_players": ranked.size(),
		"source": "cloud" if is_cloud else "local",
		"offline": not is_cloud,
	}

func _build_flip_slices(ranked_after: Array[Dictionary], uid: String, _pname: String, prev_rank: int, prev_best: int, new_rank: int, total_players: int) -> Dictionary:
	var my_idx := -1
	for i in range(ranked_after.size()):
		if ranked_after[i]["uid"] == uid:
			my_idx = i
			break
	var window_size := 5
	var slice_start := 0
	if my_idx >= 0:
		slice_start = maxi(0, mini(my_idx - 1, maxi(0, ranked_after.size() - window_size)))
	var after_slice: Array[Dictionary] = []
	for i in range(slice_start, mini(slice_start + window_size, ranked_after.size())):
		var copy := ranked_after[i].duplicate()
		copy["is_current_user"] = (copy["uid"] == uid)
		after_slice.append(copy)

	var ranks_gained: int = 0
	if prev_rank > 0:
		ranks_gained = maxi(0, prev_rank - new_rank)
	else:
		ranks_gained = maxi(0, total_players - new_rank)

	if ranks_gained <= 0 or my_idx < 0:
		return {
			"before_slice": after_slice.duplicate(true),
			"after_slice": after_slice,
			"ranks_gained": 0,
			"surpassed_names": [],
		}

	var surpassed_names: Array[String] = []
	var others_before: Array[Dictionary] = []
	var my_after: Dictionary = {}
	for e in after_slice:
		if e["uid"] == uid:
			my_after = e.duplicate()
		else:
			if int(e["rank"]) > new_rank and (prev_rank < 0 or int(e["rank"]) <= prev_rank):
				surpassed_names.append(str(e["player_name"]))
			var o := e.duplicate()
			if int(o["rank"]) > new_rank:
				o["rank"] = int(o["rank"]) - 1
			o["is_current_user"] = false
			others_before.append(o)

	my_after["rank"] = prev_rank if prev_rank > 0 else total_players
	if prev_best > 0:
		my_after["best_time_ms"] = prev_best
	my_after["is_current_user"] = true
	others_before.append(my_after)
	return {
		"before_slice": others_before,
		"after_slice": after_slice,
		"ranks_gained": ranks_gained,
		"surpassed_names": surpassed_names,
	}

func _sync_completion_cloud_async(game_id: String, pname: String, best_time_ms: int, runs_completed: int, best_wave: int = 0) -> void:
	if _id_token.is_empty():
		var auth_http := HTTPRequest.new()
		auth_http.timeout = 6.0
		add_child(auth_http)
		var url := "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=%s" % _api_key
		auth_http.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
			auth_http.queue_free()
			if code == 200:
				var json: Variant = JSON.parse_string(body.get_string_from_utf8())
				if typeof(json) == TYPE_DICTIONARY:
					_id_token = str(json.get("idToken", ""))
					_refresh_token = str(json.get("refreshToken", ""))
					var remote_uid := str(json.get("localId", ""))
					if not remote_uid.is_empty():
						_local_uid = remote_uid
						_save_cache()
					_save_auth()
					_commit_score_rest(game_id, pname, best_time_ms, runs_completed, true, best_wave)
		)
		auth_http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"returnSecureToken": true}))
	else:
		_commit_score_rest(game_id, pname, best_time_ms, runs_completed, true, best_wave)

func _commit_score_rest(game_id: String, pname: String, best_time_ms: int, runs_completed: int, allow_refresh: bool, best_wave: int = 0) -> void:
	if _id_token.is_empty() or _local_uid.is_empty():
		return
	var http := HTTPRequest.new()
	http.timeout = 6.0
	add_child(http)
	var board_id := _cloud_board_id(game_id)
	var doc_path := "projects/%s/databases/(default)/documents/leaderboards/%s/entries/%s" % [_project_id, board_id, _local_uid]
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents:commit" % _project_id
	var fs_fields := {
		"uid": {"stringValue": _local_uid},
		"playerName": {"stringValue": pname},
		"gameId": {"stringValue": game_id},
		"bestTimeMs": {"integerValue": str(best_time_ms)},
		"runsCompleted": {"integerValue": str(runs_completed)},
	}
	if best_wave > 0:
		fs_fields["bestWave"] = {"integerValue": str(best_wave)}
	var payload := {
		"writes": [
			{
				"update": {
					"name": doc_path,
					"fields": fs_fields,
				},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			},
		],
	}
	http.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		http.queue_free()
		if code == 200:
			refresh_leaderboard_cloud(game_id)
		elif (code == 401 or code == 403) and allow_refresh and not _refresh_token.is_empty():
			_refresh_id_token_and_retry(game_id, pname, best_time_ms, runs_completed, best_wave)
	)
	var headers := ["Content-Type: application/json", "Authorization: Bearer " + _id_token]
	http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))

func _refresh_id_token_and_retry(game_id: String, pname: String, best_time_ms: int, runs_completed: int, best_wave: int = 0) -> void:
	var http := HTTPRequest.new()
	http.timeout = 6.0
	add_child(http)
	var url := "https://securetoken.googleapis.com/v1/token?key=%s" % _api_key
	http.request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		if code == 200:
			var json: Variant = JSON.parse_string(body.get_string_from_utf8())
			if typeof(json) == TYPE_DICTIONARY:
				_id_token = str(json.get("id_token", ""))
				_refresh_token = str(json.get("refresh_token", _refresh_token))
				_save_auth()
				_commit_score_rest(game_id, pname, best_time_ms, runs_completed, false, best_wave)
	)
	http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"grant_type": "refresh_token", "refresh_token": _refresh_token}))

func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		_api_key = str(cfg.get_value("firebase", "api_key", "")).strip_edges()
		_project_id = str(cfg.get_value("firebase", "project_id", "")).strip_edges()

func _load_auth() -> void:
	if not FileAccess.file_exists(AUTH_PATH):
		return
	var f := FileAccess.open(AUTH_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	_id_token = str(d.get("id_token", ""))
	_refresh_token = str(d.get("refresh_token", ""))
	var saved_uid := str(d.get("uid", ""))
	if not saved_uid.is_empty():
		_local_uid = saved_uid

func _save_auth() -> void:
	var f := FileAccess.open(AUTH_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"uid": _local_uid, "id_token": _id_token, "refresh_token": _refresh_token}, "\t"))

func _load_cache() -> void:
	if not FileAccess.file_exists(CACHE_PATH):
		return
	var f := FileAccess.open(CACHE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	if _local_uid.is_empty():
		_local_uid = str(d.get("uid", ""))
	if typeof(d.get("entries")) == TYPE_DICTIONARY:
		_cache = d["entries"]

func _save_cache() -> void:
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"uid": _local_uid, "entries": _cache}, "\t"))
