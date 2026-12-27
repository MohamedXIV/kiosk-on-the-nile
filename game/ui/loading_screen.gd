class_name LoadingScreen
extends CanvasLayer
## Full-bleed twilight Nile Corniche loading overlay used at boot, 3D/session load,
## and location transitions. Never adds generic "time keeps moving" reminders.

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
var _scenery: NileLoadingScenery
var _stage: Label
var _flavor: Label
var _bar: ProgressBar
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

	_scenery = NileLoadingScenery.new()
	_root.add_child(_scenery)

	# Sleek translucent title badge centered softly above the Nile horizon
	var title_box := VBoxContainer.new()
	title_box.anchor_left = 0.0
	title_box.anchor_right = 1.0
	title_box.anchor_top = 0.20
	title_box.anchor_bottom = 0.42
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(title_box)

	var brand := Label.new()
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	brand.text = "كشك ع النيل" if rtl else "Kiosk on the Nile"
	brand.text_direction = Control.TEXT_DIRECTION_AUTO
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 40)
	brand.add_theme_color_override("font_color", Color("#fff2cf"))
	brand.add_theme_color_override("font_shadow_color", Color(0.06, 0.11, 0.16, 0.85))
	brand.add_theme_constant_override("shadow_offset_y", 3)
	brand.set_meta("centered", true)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(brand)

	# Translucent bottom strip anchored over the stone corniche deck
	var footer := PanelContainer.new()
	footer.anchor_left = 0.5
	footer.anchor_right = 0.5
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_left = -230
	footer.offset_right = 230
	footer.offset_top = -114
	footer.offset_bottom = -22
	footer.add_theme_stylebox_override("panel", CozyTheme.box(Color(0.09, 0.13, 0.17, 0.72), Color("#e5b94e", 0.55), 14, 14))
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(footer)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(col)

	_stage = Label.new()
	_stage.text_direction = Control.TEXT_DIRECTION_AUTO
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.set_meta("centered", true)
	_stage.add_theme_color_override("font_color", CozyTheme.IVORY)
	_stage.add_theme_font_size_override("font_size", 17)
	col.add_child(_stage)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(360, 10)
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.add_theme_stylebox_override("background", CozyTheme.box(Color("#1f160f"), Color("#8c6b3d"), 5, 0))
	_bar.add_theme_stylebox_override("fill", CozyTheme.box(Color("#e5b94e"), Color.TRANSPARENT, 5, 0))
	col.add_child(_bar)

	_flavor = Label.new()
	_flavor.text_direction = Control.TEXT_DIRECTION_AUTO
	_flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flavor.custom_minimum_size.x = 340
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
	if is_instance_valid(_scenery):
		_scenery.set_active(true)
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
	if is_instance_valid(_scenery):
		_scenery.set_active(false)
	if is_instance_valid(_root):
		_root.modulate.a = 0.0
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.hide()
