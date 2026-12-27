class_name LoadingScreen
extends CanvasLayer
## Warm twilight Nile pixel-art loading overlay used at boot, 3D/session load,
## and location transitions. Never adds generic "time keeps moving" reminders.
const ANIM_TEX = preload("res://assets/ui/pixel/loading_nile_anim.png")
const FRAME_COUNT := 8
const FRAME_SIZE := 64
const FPS := 6.0

const COZY_LINES_AR := [
	"الشاي على النار، والنيل هادي النهارده…",
	"بنفرش القعدة وبنظبّط الكراسي…",
	"ريحة النعناع والعيش الطازة في الجو…",
	"خطوة بخطوة، الكشك جاهز للناس…",
]
const COZY_LINES_EN := [
	"The kettle is warm by the quiet Nile…",
	"Setting out the chairs along the corniche…",
	"Fresh mint tea and warm bread in the air…",
	"Getting the kiosk cozy and ready…",
]

var _root: Control
var _sprite: TextureRect
var _atlas: AtlasTexture
var _stage: Label
var _flavor: Label
var _bar: ProgressBar
var _frame_time: float = 0.0
var _frame_index: int = 0
var _line_index: int = 0
var _active: bool = false

func _init() -> void:
	layer = 20

func _ready() -> void:
	_build()
	hide_instant()

func _build() -> void:
	if is_instance_valid(_root):
		return
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = CozyTheme.make()
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color("#182c38")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var card := PanelContainer.new()
	card.theme_type_variation = "ToastPill"
	card.custom_minimum_size = Vector2(300, 0)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)

	_atlas = AtlasTexture.new()
	_atlas.atlas = ANIM_TEX
	_atlas.region = Rect2(0, 0, FRAME_SIZE, FRAME_SIZE)
	_atlas.filter_clip = true
	_sprite = TextureRect.new()
	_sprite.texture = _atlas
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.custom_minimum_size = Vector2(128, 128)
	_sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_sprite)

	_stage = Label.new()
	_stage.text_direction = Control.TEXT_DIRECTION_AUTO
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.set_meta("centered", true)
	_stage.add_theme_color_override("font_color", CozyTheme.IVORY)
	_stage.add_theme_font_size_override("font_size", 18)
	col.add_child(_stage)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(240, 12)
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.add_theme_stylebox_override("background", CozyTheme.box(Color("#2a1c12"), Color("#8c6b3d"), 4, 0))
	_bar.add_theme_stylebox_override("fill", CozyTheme.box(Color("#e5b94e"), Color.TRANSPARENT, 4, 0))
	col.add_child(_bar)

	_flavor = Label.new()
	_flavor.text_direction = Control.TEXT_DIRECTION_AUTO
	_flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flavor.custom_minimum_size.x = 260
	_flavor.set_meta("centered", true)
	_flavor.add_theme_color_override("font_color", Color("#e4c99f"))
	_flavor.add_theme_font_size_override("font_size", 13)
	col.add_child(_flavor)

func show_loading(stage_text: String = "", progress: float = -1.0) -> void:
	_build()
	_active = true
	_root.show()
	_root.modulate.a = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	set_progress(progress, stage_text)
	_pick_flavor()

func set_progress(progress: float, stage_text: String = "") -> void:
	_build()
	if not stage_text.is_empty():
		_stage.text = stage_text
	elif _stage.text.is_empty():
		var rtl := LocaleService.current == null or LocaleService.current.rtl()
		_stage.text = "بنجهّز القعدة…" if rtl else "Preparing the kiosk…"
	if progress >= 0.0:
		_bar.value = clampf(progress, 0.0, 1.0)
	else:
		_bar.value = 0.35

func _pick_flavor() -> void:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var pool: Array = COZY_LINES_AR if rtl else COZY_LINES_EN
	_flavor.text = str(pool[_line_index % pool.size()])
	_line_index += 1

func fade_out(seconds: float = 0.24) -> void:
	if not is_instance_valid(_root) or not _active:
		return
	_active = false
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		var tween := create_tween()
		tween.tween_property(_root, "modulate:a", 0.0, seconds)
		await tween.finished
	hide_instant()

func hide_instant() -> void:
	_active = false
	if is_instance_valid(_root):
		_root.modulate.a = 0.0
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.hide()

func _process(delta: float) -> void:
	if not _active or not is_instance_valid(_atlas):
		return
	_frame_time += delta
	if _frame_time >= 1.0 / FPS:
		_frame_time = fposmod(_frame_time, 1.0 / FPS)
		_frame_index = (_frame_index + 1) % FRAME_COUNT
		_atlas.region = Rect2(_frame_index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
