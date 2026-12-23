extends Node
## Minimalist Anthology Director (UFO 50 / Sekiro / Dead Cells style).
## No generic shard lore or radio popups — only crisp 1-line cartridge premises,
## 3-word entry goals, dramatic boss epithets, and clean arcade stamps.

const REALM_CARDS: Dictionary = {
	"runeslinger": {
		"premise": "Three seals left. Unmake the architect.",
		"entry_goal": "BREAK 3 SHRINES",
		"boss_name": "ARCH-RUNESMITH",
		"boss_epithet": "Keeper of the Broken Sky",
		"stamp": "Seals broken.",
	},
	"aether-clock": {
		"premise": "120 seconds until the bell drops. Climb.",
		"entry_goal": "CLAIM 4 SEALS",
		"boss_name": "THE PENDULUM",
		"boss_epithet": "Last Hour of the Spire",
		"stamp": "Clock held.",
	},
	"chrono-siege": {
		"premise": "Hold the gorge. Break the iron siege.",
		"entry_goal": "LIBERATE 3 OUTPOSTS",
		"boss_name": "SIEGE GOLEM",
		"boss_epithet": "Iron Gatebreaker",
		"stamp": "Valley held.",
	},
	"sky-forge": {
		"premise": "Storm front closing. Crack the flagship.",
		"entry_goal": "SINK 3 FRIGATES",
		"boss_name": "AETHER DREADNOUGHT",
		"boss_epithet": "Flagship of the Gale",
		"stamp": "Skies cleared.",
	},
	"abyssal-vault": {
		"premise": "Hull pressure critical. Break the relays and surface.",
		"entry_goal": "BREAK 3 RELAYS",
		"boss_name": "CLOCKWORK LEVIATHAN",
		"boss_epithet": "Terror of the Trench",
		"stamp": "Surfaced alive.",
	},
	"cinder-rail": {
		"premise": "The foundry furnace is redlining. Pull the kill-switch.",
		"entry_goal": "BREAK 3 CRUCIBLES",
		"boss_name": "ANVIL COLOSSUS",
		"boss_epithet": "Heart of the Kiln",
		"stamp": "Furnace cold.",
	},
	"rift-blade": {
		"premise": "Midnight rain. No backup. Hold the bridge until dawn.",
		"entry_goal": "HOLD THE BRIDGE",
		"boss_name": "SHOGUN KUROGANE",
		"boss_epithet": "Blade of the Rain",
		"stamp": "Dawn holds.",
	},
	"astral-survivor": {
		"premise": "Keep the sundial lit until sunrise.",
		"entry_goal": "SURVIVE THE NIGHT",
		"boss_name": "ECLIPSE WARDEN",
		"boss_epithet": "Keeper of Dusk",
		"stamp": "Night survived.",
	},
	"gauntlet": {
		"premise": "Six realms. One unbroken run.",
		"entry_goal": "CLEAR ALL SIX",
		"boss_name": "FINAL BREACH",
		"boss_epithet": "Six-Realm Gauntlet",
		"stamp": "Run complete.",
	},
}

func get_story(game_id: String) -> Dictionary:
	return REALM_CARDS.get(game_id, REALM_CARDS["runeslinger"])

func get_briefing(game_id: String) -> String:
	return str(get_story(game_id).get("premise", ""))

func get_epilogue(game_id: String) -> String:
	return str(get_story(game_id).get("stamp", ""))

func get_entry_goal(game_id: String) -> String:
	return str(get_story(game_id).get("entry_goal", ""))

func get_boss_card(game_id: String) -> Dictionary:
	var st := get_story(game_id)
	return {"name": str(st.get("boss_name", "")), "epithet": str(st.get("boss_epithet", ""))}

func unlock_realm_codex(game_id: String) -> bool:
	if SaveStore != null and SaveStore.has_method("unlock_codex"):
		return bool(SaveStore.call("unlock_codex", game_id))
	return false

func get_unlocked_count() -> int:
	var n := 0
	for gid in ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail", "rift-blade", "astral-survivor"]:
		if SaveStore != null and SaveStore.has_method("is_codex_unlocked") and bool(SaveStore.call("is_codex_unlocked", gid)):
			n += 1
	return n
