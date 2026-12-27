class_name RelicModal
extends Control
## Sleek, de-clustered Loadout & Forge drawer backed by res://ui/relic_modal.tscn.
##   Tab 0 ("relics"): 8 Cross-Realm Signature Relics (equip any 2)
##   Tab 1 ("boons"):  4 Permanent Tier-2 Boon Expansions (+2 Golden Duos)
##   Tab 2 ("heat"):   4 Stackable Heat Dial Modifiers (up to 3.10x Sparks)

signal closed

const SCENE_PATH: String = "res://ui/relic_modal.tscn"

var active_tab: String = "relics"

@onready var _modal_card: PanelContainer = get_node_or_null("%ModalCard") as PanelContainer
@onready var _sparks_lbl: Label = get_node_or_null("%SparksLabel") as Label
@onready var _done_btn: Button = get_node_or_null("%DoneButton") as Button
@onready var _tab_relics: Button = get_node_or_null("%TabRelics") as Button
@onready var _tab_boons: Button = get_node_or_null("%TabBoons") as Button
@onready var _tab_heat: Button = get_node_or_null("%TabHeat") as Button
@onready var _status_lbl: Label = get_node_or_null("%StatusLabel") as Label
@onready var _scroll: ScrollContainer = get_node_or_null("%Scroll") as ScrollContainer
@onready var _grid: GridContainer = get_node_or_null("%ContentGrid") as GridContainer

static func create() -> RelicModal:
	var ps := load(SCENE_PATH) as PackedScene
	if ps != null:
		return ps.instantiate() as RelicModal
	return RelicModal.new()

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _grid == null:
		# Fallback if instantiated via .new() directly
		var ps := load(SCENE_PATH) as PackedScene
		if ps != null:
			var inst := ps.instantiate()
			for ch in inst.get_children():
				inst.remove_child(ch)
				add_child(ch)
			inst.free()
			_modal_card = get_node_or_null("%ModalCard") as PanelContainer
			_sparks_lbl = get_node_or_null("%SparksLabel") as Label
			_done_btn = get_node_or_null("%DoneButton") as Button
			_tab_relics = get_node_or_null("%TabRelics") as Button
			_tab_boons = get_node_or_null("%TabBoons") as Button
			_tab_heat = get_node_or_null("%TabHeat") as Button
			_status_lbl = get_node_or_null("%StatusLabel") as Label
			_scroll = get_node_or_null("%Scroll") as ScrollContainer
			_grid = get_node_or_null("%ContentGrid") as GridContainer
	if _done_btn != null:
		_done_btn.pressed.connect(func() -> void:
			AudioFX.play("ui_click")
			closed.emit()
			queue_free()
		)
	if _tab_relics != null:
		_tab_relics.pressed.connect(func() -> void: _switch_tab("relics"))
	if _tab_boons != null:
		_tab_boons.pressed.connect(func() -> void: _switch_tab("boons"))
	if _tab_heat != null:
		_tab_heat.pressed.connect(func() -> void: _switch_tab("heat"))
	if _scroll != null:
		TouchScroller.attach(_scroll, false)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_refresh()

func _switch_tab(tid: String) -> void:
	if active_tab == tid:
		return
	AudioFX.play("ui_click")
	active_tab = tid
	if _scroll != null:
		_scroll.scroll_vertical = 0
	_refresh()

func _fit_to_viewport() -> void:
	if _modal_card == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_modal_card.custom_minimum_size = Vector2(clampf(vp.x - 32.0, 320.0, 740.0), clampf(vp.y - 36.0, 300.0, 540.0))
	if _grid != null:
		_grid.columns = 1 if vp.x < 520.0 else 2

func _refresh() -> void:
	if _grid == null:
		return
	if _sparks_lbl != null:
		_sparks_lbl.text = "✦ %d" % SaveStore.sparks
	var h_lvl := SaveStore.get_heat_level()
	if _tab_relics != null:
		_tab_relics.text = "⚡ RELICS %d/2" % SaveStore.equipped_relics.size()
	if _tab_boons != null:
		_tab_boons.text = "✦ BOONS %d/4" % SaveStore.get_unlocked_boon_count()
	if _tab_heat != null:
		_tab_heat.text = "🔥 HEAT %d" % h_lvl

	var tab_map := {"relics": _tab_relics, "boons": _tab_boons, "heat": _tab_heat}
	for tid in tab_map.keys():
		var btn: Button = tab_map[tid]
		if btn == null:
			continue
		var is_on := (str(tid) == active_tab)
		btn.add_theme_stylebox_override("normal", AetherTheme.box(
			Color(251.0/255.0, 191.0/255.0, 36.0/255.0, 0.22) if is_on else AetherTheme.BG_SECTION,
			AetherTheme.GOLD if is_on else Color(1, 1, 1, 0.14), 2 if is_on else 1, 999, 10, 6
		))
		btn.add_theme_color_override("font_color", AetherTheme.GOLD_BRIGHT if is_on else AetherTheme.TEXT_SEC)

	for ch in _grid.get_children():
		ch.queue_free()

	if active_tab == "relics":
		_build_relics_tab()
	elif active_tab == "boons":
		_build_boons_tab()
	else:
		_build_heat_tab()

