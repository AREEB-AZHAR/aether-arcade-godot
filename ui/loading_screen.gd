class_name LoadingScreen
extends Control
## Full-bleed realm loading screen (900ms Ken Burns zoom).
## Layout & styling live in res://ui/loading_screen.tscn; binds via %UniqueName.

signal loading_finished

var meta: Dictionary = {}
var _elapsed: float = 0.0
var _duration: float = 0.90
var _done: bool = false

@onready var _bg_tex: TextureRect = %BgTex
@onready var _genre_pill: PanelContainer = %GenrePill
@onready var _genre_lbl: Label = %GenreLabel
@onready var _title_lbl: Label = %TitleLabel
@onready var _hero_lbl: Label = %HeroLabel
@onready var _stage_lbl: Label = %StageLabel
@onready var _pct_lbl: Label = %PctLabel
@onready var _bar: ProgressBar = %LoadBar
@onready var _tip_lbl: Label = %TipLabel

func _ready() -> void:
	AetherTheme.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var accent: Color = meta.get("accent_color", AetherTheme.CYAN)
	_bg_tex.texture = SpriteAtlas.get_loading_tex(str(meta.get("loading_image", "")))
	_genre_pill.add_theme_stylebox_override("panel", AetherTheme.box(Color(7.0/255.0, 10.0/255.0, 20.0/255.0, 0.8), accent, 1, 999, 14, 4))
	var gid := str(meta.get("id", "runeslinger"))
	var st := StoryDirector.get_story(gid)
	var act := str(st.get("act", str(meta.get("genre", "")))).to_upper()
	_genre_lbl.text = act
	_genre_lbl.add_theme_color_override("font_color", accent)
	_title_lbl.text = str(meta.get("title", "")).to_upper()
	_hero_lbl.text = "%s • %s" % [str(meta.get("hero_name", "")), str(meta.get("hero_role", ""))]
	_hero_lbl.add_theme_color_override("font_color", accent)
	_bar.add_theme_stylebox_override("fill", AetherTheme.box(accent, Color.TRANSPARENT, 0, 999, 0, 0))
	var brief := str(st.get("briefing", ""))
	_tip_lbl.text = (brief + "\n" + str(meta.get("loading_tip", ""))) if not brief.is_empty() else str(meta.get("loading_tip", ""))

func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += minf(delta, 0.05)
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var pct := int(roundf(p * 100.0))
	_bar.value = p * 100.0
	_pct_lbl.text = "%d%%" % pct
	if _bg_tex != null:
		var z := lerpf(1.02, 1.09, p)
		_bg_tex.pivot_offset = _bg_tex.size * 0.5
		_bg_tex.scale = Vector2(z, z)
	if pct < 38:
		_stage_lbl.text = "CHARTING THE REALM..."
	elif pct < 78:
		_stage_lbl.text = "AWAKENING GUARDIANS..."
	else:
		_stage_lbl.text = "READY"
	if p >= 1.0:
		_done = true
		loading_finished.emit()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.30)
		tw.tween_callback(queue_free)
