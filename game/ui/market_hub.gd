class_name MarketHub
extends PanelContainer
## Ephemeral navigation only. TravelService authorizes stores and returns.
signal decor_shop_requested

const STORES := ["market", "attar", "cookware", "homewares", "appliances", "second_hand"]
const ATLAS = preload("res://assets/ui/nile/market_fronts.svg")

var selected_shop: StringName = &""
var _decor_shop_enabled: bool = false
var _decor_button: Button
var _decor_label: Label
var _decor_badge: Label
var _session: GameSession
var _text: UiText
var _journey_id: String = ""
var _locale_revision: int = -1
var _buttons: Dictionary = {}
var _labels: Dictionary = {}
var _images: Dictionary = {}
var _status_badges: Dictionary = {}
var _return_buttons: Dictionary = {}
var _feedback := SheetControls.label()
var _grid: GridContainer
var _bag_label: Label
var _wallet_label: Label
var _date_pill: Label
var _footer_hint: Label


static func browsing(session: GameSession) -> bool:
	return session.travel.journey.data.get("route_id") == "market" and not session.travel.available_shops().is_empty()


static func shop_title(id: StringName) -> String:
	return UiText.localized("market.shop." + str(id), {}, str(id))


func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.shell(self, 960, 96, 10)
	theme_type_variation = "ShopBoard"

	var column := VBoxContainer.new()
	column.theme_type_variation = "ContentStack"
	add_child(column)

	# Street-sign Dusk header with brass rivets, Bag count pill & Wallet pill
	var header := PanelContainer.new()
	header.name = "StreetSignHeader"
	header.theme_type_variation = "DuskBar"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(header)
	header.add_child(SheetControls.brass_rivets())

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	header.add_child(header_row)

	var icon_badge := PanelContainer.new()
	icon_badge.theme_type_variation = "SectionNile"
	icon_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(icon_badge)
	icon_badge.add_child(CozyTheme.pixel_icon("outings", 22.0))

	var title := SheetControls.label()
	title.theme_type_variation = "DuskHeading"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiText.bind_control(title, "market.title")
	header_row.add_child(title)

	_date_pill = UiText.label("")
	_date_pill.theme_type_variation = "AmberBadge"
	_date_pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	_date_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_date_pill)

	# Bag count pill
	var bag_pill := PanelContainer.new()
	bag_pill.theme_type_variation = "DuskInset"
	bag_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(bag_pill)
	var bag_row := HBoxContainer.new()
	bag_row.add_theme_constant_override("separation", 5)
	bag_pill.add_child(bag_row)
	bag_row.add_child(CozyTheme.pixel_icon("bag", 18.0))
	_bag_label = UiText.label("0")
	_bag_label.theme_type_variation = "DuskLabel"
	_bag_label.add_theme_font_override("font", CozyTheme.display_font())
	_bag_label.add_theme_font_size_override("font_size", 12)
	_bag_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	bag_row.add_child(_bag_label)

	# Wallet Pill (Space Mono, LTR isolated)
	var wallet_pill := PanelContainer.new()
	wallet_pill.theme_type_variation = "WalletPill"
	wallet_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(wallet_pill)
	var wallet_row := HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 5)
	wallet_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wallet_row.set_meta("pin_ltr", true)
	wallet_pill.add_child(wallet_row)
	wallet_row.add_child(CozyTheme.pixel_icon("money", 18.0))
	_wallet_label = UiText.label("0.00")
	_wallet_label.theme_type_variation = "DuskMonoLabel"
	_wallet_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wallet_label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_wallet_label.set_meta("pin_ltr", true)
	wallet_row.add_child(_wallet_label)

	# 3x2 Physical Storefront Grid inside Dusk dot-matrix board
	var board := PanelContainer.new()
	board.theme_type_variation = "StorageTray"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(board)
	board.add_child(SheetControls.dusk_dot_grid())

	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	var storefront_normal := CozyTheme.flat_box(CozyTheme.DUSK_CONTAINER, 4, CozyTheme.RADIUS_DEFAULT, 8, 6, CozyTheme.ESPRESSO_INK, 2)
	var storefront_hover := CozyTheme.flat_box(CozyTheme.DUSK_HIGH, 4, CozyTheme.RADIUS_DEFAULT, 8, 6, CozyTheme.AMBER, 2)
	var storefront_pressed := CozyTheme.pressed_flat_box(CozyTheme.DUSK_LOW, CozyTheme.RADIUS_DEFAULT, 8, 6, CozyTheme.AMBER, 2)
	var storefront_disabled := CozyTheme.flat_box(CozyTheme.DUSK_SURFACE, 2, CozyTheme.RADIUS_DEFAULT, 8, 6, CozyTheme.LINE, 2)

	for index in range(STORES.size()):
		var id := StringName(STORES[index])
		var button := UiText.button("", func(): choose_shop(id))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = "QuietButton"
		button.add_theme_stylebox_override("normal", storefront_normal)
		button.add_theme_stylebox_override("hover", storefront_hover)
		button.add_theme_stylebox_override("pressed", storefront_pressed)
		button.add_theme_stylebox_override("disabled", storefront_disabled)
		_grid.add_child(button)

		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 3)
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 8
		content.offset_right = -8
		content.offset_top = 5
		content.offset_bottom = -8

		var badge_row := HBoxContainer.new()
		badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.alignment = BoxContainer.ALIGNMENT_END
		content.add_child(badge_row)

		var status_badge := UiText.label("")
		status_badge.theme_type_variation = "MintBadge"
		status_badge.add_theme_font_size_override("font_size", 10)
		status_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		status_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_child(status_badge)

		var image := TextureRect.new()
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(image)
		var texture := AtlasTexture.new()
		texture.atlas = ATLAS
		texture.region = Rect2(index * 120, 0, 120, 80)
		texture.filter_clip = true
		image.texture = texture

		var label := SheetControls.label()
		label.theme_type_variation = "DuskLabel"
		label.add_theme_font_override("font", CozyTheme.display_font())
		label.add_theme_font_size_override("font_size", 13)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_meta("centered", true)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)

		_buttons[id] = button
		_labels[id] = label
		_images[id] = image
		_status_badges[id] = status_badge

	# 7th Storefront Card: 3D Furniture & Paint Shop ("سوق الأثاث والدهانات")
	_decor_button = UiText.button("", func():
		Soundscape.play_ui(&"panel_wood_open")
		Haptics.light()
		decor_shop_requested.emit())
	_decor_button.name = "DecorShopStorefront"
	_decor_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_decor_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_decor_button.theme_type_variation = "QuietButton"
	_decor_button.add_theme_stylebox_override("normal", storefront_normal)
	_decor_button.add_theme_stylebox_override("hover", storefront_hover)
	_decor_button.add_theme_stylebox_override("pressed", storefront_pressed)
	_decor_button.add_theme_stylebox_override("disabled", storefront_disabled)
	_decor_button.visible = _decor_shop_enabled
	_grid.add_child(_decor_button)

	var d_content := VBoxContainer.new()
	d_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_content.add_theme_constant_override("separation", 3)
	_decor_button.add_child(d_content)
	d_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d_content.offset_left = 8
	d_content.offset_right = -8
	d_content.offset_top = 5
	d_content.offset_bottom = -8

	var d_badge_row := HBoxContainer.new()
	d_badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_badge_row.alignment = BoxContainer.ALIGNMENT_END
	d_content.add_child(d_badge_row)

	_decor_badge = UiText.label("")
	_decor_badge.theme_type_variation = "AmberBadge"
	_decor_badge.add_theme_font_size_override("font_size", 10)
	_decor_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	_decor_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_badge_row.add_child(_decor_badge)

	var d_icon := CozyTheme.pixel_icon("decor", 44.0)
	d_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	d_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_content.add_child(d_icon)

	_decor_label = SheetControls.label("")
	_decor_label.theme_type_variation = "DuskLabel"
	_decor_label.add_theme_font_override("font", CozyTheme.display_font())
	_decor_label.add_theme_font_size_override("font_size", 13)
	_decor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_decor_label.set_meta("centered", true)
	_decor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_content.add_child(_decor_label)

	_feedback.theme_type_variation = "TerracottaBadge"
	_feedback.hide()
	column.add_child(_feedback)

	# Footer Return Bar (Kiosk Amber / Rooftop Nile-Teal)
	var footer_panel := PanelContainer.new()
	footer_panel.theme_type_variation = "DuskBar"
	column.add_child(footer_panel)

	var footer := HBoxContainer.new()
	footer.theme_type_variation = "BannerRow"
	footer_panel.add_child(footer)

	_footer_hint = SheetControls.label("")
	_footer_hint.theme_type_variation = "DuskMuted"
	_footer_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_footer_hint)

	for destination in [&"kiosk", &"rooftop"]:
		var button := SheetControls.button("", func(): return_to(destination))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if destination == &"kiosk":
			SheetControls.primary(button)
		else:
			SheetControls.nile(button)
		UiText.bind_control(button, "market.return." + str(destination))
		footer.add_child(button)
		_return_buttons[destination] = button

	get_viewport().size_changed.connect(_fit)
	resized.connect(_fit)
	_fit()
	hide()


