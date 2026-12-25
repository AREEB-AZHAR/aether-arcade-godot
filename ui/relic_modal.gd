class_name RelicModal
extends Control
## Unified 3-Tab Endgame Vault Drawer:
##   Tab 0 ("relics"): Cross-Realm Signature Relics (equip any 2 across all 8 realms)
##   Tab 1 ("boons"):  Dead Cells-style Boon Pool Expansions (unlock 4 Tier-2 Boons + 2 Duo Evolutions)
##   Tab 2 ("heat"):   Stackable Heat Dial (4 switches -> up to 3.1x Aether Sparks + Mastery Star ★★★)

signal closed

var active_tab: String = "relics"

var _sparks_lbl: Label
var _status_lbl: Label
var _tab_btns: Dictionary = {}
var _grid: GridContainer

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(4.0 / 255.0, 6.0 / 255.0, 16.0 / 255.0, 0.86)
	AetherTheme.fill_parent(dim)
	add_child(dim)

	var cc := CenterContainer.new()
	AetherTheme.fill_parent(cc)
	var vp := get_viewport_rect().size
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(clampf(vp.x - 36.0, 320.0, 760.0), clampf(vp.y - 40.0, 310.0, 575.0))
	card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, AetherTheme.GOLD, 2, 20, 22, 16, 0.88, 32))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 9)

	# Header bar
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 2)
	hvb.add_child(AetherTheme.make_label("⚡ AETHER ENDGAME VAULT", 18, AetherTheme.GOLD, "cinzel_black"))
	hvb.add_child(AetherTheme.make_label("Equip 2 Cross-Realm Relics, unlock Boon Expansions, or crank the Heat Dial for 3.1x Sparks!", 11, AetherTheme.TEXT_SEC, "semibold"))
	hrow.add_child(hvb)

	var close_btn := AetherTheme.make_button("✕ DONE", "primary", "sm")
	close_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
	)
	hrow.add_child(close_btn)
	root_vb.add_child(hrow)

	# 3-Tab Switcher Row + Sparks Balance Pill
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	for td in [
		{"id": "relics", "lbl": "⚡ RELICS"},
		{"id": "boons", "lbl": "✦ BOON POOL"},
		{"id": "heat", "lbl": "🔥 HEAT DIAL"},
	]:
		var tid := str(td["id"])
		var tb := AetherTheme.make_button(str(td["lbl"]), "chip_active" if active_tab == tid else "chip", "sm")
		var cap_t := tid
		tb.pressed.connect(func() -> void:
			AudioFX.play("ui_click")
			active_tab = cap_t
			_refresh()
		)
		_tab_btns[tid] = tb
		trow.add_child(tb)

	var sp_fill := Control.new()
	sp_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(sp_fill)

	var spark_p := PanelContainer.new()
	spark_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(28.0 / 255.0, 20.0 / 255.0, 8.0 / 255.0, 0.88), AetherTheme.GOLD, 1, 10, 14, 5))
	_sparks_lbl = AetherTheme.make_label("", 12, Color("#fde68a"), "black", HORIZONTAL_ALIGNMENT_CENTER)
	spark_p.add_child(_sparks_lbl)
	trow.add_child(spark_p)
	root_vb.add_child(trow)

	# Dynamic Status Strip
	var slot_p := PanelContainer.new()
	slot_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(15.0 / 255.0, 22.0 / 255.0, 42.0 / 255.0, 0.85), Color(0.22, 0.74, 0.97, 0.45), 1, 10, 12, 6))
	_status_lbl = AetherTheme.make_label("", 11, Color("#e0f2fe"), "extrabold")
	slot_p.add_child(_status_lbl)
	root_vb.add_child(slot_p)

	# Scrollable 2-column content grid
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_grid)
	root_vb.add_child(sc)

	card.add_child(root_vb)
	cc.add_child(card)
	add_child(cc)

func _refresh() -> void:
	_sparks_lbl.text = "✦ %d SPARKS" % SaveStore.sparks
	var h_lvl := SaveStore.get_heat_level()
	(_tab_btns["relics"] as Button).text = "⚡ RELICS (%d/2)" % SaveStore.equipped_relics.size()
	(_tab_btns["boons"] as Button).text = "✦ BOONS (+%d/4)" % SaveStore.get_unlocked_boon_count()
	(_tab_btns["heat"] as Button).text = "🔥 HEAT (%d)" % h_lvl
	for tid in _tab_btns.keys():
		var btn := _tab_btns[tid] as Button
		var is_on := (str(tid) == active_tab)
		btn.add_theme_stylebox_override("normal", AetherTheme.box(Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.22) if is_on else AetherTheme.BG_SECTION, AetherTheme.GOLD if is_on else Color(1, 1, 1, 0.14), 2 if is_on else 1, 10, 12, 5))

	for ch in _grid.get_children():
		ch.queue_free()

	if active_tab == "relics":
		_build_relics_tab()
	elif active_tab == "boons":
		_build_boons_tab()
	else:
		_build_heat_tab()

