class_name CombatJuice
extends RefCounted
## Shared combat feel toolkit matching src/engine/CombatJuice.ts 1:1:
## GhostTrail, MagneticOrbPool, ComboTracker, ScreenPulse, Urn/Crate pixel props, haptics.

const ORB_PALETTES := {
	"hp": {"outer": Color("#fb7185"), "core": Color("#ffe4e6"), "outline": Color("#881337"), "glow": Color(251.0/255.0, 113.0/255.0, 133.0/255.0, 0.24)},
	"mana": {"outer": Color("#38bdf8"), "core": Color("#e0f2fe"), "outline": Color("#0c4a6e"), "glow": Color(56.0/255.0, 189.0/255.0, 248.0/255.0, 0.24)},
	"shell": {"outer": Color("#fbbf24"), "core": Color("#fef9c3"), "outline": Color("#78350f"), "glow": Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.24)},
	"trap": {"outer": Color("#34d399"), "core": Color("#d1fae5"), "outline": Color("#064e3b"), "glow": Color(52.0/255.0, 211.0/255.0, 153.0/255.0, 0.24)},
}

static var _last_haptic_ms: int = 0

static func trigger_haptic(kind: String, force: bool = false) -> void:
	if not SettingsStore.haptics_enabled:
		return
	var is_mob := OS.get_name() == "Android" or OS.get_name() == "iOS" or OS.has_feature("mobile")
	if not is_mob:
		return
	var ms := 28
	var amp := 0.72
	var high_prio := force
	match kind:
		"light":
			ms = 22; amp = 0.52
		"tap":
			ms = 26; amp = 0.62
		"dash":
			ms = 32; amp = 0.70
		"hit":
			ms = 34; amp = 0.74
		"overdrive":
			ms = 44; amp = 0.85; high_prio = true
		"parry":
			ms = 52; amp = 0.92; high_prio = true
		"crit":
			ms = 56; amp = 0.95; high_prio = true
		"damage":
			ms = 68; amp = 1.00; high_prio = true
		"boom":
			ms = 84; amp = 1.00; high_prio = true
		"victory":
			ms = 92; amp = 0.95; high_prio = true
		"test":
			ms = 75; amp = 0.92; high_prio = true
	var now_ms := Time.get_ticks_msec()
	if not high_prio and now_ms - _last_haptic_ms < 55:
		return
	_last_haptic_ms = now_ms
	Input.vibrate_handheld(ms, amp)

static func draw_pixel_urn(ci: CanvasItem, x: float, y: float, hit_flash: bool, now_sec: float) -> void:
	var px := roundf(x)
	var py := roundf(y)
	ci.draw_rect(Rect2(px - 10, py + 9, 20, 5), Color(3.0/255.0, 6.0/255.0, 14.0/255.0, 0.48))
	if hit_flash:
		ci.draw_rect(Rect2(px - 8, py - 14, 16, 4), Color.WHITE)
		ci.draw_rect(Rect2(px - 6, py - 10, 12, 4), Color.WHITE)
		ci.draw_rect(Rect2(px - 10, py - 6, 20, 14), Color.WHITE)
		ci.draw_rect(Rect2(px - 8, py + 8, 16, 4), Color.WHITE)
		return
	ci.draw_rect(Rect2(px - 8, py - 15, 16, 5), Color("#090b12"))
	ci.draw_rect(Rect2(px - 6, py - 10, 12, 4), Color("#090b12"))
	ci.draw_rect(Rect2(px - 11, py - 6, 22, 15), Color("#090b12"))
	ci.draw_rect(Rect2(px - 8, py + 9, 16, 4), Color("#090b12"))
	ci.draw_rect(Rect2(px - 6, py - 13, 12, 3), Color("#d97706"))
	ci.draw_rect(Rect2(px - 5, py - 13, 6, 1), Color("#fde68a"))
	ci.draw_rect(Rect2(px - 9, py - 5, 18, 13), Color("#1e3a8a"))
	ci.draw_rect(Rect2(px - 7, py - 5, 10, 11), Color("#2563eb"))
	ci.draw_rect(Rect2(px - 6, py - 4, 3, 7), Color("#60a5fa"))
	ci.draw_rect(Rect2(px - 4, py - 10, 8, 5), Color("#1d4ed8"))
	ci.draw_rect(Rect2(px - 6, py + 8, 12, 3), Color("#b45309"))
	ci.draw_rect(Rect2(px - 9, py - 2, 18, 2), Color("#fbbf24"))
	ci.draw_rect(Rect2(px - 2, py + 2, 4, 4), Color("#7dd3fc") if sin(now_sec * 5.0 + x * 0.1) > 0.0 else Color("#38bdf8"))
	ci.draw_rect(Rect2(px - 1, py + 3, 2, 2), Color("#e0f2fe"))

