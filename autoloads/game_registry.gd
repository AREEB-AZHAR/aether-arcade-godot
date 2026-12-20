extends Node
## Global pluggable Game Registry & version metadata for Aether Arcade (v1.6.3).

const APP_VERSION: String = "v1.6.3"

const GAMES: Array[Dictionary] = [
	{
		"id": "runeslinger",
		"scene_path": "res://games/runeslinger/runeslinger.tscn",
		"loading_image": "res://assets/art/loading-runeslinger.png",
		"loading_tip": "Tip: Press 1, 2, or 3 mid-fight to trigger Chrono-Forge slow-motion and match elemental weaknesses for 2x damage.",
		"title": "Runeslinger: Shattered Isles",
		"subtitle": "Procedural Spell-Forging Bullet-Hell RPG",
		"genre": "Action RPG",
		"hero_name": "Vaelen",
		"hero_role": "Oathbound Arcanist",
		"accent_color": Color("#38bdf8"),
		"secondary_color": Color("#f97316"),
		"accent_hex": "#38bdf8",
		"secondary_hex": "#f97316",
		"description": "Shatter 3 outer shrines and defeat the Arch-Runesmith.",
		"controls": [
			{"keys": "W A S D", "action": "Strafe across floating islands"},
			{"keys": "Mouse Aim & Click", "action": "Aim & fire compiled spell wand"},
			{"keys": "Space", "action": "Aether Dash with invulnerability frames"},
			{"keys": "1 • 2 • 3", "action": "Swap Core, Form & Catalyst (25% Slow-Mo)"},
		],
	},
	{
		"id": "aether-clock",
		"scene_path": "res://games/aether-clock/aether_clock.tscn",
		"loading_image": "res://assets/art/loading-aether-clock.png",
		"loading_tip": "Tip: Use your 8-Way Quick-Dash from the start (hold Up + Dash to soar straight up!), fire your Flintlock downward for recoil-jumps, and Rapier-parry enemy magma orbs for massive counter-crits.",
		"title": "Aether-Clock Citadel",
		"subtitle": "120-Second Time-Loop Metroidvania",
		"genre": "Metroidvania",
		"hero_name": "Seraphina",
		"hero_role": "Chrono-Dragoon",
		"accent_color": Color("#fbbf24"),
		"secondary_color": Color("#c084fc"),
		"accent_hex": "#fbbf24",
		"secondary_hex": "#c084fc",
		"description": "Claim the Apex Chrono-Seal before the 120s clock ends.",
		"controls": [
			{"keys": "A D / Left-Right", "action": "Run & steer aerial momentum"},
			{"keys": "W / Space / S", "action": "Variable Jump & Drop through Brass Grates"},
			{"keys": "Left Click / Right Click", "action": "Flintlock Recoil-Shot & Rapier Parry/Siphon"},
			{"keys": "Shift / R", "action": "8-Way Quick-Dash / Phase-Shift & Manual Rewind"},
		],
	},
	{
		"id": "chrono-siege",
		"scene_path": "res://games/chrono-siege/chrono_siege.tscn",
		"loading_image": "res://assets/art/loading-chrono-siege.png",
		"loading_tip": "Tip: Shoot past shielded Iron Bulwark Knights, roll behind them with Space, and yank your Tether-Bolt back for 1.5x backstab damage.",
		"title": "Chrono-Siege: The Last Bastion",
		"subtitle": "Tactical Single-Bolt Tether Crossbow RPG",
		"genre": "Tactical Action",
		"hero_name": "Kaelen",
		"hero_role": "Valley Tether-Warden",
		"accent_color": Color("#34d399"),
		"secondary_color": Color("#fbbf24"),
		"accent_hex": "#34d399",
		"secondary_hex": "#fbbf24",
		"description": "Liberate 3 valley outposts and defeat the Siege Golem.",
		"controls": [
			{"keys": "W A S D", "action": "Navigate valley roads & ruin cover"},
			{"keys": "Left Click", "action": "Launch Tether-Bolt (Click again to Yank!)"},
			{"keys": "Right Click / E", "action": "Recall pinned bolt through enemy backs"},
			{"keys": "Space / Q", "action": "Ranger Dodge-Roll & Deploy Spike Trap"},
		],
	},
	{
		"id": "sky-forge",
		"scene_path": "res://games/sky-forge/sky_forge.tscn",
		"loading_image": "res://assets/art/loading-sky-forge.png",
		"loading_tip": "Tip: Graze close to enemy plasma orbs to charge your Aether Nova faster, then unleash E / NOVA to vaporize bullets and pierce the Dreadnought!",
		"title": "Sky-Forge: Aether Dreadnought",
		"subtitle": "Arcade Steampunk Airship Boss-Rush",
		"genre": "Sky Shooter",
		"hero_name": "Lyra",
		"hero_role": "Aether-Wing Ace",
		"accent_color": Color("#f43f5e"),
		"secondary_color": Color("#c084fc"),
		"accent_hex": "#f43f5e",
		"secondary_hex": "#c084fc",
		"description": "Destroy 3 Escort Frigates and shatter the Aether Dreadnought.",
		"controls": [
			{"keys": "W A S D", "action": "360° Free-Flight across the storm cloud-sea"},
			{"keys": "Mouse Aim & Click", "action": "Fire Twin Aether Autocannons"},
			{"keys": "Space", "action": "Afterburner Barrel-Roll (invulnerable boost)"},
			{"keys": "Right Click / E", "action": "Aether Nova (vaporize bullets & pierce boss)"},
		],
	},
]

const GAUNTLET_ORDER: Array[String] = ["runeslinger", "aether-clock", "chrono-siege", "sky-forge"]

const GAUNTLET_META: Dictionary = {
	"id": "gauntlet",
	"title": "Shattered Realms Gauntlet",
	"subtitle": "Clear All 4 Realms in One Continuous Run",
	"genre": "4-Realm Gauntlet",
	"hero_name": "All Champions",
	"hero_role": "Rift Conqueror",
	"accent_color": Color("#fbbf24"),
	"secondary_color": Color("#38bdf8"),
	"description": "Conquer Runeslinger, Aether-Clock, Chrono-Siege & Sky-Forge back-to-back through Boss Rift Portals.",
}

const HEROIC_PRESETS: Array[String] = [
	"AetherVanguard", "ChronoDragoon", "RiftArcanist", "BastionWarden",
	"StarlightSage", "ClockworkAce", "DawnSlinger", "IronSentinel",
	"VoidStrider", "Runeblade", "GildedRanger", "Skyforged",
]

func find_game_by_id(game_id: String) -> Dictionary:
	if game_id == "gauntlet":
		return GAUNTLET_META
	for g in GAMES:
		if g["id"] == game_id:
			return g
	return {}

func get_genres() -> Array[String]:
	var out: Array[String] = ["ALL"]
	for g in GAMES:
		var genre: String = str(g["genre"])
		if not out.has(genre):
			out.append(genre)
	return out

func pick_random_game_id() -> String:
	var base: String = HEROIC_PRESETS[randi() % HEROIC_PRESETS.size()]
	var num: int = 10 + (randi() % 89)
	return (base + str(num)).substr(0, 20)
