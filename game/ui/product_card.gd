class_name ProductCard
extends PanelContainer
signal selected(offer_id: StringName)
var _button: Button
var _selected: bool = false

func configure(offer: Dictionary, definition: Dictionary, text: UiText, shop_id: StringName) -> void:
	theme_type_variation = "ItemSlot"
	custom_minimum_size = Vector2(126, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)

	var thumbnail := ItemGlyph.new()
	thumbnail.configure(definition, str(offer.contents[0].definition_id))
	thumbnail.custom_minimum_size = Vector2(52, 52)
	thumbnail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(thumbnail)

	var name_label := SheetControls.label(OutingText.offer(shop_id, offer, "label"))
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.set_meta("centered", true)
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(name_label)

	if definition.has("measurement") and offer.contents.size() == 1:
		var net := SheetControls.label(ItemText.amount(definition, offer.contents[0].quantity))
		net.add_theme_font_size_override("font_size", 11)
		SheetControls.muted(net)
		net.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		net.set_meta("centered", true)
		column.add_child(net)

	var price := SheetControls.label(text.text("shop_price", {"price": "%.2f" % (int(offer.price_minor) / 100.0), "stock": offer.available}))
	price.theme_type_variation = "PriceTag"
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.set_meta("centered", true)
	column.add_child(price)

	_button = SheetControls.button(UiText.localized("cozy.inspect", {}, "Details"), func(): selected.emit(StringName(offer.id)))
	_button.custom_minimum_size = Vector2(0, 44)
	_button.disabled = int(offer.available) <= 0
	_button.size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_child(_button)

func set_selected(value: bool) -> void:
	_selected = value
	theme_type_variation = "SelectedItemSlot" if value else "ItemSlot"
	_button.theme_type_variation = "PrimaryButton" if value else "QuietButton"
	_button.button_pressed = value
