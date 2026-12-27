class_name LocationTransition
extends CanvasLayer
signal committed
var active: bool = false
var _veil: Control
var _timing: Dictionary
var _message: Label
var _sprite: TextureRect
var _atlas: AtlasTexture
var _frame_time: float = 0.0
var _frame_index: int = 0
const ANIM_TEX = preload("res://assets/ui/pixel/loading_nile_anim.png")
const FRAME_COUNT := 8
const FRAME_SIZE := 64

func configure(timing: Dictionary, source_theme: Theme = null) -> void:
	_timing = timing.duplicate(true)
	layer = 20
	_veil = ColorRect.new()
	(_veil as ColorRect).color = Color("#182c38")
	_veil.modulate.a = 0
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)

	_atlas = AtlasTexture.new()
	_atlas.atlas = ANIM_TEX
	_atlas.region = Rect2(0, 0, FRAME_SIZE, FRAME_SIZE)
	_atlas.filter_clip = true
	_sprite = TextureRect.new()
	_sprite.texture = _atlas
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.custom_minimum_size = Vector2(96, 96)
	_sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_sprite)

	_message = Label.new()
	_message.theme = source_theme
	_message.text_direction = Control.TEXT_DIRECTION_AUTO
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", CozyTheme.IVORY)
	_message.add_theme_font_size_override("font_size", 18)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_message)

func _process(delta: float) -> void:
	if not active or not is_instance_valid(_atlas):
		return
	_frame_time += delta
	if _frame_time >= 1.0 / 6.0:
		_frame_time = fposmod(_frame_time, 1.0 / 6.0)
		_frame_index = (_frame_index + 1) % FRAME_COUNT
		_atlas.region = Rect2(_frame_index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)

func run(commit: Callable, message: String = "") -> ActionResult:
	if active:
		return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"transition_active")
	active = true
	_message.text = message
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	await create_tween().tween_property(_veil, "modulate:a", 1.0, float(_timing.fade_out)).finished
	var result: ActionResult = commit.call()
	committed.emit()
	await create_tween().tween_property(_veil, "modulate:a", 0.0, float(_timing.fade_in)).finished
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active = false
	return result
