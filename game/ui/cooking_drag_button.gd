class_name CookingDragButton
extends Button
## Tactile pixel-art drag/drop ingredient & cookware tray tile.
## Supports real Drag-and-Drop with floating pixel preview AND single-tap fallback.
var payload: Dictionary = {}
var preview_definition: Dictionary = {}
var accepts: Callable
var transfer: Callable

func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 46)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_icon = true
	add_theme_constant_override("icon_max_width", 26)

func configure_visual(definition: Dictionary, identity: String = "") -> void:
	preview_definition = definition
	var tex := ItemGlyph.texture_for(identity if not identity.is_empty() else str(definition.get("id", "")))
	if tex != null:
		icon = tex
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	tooltip_text = ("اسحب أو اضغط" if rtl else "Drag or tap") if tooltip_text.is_empty() else tooltip_text

func _get_drag_data(_position: Vector2) -> Variant:
	if disabled or payload.is_empty():
		return null
	var preview := ItemGlyph.new()
	preview.configure(preview_definition, str(payload.get("definition_id", "")))
	preview.custom_minimum_size = Vector2(56, 56)
	preview.size = Vector2(56, 56)
	set_drag_preview(preview)
	return payload.duplicate(true)

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return not disabled and accepts.is_valid() and data is Dictionary and accepts.call(data)

func _drop_data(position: Vector2, data: Variant) -> void:
	if _can_drop_data(position, data) and transfer.is_valid():
		transfer.call(data)