static func draw_pixel_crate(ci: CanvasItem, x: float, y: float, hit_flash: bool) -> void:
	var px := roundf(x)
	var py := roundf(y)
	ci.draw_rect(Rect2(px - 13, py + 10, 26, 5), Color(3.0/255.0, 6.0/255.0, 14.0/255.0, 0.48))
	if hit_flash:
		ci.draw_rect(Rect2(px - 12, py - 12, 24, 24), Color.WHITE)
		return
	ci.draw_rect(Rect2(px - 13, py - 13, 26, 26), Color("#090b12"))
	ci.draw_rect(Rect2(px - 11, py - 11, 22, 22), Color("#92400e"))
	ci.draw_rect(Rect2(px - 11, py - 11, 22, 3), Color("#d97706"))
	ci.draw_rect(Rect2(px - 11, py - 11, 3, 22), Color("#d97706"))
	ci.draw_rect(Rect2(px - 8, py - 8, 16, 16), Color("#78350f"))
	ci.draw_rect(Rect2(px - 8, py - 3, 16, 2), Color("#451a03"))
	ci.draw_rect(Rect2(px - 8, py + 2, 16, 2), Color("#451a03"))
	for off in [-7, -4, -1, 2, 4]:
		ci.draw_rect(Rect2(px + off, py + off, 4, 4), Color("#b45309"))
	ci.draw_rect(Rect2(px - 10, py - 10, 2, 2), Color("#cbd5e1"))
	ci.draw_rect(Rect2(px + 8, py - 10, 2, 2), Color("#cbd5e1"))
	ci.draw_rect(Rect2(px - 10, py + 8, 2, 2), Color("#cbd5e1"))
	ci.draw_rect(Rect2(px + 8, py + 8, 2, 2), Color("#cbd5e1"))


class GhostTrail:
	extends RefCounted
	const CAP: int = 18
	var slots: Array[Dictionary] = []
	var cursor: int = 0

	func _init() -> void:
		for _i in range(CAP):
			slots.append({"active": false})

	func spawn(hero: String, x: float, y: float, size: float, frame: int, flip_x: bool, variant: String = "ghost_cyan", duration: float = 0.22) -> void:
		slots[cursor] = {
			"active": true, "hero": hero, "x": x, "y": y, "size": size,
			"frame": frame, "flip_x": flip_x, "variant": variant,
			"life": duration, "max_life": maxf(0.01, duration),
		}
		cursor = (cursor + 1) % CAP

	func update(dt: float) -> void:
		for s in slots:
			if not s["active"]:
				continue
			s["life"] = float(s["life"]) - dt
			if float(s["life"]) <= 0.0:
				s["active"] = false

	func render(ci: CanvasItem) -> void:
		for off in range(CAP):
			var idx := (cursor + off) % CAP
			var s := slots[idx]
			if not s["active"]:
				continue
			var alpha := (float(s["life"]) / float(s["max_life"])) * 0.56
			if alpha <= 0.01:
				continue
			SpriteAtlas.draw_hero(ci, str(s["hero"]), Vector2(float(s["x"]), float(s["y"])), float(s["size"]), int(s["frame"]), bool(s["flip_x"]), Vector2.ONE, alpha, str(s["variant"]))

	func clear() -> void:
		for s in slots:
			s["active"] = false
		cursor = 0


