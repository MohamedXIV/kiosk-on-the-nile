class_name OrderBadge
extends PanelContainer
## Warm Papyrus floating order slip with #201B0C ink outline, 150ms pop-in, and gentle waiting bob.

var _glyph := OrderGlyph.new()
var _label := Label.new()
var _row: HBoxContainer
var _bob_time: float = 0.0
var _popped: bool = false


func configure(text: UiText, food: Dictionary) -> void:
	theme = text.make_theme()
	theme_type_variation = "OrderSlip"
	add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.PAPYRUS, 4, CozyTheme.RADIUS_SM, 10, 6, CozyTheme.ESPRESSO_INK, 2))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 7)
	add_child(_row)
	_row.add_child(_glyph)
	_glyph.kind = str(food.get("order_icon", "plate"))
	_glyph.queue_redraw()
	_label.text = str(food.get("menu_label", ""))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", CozyTheme.display_font())
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
	_row.add_child(_label)
	set_process(not UiJuice.is_reduced_motion())


func _ready() -> void:
	if _popped:
		return
	_popped = true
	if UiJuice.is_reduced_motion():
		modulate.a = 1.0
		scale = Vector2.ONE
		return
	var sz := get_combined_minimum_size()
	pivot_offset = sz * 0.5
	scale = Vector2(0.88, 0.88)
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if UiJuice.is_reduced_motion():
		set_process(false)
		if is_instance_valid(_row):
			_row.position.y = 0.0
		return
	_bob_time += delta
	if is_instance_valid(_row):
		_row.position.y = sin(_bob_time * 2.4) * 2.0


func present(session: GameSession, food_id: StringName) -> void:
	_label.text = OutingText.order(session, food_id)
	_label.text_direction = Control.TEXT_DIRECTION_RTL if LocaleService.current.rtl() else Control.TEXT_DIRECTION_LTR
