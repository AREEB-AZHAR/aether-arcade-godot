extends Node
## Leaderboard Service: Local persistent standings (user://leaderboard_cache.json) +
## optional live Firebase Firestore REST API sync (reads res://firebase_config.cfg if present).
## Implements exact FLIP slice calculation matching src/firebase/LeaderboardService.ts.

const CACHE_PATH: String = "user://leaderboard_cache.json"
const AUTH_PATH: String = "user://auth.json"
const CONFIG_PATH: String = "res://firebase_config.cfg"
const MIN_TIME_MS: int = 3000
const MAX_TIME_MS: int = 3600000

var _local_uid: String = ""
var _cache: Dictionary = {} # game_id -> Dictionary[uid -> entry]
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
}

func _ready() -> void:
	_load_config()
	_load_cache()
	_ensure_seeded_rivals()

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

static func format_duration_ms(ms: int) -> String:
	var safe: int = maxi(0, ms)
	if safe >= 60000:
		var mins: int = safe / 60000
		var rem_sec: float = float(safe % 60000) / 1000.0
		var sec_str: String = "%05.2f" % rem_sec
		return "%d:%s" % [mins, sec_str]
	return "%.2fs" % (float(safe) / 1000.0)

static func format_rank_badge(rank: int) -> String:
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
	return _get_local_snapshot(game_id, max_entries)

func submit_stage_completion(game_id: String, elapsed_ms: int) -> Dictionary:
	var uid := get_uid()
	var pname := _resolve_name()
	var clamped := _clamp_time_ms(elapsed_ms)
	var now_ms := int(Time.get_unix_time_from_system() * 1000.0)

	if not _cache.has(game_id):
		_cache[game_id] = {}
	var bucket: Dictionary = _cache[game_id]

	var before_ranked := _rank_bucket(bucket, uid)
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

	bucket[uid] = {
		"uid": uid,
		"player_name": pname,
		"game_id": game_id,
		"best_time_ms": best_time,
		"runs_completed": runs,
		"updated_at_ms": now_ms,
	}
	_cache[game_id] = bucket
	_save_cache()

	# Optional async Firestore REST sync if configured (fire-and-forget with timeout)
	if is_firebase_configured():
		_sync_completion_cloud_async(game_id, pname, best_time, runs)

	var after_ranked := _rank_bucket(bucket, uid)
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
		"source": "cloud" if is_firebase_configured() else "local",
	}

func sync_player_name(new_name: String) -> void:
	var uid := get_uid()
	for gid in _cache.keys():
		var bucket: Dictionary = _cache[gid]
		if bucket.has(uid):
			bucket[uid]["player_name"] = new_name
	_save_cache()

func _rank_bucket(bucket: Dictionary, current_uid: String) -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for k in bucket.keys():
		var raw: Dictionary = bucket[k]
		arr.append({
			"uid": str(raw.get("uid", k)),
			"player_name": str(raw.get("player_name", "Wanderer")),
			"game_id": str(raw.get("game_id", "")),
			"best_time_ms": int(raw.get("best_time_ms", MAX_TIME_MS)),
			"runs_completed": int(raw.get("runs_completed", 1)),
			"updated_at_ms": int(raw.get("updated_at_ms", 0)),
			"is_current_user": str(raw.get("uid", k)) == current_uid,
		})
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["best_time_ms"]) != int(b["best_time_ms"]):
			return int(a["best_time_ms"]) < int(b["best_time_ms"])
		return int(a["updated_at_ms"]) < int(b["updated_at_ms"])
	)
	for i in range(arr.size()):
		arr[i]["rank"] = i + 1
	return arr

func _get_local_snapshot(game_id: String, max_entries: int) -> Dictionary:
	var uid := get_uid()
	var bucket: Dictionary = _cache.get(game_id, {})
	var ranked := _rank_bucket(bucket, uid)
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
		"source": "cloud" if is_firebase_configured() else "local",
		"offline": not is_firebase_configured(),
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

func _sync_completion_cloud_async(game_id: String, pname: String, best_time_ms: int, runs_completed: int) -> void:
	# Non-blocking Firestore REST commit using REQUEST_TIME server timestamp transform
	if _id_token.is_empty():
		var auth_http := HTTPRequest.new()
		auth_http.timeout = 4.0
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
					_commit_score_rest(game_id, pname, best_time_ms, runs_completed)
		)
		auth_http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"returnSecureToken": true}))
	else:
		_commit_score_rest(game_id, pname, best_time_ms, runs_completed)

func _commit_score_rest(game_id: String, pname: String, best_time_ms: int, runs_completed: int) -> void:
	if _id_token.is_empty() or _local_uid.is_empty():
		return
	var http := HTTPRequest.new()
	http.timeout = 4.0
	add_child(http)
	var doc_path := "projects/%s/databases/(default)/documents/leaderboards/%s/entries/%s" % [_project_id, game_id, _local_uid]
	var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents:commit" % _project_id
	var payload := {
		"writes": [
			{
				"update": {
					"name": doc_path,
					"fields": {
						"uid": {"stringValue": _local_uid},
						"playerName": {"stringValue": pname},
						"gameId": {"stringValue": game_id},
						"bestTimeMs": {"integerValue": str(best_time_ms)},
						"runsCompleted": {"integerValue": str(runs_completed)},
					},
				},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			},
		],
	}
	http.request_completed.connect(func(_r: int, _code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		http.queue_free()
	)
	var headers := ["Content-Type: application/json", "Authorization: Bearer " + _id_token]
	http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))

func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		_api_key = str(cfg.get_value("firebase", "api_key", "")).strip_edges()
		_project_id = str(cfg.get_value("firebase", "project_id", "")).strip_edges()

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
	_local_uid = str(d.get("uid", ""))
	if typeof(d.get("entries")) == TYPE_DICTIONARY:
		_cache = d["entries"]

func _save_cache() -> void:
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"uid": _local_uid, "entries": _cache}, "\t"))