class MagneticOrbPool:
	extends RefCounted
	const CAP: int = 32
	var slots: Array[Dictionary] = []
	var cursor: int = 0

	func _init() -> void:
		for _i in range(CAP):
			slots.append({"active": false})

	func spawn(x: float, y: float, kind: String, value: int) -> void:
		if kind == "hp" and EndgameDirector.block_heal_orbs():
			return
		var idx := -1
		for i in range(CAP):
			var c := (cursor + i) % CAP
			if not slots[c]["active"]:
				idx = c
				cursor = (c + 1) % CAP
				break
		if idx < 0:
			idx = cursor
			cursor = (cursor + 1) % CAP
		var angle := randf() * TAU
		var spd := 75.0 + randf() * 65.0
		slots[idx] = {
			"active": true, "x": x, "y": y,
			"vx": cos(angle) * spd, "vy": sin(angle) * spd - 22.0,
			"kind": kind, "value": value,
			"life": 12.0, "max_life": 12.0, "age": 0.0, "phase": randf() * TAU,
		}

	func update(dt: float, px: float, py: float, magnet_r: float, pickup_r: float, on_collect: Callable) -> void:
		var mag_sq := magnet_r * magnet_r
		var pick_sq := pickup_r * pickup_r
		var damp := pow(0.06, dt)
		for s in slots:
			if not s["active"]:
				continue
			s["age"] = float(s["age"]) + dt
			s["life"] = float(s["life"]) - dt
			if float(s["life"]) <= 0.0:
				s["active"] = false
				continue
			var dx := px - float(s["x"])
			var dy := py - float(s["y"])
			var d_sq := dx * dx + dy * dy
			if d_sq <= pick_sq:
				s["active"] = false
				on_collect.call(str(s["kind"]), int(s["value"]))
				continue
			if float(s["age"]) > 0.12 and d_sq <= mag_sq and d_sq > 0.0001:
				var dist := sqrt(d_sq)
				var closeness := 1.0 - dist / maxf(1.0, magnet_r)
				var pull_spd := 380.0 + closeness * 640.0
				var blend := minf(1.0, dt * 14.0)
				s["vx"] = lerpf(float(s["vx"]), (dx / dist) * pull_spd, blend)
				s["vy"] = lerpf(float(s["vy"]), (dy / dist) * pull_spd, blend)
			else:
				s["vx"] = float(s["vx"]) * damp
				s["vy"] = float(s["vy"]) * damp
			s["x"] = float(s["x"]) + float(s["vx"]) * dt
			s["y"] = float(s["y"]) + float(s["vy"]) * dt

	func render(ci: CanvasItem, now_sec: float, bounds: Rect2) -> void:
		for s in slots:
			if not s["active"]:
				continue
			var sx := float(s["x"])
			var sy := float(s["y"])
			if bounds.size.x > 0.0 and not bounds.has_point(Vector2(sx, sy)):
				continue
			if float(s["life"]) < 2.0 and int(floorf(now_sec * 14.0)) % 2 == 0:
				continue
			var pal: Dictionary = ORB_PALETTES.get(str(s["kind"]), ORB_PALETTES["hp"])
			var bob := sin(now_sec * 6.5 + float(s["phase"])) * 2.5
			var rx := roundf(sx)
			var ry := roundf(sy + bob)
			ci.draw_rect(Rect2(rx - 9, ry - 9, 18, 18), pal["glow"])
			ci.draw_rect(Rect2(rx - 6, ry - 4, 12, 8), pal["outline"])
			ci.draw_rect(Rect2(rx - 4, ry - 6, 8, 12), pal["outline"])
			ci.draw_rect(Rect2(rx - 4, ry - 3, 8, 6), pal["outer"])
			ci.draw_rect(Rect2(rx - 3, ry - 4, 6, 8), pal["outer"])
			ci.draw_rect(Rect2(rx - 2, ry - 2, 4, 4), pal["core"])
			ci.draw_rect(Rect2(rx - 2, ry - 2, 2, 2), Color.WHITE)

	func clear() -> void:
		for s in slots:
			s["active"] = false
		cursor = 0


