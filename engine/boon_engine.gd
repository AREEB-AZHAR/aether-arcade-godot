class_name BoonEngine
extends RefCounted
## Shared multiplicative Boon & Duo Evolution engine for all Aether Arcade realms.
## Powers Second-0 Opening Drafts, milestone/level-up 3-card drafts, 8 rule-bending
## Boons across 4 synergy families (STORM / EMBER / PHANTOM / BLOOD), and 4 automatic
## Duo Evolutions that dramatically transform runs.

const BOONS: Array[Dictionary] = [
	{
		"id": "chain_arc", "name": "Chain Arc", "tag": "STORM", "pair": "echo_volley", "evo": "storm_engine",
		"col": "#38bdf8", "desc": "Attacks bounce lightning to 2 nearby foes (40% DMG).",
	},
	{
		"id": "echo_volley", "name": "Echo Volley", "tag": "STORM", "pair": "chain_arc", "evo": "storm_engine",
		"col": "#818cf8", "desc": "Every 3rd attack fires an echoing bonus strike (+28% DMG).",
	},
	{
		"id": "volatile_corpses", "name": "Volatile Corpses", "tag": "EMBER", "pair": "executioner", "evo": "chain_reaction",
		"col": "#f97316", "desc": "Slain enemies explode in a 130px fiery blast that chains.",
	},
	{
		"id": "executioner", "name": "Executioner", "tag": "EMBER", "pair": "volatile_corpses", "evo": "chain_reaction",
		"col": "#ef4444", "desc": "+120% Crit DMG against enemies below 35% HP.",
	},
	{
		"id": "dash_nova", "name": "Dash Nova", "tag": "PHANTOM", "pair": "shadow_momentum", "evo": "phantom_blitz",
		"col": "#c084fc", "desc": "Dashing releases a 150px shockwave that clears enemy bolts.",
	},
	{
		"id": "shadow_momentum", "name": "Shadow Momentum", "tag": "PHANTOM", "pair": "dash_nova", "evo": "phantom_blitz",
		"col": "#2dd4bf", "desc": "Kills cut 40% off dash/ability cooldowns + 14% move speed.",
	},
	{
		"id": "vampiric_edge", "name": "Vampiric Edge", "tag": "BLOOD", "pair": "glass_cannon", "evo": "crimson_fury",
		"col": "#fb7185", "desc": "Kills & crits heal +3 HP (tradeoff: -15% Max HP).",
	},
	{
		"id": "glass_cannon", "name": "Glass Cannon", "tag": "BLOOD", "pair": "vampiric_edge", "evo": "crimson_fury",
		"col": "#fde047", "desc": "+60% Damage dealt, +25% Damage taken.",
	},
	# Dead Cells-style Unlockable Boon Pool Expansions (buy permanently with Aether Sparks in Vault!)
	{
		"id": "frostbite", "name": "Frostbite", "tag": "FROST", "pair": "glacial_shards", "evo": "absolute_zero",
		"col": "#67e8f9", "expansion": true, "cost": 140,
		"desc": "Hits chill foes (-35% speed) and deal +24% bonus DMG to chilled targets.",
	},
	{
		"id": "glacial_shards", "name": "Glacial Shards", "tag": "FROST", "pair": "frostbite", "evo": "absolute_zero",
		"col": "#38bdf8", "expansion": true, "cost": 160,
		"desc": "Every 3rd hit bursts ice shards dealing 45% splash DMG around the target.",
	},
	{
		"id": "overclock_core", "name": "Overclock Core", "tag": "AETHER", "pair": "singularity_pull", "evo": "singularity_engine",
		"col": "#a78bfa", "expansion": true, "cost": 150,
		"desc": "+22% Move/Cooldown tempo & +22% Crit Chance on every attack.",
	},
	{
		"id": "singularity_pull", "name": "Singularity Pull", "tag": "AETHER", "pair": "overclock_core", "evo": "singularity_engine",
		"col": "#c084fc", "expansion": true, "cost": 170,
		"desc": "Crits pull nearby enemies inward & expose them (+30% bonus DMG).",
	},
]

