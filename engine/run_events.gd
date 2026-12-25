class_name RunEvents
extends RefCounted
## Push-Your-Luck Run Events shared across all Aether Arcade realms:
##   1. Dual Boss Portals: GOLD (Bank & Extract 100%) vs. CRIMSON (Loop +1, Keep Build, 2x/3x/5x Sparks!)
##   2. Mid-Run Cursed Altar: Optional 15-second Elite Ambush -> Free Bonus Boon Draft + 85 Sparks!

const LOOP_MULTS: Array[int] = [1, 2, 3, 5]

# Dual Portal state
var dual_active: bool = false
var extract_pos: Vector2 = Vector2.ZERO
var loop_pos: Vector2 = Vector2.ZERO
var loop_level: int = 0
var banked_loop_sparks: int = 0
var _portal_grace: float = 0.0

# Cursed Altar state
var altar_state: String = "pending" # pending -> idle -> active -> done
var altar_pos: Vector2 = Vector2.ZERO
var altar_wait: float = 13.0
var altar_timer: float = 15.0

func reset_full() -> void:
	dual_active = false
	loop_level = 0
	banked_loop_sparks = 0
	_portal_grace = 0.0
	reset_altar()

func reset_for_loop(earned_this_clear: int) -> void:
	dual_active = false
	banked_loop_sparks += earned_this_clear
	loop_level += 1
	_portal_grace = 0.0
	reset_altar()

func reset_altar() -> void:
	altar_state = "pending"
	altar_wait = 13.0
	altar_timer = 15.0

func get_loop_mult() -> int:
	return LOOP_MULTS[mini(loop_level, LOOP_MULTS.size() - 1)]

func get_next_loop_mult() -> int:
	return LOOP_MULTS[mini(loop_level + 1, LOOP_MULTS.size() - 1)]

func get_enemy_hp_mult(is_boss: bool = false) -> float:
	return (1.0 + float(loop_level) * 0.48) * EndgameDirector.get_enemy_hp_mult(is_boss)

func get_enemy_spd_mult() -> float:
	return (1.0 + float(loop_level) * 0.14) * EndgameDirector.get_enemy_spd_mult()

func get_elite_chance_bonus() -> float:
	return minf(0.45, float(loop_level) * 0.18)

func compute_death_sparks(base_run_sparks: int) -> Dictionary:
	## Dying on Loop 0 pays 100% base. Dying during Loop >= 1 keeps 100% base + 50% of unbanked Loop jackpot!
	if loop_level <= 0:
		return {"sparks": maxi(20, base_run_sparks), "note": ""}
	var kept_loop := int(roundf(float(banked_loop_sparks) * 0.5))
	return {
		"sparks": maxi(35, base_run_sparks + kept_loop),
		"note": "Kept 50%% of Loop %d Jackpot (+%d ✦)!" % [loop_level, kept_loop],
	}

func compute_extract_sparks(base_run_sparks: int) -> int:
	return (base_run_sparks + banked_loop_sparks) * get_loop_mult()

func open_dual_portals(boss_pos: Vector2, arena_half_w: float, arena_half_h: float, walls: Array[Rect2] = []) -> void:
	dual_active = true
	_portal_grace = 0.70
	var cx := clampf(boss_pos.x, -arena_half_w + 170.0, arena_half_w - 170.0)
	var cy := clampf(boss_pos.y, -arena_half_h + 120.0, arena_half_h - 120.0)
	extract_pos = Vector2(cx - 108.0, cy)
	loop_pos = Vector2(cx + 108.0, cy)
	if not walls.is_empty():
		extract_pos = AetherPhysics.resolve_circle_rects(extract_pos, 52.0, walls)
		loop_pos = AetherPhysics.resolve_circle_rects(loop_pos, 52.0, walls)
	AudioFX.play("portal_open", 1.0, 0.0)

func update_dual_portals(dt: float, ppos: Vector2) -> String:
	## Returns "", "extract", or "loop"
	if not dual_active:
		return ""
	if EndgameDirector.daily_active:
		dual_active = false
		return "extract"
	if _portal_grace > 0.0:
		_portal_grace -= dt
		return ""
	if ppos.distance_to(extract_pos) <= 50.0:
		dual_active = false
		return "extract"
	if ppos.distance_to(loop_pos) <= 50.0:
		dual_active = false
		return "loop"
	return ""