class ComboTracker:
	extends RefCounted
	const DECAY_WINDOW: float = 4.5
	var count: int = 0
	var timer: float = 0.0
	var best_combo: int = 0
	var pop_timer: float = 0.0
	var last_milestone: int = 0
	var overdrive_timer: float = 0.0
	var overdrive_count: int = 0
	var _was_overdrive: bool = false

	func register_kill() -> int:
		count += 1
		if count > best_combo:
			best_combo = count
		timer = DECAY_WINDOW
		pop_timer = 0.24
		if overdrive_timer > 0.0:
			overdrive_timer = minf(7.5, overdrive_timer + 0.85)
		elif count >= 10 and (count % 10) == 0:
			overdrive_timer = 6.0
			overdrive_count += 1
		return count

	func is_overdrive() -> bool:
		return overdrive_timer > 0.0

	func extend_timer(bonus_sec: float = 2.0) -> void:
		if count > 0:
			timer = minf(DECAY_WINDOW + 1.5, timer + bonus_sec)

	func consume_milestone() -> String:
		var ms := 0
		var lbl := ""
		if count >= 25 and last_milestone < 25:
			ms = 25; lbl = "★ GODLIKE! 25x"
		elif count >= 15 and last_milestone < 15:
			ms = 15; lbl = "⚡ UNSTOPPABLE! 15x"
		elif count >= 10 and last_milestone < 10:
			ms = 10; lbl = "🔥 BLAZING! 10x"
		elif count >= 5 and last_milestone < 5:
			ms = 5; lbl = "▲ HOT STREAK! 5x"
		if ms > 0:
			last_milestone = ms
		return lbl

	func get_fire_rate_mult() -> float:
		var base := 1.0 + minf(0.18, maxf(0.0, float(count - 2)) * 0.018)
		return base * (1.30 if overdrive_timer > 0.0 else 1.0)

	func update(dt: float) -> void:
		if pop_timer > 0.0:
			pop_timer = maxf(0.0, pop_timer - dt)
		var now_od := overdrive_timer > 0.0
		if now_od:
			overdrive_timer = maxf(0.0, overdrive_timer - dt)
			now_od = overdrive_timer > 0.0
		if now_od != _was_overdrive:
			_was_overdrive = now_od
			AudioFX.set_music_energy(1.06 if now_od else 1.0)
		if count <= 0:
			return
		timer -= dt
		if timer <= 0.0:
			count = 0
			timer = 0.0
			last_milestone = 0

	func reset() -> void:
		count = 0
		timer = 0.0
		best_combo = 0
		pop_timer = 0.0
		last_milestone = 0
		overdrive_timer = 0.0
		overdrive_count = 0
		if _was_overdrive:
			_was_overdrive = false
			AudioFX.set_music_energy(1.0)

	func get_damage_mult() -> float:
		var base := 1.0 + minf(0.25, maxf(0.0, float(count - 1)) * 0.05)
		return base * (1.22 if overdrive_timer > 0.0 else 1.0)

	func get_speed_mult() -> float:
		var base := 1.0 + minf(0.12, maxf(0.0, float(count - 1)) * 0.025)
		return base * (1.18 if overdrive_timer > 0.0 else 1.0)

	var _sb_cache: Dictionary = {}

	func render_hud(ci: CanvasItem, view_size: Vector2, now_sec: float, y_offset: float = 0.0) -> void:
		if count < 2 and overdrive_timer <= 0.0:
			return
		if overdrive_timer <= 0.0 and timer <= 0.0:
			return
		var od := overdrive_timer > 0.0
		var tier := 3 if od else (2 if count >= 7 else (1 if count >= 4 else 0))
		var accent := Color("#fde047") if od else (Color("#fb7185") if tier == 2 else (Color("#fbbf24") if tier == 1 else Color("#38bdf8")))
		var ratio := clampf(overdrive_timer / 6.0, 0.0, 1.0) if od else clampf(timer / DECAY_WINDOW, 0.0, 1.0)
		var pop_scale := (1.0 + sin((pop_timer / 0.24) * PI) * 0.16) if pop_timer > 0.0 else (1.04 + sin(now_sec * 14.0) * 0.03 if od else 1.0)
		var pulse := 0.92 + sin(now_sec * 10.0) * 0.08
		var badge_w := 178.0 if od else 152.0
		var badge_h := 38.0
		var cx := roundf(view_size.x * 0.5)
		var cy := (74.0 if view_size.y <= 520.0 else 88.0) + y_offset
		var dmg_pct := int(roundf((get_damage_mult() - 1.0) * 100.0))

		ci.draw_set_transform(Vector2(cx, cy), 0.0, Vector2(pop_scale, pop_scale))
		if not _sb_cache.has(tier):
			_sb_cache[tier] = AetherTheme.box(Color(24.0/255.0, 16.0/255.0, 6.0/255.0, 0.92) if od else Color(9.0/255.0, 13.0/255.0, 26.0/255.0, 0.88), accent, 2, 10, 0, 0)
		ci.draw_style_box(_sb_cache[tier], Rect2(-badge_w * 0.5, -badge_h * 0.5, badge_w, badge_h))
		var left_txt := "⚡ OVERDRIVE" if od else ("%dx COMBO" % count)
		var right_txt := ("%.1fs" % overdrive_timer) if od else ("+%d%% DMG" % dmg_pct)
		ci.draw_string(SpriteAtlas.font_inter_black, Vector2(-badge_w * 0.5 + 11.0, 2.0), left_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if od else 14, accent)
		ci.draw_string(SpriteAtlas.font_inter_extrabold, Vector2(0.0, 1.0), right_txt, HORIZONTAL_ALIGNMENT_RIGHT, int(badge_w * 0.5 - 11.0), 10, Color(248.0/255.0, 250.0/255.0, 252.0/255.0, pulse))
		var track_x := -badge_w * 0.5 + 10.0
		var track_y := badge_h * 0.5 - 9.0
		var track_w := badge_w - 20.0
		ci.draw_rect(Rect2(track_x, track_y, track_w, 4.0), Color(30.0/255.0, 41.0/255.0, 59.0/255.0, 0.95))
		ci.draw_rect(Rect2(track_x, track_y, roundf(track_w * ratio), 4.0), accent)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class ScreenPulse:
	extends RefCounted
	var color: Color = Color("#fb7185")
	var peak_alpha: float = 0.32
	var life: float = 0.0
	var max_life: float = 0.22

	func trigger(col: Color, alpha: float = 0.32, duration: float = 0.22) -> void:
		if not SettingsStore.screen_shake:
			return
		color = col
		peak_alpha = clampf(alpha, 0.02, 0.85)
		max_life = maxf(0.02, duration)
		life = max_life

	func update(dt: float) -> void:
		if life > 0.0:
			life = maxf(0.0, life - dt)

	func render(ci: CanvasItem, view_size: Vector2) -> void:
		if life <= 0.0:
			return
		var a := (life / max_life) * peak_alpha
		if a <= 0.005:
			return
		var vw := view_size.x
		var vh := view_size.y
		var outer_t := maxf(12.0, roundf(minf(vw, vh) * 0.032))
		var inner_t := maxf(8.0, roundf(outer_t * 0.65))
		var c1 := Color(color.r, color.g, color.b, a)
		var c2 := Color(color.r, color.g, color.b, a * 0.42)
		ci.draw_rect(Rect2(0, 0, vw, outer_t), c1)
		ci.draw_rect(Rect2(0, vh - outer_t, vw, outer_t), c1)
		ci.draw_rect(Rect2(0, outer_t, outer_t, maxf(0.0, vh - outer_t * 2.0)), c1)
		ci.draw_rect(Rect2(vw - outer_t, outer_t, outer_t, maxf(0.0, vh - outer_t * 2.0)), c1)
		var iw := maxf(0.0, vw - outer_t * 2.0)
		var ih := maxf(0.0, vh - (outer_t + inner_t) * 2.0)
		ci.draw_rect(Rect2(outer_t, outer_t, iw, inner_t), c2)
		ci.draw_rect(Rect2(outer_t, vh - outer_t - inner_t, iw, inner_t), c2)
		ci.draw_rect(Rect2(outer_t, outer_t + inner_t, inner_t, ih), c2)
		ci.draw_rect(Rect2(vw - outer_t - inner_t, outer_t + inner_t, inner_t, ih), c2)

	func clear() -> void:
		life = 0.0