func set_decor_shop_enabled(enabled: bool) -> void:
	_decor_shop_enabled = enabled
	if is_instance_valid(_decor_button):
		_decor_button.visible = enabled


func _fit() -> void:
	var extent := get_viewport_rect().size
	var short_landscape := CozyTheme.short_landscape_for(extent)
	var compact := CozyTheme.compact_for(extent)
	var height := 68.0 if short_landscape else (104.0 if compact else 148.0)
	for id in _buttons:
		var button: Button = _buttons[id]
		button.custom_minimum_size = Vector2(96, height)
		var badge: Label = _status_badges[id]
		badge.visible = not short_landscape
	if is_instance_valid(_decor_button):
		_decor_button.custom_minimum_size = Vector2(96, height)
	if is_instance_valid(_decor_badge):
		_decor_badge.visible = not short_landscape
	var touch_h := 44.0 if short_landscape else SheetControls.min_touch_height(extent)
	for button in _return_buttons.values():
		button.custom_minimum_size = Vector2(110, touch_h)
	if is_instance_valid(_date_pill):
		_date_pill.visible = extent.x >= 760.0 and not short_landscape
	if is_instance_valid(_footer_hint):
		_footer_hint.visible = extent.x >= 840.0 and not short_landscape


func _bag_item_count() -> int:
	var total := 0
	var state := _session.items.storage_view()
	for container in state.containers.values():
		if str(container.get("kind", "")) == "purchase_bag":
			for item in state.items.values():
				if item.container_id == container.id:
					total += 1
	return total


