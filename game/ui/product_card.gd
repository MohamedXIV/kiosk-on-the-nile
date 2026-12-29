class_name ProductCard
extends PanelContainer
signal selected(offer_id: StringName)

var _button: Button
var _selected: bool = false
var _price_pill: PanelContainer
var _price_label: Label


func configure(offer: Dictionary, definition: Dictionary, text: UiText, shop_id: StringName, owned_count: int = 0) -> void:
	theme_type_variation = "ItemSlot"
	custom_minimum_size = Vector2(134, 0)

	var dots := SheetControls.dusk_dot_grid()
	dots.name = "CardDots"
	add_child(dots)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	add_child(column)

	# Top truthful status chips (stock / owned / placement — never invented Lv.1)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(chips)

	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var available := int(offer.get("available", 0))
	var stock_chip := UiText.label(
		UiText.localized("shop.sold_out", {}, "نفد" if rtl else "Sold out") if available <= 0
		else UiText.localized("shop.stock_chip", {"count": available}, ("متاح %d" % available) if rtl else ("%d left" % available))
	)
	stock_chip.theme_type_variation = "TerracottaBadge" if available <= 0 else "MintBadge"
	stock_chip.add_theme_font_size_override("font_size", 11)
	stock_chip.autowrap_mode = TextServer.AUTOWRAP_OFF
	chips.add_child(stock_chip)

	if owned_count > 0:
		var owned_chip := UiText.label(UiText.localized("shop.owned_badge", {"count": owned_count}, ("مملوك ×%d" % owned_count) if rtl else ("Owned ×%d" % owned_count)))
		owned_chip.theme_type_variation = "AmberBadge"
		owned_chip.add_theme_font_size_override("font_size", 11)
		owned_chip.autowrap_mode = TextServer.AUTOWRAP_OFF
		chips.add_child(owned_chip)
	elif bool(definition.get("mountable", false)):
		var place_chip := UiText.label(UiText.localized("shop.placement_counter", {}, "على السطح" if rtl else "Counter"))
		place_chip.theme_type_variation = "DuskMuted"
		place_chip.add_theme_font_size_override("font_size", 10)
		place_chip.autowrap_mode = TextServer.AUTOWRAP_OFF
		chips.add_child(place_chip)

	# 64x64 outlined SVG icon inside framed Dusk well
	var art_well := PanelContainer.new()
	art_well.theme_type_variation = "DuskInset"
	art_well.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(art_well)

	var thumbnail := ItemGlyph.new()
	thumbnail.configure(definition, str(offer.contents[0].definition_id))
	thumbnail.custom_minimum_size = Vector2(64, 64)
	thumbnail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art_well.add_child(thumbnail)

	# Product title
	var name_label := SheetControls.label(OutingText.offer(shop_id, offer, "label"))
	name_label.theme_type_variation = "DuskLabel"
	name_label.add_theme_font_override("font", CozyTheme.display_font())
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.set_meta("centered", true)
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(name_label)

	if definition.has("measurement") and offer.contents.size() == 1:
		var net := SheetControls.label(ItemText.amount(definition, offer.contents[0].quantity))
		net.theme_type_variation = "DuskMuted"
		net.add_theme_font_size_override("font_size", 11)
		net.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		net.set_meta("centered", true)
		column.add_child(net)

	# Skewed Amber price pill with tabular Space Mono
	_price_pill = PanelContainer.new()
	_price_pill.theme_type_variation = "SkewedTag"
	_price_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_price_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_price_pill)

	var price_text := "%.2f" % (int(offer.price_minor) / 100.0)
	var currency := "ج.م" if rtl else "EGP"
	_price_label = UiText.label(price_text + " " + currency)
	_price_label.add_theme_font_override("font", CozyTheme.mono_font())
	_price_label.add_theme_font_size_override("font_size", 12)
	_price_label.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
	_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price_label.set_meta("centered", true)
	_price_label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_price_label.set_meta("pin_ltr", true)
	_price_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_price_label.tooltip_text = text.text("shop_price", {"price": price_text, "stock": available})
	_price_pill.add_child(_price_label)

	_button = SheetControls.button(UiText.localized("cozy.inspect", {}, "Details"), func(): selected.emit(StringName(offer.id)))
	_button.custom_minimum_size = Vector2(0, 44)
	_button.disabled = available <= 0
	_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_button.theme_type_variation = "QuietButton"
	column.add_child(_button)


func set_selected(value: bool) -> void:
	_selected = value
	theme_type_variation = "SelectedItemSlot" if value else "ItemSlot"
	if is_instance_valid(_button):
		_button.theme_type_variation = "PrimaryButton" if value else "QuietButton"
		_button.button_pressed = value
