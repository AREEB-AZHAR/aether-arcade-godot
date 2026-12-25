extends Node
## Global pluggable Game Registry & version metadata for Aether Arcade (v1.6.4).

const APP_VERSION: String = "v1.6.4"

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
	{
		"id": "abyssal-vault",
		"scene_path": "res://games/abyssal-vault/abyssal_vault.tscn",
		"loading_image": "res://assets/art/loading-abyssal-vault.png",
		"loading_tip": "Tip: Trigger Sonar Depth-Charge (E / Right-Click) to stun Kraken-Drones and detonate incoming sea-mines before surfacing against the Leviathan!",
		"title": "Abyssal Vault: Leviathan's Wake",
		"subtitle": "Deep-Sea Steampunk Submersible Boss-Rush",
		"genre": "Abyssal Action",
		"hero_name": "Orin",
		"hero_role": "Nautilus-IX Captain",
		"accent_color": Color("#14b8a6"),
		"secondary_color": Color("#a855f7"),
		"accent_hex": "#14b8a6",
		"secondary_hex": "#a855f7",
		"description": "Shatter 3 Sunken Pressure Relays and defeat the Clockwork Leviathan.",
		"controls": [
			{"keys": "W A S D", "action": "Steer Nautilus-IX across the abyssal trench"},
			{"keys": "Mouse Aim & Click", "action": "Fire Bioluminescent Plasma Harpoons"},
			{"keys": "Space", "action": "Hydro-Jet Dash (invulnerable propulsion)"},
			{"keys": "Right Click / E", "action": "Sonar Depth-Charge (stun & clear mines)"},
		],
	},
	{
		"id": "cinder-rail",
		"scene_path": "res://games/cinder-rail/cinder_rail.tscn",
		"loading_image": "res://assets/art/loading-cinder-rail.png",
		"loading_tip": "Tip: Smash through Forge-Spiders with Piston Charge (Space) and unleash Anvil Quake (E / Right-Click) to shatter enemy magma bolts!",
		"title": "Cinder-Rail: Magma Foundry",
		"subtitle": "Armored Steampunk Mech Arena Brawler",
		"genre": "Mech Brawler",
		"hero_name": "Drax",
		"hero_role": "Vulcan-IV Forge-Knight",
		"accent_color": Color("#f97316"),
		"secondary_color": Color("#fbbf24"),
		"accent_hex": "#f97316",
		"secondary_hex": "#fbbf24",
		"description": "Destroy 3 Magma Crucibles and topple the Molten Anvil Colossus.",
		"controls": [
			{"keys": "W A S D", "action": "March Vulcan-IV across the molten foundry"},
			{"keys": "Mouse Aim & Click", "action": "Fire 3-Pellet Molten Scatter-Cannon"},
			{"keys": "Space", "action": "Piston Charge (invulnerable ram dash)"},
			{"keys": "Right Click / E", "action": "Anvil Quake (shockwave clears bolts & stuns)"},
		],
	},
	{
		"id": "rift-blade",
		"scene_path": "res://games/rift-blade/rift_blade.tscn",
		"loading_image": "res://assets/art/loading-rift-blade.png",
		"loading_tip": "Tip: Every kill instantly resets Blink-Slash! Time your Katana Parry (E / Right-Click) on red glints to deflect energy waves back for massive crits.",
		"title": "Rift-Blade: Neon Ronin",
		"subtitle": "Endless Katana Blink-Slash & Parry Wave Arena",
		"genre": "Melee Wave Arena",
		"score_mode": "wave",
		"standalone": true,
		"hero_name": "Kaito",
		"hero_role": "Neon Rift-Ronin",
		"accent_color": Color("#ec4899"),
		"secondary_color": Color("#a855f7"),
		"accent_hex": "#ec4899",
		"secondary_hex": "#a855f7",
		"description": "Chain Blink-Slashes & parry energy waves through escalating Samurai waves & Shogun Kurogane.",
		"controls": [
			{"keys": "W A S D", "action": "Footwork & arena positioning"},
			{"keys": "Mouse Aim & Click", "action": "Blink-Slash (kills reset cooldown!)"},
			{"keys": "Right Click / E", "action": "Katana Parry (reflect energy waves & stagger)"},
			{"keys": "Space", "action": "Shadow-Step evade (brief i-frames)"},
		],
	},
	{
		"id": "astral-survivor",
		"scene_path": "res://games/astral-survivor/astral_survivor.tscn",
		"loading_image": "res://assets/art/loading-astral-survivor.png",
		"loading_tip": "Tip: Dodge swarms & vacuum glowing XP gems to pick 1-tap Relic Upgrades. Your Orbital Blades, Arc Lightning & Solar Nova fire automatically!",
		"title": "Astral Survivor: Solar Vanguard",
		"subtitle": "Endless Auto-Battler Horde Wave Survival",
		"genre": "Horde Survival",
		"score_mode": "wave",
		"standalone": true,
		"hero_name": "Aurelia",
		"hero_role": "Solar Vanguard",
		"accent_color": Color("#eab308"),
		"secondary_color": Color("#06b6d4"),
		"accent_hex": "#eab308",
		"secondary_hex": "#06b6d4",
		"description": "Survive escalating Void Wraith waves, evolve auto-weapons with relics, and face the Eclipse Warden.",
		"controls": [
			{"keys": "W A S D", "action": "Weave through swarms & vacuum XP gems"},
			{"keys": "Auto-Weapons", "action": "Orbital Blades, Arc Lightning & Solar Nova"},
			{"keys": "Space", "action": "Astral Dash (invulnerable slip through hordes)"},
			{"keys": "1 • 2 • 3 / Tap", "action": "Pick a Relic Upgrade on Level-Up"},
		],
	},
]

const GAUNTLET_ORDER: Array[String] = ["runeslinger", "aether-clock", "chrono-siege", "sky-forge", "abyssal-vault", "cinder-rail"]

const GAUNTLET_META: Dictionary = {
	"id": "gauntlet",
	"title": "Shattered Realms Gauntlet",
	"subtitle": "Clear All 6 Realms in One Continuous Run",
	"genre": "6-Realm Gauntlet",
	"hero_name": "All Champions",
	"hero_role": "Rift Conqueror",
	"accent_color": Color("#fbbf24"),
	"secondary_color": Color("#38bdf8"),
	"description": "Conquer all 6 realms back-to-back through Boss Rift Portals in one unbroken run.",
}

const DAILY_META: Dictionary = {
	"id": "daily-rift",
	"title": "Daily Rift Challenge",
	"subtitle": "Seeded UTC Daily Realm + 2 Wild Mutators",
	"genre": "Daily Rift",
	"hero_name": "Daily Challenger",
	"hero_role": "Seeded Runner",
	"accent_color": Color("#c084fc"),
	"secondary_color": Color("#f472b6"),
	"description": "Shared UTC daily seed, 2 wild mutators, 2x Aether Sparks & daily global rankings.",
}

const HEROIC_PRESETS: Array[String] = [
	"AetherVanguard", "ChronoDragoon", "RiftArcanist", "BastionWarden",
	"StarlightSage", "ClockworkAce", "DawnSlinger", "IronSentinel",
	"VoidStrider", "Runeblade", "GildedRanger", "Skyforged",
]

func find_game_by_id(game_id: String) -> Dictionary:
	if game_id == "gauntlet":
		return GAUNTLET_META
	if game_id == "daily-rift":
		return DAILY_META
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