const EVOLUTIONS: Dictionary = {
	"storm_engine": {
		"id": "storm_engine", "name": "STORM ENGINE", "icon": "⚡", "col": "#38bdf8",
		"desc": "Every hit unleashes 4-target forked lightning chains (+55% arc DMG)!",
	},
	"chain_reaction": {
		"id": "chain_reaction", "name": "CHAIN REACTION", "icon": "🔥", "col": "#f97316",
		"desc": "Corpse blasts auto-execute foes under 45% HP in room-clearing chains!",
	},
	"phantom_blitz": {
		"id": "phantom_blitz", "name": "PHANTOM BLITZ", "icon": "💫", "col": "#c084fc",
		"desc": "Dashing triggers a massive 200px double shockwave & resets dash on kill!",
	},
	"crimson_fury": {
		"id": "crimson_fury", "name": "CRIMSON FURY", "icon": "🩸", "col": "#fb7185",
		"desc": "Below 50% HP, EVERY attack becomes a lifestealing 1.85x mega-crit!",
	},
	"absolute_zero": {
		"id": "absolute_zero", "name": "ABSOLUTE ZERO", "icon": "❄", "col": "#67e8f9",
		"desc": "Slain foes shatter in a 185px cryo nova that freezes & crits every neighbor!",
	},
	"singularity_engine": {
		"id": "singularity_engine", "name": "SINGULARITY ENGINE", "icon": "🌀", "col": "#a78bfa",
		"desc": "Crits collapse enemies into a 200px gravity implosion dealing 85 DMG!",
	},
}

var owned: Dictionary = {} # boon_id -> stacks (1..3)
var evolutions: Dictionary = {} # evo_id -> true
var attack_counter: int = 0
var _blast_depth: int = 0

func reset() -> void:
	owned.clear()
	evolutions.clear()
	attack_counter = 0
	_blast_depth = 0

func has_boon(bid: String) -> bool:
	return int(owned.get(bid, 0)) > 0

func stacks(bid: String) -> int:
	return int(owned.get(bid, 0))

func has_evo(eid: String) -> bool:
	return bool(evolutions.get(eid, false))

func find_boon(bid: String) -> Dictionary:
	for b in BOONS:
		if str(b["id"]) == bid:
			return b
	return {}

func roll_choices(count: int = 3) -> Array[Dictionary]:
	## Smart draft: prioritizes offering the missing half of a Duo Evolution
	## so players reliably taste broken synergies inside a single 60-90s run!
	var pair_cands: Array[Dictionary] = []
	var fresh_cands: Array[Dictionary] = []
	var stack_cands: Array[Dictionary] = []
	for b in BOONS:
		var bid := str(b["id"])
		if bool(b.get("expansion", false)) and not SaveStore.is_boon_unlocked(bid):
			continue
		var pair_id := str(b["pair"])
		var st := stacks(bid)
		var card := b.duplicate(true)
		card["completes_evo"] = ""
		if st == 0 and has_boon(pair_id) and not has_evo(str(b["evo"])):
			var evo: Dictionary = EVOLUTIONS[str(b["evo"])]
			card["completes_evo"] = "%s DUO: %s" % [str(evo["icon"]), str(evo["name"])]
			pair_cands.append(card)
		elif st == 0:
			fresh_cands.append(card)
		elif st < 3:
			card["stack_next"] = st + 1
			stack_cands.append(card)
	pair_cands.shuffle()
	fresh_cands.shuffle()
	stack_cands.shuffle()
	var out: Array[Dictionary] = []
	# Guarantee up to 1 duo-completer slot if available (~70% chance)
	if not pair_cands.is_empty() and randf() < 0.72:
		out.append(pair_cands.pop_front())
	var pool: Array[Dictionary] = []
	pool.append_array(pair_cands)
	pool.append_array(fresh_cands)
	pool.append_array(stack_cands)
	for c in pool:
		if out.size() >= count:
			break
		out.append(c)
	return out

