extends Node
## Local player record store (plays, wins, personal bests) persisted to user://save.json.

const SAVE_PATH: String = "user://save.json"

var last_game_id: String = ""
var records: Dictionary = {}
var unlocked_codex: Dictionary = {}
var sparks: int = 0
var unlocked_relics: Dictionary = {}
var equipped_relics: Array[String] = []

func _ready() -> void:
	_load_save()

func mark_played(game_id: String) -> void:
	last_game_id = game_id
	var rec: Dictionary = records.get(game_id, {"plays": 0, "wins": 0})
	rec["plays"] = int(rec.get("plays", 0)) + 1
	rec["last_played_at"] = int(Time.get_unix_time_from_system() * 1000.0)
	records[game_id] = rec
	_persist()

func record_result(game_id: String, won: bool, best_label: String = "", numeric_value: float = -1.0, lower_is_better: bool = false) -> void:
	var rec: Dictionary = records.get(game_id, {"plays": 1, "wins": 0})
	if won:
		rec["wins"] = int(rec.get("wins", 0)) + 1
	if not best_label.is_empty() and numeric_value >= 0.0:
		var has_best: bool = rec.has("best_numeric")
		var is_better: bool = not has_best
		if has_best:
			var cur: float = float(rec["best_numeric"])
			is_better = (numeric_value < cur) if lower_is_better else (numeric_value > cur)
		if is_better:
			rec["best_numeric"] = numeric_value
			rec["best_score_label"] = best_label
	records[game_id] = rec
	_persist()

func get_record(game_id: String) -> Dictionary:
	return records.get(game_id, {"plays": 0, "wins": 0})

func get_total_wins() -> int:
	var total := 0
	for k in records.keys():
		total += int((records[k] as Dictionary).get("wins", 0))
	return total

func unlock_codex(game_id: String) -> bool:
	if bool(unlocked_codex.get(game_id, false)):
		return false
	unlocked_codex[game_id] = true
	_persist()
	return true

func is_codex_unlocked(game_id: String) -> bool:
	return bool(unlocked_codex.get(game_id, false))

func add_sparks(amount: int) -> int:
	if amount <= 0:
		return sparks
	sparks += amount
	_persist()
	return sparks

func is_relic_unlocked(relic_id: String) -> bool:
	return bool(unlocked_relics.get(relic_id, false))

func unlock_relic(relic_id: String) -> bool:
	if relic_id.is_empty() or bool(unlocked_relics.get(relic_id, false)):
		return false
	unlocked_relics[relic_id] = true
	if equipped_relics.size() < 2 and not equipped_relics.has(relic_id):
		equipped_relics.append(relic_id)
	_persist()
	return true

func buy_relic_with_sparks(relic_id: String, cost: int) -> bool:
	if is_relic_unlocked(relic_id) or sparks < cost:
		return false
	sparks -= cost
	unlocked_relics[relic_id] = true
	if equipped_relics.size() < 2 and not equipped_relics.has(relic_id):
		equipped_relics.append(relic_id)
	_persist()
	return true

func toggle_equip_relic(relic_id: String) -> Array[String]:
	if not is_relic_unlocked(relic_id):
		return equipped_relics
	if equipped_relics.has(relic_id):
		equipped_relics.erase(relic_id)
	else:
		if equipped_relics.size() >= 2:
			equipped_relics.pop_front()
		equipped_relics.append(relic_id)
	_persist()
	return equipped_relics

func has_equipped_relic(relic_id: String) -> bool:
	return equipped_relics.has(relic_id)

func get_unlocked_relic_count() -> int:
	return unlocked_relics.size()

func _backfill_relics_from_records() -> void:
	var realm_to_relic := {
		"runeslinger": "arcane_conduit",
		"aether-clock": "chrono_rewind",
		"chrono-siege": "tether_snare",
		"sky-forge": "graze_capacitor",
		"abyssal-vault": "sonar_pulse",
		"cinder-rail": "slag_detonator",
		"rift-blade": "ronin_afterimage",
		"astral-survivor": "solar_orbit",
	}
	var changed := false
	for gid_v in realm_to_relic.keys():
		var gid: String = str(gid_v)
		var rid: String = str(realm_to_relic[gid])
		if bool(unlocked_relics.get(rid, false)):
			continue
		var rec: Dictionary = records.get(gid, {})
		var won: bool = int(rec.get("wins", 0)) > 0
		var wave_ok: bool = (gid == "rift-blade" or gid == "astral-survivor") and float(rec.get("best_numeric", 0.0)) >= 4.0
		if won or wave_ok or bool(unlocked_codex.get(gid, false)):
			unlocked_relics[rid] = true
			changed = true
	if changed:
		_persist()

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	last_game_id = str(d.get("last_game_id", ""))
	sparks = maxi(0, int(d.get("sparks", 0)))
	if typeof(d.get("records")) == TYPE_DICTIONARY:
		records = d["records"]
	if typeof(d.get("unlocked_codex")) == TYPE_DICTIONARY:
		unlocked_codex = d["unlocked_codex"]
	if typeof(d.get("unlocked_relics")) == TYPE_DICTIONARY:
		unlocked_relics = d["unlocked_relics"]
	equipped_relics.clear()
	if typeof(d.get("equipped_relics")) == TYPE_ARRAY:
		for r in (d["equipped_relics"] as Array):
			var rs := str(r)
			if bool(unlocked_relics.get(rs, false)) and not equipped_relics.has(rs) and equipped_relics.size() < 2:
				equipped_relics.append(rs)
	_backfill_relics_from_records()

func _persist() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"last_game_id": last_game_id,
			"sparks": sparks,
			"records": records,
			"unlocked_codex": unlocked_codex,
			"unlocked_relics": unlocked_relics,
			"equipped_relics": equipped_relics,
		}, "\t"))
