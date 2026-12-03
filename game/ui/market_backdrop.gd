class_name MarketBackdrop
extends TextureRect
## A non-interactive scene backdrop, shared by the hub and its shop sheets.
const ART=preload("res://assets/ui/nile/market_background.webp")
static func mount(parent: Control) -> MarketBackdrop:
 var view := MarketBackdrop.new()
 view.texture=ART
 view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 view.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(view)
 parent.move_child(view,0)
 view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 view.hide()
 return view
func present(session: GameSession) -> void:
 visible=MarketHub.browsing(session)