func _make_tile(accent: Color, active: bool, unlocked: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var bg := Color(accent.r * 0.18, accent.g * 0.16, accent.b * 0.20, 0.94) if active else (Color(14.0/255.0, 20.0/255.0, 38.0/255.0, 0.90) if unlocked else Color(9.0/255.0, 12.0/255.0, 24.0/255.0, 0.82))
	box.add_theme_stylebox_override("panel", AetherTheme.box(bg, AetherTheme.GOLD if active else (Color(accent.r, accent.g, accent.b, 0.55) if unlocked else Color(1, 1, 1, 0.10)), 2 if active else 1, 14, 12, 10))
	return box

func _build_relics_tab() -> void:
	var eq_names: Array[String] = []
	for rid in SaveStore.equipped_relics:
		var r := RelicEngine.find_relic(rid)
		if not r.is_empty():
			eq_names.append("%s %s" % [str(r["icon"]), str(r["name"])])
	if _status_lbl != null:
		_status_lbl.text = "EQUIPPED (%d/2):  %s" % [eq_names.size(), "  +  ".join(eq_names) if not eq_names.is_empty() else "Tap any unlocked relic below"]
	for r in RelicEngine.RELICS:
		var rid := str(r["id"])
		var col := Color(str(r["col"]))
		var unlocked := SaveStore.is_relic_unlocked(rid)
		var equipped := SaveStore.has_equipped_relic(rid)
		var cost := int(r["cost"])

		var box := _make_tile(col, equipped, unlocked)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 10)

		# Compact glowing icon badge
		var ic_box := PanelContainer.new()
		ic_box.custom_minimum_size = Vector2(40, 40)
		ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic_box.mouse_filter = Control.MOUSE_FILTER_PASS
		ic_box.add_theme_stylebox_override("panel", AetherTheme.box(Color(col.r, col.g, col.b, 0.16 if unlocked else 0.06), AetherTheme.GOLD if equipped else col, 1, 12, 0, 0))
		var ic_l := AetherTheme.make_label(str(r["icon"]) if unlocked else "🔒", 18, col if unlocked else AetherTheme.TEXT_MUTED, "black", HORIZONTAL_ALIGNMENT_CENTER)
		ic_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ic_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_box.add_child(ic_l)
		row.add_child(ic_box)

		# Crisp title + 1-line effect
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.mouse_filter = Control.MOUSE_FILTER_PASS
		info.add_theme_constant_override("separation", 2)
		var nl := AetherTheme.make_label(str(r["name"]).to_upper(), 12, AetherTheme.GOLD if equipped else (Color.WHITE if unlocked else AetherTheme.TEXT_MUTED), "cinzel_black")
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(nl)
		var dl := AetherTheme.make_label(str(r["desc"]), 10, AetherTheme.TEXT_SEC if unlocked else AetherTheme.TEXT_MUTED, "semibold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(dl)
		row.add_child(info)

		# Compact 1-tap action pill
		if unlocked:
			var eq_btn := AetherTheme.make_button("✓ ON" if equipped else "EQUIP", "primary" if equipped else "accent", "sm", col)
			eq_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			eq_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			var cap_id := rid
			eq_btn.pressed.connect(func() -> void:
				AudioFX.play("overdrive_pop" if not SaveStore.has_equipped_relic(cap_id) else "ui_click", 1.1)
				SaveStore.toggle_equip_relic(cap_id)
				_refresh()
			)
			row.add_child(eq_btn)
		else:
			var can_buy := SaveStore.sparks >= cost
			var buy_btn := AetherTheme.make_button("✦ %d" % cost, "primary" if can_buy else "glass", "sm")
			buy_btn.disabled = not can_buy
			buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			buy_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			var cap_id := rid
			var cap_cost := cost
			buy_btn.pressed.connect(func() -> void:
				if SaveStore.buy_relic_with_sparks(cap_id, cap_cost):
					AudioFX.play("level_up", 1.15)
					CombatJuice.trigger_haptic("victory", true)
					_refresh()
			)
			row.add_child(buy_btn)

		box.add_child(row)
		_grid.add_child(box)

func _build_boons_tab() -> void:
	if _status_lbl != null:
		_status_lbl.text = "UNLOCK PERMANENT TIER-2 BOONS (%d/4)  •  Adds 2 Golden Duo Evolutions" % SaveStore.get_unlocked_boon_count()
	for b in BoonEngine.BOONS:
		if not bool(b.get("expansion", false)):
			continue
		var bid := str(b["id"])
		var col := Color(str(b["col"]))
		var unlocked := SaveStore.is_boon_unlocked(bid)
		var cost := int(b.get("cost", 150))
		var evo: Dictionary = BoonEngine.EVOLUTIONS.get(str(b["evo"]), {})

		var box := _make_tile(col, unlocked, true)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 10)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.mouse_filter = Control.MOUSE_FILTER_PASS
		info.add_theme_constant_override("separation", 3)
		var nl := AetherTheme.make_label("%s  %s" % [str(evo.get("icon", "✦")), str(b["name"]).to_upper()], 13, Color.WHITE, "cinzel_black")
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(nl)
		var dl := AetherTheme.make_label(str(b["desc"]), 10, AetherTheme.TEXT_SEC, "semibold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(dl)
		if not evo.is_empty():
			var el := AetherTheme.make_label("Duo → %s" % str(evo["name"]), 9, AetherTheme.GOLD_BRIGHT, "black")
			el.mouse_filter = Control.MOUSE_FILTER_IGNORE
			info.add_child(el)
		row.add_child(info)

		if unlocked:
			var ok_l := AetherTheme.make_label("✓ IN POOL", 10, AetherTheme.EMERALD, "black", HORIZONTAL_ALIGNMENT_CENTER)
			ok_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ok_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ok_l)
		else:
			var can_buy := SaveStore.sparks >= cost
			var buy_btn := AetherTheme.make_button("✦ %d" % cost, "primary" if can_buy else "glass", "sm")
			buy_btn.disabled = not can_buy
			buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			buy_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			var cap_id := bid
			var cap_c := cost
			buy_btn.pressed.connect(func() -> void:
				if SaveStore.buy_boon_with_sparks(cap_id, cap_c):
					AudioFX.play("level_up", 1.18)
					CombatJuice.trigger_haptic("victory", true)
					_refresh()
			)
			row.add_child(buy_btn)

		box.add_child(row)
		_grid.add_child(box)

