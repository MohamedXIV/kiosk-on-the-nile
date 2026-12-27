class_name LocationTransition
extends CanvasLayer
signal committed
var active: bool = false
var _veil: Control
var _scenery: NileLoadingScenery
var _timing: Dictionary
var _message: Label

func configure(timing: Dictionary, source_theme: Theme = null) -> void:
	_timing = timing.duplicate(true)
	layer = 20
	_veil = Control.new()
	_veil.modulate.a = 0
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)

	_scenery = NileLoadingScenery.new()
	_scenery.set_active(false)
	_veil.add_child(_scenery)

	var footer := PanelContainer.new()
	footer.anchor_left = 0.5
	footer.anchor_right = 0.5
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_left = -200
	footer.offset_right = 200
	footer.offset_top = -84
	footer.offset_bottom = -28
	footer.add_theme_stylebox_override("panel", CozyTheme.box(Color(0.09, 0.13, 0.17, 0.72), Color("#e5b94e", 0.5), 12, 12))
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(footer)

	_message = Label.new()
	_message.theme = source_theme
	_message.text_direction = Control.TEXT_DIRECTION_AUTO
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", CozyTheme.IVORY)
	_message.add_theme_font_size_override("font_size", 18)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_message)

func run(commit: Callable, message: String = "") -> ActionResult:
	if active:
		return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"transition_active")
	active = true
	_message.text = message
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	if is_instance_valid(_scenery):
		_scenery.set_active(true)
	await create_tween().tween_property(_veil, "modulate:a", 1.0, float(_timing.fade_out)).finished
	var result: ActionResult = commit.call()
	committed.emit()
	await create_tween().tween_property(_veil, "modulate:a", 0.0, float(_timing.fade_in)).finished
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_scenery):
		_scenery.set_active(false)
	active = false
	return result