func _build_relics_tab() -> void:
	var eq_names: Array[String] = []
	for rid in SaveStore.equipped_relics:
		var r := RelicEngine.find_relic(rid)
		if not r.is_empty():
			eq_names.append("%s %s" % [str(r["icon"]), str(r["name"])])
	_status_lbl.text = ("EQUIPPED (%d/2):  " % eq_names.size()) + ("  +  ".join(eq_names) if not eq_names.is_empty() else "None — clear realms or spend Sparks below to equip up to 2 Relics!")
	for r in RelicEngine.RELICS:
		var rid := str(r["id"])
		var col := Color(str(r["col"]))
		var unlocked := SaveStore.is_relic_unlocked(rid)
		var equipped := SaveStore.has_equipped_relic(rid)
		var cost := int(r["cost"])

		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(col.r * 0.16, col.g * 0.16, col.b * 0.18, 0.94) if equipped else (Color(14.0 / 255.0, 20.0 / 255.0, 38.0 / 255.0, 0.90) if unlocked else Color(10.0 / 255.0, 12.0 / 255.0, 24.0 / 255.0, 0.80))
		box.add_theme_stylebox_override("panel", AetherTheme.box(bg, AetherTheme.GOLD if equipped else (col if unlocked else Color(1, 1, 1, 0.12)), 2 if equipped else 1, 14, 14, 10))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		var name_l := AetherTheme.make_label("%s  %s" % [str(r["icon"]), str(r["name"]).to_upper()], 13, AetherTheme.GOLD if equipped else (Color.WHITE if unlocked else Color("#94a3b8")), "cinzel_black")
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_l)
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", AetherTheme.box(Color(col.r, col.g, col.b, 0.16), col, 1, 8, 7, 2))
		tag.add_child(AetherTheme.make_label(str(r["realm_name"]).to_upper(), 8, col, "black"))
		top.add_child(tag)
		vb.add_child(top)

		var dl := AetherTheme.make_label(str(r["desc"]), 11, Color("#e2e8f0") if unlocked else AetherTheme.TEXT_MUTED, "semibold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(dl)

		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 8)
		if unlocked:
			var eq_btn := AetherTheme.make_button("✓ EQUIPPED (TAP TO REMOVE)" if equipped else "⚡ EQUIP RELIC", "primary" if equipped else "accent", "sm", col)
			eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cap_id := rid
			eq_btn.pressed.connect(func() -> void:
				AudioFX.play("overdrive_pop" if not SaveStore.has_equipped_relic(cap_id) else "ui_click", 1.1)
				SaveStore.toggle_equip_relic(cap_id)
				_refresh()
			)
			act_row.add_child(eq_btn)
		else:
			var hint := AetherTheme.make_label("🔒 " + str(r["unlock_note"]), 10, AetherTheme.TEXT_MUTED, "bold")
			hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act_row.add_child(hint)
			var can_buy := SaveStore.sparks >= cost
			var buy_btn := AetherTheme.make_button("✦ UNLOCK (%d)" % cost, "primary" if can_buy else "glass", "sm")
			buy_btn.disabled = not can_buy
			var cap_id := rid
			var cap_cost := cost
			buy_btn.pressed.connect(func() -> void:
				if SaveStore.buy_relic_with_sparks(cap_id, cap_cost):
					AudioFX.play("level_up", 1.15)
					CombatJuice.trigger_haptic("victory", true)
					_refresh()
			)
			act_row.add_child(buy_btn)
		vb.add_child(act_row)
		box.add_child(vb)
		_grid.add_child(box)

