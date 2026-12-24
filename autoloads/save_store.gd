extends Node
## Local player record store (plays, wins, personal bests) persisted to user://save.json.

const SAVE_PATH: String = "user://save.json"

var last_game_id: String = ""
var records: Dictionary = {}
var unlocked_codex: Dictionary = {}
var sparks: int = 0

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

func _persist() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"last_game_id": last_game_id, "sparks": sparks, "records": records, "unlocked_codex": unlocked_codex}, "\t"))