func present() -> void:
	var journey_id := str(_session.travel.journey.data.get("id", ""))
	if journey_id != _journey_id:
		_journey_id = journey_id
		selected_shop = &""
		_feedback.hide()
	var active := browsing(_session)
	if not active or not _session.travel.can_shop(selected_shop):
		selected_shop = &""
	visible = active and selected_shop.is_empty()
	if not visible:
		return
	var locale_revision := LocaleService.current.revision
	if _locale_revision != locale_revision:
		_locale_revision = locale_revision
		UiText.refresh_tree(self)

	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var bag_count := _bag_item_count()
	_bag_label.text = UiText.localized("market.bag_count", {"count": bag_count}, ("الشنطة: %d" % bag_count) if rtl else ("Bag: %d" % bag_count))
	_wallet_label.text = ("%.2f " % (_session.wallet.balance / 100.0)) + ("ج.م" if rtl else "EGP")
	_date_pill.text = ("يوم %d" % _session.clock.day) if rtl else ("Day %d" % _session.clock.day)
	_footer_hint.text = UiText.localized("market.footer_hint", {}, "شنطتك معاك من محل للتاني" if rtl else "Your bag travels with you between shops.")

	for id in _buttons:
		var allowed := _session.travel.can_shop(id)
		var button: Button = _buttons[id]
		button.disabled = not allowed
		var title := shop_title(id)
		var label: Label = _labels[id]
		label.text = title if allowed else title + " · " + UiText.localized("market.later")
		button.tooltip_text = label.text
		var image: TextureRect = _images[id]
		image.modulate = Color.WHITE if allowed else Color(0.55, 0.58, 0.62, 0.72)
		var badge: Label = _status_badges[id]
		badge.text = UiText.localized("market.open_badge", {}, "مفتوح" if rtl else "Open") if allowed else UiText.localized("market.locked_badge", {}, "مغلق حاليًا" if rtl else "Locked")
		badge.theme_type_variation = "MintBadge" if allowed else "DuskMuted"

	if is_instance_valid(_decor_button):
		_decor_button.visible = _decor_shop_enabled
		if is_instance_valid(_decor_label):
			_decor_label.text = UiText.localized("world3d.decor_shop", {}, "سوق الأثاث والدهانات" if rtl else "Furniture & Paint Shop")
			_decor_button.tooltip_text = _decor_label.text
		if is_instance_valid(_decor_badge):
			_decor_badge.text = UiText.localized("market.open_badge", {}, "مفتوح" if rtl else "Open")

	var options := _session.travel.return_options()
	for id in _return_buttons:
		_return_buttons[id].disabled = not options.has(str(id))
	_fit()


func choose_shop(id: StringName) -> bool:
	if not visible or not browsing(_session) or not _session.travel.can_shop(id) or not id in _buttons:
		return false
	selected_shop = id
	_feedback.hide()
	Soundscape.play_ui(&"panel_wood_open")
	Haptics.light()
	hide()
	return true


func close_shop() -> void:
	selected_shop = &""
	present()


func return_to(destination: StringName) -> void:
	if not visible or not browsing(_session) or not selected_shop.is_empty():
		return
	var result := _session.travel.begin_return(destination)
	if result.ok:
		present()
	else:
		_feedback.text = _text.outcome(result)
		_feedback.show()
		UiJuice.pulse_denied(_feedback)