func pick(bid: String) -> Dictionary:
	var b := find_boon(bid)
	if b.is_empty():
		return {}
	owned[bid] = stacks(bid) + 1
	var evolved: Dictionary = {}
	var pair_id := str(b["pair"])
	var evo_id := str(b["evo"])
	if has_boon(pair_id) and not has_evo(evo_id) and EVOLUTIONS.has(evo_id):
		evolutions[evo_id] = true
		evolved = (EVOLUTIONS[evo_id] as Dictionary).duplicate(true)
	return {"boon": b, "evolved": evolved, "stacks": stacks(bid)}

func next_attack_is_echo() -> bool:
	attack_counter += 1
	if has_evo("storm_engine"):
		return (attack_counter % 2) == 0
	if has_boon("echo_volley"):
		var every := maxi(2, 4 - stacks("echo_volley"))
		return (attack_counter % every) == 0
	return false

func eval_damage(base_dmg: float, player_hp_ratio: float, target_hp_ratio: float, already_crit: bool = false, last_stand: bool = false) -> Dictionary:
	var mult := EndgameDirector.get_player_dmg_mult()
	var crit := already_crit
	if has_boon("glass_cannon"):
		mult *= 1.0 + 0.60 * float(stacks("glass_cannon")) * 0.75 + 0.15
	if has_boon("frostbite"):
		mult *= 1.0 + 0.24 * float(stacks("frostbite"))
	if has_boon("singularity_pull") and crit:
		mult *= 1.30
	if has_boon("executioner") and target_hp_ratio <= (0.45 if has_evo("chain_reaction") else 0.35):
		mult *= 1.0 + 1.15 + float(stacks("executioner") - 1) * 0.35
		crit = true
	if has_evo("crimson_fury") and player_hp_ratio <= 0.50:
		mult *= 1.85
		crit = true
	else:
		var extra_crit := EndgameDirector.get_bonus_crit_chance() + (0.22 * float(stacks("overclock_core")) if has_boon("overclock_core") else 0.0) + (0.38 if last_stand else 0.0)
		if not crit and extra_crit > 0.0 and randf() < minf(0.85, extra_crit):
			mult *= 1.48
			crit = true
	return {"dmg": roundf(base_dmg * mult), "crit": crit}

func get_damage_taken_mult() -> float:
	var m := EndgameDirector.get_player_taken_mult()
	if has_boon("glass_cannon"):
		m *= 1.0 + 0.25 * float(stacks("glass_cannon"))
	return m

func get_speed_mult() -> float:
	var m := EndgameDirector.get_player_spd_mult()
	if has_boon("shadow_momentum"):
		m *= 1.0 + 0.14 * float(stacks("shadow_momentum"))
	if has_boon("overclock_core"):
		m *= 1.0 + 0.16 * float(stacks("overclock_core"))
	return m

func get_cd_shave_on_kill() -> float:
	if has_evo("phantom_blitz") or has_evo("singularity_engine"):
		return 1.0
	var base := minf(0.75, 0.40 * float(stacks("shadow_momentum"))) if has_boon("shadow_momentum") else 0.0
	if has_boon("overclock_core"):
		base = minf(0.85, base + 0.22)
	return base

func get_heal_on_kill_or_crit(player_hp_ratio: float) -> float:
	var h := EndgameDirector.get_bonus_crit_heal()
	if has_evo("crimson_fury") and player_hp_ratio <= 0.50:
		return h + 5.0
	if has_boon("vampiric_edge"):
		return h + 3.0 * float(stacks("vampiric_edge"))
	return h

