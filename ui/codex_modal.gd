class_name CodexModal
extends Control
## Clean Mastery & Records modal backed by res://ui/codex_modal.tscn + 1-finger TouchScroller.

signal closed

const SCENE_PATH: String = "res://ui/codex_modal.tscn"

@onready var _modal_card: PanelContainer = get_node_or_null("%ModalCard") as PanelContainer
@onready var _sub_lbl: Label = get_node_or_null("%SubLabel") as Label
@onready var _close_btn: Button = get_node_or_null("%CloseButton") as Button
@onready var _scroll: ScrollContainer = get_node_or_null("%Scroll") as ScrollContainer
@onready var _list: VBoxContainer = get_node_or_null("%RecordsList") as VBoxContainer

static func create() -> CodexModal:
	var ps := load(SCENE_PATH) as PackedScene
	if ps != null:
		return ps.instantiate() as CodexModal
	return CodexModal.new()

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _list == null:
		var ps := load(SCENE_PATH) as PackedScene
		if ps != null:
			var inst := ps.instantiate()
			for ch in inst.get_children():
				inst.remove_child(ch)
				add_child(ch)
			inst.free()
			_modal_card = get_node_or_null("%ModalCard") as PanelContainer
			_sub_lbl = get_node_or_null("%SubLabel") as Label
			_close_btn = get_node_or_null("%CloseButton") as Button
			_scroll = get_node_or_null("%Scroll") as ScrollContainer
			_list = get_node_or_null("%RecordsList") as VBoxContainer
	if _close_btn != null:
		_close_btn.pressed.connect(func() -> void:
			AudioFX.play("ui_click")
			closed.emit()
			queue_free()
		)
	if _scroll != null:
		TouchScroller.attach(_scroll, false)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_populate()

func _fit_to_viewport() -> void:
	if _modal_card == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_modal_card.custom_minimum_size = Vector2(clampf(vp.x - 36.0, 320.0, 660.0), clampf(vp.y - 40.0, 280.0, 500.0))

func _populate() -> void:
	if _sub_lbl != null:
		_sub_lbl.text = "★ %d / 24 MASTERY STARS  •  %d / 8 REALMS CLEARED" % [SaveStore.get_total_mastery_stars(), StoryDirector.get_unlocked_count()]
	if _list == null:
		return
	for ch in _list.get_children():
		ch.queue_free()
	for g in GameRegistry.GAMES:
		var gid := str(g["id"])
		var accent: Color = g["accent_color"]
		var rec := SaveStore.get_record(gid)
		var best := str(rec.get("best_score_label", "—"))
		var cleared := SaveStore.is_codex_unlocked(gid)
		var m_stars := SaveStore.get_mastery_count(gid)
		var m_heat := int(SaveStore.get_mastery(gid).get("best_heat", 0))
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_stylebox_override("panel", AetherTheme.box(
			Color(15.0/255.0, 21.0/255.0, 38.0/255.0, 0.86),
			AetherTheme.GOLD if m_stars >= 3 else (Color(accent.r, accent.g, accent.b, 0.45) if cleared else Color(1, 1, 1, 0.08)),
			2 if m_stars >= 3 else 1, 10, 14, 9
		))
		var rh := HBoxContainer.new()
		rh.mouse_filter = Control.MOUSE_FILTER_PASS
		var rvb := VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.add_theme_constant_override("separation", 2)
		rvb.mouse_filter = Control.MOUSE_FILTER_PASS
		rvb.add_child(AetherTheme.make_label(str(g["title"]), 13, Color.WHITE, "bold"))
		rvb.add_child(AetherTheme.make_label(StoryDirector.get_briefing(gid), 10, AetherTheme.TEXT_MUTED, "regular"))
		rh.add_child(rvb)
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 2)
		svb.custom_minimum_size = Vector2(118, 0)
		svb.mouse_filter = Control.MOUSE_FILTER_PASS
		var star_line := SaveStore.format_stars(gid) + (("  🔥H%d" % m_heat) if m_heat > 0 else "")
		svb.add_child(AetherTheme.make_label(star_line, 12, AetherTheme.GOLD if m_stars > 0 else AetherTheme.TEXT_MUTED, "black", HORIZONTAL_ALIGNMENT_RIGHT))
		svb.add_child(AetherTheme.make_label(best, 12, accent if cleared else AetherTheme.TEXT_SEC, "cinzel_black", HORIZONTAL_ALIGNMENT_RIGHT))
		rh.add_child(svb)
		row.add_child(rh)
		_list.add_child(row)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()
