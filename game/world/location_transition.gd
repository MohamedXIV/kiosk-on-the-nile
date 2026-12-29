class_name LocationTransition
extends CanvasLayer
signal committed

var active: bool = false
var _veil: Control
var _scenery: NileLoadingScenery
var _sun_wash: ColorRect
var _timing: Dictionary
var _message: Label


func configure(timing: Dictionary, source_theme: Theme = null) -> void:
	_timing = timing.duplicate(true)
	layer = 20
	_veil = Control.new()
	_veil.modulate.a = 0.0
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
	footer.offset_left = -220
	footer.offset_right = 220
	footer.offset_top = -92
	footer.offset_bottom = -26
	footer.add_theme_stylebox_override("panel", CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.92), 4, CozyTheme.RADIUS_LG, 16, 12, CozyTheme.AMBER, 2))
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(footer)

	var rivets := SheetControls.brass_rivets()
	footer.add_child(rivets)

	_message = Label.new()
	_message.theme = source_theme
	_message.text_direction = Control.TEXT_DIRECTION_AUTO
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.add_theme_font_override("font", CozyTheme.display_font())
	_message.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_message.add_theme_font_size_override("font_size", 18)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_message)

	# Warm golden morning sun-wash overlay used when waking from sleep
	_sun_wash = ColorRect.new()
	_sun_wash.name = "MorningSunWash"
	_sun_wash.color = Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.0)
	_sun_wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sun_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sun_wash.hide()
	add_child(_sun_wash)


func _is_sleep_message(message: String) -> bool:
	if message.is_empty():
		return false
	var sleeping_loc := UiText.localized("ui.sleeping", {}, "")
	if not sleeping_loc.is_empty() and message == sleeping_loc:
		return true
	var lower := message.to_lower()
	return lower.contains("sleep") or message.contains("نوم") or message.contains("تنام") or message.contains("تستريح")


func run_morning_wake(commit: Callable, message: String = "") -> ActionResult:
	return await run(commit, message, true)


func run(commit: Callable, message: String = "", morning_wake: bool = false) -> ActionResult:
	if active:
		return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"transition_active")
	active = true
	var is_wake := morning_wake or _is_sleep_message(message)
	_message.text = message
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	if is_instance_valid(_scenery):
		_scenery.set_active(true)
	if is_wake:
		Soundscape.play_ui(&"sleep_rest")
	var fade_out_dur := 0.01 if UiJuice.is_reduced_motion() else float(_timing.fade_out)
	var fade_in_dur := 0.01 if UiJuice.is_reduced_motion() else float(_timing.fade_in)
	await create_tween().tween_property(_veil, "modulate:a", 1.0, fade_out_dur).finished
	var result: ActionResult = commit.call()
	committed.emit()
	if is_wake and result.ok:
		Soundscape.play_ui(&"morning_wake")
		if is_instance_valid(_sun_wash) and not UiJuice.is_reduced_motion():
			_sun_wash.color = Color(0.98, 0.78, 0.36, 0.42)
			_sun_wash.show()
	await create_tween().tween_property(_veil, "modulate:a", 0.0, fade_in_dur).finished
	if is_wake and result.ok and is_instance_valid(_sun_wash) and _sun_wash.visible:
		var wash_tw := create_tween()
		wash_tw.set_trans(Tween.TRANS_SINE)
		wash_tw.set_ease(Tween.EASE_OUT)
		wash_tw.tween_property(_sun_wash, "color:a", 0.0, 0.48)
		await wash_tw.finished
		_sun_wash.hide()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_scenery):
		_scenery.set_active(false)
	active = false
	return result
