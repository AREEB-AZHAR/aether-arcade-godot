class_name EndgameDirector
extends RefCounted
## Phase 3 Endgame Mastery Director:
##   1. Stackable Heat Dial (Turbo Foes, Double Elites, Drought, Enraged Boss -> up to 3.1x Sparks)
##   2. Deterministic UTC-Seeded Daily Rift (1 shared Realm + 2 wild Mutators + 2x Sparks + dedicated board)
##   3. Lightweight static runtime queries consumed cleanly by all 8 realms.

const HEAT_MODS: Array[Dictionary] = [
	{
		"id": "turbo_foes", "name": "Turbo Foes", "icon": "🔥", "heat": 1, "col": "#f97316",
		"desc": "Enemies move & attack +22% faster (+35% Sparks).",
	},
	{
		"id": "double_elites", "name": "Double Elites", "icon": "⚡", "heat": 1, "col": "#fde047",
		"desc": "+35% Elite spawn chance across every encounter (+35% Sparks).",
	},
	{
		"id": "no_heal_orbs", "name": "Blood Drought", "icon": "🩸", "heat": 2, "col": "#fb7185",
		"desc": "Slain foes drop zero HP heal orbs (+70% Sparks).",
	},
	{
		"id": "enraged_boss", "name": "Enraged Boss", "icon": "☠", "heat": 2, "col": "#c084fc",
		"desc": "Bosses & sub-bosses gain +45% HP & faster volleys (+70% Sparks).",
	},
]

const DAILY_REALMS: Array[String] = [
	"rift-blade", "cinder-rail", "sky-forge", "abyssal-vault",
	"astral-survivor", "runeslinger", "chrono-siege", "aether-clock",
]

const DAILY_MUTATORS: Array[Dictionary] = [
	{"id": "hyper_crit", "name": "Hyper-Crit", "icon": "⚡", "col": "#fde047", "desc": "+35% Crit Chance on every hit"},
	{"id": "glass_drive", "name": "Glass Hyperdrive", "icon": "🔥", "col": "#fb7185", "desc": "+45% DMG dealt, +35% DMG taken"},
	{"id": "elite_swarm", "name": "Elite Swarm", "icon": "☠", "col": "#c084fc", "desc": "+40% Elites & faster foes"},
	{"id": "mach_pace", "name": "Mach Pace", "icon": "💨", "col": "#38bdf8", "desc": "+22% Move Speed for everyone"},
	{"id": "blood_moon", "name": "Blood Moon", "icon": "🩸", "col": "#f43f5e", "desc": "No HP orbs — crits heal +4 HP"},
	{"id": "titan_boss", "name": "Titan Overlord", "icon": "👑", "col": "#f59e0b", "desc": "+45% Boss HP & 2x Spark haul"},
]

# Active Daily Rift runtime state (reset cleanly when exiting Daily Rift)
static var daily_active: bool = false
static var daily_info: Dictionary = {}

static func get_today_daily() -> Dictionary:
	var dt := Time.get_date_dict_from_system(true)
	var y: int = int(dt.get("year", 2026))
	var m: int = int(dt.get("month", 1))
	var d: int = int(dt.get("day", 1))
	var date_key := "%04d-%02d-%02d" % [y, m, d]
	var day_num: int = y * 10000 + m * 100 + d
	var h: int = abs((day_num * 2654435761) ^ (day_num >> 5))
	var realm_id: String = DAILY_REALMS[h % DAILY_REALMS.size()]
	var m1_idx: int = (h / 7) % DAILY_MUTATORS.size()
	var m2_idx: int = (m1_idx + 1 + ((h / 31) % (DAILY_MUTATORS.size() - 1))) % DAILY_MUTATORS.size()
	var mut1: Dictionary = DAILY_MUTATORS[m1_idx]
	var mut2: Dictionary = DAILY_MUTATORS[m2_idx]
	return {
		"date_key": date_key,
		"seed": h % 2147483647,
		"realm_id": realm_id,
		"mutators": [mut1, mut2],
		"mutator_ids": [str(mut1["id"]), str(mut2["id"])],
		"banner": "%s %s  +  %s %s" % [str(mut1["icon"]), str(mut1["name"]), str(mut2["icon"]), str(mut2["name"])],
	}

static func start_daily() -> Dictionary:
	daily_info = get_today_daily()
	daily_active = true
	seed(int(daily_info["seed"]))
	return daily_info

static func stop_daily() -> void:
	daily_active = false
	daily_info = {}
	randomize()

static func has_daily_mutator(mid: String) -> bool:
	if not daily_active:
		return false
	var ids: Array = daily_info.get("mutator_ids", [])
	return ids.has(mid)

static func get_active_heat_level() -> int:
	return 2 if daily_active else SaveStore.get_heat_level()

static func get_spark_mult() -> float:
	if daily_active:
		return 2.0 + (0.5 if has_daily_mutator("titan_boss") else 0.0)
	return 1.0 + float(SaveStore.get_heat_level()) * 0.35

static func get_enemy_hp_mult(is_boss_or_sub: bool = false) -> float:
	var m := 1.0
	if is_boss_or_sub and (SaveStore.is_heat_on("enraged_boss") or has_daily_mutator("titan_boss")):
		m *= 1.45
	return m

static func get_enemy_spd_mult() -> float:
	var m := 1.0
	if SaveStore.is_heat_on("turbo_foes") or has_daily_mutator("elite_swarm") or has_daily_mutator("mach_pace"):
		m *= 1.22
	return m

static func get_player_spd_mult() -> float:
	return 1.22 if has_daily_mutator("mach_pace") else 1.0

static func get_elite_bonus() -> float:
	var b := 0.0
	if SaveStore.is_heat_on("double_elites"):
		b += 0.35
	if has_daily_mutator("elite_swarm"):
		b += 0.40
	return b

static func block_heal_orbs() -> bool:
	return SaveStore.is_heat_on("no_heal_orbs") or has_daily_mutator("blood_moon")

static func get_player_dmg_mult() -> float:
	return 1.45 if has_daily_mutator("glass_drive") else 1.0

static func get_player_taken_mult() -> float:
	return 1.35 if has_daily_mutator("glass_drive") else 1.0

static func get_bonus_crit_chance() -> float:
	return 0.35 if has_daily_mutator("hyper_crit") else 0.0

static func get_bonus_crit_heal() -> float:
	return 4.0 if has_daily_mutator("blood_moon") else 0.0