static func draw_overdrive_aura(ci: CanvasItem, pos: Vector2, r: float, now: float) -> void:
	var p := 0.85 + sin(now * 14.0) * 0.15
	ci.draw_circle(pos, r * 1.45 * p, Color(0.98, 0.80, 0.08, 0.14))
	ci.draw_arc(pos, r * 1.25, now * 5.0, now * 5.0 + PI * 1.3, 24, Color(0.99, 0.88, 0.28, 0.72), 2.5)
	ci.draw_arc(pos, r * 1.05, -now * 6.5, -now * 6.5 + PI * 1.1, 20, Color(1.0, 0.98, 0.85, 0.55), 1.6)


class LastStand:
	extends RefCounted
	var active: bool = false
	var armed: bool = true

	func reset() -> void:
		active = false
		armed = true

	func check(hp_ratio: float) -> bool:
		## Returns true on the exact moment Last-Stand Adrenaline ignites!
		if hp_ratio > 0.36:
			armed = true
			active = false
			return false
		if hp_ratio > 0.0 and hp_ratio <= 0.22:
			active = true
			if armed:
				armed = false
				return true
		return false


static func compute_style_rank(is_wave: bool, score_val: int, best_combo: int = 0, bonus_stat: int = 0) -> Dictionary:
	var pts := 0
	if is_wave:
		pts = score_val * 12 + best_combo * 3 + bonus_stat * 4
		if pts >= 110:
			return {"grade": "S", "col": Color("#fde047"), "note": "MASTER RUN"}
		elif pts >= 72:
			return {"grade": "A", "col": Color("#38bdf8"), "note": "SHARP BLADE"}
		elif pts >= 40:
			return {"grade": "B", "col": Color("#34d399"), "note": "SOLID STAND"}
		return {"grade": "C", "col": Color("#94a3b8"), "note": "WARM-UP"}
	else:
		# Time clear (lower ms = better!)
		var sec := float(score_val) / 1000.0
		if sec <= 45.0 or (sec <= 62.0 and best_combo >= 8):
			return {"grade": "S", "col": Color("#fde047"), "note": "LEGENDARY PACE"}
		elif sec <= 78.0:
			return {"grade": "A", "col": Color("#38bdf8"), "note": "CLEAN CLEAR"}
		elif sec <= 115.0:
			return {"grade": "B", "col": Color("#34d399"), "note": "VICTORIOUS"}
		return {"grade": "C", "col": Color("#94a3b8"), "note": "CONQUERED"}