func update_altar(dt: float, ppos: Vector2, desired_spot: Vector2, fx: ParticleSystem, spawn_ambush_cb: Callable, reward_cb: Callable, walls: Array[Rect2] = []) -> void:
	if altar_state == "done":
		return
	if altar_state == "pending":
		altar_wait -= dt
		if altar_wait <= 0.0:
			altar_pos = desired_spot
			if not walls.is_empty():
				altar_pos = AetherPhysics.resolve_circle_rects(altar_pos, 58.0, walls)
			altar_state = "idle"
			fx.spawn_ring(altar_pos.x, altar_pos.y, 82.0, Color("#f43f5e"), 0.42, 3.6)
			fx.spawn_text(altar_pos.x, altar_pos.y - 46.0, "☠ CURSED ALTAR APPEARED!", Color("#fb7185"), 1.2)
			AudioFX.play("boss_warn", 1.35, -5.0, 120)
	elif altar_state == "idle":
		if ppos.distance_to(altar_pos) <= 54.0:
			altar_state = "active"
			altar_timer = 15.0
			AudioFX.play("boss_warn", 0.95, -2.0)
			fx.spawn_ring(altar_pos.x, altar_pos.y, 170.0, Color("#ef4444"), 0.45, 4.5)
			fx.spawn_text(altar_pos.x, altar_pos.y - 54.0, "☠ CURSED AMBUSH — SURVIVE 15s!", Color("#fda4af"), 1.32)
			spawn_ambush_cb.call(altar_pos)
	elif altar_state == "active":
		altar_timer -= dt
		if altar_timer <= 0.0:
			altar_state = "done"
			AudioFX.play("shrine_done")
			fx.spawn_ring(ppos.x, ppos.y, 240.0, Color("#fde047"), 0.48, 5.5)
			fx.spawn_text(ppos.x, ppos.y - 54.0, "✦ CURSE CONQUERED! +85 SPARKS & BONUS BOON!", Color("#fde047"), 1.35)
			reward_cb.call()

func render(ci: CanvasItem, now: float) -> void:
	if altar_state == "idle":
		var pulse := 0.88 + sin(now * 5.0) * 0.12
		ci.draw_circle(altar_pos, 52.0 * pulse, Color(0.94, 0.25, 0.37, 0.15))
		ci.draw_arc(altar_pos, 52.0, now * 1.4, now * 1.4 + TAU, 28, Color("#f43f5e"), 2.8)
		ci.draw_arc(altar_pos, 34.0, -now * 2.2, -now * 2.2 + PI * 1.5, 22, Color("#fde047"), 2.2)
		ci.draw_circle(altar_pos, 10.0, Color("#fda4af"))
		var lbl := "☠ CURSED ALTAR (+BOON)"
		var tw := SpriteAtlas.font_inter_extrabold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		ci.draw_string(SpriteAtlas.font_inter_extrabold, Vector2(altar_pos.x - tw * 0.5, altar_pos.y - 60.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fda4af"))
	elif altar_state == "active":
		var frac := clampf(altar_timer / 15.0, 0.0, 1.0)
		ci.draw_circle(altar_pos, 42.0, Color(0.94, 0.25, 0.37, 0.20))
		ci.draw_arc(altar_pos, 46.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 28, Color("#fde047"), 4.0)
		var lbl := "☠ SURVIVE %ds" % maxi(1, int(ceilf(altar_timer)))
		var tw := SpriteAtlas.font_inter_extrabold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		ci.draw_string(SpriteAtlas.font_inter_extrabold, Vector2(altar_pos.x - tw * 0.5, altar_pos.y - 54.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fde047"))
	if dual_active:
		CombatJuice.draw_rift_portal(ci, extract_pos, now, "✦ EXTRACT (%dx SPARKS)" % get_loop_mult(), Color("#fbbf24"))
		CombatJuice.draw_rift_portal(ci, loop_pos, now, "☠ LOOP +%d (%dx • KEEP BUILD)" % [loop_level + 1, get_next_loop_mult()], Color("#f43f5e"))