func trigger_chain_arc(origin: Vector2, skip_enemy: Dictionary, enemies: Array, base_dmg: float, fx: ParticleSystem, hit_cb: Callable) -> Array[Dictionary]:
	## Returns list of visual lightning segments {x1,y1,x2,y2} to render briefly.
	## Also drives Expansion Boons (Frostbite chill, Glacial Shards splash, Singularity Pull/Engine)!
	var segs: Array[Dictionary] = []
	if has_boon("frostbite") and not skip_enemy.is_empty():
		if skip_enemy.has("stun"):
			skip_enemy["stun"] = maxf(float(skip_enemy["stun"]), 0.35)
		skip_enemy["relic_stun"] = maxf(float(skip_enemy.get("relic_stun", 0.0)), 0.75)
	if has_boon("glacial_shards") and (attack_counter % 3 == 0) and _blast_depth < 2:
		_blast_depth += 1
		fx.spawn_ring(origin.x, origin.y, 130.0, Color("#67e8f9"), 0.26, 3.2)
		var g_r2 := 130.0 * 130.0
		var sd := roundf(maxf(14.0, base_dmg * 0.45))
		for ge in enemies.duplicate():
			if ge == skip_enemy or not enemies.has(ge) or float(ge.get("hp", 0.0)) <= 0.0: continue
			if origin.distance_squared_to(Vector2(float(ge["x"]), float(ge["y"]))) <= g_r2:
				hit_cb.call(ge, sd)
		_blast_depth -= 1
	if (has_boon("singularity_pull") or has_evo("singularity_engine")) and _blast_depth < 2:
		_blast_depth += 1
		var is_se := has_evo("singularity_engine")
		var srad := 200.0 if is_se else 155.0
		var sr2 := srad * srad
		var pulled := 0
		for se in enemies.duplicate():
			if se == skip_enemy or not enemies.has(se) or float(se.get("hp", 0.0)) <= 0.0: continue
			if str(se.get("type", "")) in ["boss", "shogun", "golem", "relay", "crucible", "frigate"]: continue
			var sep := Vector2(float(se["x"]), float(se["y"]))
			if origin.distance_squared_to(sep) <= sr2:
				var np := sep.lerp(origin, 0.42)
				se["x"] = np.x; se["y"] = np.y
				pulled += 1
				if is_se:
					hit_cb.call(se, roundf(maxf(28.0, base_dmg * 0.55)))
		if pulled > 0:
			fx.spawn_ring(origin.x, origin.y, srad, Color("#a78bfa"), 0.28, 3.8 if is_se else 2.4)
		_blast_depth -= 1
	if not has_boon("chain_arc") and not has_evo("storm_engine"):
		return segs
	var max_jumps := 4 if has_evo("storm_engine") else (1 + stacks("chain_arc"))
	var arc_dmg := roundf(base_dmg * (0.62 if has_evo("storm_engine") else (0.38 + 0.10 * float(stacks("chain_arc")))))
	var reach := 310.0 if has_evo("storm_engine") else 235.0
	var cur := origin
	var visited := [skip_enemy]
	for _j in range(max_jumps):
		var best: Dictionary = {}
		var best_d2 := reach * reach
		for e in enemies:
			if visited.has(e) or float(e.get("hp", 0.0)) <= 0.0:
				continue
			var dx := float(e["x"]) - cur.x
			var dy := float(e["y"]) - cur.y
			var d2 := dx * dx + dy * dy
			if d2 < best_d2:
				best_d2 = d2
				best = e
		if best.is_empty() or not enemies.has(best):
			break
		visited.append(best)
		var bp := Vector2(float(best["x"]), float(best["y"]))
		segs.append({"x1": cur.x, "y1": cur.y, "x2": bp.x, "y2": bp.y, "life": 0.16, "max": 0.16})
		fx.spawn_burst(bp.x, bp.y, Color("#38bdf8"), 6, 150.0)
		hit_cb.call(best, arc_dmg)
		cur = bp
	return segs