static func draw_rift_portal(ci: CanvasItem, pos: Vector2, now: float, label: String, accent: Color = Color("#38bdf8")) -> void:
	var pulse := 0.72 + 0.28 * sin(now * 5.2)
	ci.draw_circle(pos, 52.0 * pulse, Color(accent.r, accent.g, accent.b, 0.16))
	ci.draw_circle(pos, 34.0, Color(0.04, 0.07, 0.16, 0.92))
	ci.draw_arc(pos, 40.0, now * 2.2, now * 2.2 + PI * 1.4, 32, Color(accent.r, accent.g, accent.b, 0.92), 3.5)
	ci.draw_arc(pos, 30.0, -now * 3.1, -now * 3.1 + PI * 1.3, 28, Color(0.98, 0.75, 0.14, 0.90), 2.6)
	ci.draw_arc(pos, 19.0, now * 4.5, now * 4.5 + PI * 1.1, 20, Color(1.0, 1.0, 1.0, 0.85), 2.0)
	ci.draw_circle(pos, 11.0 + 3.0 * sin(now * 7.0), Color(accent.r, accent.g, accent.b, 0.78))
	ci.draw_circle(pos, 5.5, Color.WHITE)
	var tw := SpriteAtlas.font_inter_black.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var by := pos.y - 54.0 + sin(now * 4.0) * 4.0
	ci.draw_rect(Rect2(pos.x - tw * 0.5 - 10.0, by - 14.0, tw + 20.0, 20.0), Color(7.0/255.0, 10.0/255.0, 22.0/255.0, 0.88))
	ci.draw_string(SpriteAtlas.font_inter_black, Vector2(pos.x - tw * 0.5, by), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#fde68a"))

