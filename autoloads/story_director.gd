extends Node
## Cohesive indie narrative & objective director — "THE CHRONO-ARCHIVE".
## Supplies concise briefings, tiered HUD objectives, non-blocking radio/chronicle
## story beats, epilogue quotes, and persistent Meridian Shard Codex entries
## across all 8 realms + the 6-Realm Gauntlet.

signal transmission_triggered(speaker: String, emblem: String, text: String, accent: Color)

const OVERARCHING_LORE: String = (
	"When the Meridian Engine shattered, its Chrono-Heart split into shards across sky, stone, "
	+ "sea, foundry, and neon rift. Each realm's guardian drifted mad. As Archivist, you link "
	+ "with eight champions to recover the shards and silence the breach."
)

const REALM_STORIES: Dictionary = {
	"runeslinger": {
		"act": "ACT I · SHARD OF SKY",
		"shard": "Sky-Rune Shard",
		"speaker": "Vaelen",
		"emblem": "V",
		"briefing": "Three anchor shrines bind the floating isles to the Fracture. Shatter them to draw out the Arch-Runesmith.",
		"obj_phase1": "SHATTER OUTER SHRINES",
		"obj_phase2": "DEFEAT ARCH-RUNESMITH",
		"obj_portal": "ENTER THE MERIDIAN RIFT",
		"beats": {
			"start": "The rune-winds are tearing the isles apart. Break all three shrines!",
			"mid": "One shrine remains — the Arch-Runesmith feels the seal weakening.",
			"boss": "He rises from the fractured core! Swap runes to exploit his shield!",
			"win": "The Sky-Rune Shard stabilizes. The clockwork citadel awaits.",
		},
		"epilogue": "\"The wind settles beneath the floating stones. Shard I returns to the Archive.\"",
		"codex": "Once the chief architect of the floating archipelagos, the Arch-Runesmith etched forbidden catalysts to freeze his dying sky. Shattering his three shrines unravels his lock on gravity.",
	},
	"aether-clock": {
		"act": "ACT II · SHARD OF TIME",
		"shard": "Chrono-Gear Shard",
		"speaker": "Seraphina",
		"emblem": "S",
		"briefing": "The Citadel repeats its final 120 seconds before collapse. Climb fast and claim the Apex Chrono-Seal.",
		"obj_phase1": "CLAIM THE APEX CHRONO-SEAL",
		"obj_phase2": "OUTRUN THE 120s COLLAPSE",
		"obj_portal": "ENTER THE MERIDIAN RIFT",
		"beats": {
			"start": "One hundred and twenty seconds left on the pendulum. Ascend!",
			"mid": "Halfway up the spire — parry magma orbs to shave seconds clean!",
			"boss": "The Apex Seal burns bright above! Reach it before the chime!",
			"win": "The pendulum holds steady! A frozen hour is unlocked.",
		},
		"epilogue": "\"The great brass bell stops ringing in reverse. Shard II hums quietly.\"",
		"codex": "Every time the Citadel's mainspring snaps, Seraphina remembers the prior loop. Only seizing the Apex Chrono-Seal before midnight breaks the endless rewind.",
	},
	"chrono-siege": {
		"act": "ACT III · SHARD OF STONE",
		"shard": "Bastion Seal Shard",
		"speaker": "Kaelen",
		"emblem": "K",
		"briefing": "Iron Bulwark cohorts hold three valley outposts. Flank their shields with your Tether-Bolt and fell the Siege Golem.",
		"obj_phase1": "LIBERATE VALLEY OUTPOSTS",
		"obj_phase2": "TOPPLE THE SIEGE GOLEM",
		"obj_portal": "ENTER THE MERIDIAN RIFT",
		"beats": {
			"start": "Outposts locked down the gorge. Pin the bolt, roll behind, and yank!",
			"mid": "Two flags reclaimed. The ground trembles beneath the pass.",
			"boss": "The Siege Golem breaches the canyon wall — aim for its glowing back!",
			"win": "The valley breathes again. Next stop: the storm cloud-sea.",
		},
		"epilogue": "\"Banners of the Last Bastion catch the sun once more. Shard III recovered.\"",
		"codex": "Built to guard the valley aqueducts, the Siege Golem mistook Kaelen's rangers for invaders once its meridian compass shattered.",
	},
	"sky-forge": {
		"act": "ACT IV · SHARD OF STORM",
		"shard": "Tempest Core Shard",
		"speaker": "Lyra",
		"emblem": "L",
		"briefing": "Three escort frigates screen the rogue Aether Dreadnought. Ride the slipstreams, graze fire, and crack its hull.",
		"obj_phase1": "DESTROY ESCORT FRIGATES",
		"obj_phase2": "SHATTER AETHER DREADNOUGHT",
		"obj_portal": "ENTER THE MERIDIAN RIFT",
		"beats": {
			"start": "Slipstreams lit! Ride cyan currents and clip the escort frigates!",
			"mid": "Dreadnought shields flickering — fuel canisters make great chain-traps!",
			"boss": "Dreadnought inbound! Watch the telegraph beams and bank hard!",
			"phase2": "Its reactor hit overdrive! Graze shots to charge Aether Nova!",
			"win": "The storm ceiling parts. Deep below, the abyss calls.",
		},
		"epilogue": "\"Brass wreckage drifts into golden cloud-breaks. Shard IV secured.\"",
		"codex": "Sky-Forge's sky-docks once fueled peace convoys across the stratosphere. Now the flagship Dreadnought patrols on autopilot, defending a cracked Tempest Core.",
	},
	"abyssal-vault": {
		"act": "ACT V · SHARD OF DEPTH",
		"shard": "Trench Pearl Shard",
		"speaker": "Orin",
		"emblem": "O",
		"briefing": "Pressure relays keep the trench crushing Nautilus-IX. Sonar-stun guards, chain sea-mines, and surface past the Leviathan.",
		"obj_phase1": "SHATTER PRESSURE RELAYS",
		"obj_phase2": "DEFEAT CLOCKWORK LEVIATHAN",
		"obj_portal": "ENTER THE MERIDIAN RIFT",
		"beats": {
			"start": "Hull integrity green. Ping Sonar to reveal weak-points and detonate mines!",
			"mid": "Steam vents surging! Lure Kraken-Drones over the thermal plumes!",
			"boss": "Massive contact dead ahead — Clockwork Leviathan surfacing!",
			"phase2": "Thermal frenzy detected! Stay behind basalt cover during surges!",
			"win": "Sunlight pierces the silt. One final crucible remains.",
		},
		"epilogue": "\"The abyssal vault depressurizes with a solemn roar. Shard V logged.\"",
		"codex": "Forged to harvest geothermal tide-power, the Clockwork Leviathan coiled around the final trench relay after the Meridian cracked.",
	},
	"cinder-rail": {
		"act": "ACT VI · SHARD OF EMBER",
		"shard": "Anvil Heart Shard",
		"speaker": "Drax",
		"emblem": "D",
		"briefing": "The Magma Foundry overheats the whole rail line. Knock Forge-Spiders into lava trenches, break 3 Crucibles, and topple the Colossus.",
		"obj_phase1": "DESTROY MAGMA CRUCIBLES",
		"obj_phase2": "TOPPLE ANVIL COLOSSUS",
		"obj_portal": "ENTER THE MERIDIAN RIFT",
		"beats": {
			"start": "Foundry furnace is redlining! Ram spiders into the magma trenches!",
			"mid": "Slag barrels are live — trigger chain blasts near the Crucibles!",
			"boss": "The Molten Anvil Colossus marches down the rail! Dodge its slam rings!",
			"phase2": "Colossus overheated! Wait out the charge lane and unload scatter-fire!",
			"win": "The rail cools to dark iron. All six Meridian Shards resonate as one!",
		},
		"epilogue": "\"Steam hisses across quiet tracks. Shard VI completes the Meridian ring.\"",
		"codex": "Vulcan-IV's foundry once forged the very bolts holding the Meridian together. In its final fury, the Anvil Colossus tried to re-melt the world from within.",
	},
	"rift-blade": {
		"act": "RIFT ECHO · STANDALONE",
		"shard": "Neon Oath Echo",
		"speaker": "Kaito",
		"emblem": "K",
		"briefing": "An endless rain-slick rift where Shogun Kurogane's phantom army marches from both horizons. Deflect, chain, endure.",
		"obj_phase1": "SURVIVE SAMURAI WAVES",
		"obj_phase2": "PARRY SHOGUN KUROGANE",
		"beats": {
			"start": "Rain hides the blade. Kills reset Blink-Slash — never stop moving.",
			"mid": "Break shrine lanterns for vigor. Parries shatter armor and extend combos.",
			"boss": "Shogun Kurogane steps from the neon mist! Wait for the pink glint!",
			"win": "The echo resets, sharper than before. Your legend grows.",
		},
		"epilogue": "\"Neon rain washes the rooftops clean. The rift remembers your edge.\"",
		"codex": "Outside the six core realms drifts an echo-district caught between midnight and sunrise, where ronin settle debts across infinite waves.",
	},
	"astral-survivor": {
		"act": "RIFT ECHO · STANDALONE",
		"shard": "Solar Vow Echo",
		"speaker": "Aurelia",
		"emblem": "A",
		"briefing": "The Celestial Sanctuary is under siege by void swarms. Capture Solar Shrines, evolve relics, and survive the Eclipse Warden.",
		"obj_phase1": "ENDURE VOID SWARM WAVES",
		"obj_phase2": "BREAK THE ECLIPSE WARDEN",
		"beats": {
			"start": "Orbital blades online. Vacuum XP gems and shatter Astral Urns!",
			"mid": "A Solar Shrine awakens! Hold the ring to unleash Solar Judgment!",
			"boss": "The Eclipse Warden bends gravity! Escape its vortex pull!",
			"win": "Dawn holds over the sanctuary — for one more cycle.",
		},
		"epilogue": "\"The astrolabe resumes its slow golden turn. Starlight endures.\"",
		"codex": "When no champion watches the edge of the Fracture, void wraiths spill through. Aurelia stands the endless solar vigil alone.",
	},
	"gauntlet": {
		"act": "FINALE · 6-REALM CRUCIBLE",
		"shard": "Sovereign Meridian",
		"speaker": "Archive",
		"emblem": "Ω",
		"briefing": "Six corrupted realms linked by unstable boss portals. Claim every Meridian Shard in one unbroken run.",
		"obj_phase1": "CONQUER 6 REALMS IN ORDER",
		"obj_phase2": "SEAL THE FINAL BREACH",
		"beats": {
			"start": "All six breaches aligned! Clear each boss and leap through the rift portal.",
			"win": "The Meridian Engine sings whole once more. You are the Rift Conqueror.",
		},
		"epilogue": "\"Six realms aligned in one breath. The Chrono-Archive shines gold.\"",
		"codex": "Legends speak of a single continuous transit through sky, time, stone, storm, trench, and ember to restore the Meridian Engine before it drifts apart forever.",
	},
}

var _fired_beats: Dictionary = {}

func get_story(game_id: String) -> Dictionary:
	return REALM_STORIES.get(game_id, REALM_STORIES["runeslinger"])

func get_briefing(game_id: String) -> String:
	return str(get_story(game_id).get("briefing", ""))

func get_epilogue(game_id: String) -> String:
	return str(get_story(game_id).get("epilogue", ""))

func reset_run(game_id: String) -> void:
	_fired_beats[game_id] = {}

func fire_beat(game_id: String, beat_key: String, accent: Color = Color("#38bdf8")) -> void:
	if not _fired_beats.has(game_id):
		_fired_beats[game_id] = {}
	var seen: Dictionary = _fired_beats[game_id]
	if seen.has(beat_key):
		return
	var st := get_story(game_id)
	var beats: Dictionary = st.get("beats", {})
	if not beats.has(beat_key):
		return
	seen[beat_key] = true
	AudioFX.play("story_radio", 1.0, -3.0, 250)
	transmission_triggered.emit(str(st.get("speaker", "Archive")), str(st.get("emblem", "A")), str(beats[beat_key]), accent)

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