func _build_heat_tab() -> void:
	var lvl := SaveStore.get_heat_level()
	var mult := 1.0 + float(lvl) * 0.35
	if _status_lbl != null:
		_status_lbl.text = "🔥 HEAT %d / 6   •   %.2f× SPARKS   •   Heat 2+ unlocks ★★★ Star" % [lvl, mult]
	for hm in EndgameDirector.HEAT_MODS:
		var hid := str(hm["id"])
		var col := Color(str(hm["col"]))
		var active := SaveStore.is_heat_on(hid)
		var box := _make_tile(col, active, true)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 10)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.mouse_filter = Control.MOUSE_FILTER_PASS
		info.add_theme_constant_override("separation", 2)
		var nl := AetherTheme.make_label("%s %s  (+%d)" % [str(hm["icon"]), str(hm["name"]).to_upper(), int(hm["heat"])], 12, AetherTheme.GOLD if active else Color.WHITE, "cinzel_black")
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(nl)
		var dl := AetherTheme.make_label(str(hm["desc"]), 10, AetherTheme.TEXT_SEC, "semibold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(dl)
		row.add_child(info)

		var tbtn := AetherTheme.make_button("🔥 ON" if active else "OFF", "primary" if active else "glass", "sm", col)
		tbtn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tbtn.mouse_filter = Control.MOUSE_FILTER_PASS
		var cap_h := hid
		tbtn.pressed.connect(func() -> void:
			AudioFX.play("overdrive_pop" if not SaveStore.is_heat_on(cap_h) else "ui_click", 1.05)
			SaveStore.toggle_heat(cap_h)
			_refresh()
		)
		row.add_child(tbtn)
		box.add_child(row)
		_grid.add_child(box)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
