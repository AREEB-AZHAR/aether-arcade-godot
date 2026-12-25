class_name RelicModal
extends Control
## Cross-Realm Relic Vault & 2-Slot Loadout Drawer.
## Accessible from Realm Selection (MenuScreen), VictoryOverlay, and WaveEndOverlay.
## Allows instant free swapping of any 2 unlocked Signature Relics, or spending Aether Sparks to early-unlock.

signal closed

var _sparks_lbl: Label
var _slots_lbl: Label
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
	card.custom_minimum_size = Vector2(clampf(vp.x - 40.0, 320.0, 740.0), clampf(vp.y - 44.0, 300.0, 560.0))
	card.add_theme_stylebox_override("panel", AetherTheme.box(AetherTheme.BG_MODAL, AetherTheme.GOLD, 2, 20, 22, 18, 0.88, 32))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)

	# Header bar
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 2)
	hvb.add_child(AetherTheme.make_label("⚡ CROSS-REALM RELIC VAULT", 18, AetherTheme.GOLD, "cinzel_black"))
	hvb.add_child(AetherTheme.make_label("Equip any 2 unlocked Signature Relics across ALL 8 Realms — beat one realm, break another!", 11, AetherTheme.TEXT_SEC, "semibold"))
	hrow.add_child(hvb)

	var close_btn := AetherTheme.make_button("✕ DONE", "primary", "sm")
	close_btn.pressed.connect(func() -> void:
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
	)
	hrow.add_child(close_btn)
	root_vb.add_child(hrow)

	# Status strip (Equipped Slots + Sparks balance)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	var slot_p := PanelContainer.new()
	slot_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(15.0 / 255.0, 22.0 / 255.0, 42.0 / 255.0, 0.85), Color(0.22, 0.74, 0.97, 0.45), 1, 10, 12, 6))
	_slots_lbl = AetherTheme.make_label("", 11, Color("#e0f2fe"), "extrabold")
	slot_p.add_child(_slots_lbl)
	srow.add_child(slot_p)

	var spark_p := PanelContainer.new()
	spark_p.add_theme_stylebox_override("panel", AetherTheme.box(Color(28.0 / 255.0, 20.0 / 255.0, 8.0 / 255.0, 0.88), AetherTheme.GOLD, 1, 10, 14, 6))
	_sparks_lbl = AetherTheme.make_label("", 12, Color("#fde68a"), "black", HORIZONTAL_ALIGNMENT_CENTER)
	spark_p.add_child(_sparks_lbl)
	srow.add_child(spark_p)
	root_vb.add_child(srow)

	# Scrollable 2-column grid of all 8 Relics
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
	var eq_names: Array[String] = []
	for rid in SaveStore.equipped_relics:
		var r := RelicEngine.find_relic(rid)
		if not r.is_empty():
			eq_names.append("%s %s" % [str(r["icon"]), str(r["name"])])
	_slots_lbl.text = ("EQUIPPED (%d/2):  " % eq_names.size()) + ("  +  ".join(eq_names) if not eq_names.is_empty() else "None — pick up to 2 unlocked Relics below")

	for ch in _grid.get_children():
		ch.queue_free()

	for r in RelicEngine.RELICS:
		var rid := str(r["id"])
		var col := Color(str(r["col"]))
		var unlocked := SaveStore.is_relic_unlocked(rid)
		var equipped := SaveStore.has_equipped_relic(rid)
		var cost := int(r["cost"])

		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(col.r * 0.16, col.g * 0.16, col.b * 0.18, 0.94) if equipped else (Color(14.0 / 255.0, 20.0 / 255.0, 38.0 / 255.0, 0.90) if unlocked else Color(10.0 / 255.0, 12.0 / 255.0, 24.0 / 255.0, 0.80))
		var bdr := AetherTheme.GOLD if equipped else (col if unlocked else Color(1, 1, 1, 0.12))
		box.add_theme_stylebox_override("panel", AetherTheme.box(bg, bdr, 2 if equipped else 1, 14, 14, 10))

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

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		AudioFX.play("ui_click")
		closed.emit()
		queue_free()
