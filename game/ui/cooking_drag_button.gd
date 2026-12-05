class_name CookingDragButton
extends Button
## Presentation-only drag/drop endpoint. Commands remain in the owning services.
## A regular press is also available for keyboard, mouse and touch accessibility.
var payload: Dictionary={}
var preview_definition: Dictionary={}
var accepts: Callable
var transfer: Callable

func _init() -> void:
 focus_mode=Control.FOCUS_ALL
 autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 size_flags_horizontal=Control.SIZE_EXPAND_FILL
 custom_minimum_size=Vector2(0,44)

func _get_drag_data(_position: Vector2) -> Variant:
 if disabled or payload.is_empty():return null
 var preview := ItemGlyph.new()
 preview.configure(preview_definition,str(payload.get("definition_id","")))
 preview.size=Vector2(64,64)
 set_drag_preview(preview)
 return payload.duplicate(true)

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
 return not disabled and accepts.is_valid() and data is Dictionary and accepts.call(data)

func _drop_data(position: Vector2, data: Variant) -> void:
 if _can_drop_data(position,data) and transfer.is_valid():transfer.call(data)