func _build_boons_tab() -> void:
	_status_lbl.text = "DEAD CELLS–STYLE POOL EXPANSION: Unlock permanent Tier-2 Boons (%d/4 unlocked) & 2 Golden Duo Evolutions (❄ Absolute Zero • 🌀 Singularity Engine)!" % SaveStore.get_unlocked_boon_count()
	for b in BoonEngine.BOONS:
		if not bool(b.get("expansion", false)):
			continue
		var bid := str(b["id"])
		var col := Color(str(b["col"]))
		var unlocked := SaveStore.is_boon_unlocked(bid)
		var cost := int(b.get("cost", 150))
		var evo: Dictionary = BoonEngine.EVOLUTIONS.get(str(b["evo"]), {})

		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(col.r * 0.14, col.g * 0.14, col.b * 0.18, 0.92) if unlocked else Color(10.0 / 255.0, 12.0 / 255.0, 24.0 / 255.0, 0.85)
		box.add_theme_stylebox_override("panel", AetherTheme.box(bg, col if unlocked else Color(1, 1, 1, 0.14), 2 if unlocked else 1, 14, 14, 12))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)

		var top := HBoxContainer.new()
		var nl := AetherTheme.make_label("✦  " + str(b["name"]).to_upper(), 14, Color.WHITE if unlocked else Color("#cbd5e1"), "cinzel_black")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", AetherTheme.box(Color(col.r, col.g, col.b, 0.18), col, 1, 8, 8, 2))
		tag.add_child(AetherTheme.make_label(str(b["tag"]), 9, col, "black"))
		top.add_child(tag)
		vb.add_child(top)

		var dl := AetherTheme.make_label(str(b["desc"]), 11, Color("#e2e8f0"), "semibold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(dl)

		if not evo.is_empty():
			var el := AetherTheme.make_label("Pairs into %s DUO: %s — %s" % [str(evo["icon"]), str(evo["name"]), str(evo["desc"])], 10, Color("#fde68a"), "bold")
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(el)

		if unlocked:
			var ok_l := AetherTheme.make_label("✓ ACTIVE IN ALL RUN DRAFTS", 11, AetherTheme.EMERALD, "black", HORIZONTAL_ALIGNMENT_CENTER)
			vb.add_child(ok_l)
		else:
			var can_buy := SaveStore.sparks >= cost
			var buy_btn := AetherTheme.make_button("✦ UNLOCK PERMANENTLY (%d SPARKS)" % cost, "primary" if can_buy else "glass", "sm")
			buy_btn.disabled = not can_buy
			var cap_id := bid
			var cap_c := cost
			buy_btn.pressed.connect(func() -> void:
				if SaveStore.buy_boon_with_sparks(cap_id, cap_c):
					AudioFX.play("level_up", 1.18)
					CombatJuice.trigger_haptic("victory", true)
					_refresh()
			)
			vb.add_child(buy_btn)
		box.add_child(vb)
		_grid.add_child(box)

func _build_heat_tab() -> void:
	var lvl := SaveStore.get_heat_level()
	var mult := 1.0 + float(lvl) * 0.35
	_status_lbl.text = "ACTIVE HEAT: 🔥 %d / 6  •  SPARK MULTIPLIER: %.2fx  •  Clear any realm at Heat 2+ to earn its ★★★ Mastery Star!" % [lvl, mult]
	for hm in EndgameDirector.HEAT_MODS:
		var hid := str(hm["id"])
		var col := Color(str(hm["col"]))
		var active := SaveStore.is_heat_on(hid)
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(col.r * 0.20, col.g * 0.14, col.b * 0.16, 0.94) if active else Color(12.0 / 255.0, 16.0 / 255.0, 30.0 / 255.0, 0.88)
		box.add_theme_stylebox_override("panel", AetherTheme.box(bg, col if active else Color(1, 1, 1, 0.14), 2 if active else 1, 14, 14, 12))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)

		var top := HBoxContainer.new()
		var nl := AetherTheme.make_label("%s  %s" % [str(hm["icon"]), str(hm["name"]).to_upper()], 14, AetherTheme.GOLD if active else Color.WHITE, "cinzel_black")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var hp := PanelContainer.new()
		hp.add_theme_stylebox_override("panel", AetherTheme.box(Color(col.r, col.g, col.b, 0.20), col, 1, 8, 8, 2))
		hp.add_child(AetherTheme.make_label("+%d HEAT" % int(hm["heat"]), 9, col, "black"))
		top.add_child(hp)
		vb.add_child(top)

		var dl := AetherTheme.make_label(str(hm["desc"]), 11, Color("#e2e8f0"), "semibold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(dl)

		var tbtn := AetherTheme.make_button("🔥 ACTIVE (TAP TO DISABLE)" if active else "ENABLE MODIFIER", "primary" if active else "accent", "sm", col)
		var cap_h := hid
		tbtn.pressed.connect(func() -> void:
			AudioFX.play("overdrive_pop" if not SaveStore.is_heat_on(cap_h) else "ui_click", 1.05)
			SaveStore.toggle_heat(cap_h)
			_refresh()
		)
		vb.add_child(tbtn)
		box.add_child(vb)
		_grid.add_child(box)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