func trigger_corpse_blast(pos: Vector2, killed_max_hp: float, enemies: Array, fx: ParticleSystem, hit_cb: Callable, force_volatile: bool = false) -> void:
	if _blast_depth >= 3:
		return
	var is_cryo := has_evo("absolute_zero")
	if not force_volatile and not is_cryo and not has_boon("volatile_corpses") and not has_evo("chain_reaction"):
		return
	_blast_depth += 1
	var is_evo := has_evo("chain_reaction")
	var rad := 185.0 if is_cryo else (168.0 if is_evo else (130.0 if has_boon("volatile_corpses") else 120.0))
	var dmg := roundf(maxf(38.0, killed_max_hp * (0.72 if (is_evo or is_cryo) else 0.52)))
	fx.spawn_ring(pos.x, pos.y, rad, Color("#67e8f9") if is_cryo else (Color("#f97316") if not is_evo else Color("#fde047")), 0.34, 4.5)
	fx.spawn_burst(pos.x, pos.y, Color("#a5f3fc") if is_cryo else Color("#fb923c"), 14, 240.0)
	AudioFX.play("crit_shatter" if is_cryo else "barrel_boom", 1.25 if is_cryo else 1.35, -3.0, 90)
	var r2 := rad * rad
	for e in enemies.duplicate():
		if not enemies.has(e) or float(e.get("hp", 0.0)) <= 0.0:
			continue
		var dx := float(e["x"]) - pos.x
		var dy := float(e["y"]) - pos.y
		if dx * dx + dy * dy <= r2:
			if is_cryo:
				e["relic_stun"] = maxf(float(e.get("relic_stun", 0.0)), 1.35)
				if e.has("stun"):
					e["stun"] = maxf(float(e["stun"]), 1.15)
			var deal := dmg
			if is_evo and float(e["hp"]) / maxf(1.0, float(e.get("max_hp", 1.0))) <= 0.45 and not (str(e.get("type", "")) in ["boss", "shogun"]):
				deal = float(e["hp"]) + 10.0
			hit_cb.call(e, deal)
	_blast_depth -= 1

func trigger_dash_nova(pos: Vector2, enemies: Array, enemy_projs: Array, fx: ParticleSystem, hit_cb: Callable) -> int:
	if not has_boon("dash_nova") and not has_evo("phantom_blitz"):
		return 0
	var is_evo := has_evo("phantom_blitz")
	var rad := 205.0 if is_evo else (148.0 + float(stacks("dash_nova") - 1) * 26.0)
	var dmg := roundf(62.0 if is_evo else (44.0 + float(stacks("dash_nova") - 1) * 18.0))
	fx.spawn_ring(pos.x, pos.y, rad, Color("#c084fc"), 0.32, 4.5)
	if is_evo:
		fx.spawn_ring(pos.x, pos.y, rad * 0.65, Color("#fde047"), 0.24, 3.0)
	fx.spawn_burst(pos.x, pos.y, Color("#d8b4fe"), 12, 220.0)
	var cleared := 0
	var r2 := rad * rad
	var pi := enemy_projs.size() - 1
	while pi >= 0:
		var pr: Dictionary = enemy_projs[pi]
		if not bool(pr.get("friendly", false)):
			var pdx := float(pr["x"]) - pos.x
			var pdy := float(pr["y"]) - pos.y
			if pdx * pdx + pdy * pdy <= r2:
				enemy_projs.remove_at(pi)
				cleared += 1
		pi -= 1
	for e in enemies.duplicate():
		if not enemies.has(e) or float(e.get("hp", 0.0)) <= 0.0:
			continue
		var dx := float(e["x"]) - pos.x
		var dy := float(e["y"]) - pos.y
		if dx * dx + dy * dy <= r2:
			hit_cb.call(e, dmg)
	return cleared

func get_build_summary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eid in evolutions.keys():
		if bool(evolutions[eid]) and EVOLUTIONS.has(eid):
			var ev: Dictionary = EVOLUTIONS[eid]
			out.append({"label": "%s %s" % [str(ev["icon"]), str(ev["name"])], "col": str(ev["col"]), "evo": true})
	for bid in owned.keys():
		var st := int(owned[bid])
		if st <= 0:
			continue
		var b := find_boon(str(bid))
		if not b.is_empty():
			var lbl := str(b["name"]) + ((" ×%d" % st) if st > 1 else "")
			out.append({"label": lbl, "col": str(b["col"]), "evo": false})
	return out
