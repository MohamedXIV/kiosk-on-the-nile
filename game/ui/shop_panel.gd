class_name ShopPanel
extends PanelContainer
signal market_closed

var _hub_navigation: bool = false
var _back: Button
var _session: GameSession
var _text: UiText
var _shop_id: StringName
var _cards := HFlowContainer.new()
var _selection_art: ItemGlyph
var _details := SheetControls.label()
var _heading := SheetControls.label()
var _feedback := SheetControls.label()
var _wallet := SheetControls.label()
var _search := LineEdit.new()
var _quantity := SpinBox.new()
var _confirm: Button
var _add: Button
var _review_button: Button
var _switch_page: Button
var _browse: VBoxContainer
var _basket_page: VBoxContainer
var _basket_rows: VBoxContainer
var _basket_scroll: ScrollContainer
var _basket_total: Label

# Stitch UI chrome references
var _header_bar: PanelContainer
var _date_pill: Label
var _offers_badge: Label
var _inspector_band: PanelContainer
var _inspector_chips: HFlowContainer
var _balance_preview: Label
var _qty_minus: Button
var _qty_plus: Button
var _basket_band: PanelContainer
var _art_frame: PanelContainer

# A draft belongs to a single store within one outing. It is never saved,
# and never grants items or debits money: ShopService is the authority.
var _baskets: Dictionary = {}
var _basket: Dictionary = {}
var _known_offers: Dictionary = {}
var _quantity_text_dirty: bool = false
var _selected: Dictionary = {}
var _offers: Array[Dictionary] = []
var _quote: ShopQuote
var _request_id: StringName
var _revision: int = -1
var _locale_revision: int = -1
var _journey_id: String = ""
var _last_result: ActionResult
var _bought: bool = false
var _updating: bool = false


func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.shell(self, 1100, 92, 12)
	theme_type_variation = "ShopBoard"

	var column := VBoxContainer.new()
	column.theme_type_variation = "ContentStack"
	add_child(column)

	# Stitch App-Shell Top Bar (brass rivets, Terracotta Back, Title, skewed Amber Date pill, Nile-Teal Basket toggle, Wallet Pill)
	_header_bar = SheetControls.app_header("", "", _return, true)
	column.add_child(_header_bar)
	_back = _header_bar.get_meta("back_button") as Button
	UiText.bind_control(_back, "ui.journey_return")
	_back.custom_minimum_size = Vector2(88, 44)
	_heading = _header_bar.get_meta("title_label") as Label
	_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_date_pill = _header_bar.get_meta("date_pill") as Label
	_wallet = _header_bar.get_meta("wallet_label") as Label
	var actions_row := _header_bar.get_meta("actions_row") as HBoxContainer

	_switch_page = SheetControls.button("", _toggle_basket)
	SheetControls.nile(_switch_page)
	_switch_page.custom_minimum_size = Vector2(96, 44)
	_switch_page.autowrap_mode = TextServer.AUTOWRAP_OFF
	actions_row.add_child(_switch_page)

	# --- Browse Page (Search + 8+4 Grid/Inspector + Compact Action Bar) ---
	_browse = VBoxContainer.new()
	_browse.theme_type_variation = "ContentStack"
	_browse.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_browse)

	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 8)
	_browse.add_child(search_row)

	_search.placeholder_text = OutingText.t("search")
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(120, 44)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_value): _render_cards())
	search_row.add_child(_search)

	_offers_badge = UiText.label("")
	_offers_badge.theme_type_variation = "AmberBadge"
	_offers_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	_offers_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search_row.add_child(_offers_badge)

	var body := SheetControls.columns(_browse, 0)
	body.add_theme_constant_override("separation", 10)

	# 8-col Dusk dot-matrix product grid tray
	var grid_tray := PanelContainer.new()
	grid_tray.theme_type_variation = "StorageTray"
	grid_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_tray.size_flags_stretch_ratio = 1.6
	body.add_child(grid_tray)

	var grid_dots := SheetControls.dusk_dot_grid()
	grid_tray.add_child(grid_dots)

	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 60
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("h_separation", 8)
	_cards.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_cards)
	grid_tray.add_child(scroll)

	# 4-col Warm Papyrus Inspector with Nile-Teal header band & brass rivets
	var detail_panel := PanelContainer.new()
	detail_panel.theme_type_variation = "ItemDetail"
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 1.0
	body.add_child(detail_panel)

	var ruled := SheetControls.papyrus_ruled_lines(false)
	detail_panel.add_child(ruled)

	var detail_outer := VBoxContainer.new()
	detail_outer.add_theme_constant_override("separation", 6)
	detail_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_child(detail_outer)

	_inspector_band = SheetControls.nile_ledger_band(UiText.localized("cozy.product_details", {}, "Your selection"))
	detail_outer.add_child(_inspector_band)

	var detail_column := VBoxContainer.new()
	detail_column.add_theme_constant_override("separation", 6)
	var detail_scroll := SheetControls.scroll(detail_column)
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_outer.add_child(detail_scroll)

	_art_frame = PanelContainer.new()
	_art_frame.theme_type_variation = "PapyrusCard"
	_art_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	detail_column.add_child(_art_frame)
	_art_frame.add_child(SheetControls.brass_rivets())

	_selection_art = ItemGlyph.new()
	_selection_art.custom_minimum_size = Vector2(72, 72)
	_selection_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_art_frame.add_child(_selection_art)

	_inspector_chips = HFlowContainer.new()
	_inspector_chips.add_theme_constant_override("h_separation", 4)
	_inspector_chips.add_theme_constant_override("v_separation", 4)
	detail_column.add_child(_inspector_chips)

	detail_column.add_child(_details)

	var balance_card := PanelContainer.new()
	balance_card.theme_type_variation = "PapyrusInset"
	detail_column.add_child(balance_card)
	_balance_preview = SheetControls.label("")
	_balance_preview.add_theme_font_override("font", CozyTheme.mono_font())
	_balance_preview.add_theme_font_size_override("font_size", 12)
	balance_card.add_child(_balance_preview)

	# Bottom Checkout Action Strip (touch-friendly -/+ steppers, SpinBox, Amber Add-to-Basket CTA)
	var checkout := PanelContainer.new()
	checkout.theme_type_variation = "OrderSlip"
	_browse.add_child(checkout)

	var checkout_row := HFlowContainer.new()
	checkout_row.add_theme_constant_override("h_separation", 8)
	checkout_row.add_theme_constant_override("v_separation", 6)
	checkout.add_child(checkout_row)

	var quantity_group := HBoxContainer.new()
	quantity_group.add_theme_constant_override("separation", 4)
	quantity_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	checkout_row.add_child(quantity_group)

	var quantity_label := text.key_label("shop_quantity")
	quantity_group.add_child(quantity_label)

	var stepper_row := HBoxContainer.new()
	stepper_row.add_theme_constant_override("separation", 4)
	stepper_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	stepper_row.set_meta("pin_ltr", true)
	quantity_group.add_child(stepper_row)

	_qty_minus = UiText.button("−", func(): _step_quantity(-1))
	_qty_minus.custom_minimum_size = Vector2(44, 44)
	_qty_minus.theme_type_variation = "QuietButton"
	stepper_row.add_child(_qty_minus)

	_quantity.tooltip_text = text.text("shop_quantity")
	_quantity.min_value = 1
	_quantity.max_value = 1
	_quantity.step = 1
	_quantity.value = 1
	_quantity.value_changed.connect(func(_value):
		if not _updating:
			_quantity_text_dirty = false
			_update_details())
	_quantity.get_line_edit().text_changed.connect(func(_value):
		if not _updating:
			_quantity_text_dirty = true)
	_quantity.custom_minimum_size = Vector2(88, 44)
	_quantity.get_line_edit().text_direction = Control.TEXT_DIRECTION_LTR
	_quantity.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	stepper_row.add_child(_quantity)

	_qty_plus = UiText.button("+", func(): _step_quantity(1))
	_qty_plus.custom_minimum_size = Vector2(44, 44)
	_qty_plus.theme_type_variation = "QuietButton"
	stepper_row.add_child(_qty_plus)

	_add = SheetControls.key_button(text, "basket_add", _add_selected)
	SheetControls.primary(_add)
	_add.custom_minimum_size = Vector2(136, 44)
	_add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checkout_row.add_child(_add)

	# --- Papyrus Basket & 2-Step Quote Review Page ---
	_basket_page = VBoxContainer.new()
	_basket_page.theme_type_variation = "ContentStack"
	_basket_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_basket_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_basket_page)

	var ledger_panel := PanelContainer.new()
	ledger_panel.theme_type_variation = "PapyrusSheet"
	ledger_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_basket_page.add_child(ledger_panel)

	ledger_panel.add_child(SheetControls.papyrus_ruled_lines(false))

	var ledger_col := VBoxContainer.new()
	ledger_col.add_theme_constant_override("separation", 8)
	ledger_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ledger_panel.add_child(ledger_col)

	_basket_band = SheetControls.nile_ledger_band("")
	ledger_col.add_child(_basket_band)

	_basket_rows = VBoxContainer.new()
	_basket_scroll = SheetControls.scroll(_basket_rows)
	_basket_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_basket_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_basket_scroll.custom_minimum_size.y = 56
	ledger_col.add_child(_basket_scroll)

	var total_card := PanelContainer.new()
	total_card.theme_type_variation = "PapyrusInset"
	total_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_col.add_child(total_card)
	_basket_total = SheetControls.label()
	_basket_total.add_theme_font_override("font", CozyTheme.mono_font())
	_basket_total.add_theme_font_size_override("font_size", 13)
	total_card.add_child(_basket_total)

	var basket_actions := HBoxContainer.new()
	basket_actions.theme_type_variation = "BannerRow"
	basket_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_basket_page.add_child(basket_actions)

	_review_button = SheetControls.key_button(text, "shop_review", _review)
	SheetControls.nile(_review_button)
	_review_button.custom_minimum_size = Vector2(110, 44)
	_review_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	basket_actions.add_child(_review_button)

	_confirm = SheetControls.key_button(text, "shop_confirm", _purchase)
	_confirm.disabled = true
	SheetControls.primary(_confirm)
	_confirm.custom_minimum_size = Vector2(110, 44)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	basket_actions.add_child(_confirm)
	_basket_page.hide()

	_feedback.theme_type_variation = "Notice"
	column.add_child(_feedback)
	_feedback.hide()

	# Hiding a shop may retain its draft, but never its confirmation authority.
	visibility_changed.connect(func():
		if not visible:
			_invalidate()
			_update_feedback())

	var fit := func():
		var extent := get_viewport_rect().size
		var compact := CozyTheme.compact_for(extent)
		var short_landscape := CozyTheme.short_landscape_for(extent)
		var touch_h := SheetControls.min_touch_height(extent)
		column.add_theme_constant_override("separation", 4 if short_landscape else (6 if compact else 10))
		quantity_label.visible = size.x >= 820.0 and not short_landscape
		_offers_badge.visible = size.x >= 680.0 and not short_landscape
		_date_pill.visible = size.x >= 720.0 and not short_landscape
		body.vertical = false
		_selection_art.custom_minimum_size = Vector2.ONE * (44.0 if compact else 72.0)
		_inspector_band.visible = not short_landscape
		_basket_band.visible = not short_landscape
		_search.custom_minimum_size.y = 40.0 if short_landscape else 44.0
		var step_side := 44.0 if short_landscape else touch_h
		_qty_minus.custom_minimum_size = Vector2(step_side, step_side)
		_qty_plus.custom_minimum_size = Vector2(step_side, step_side)
		_quantity.custom_minimum_size = Vector2(78.0 if compact else 92.0, step_side)
		_add.custom_minimum_size.y = step_side
		_back.custom_minimum_size = Vector2(76.0 if compact else 96.0, 44.0 if short_landscape else touch_h)
		_switch_page.custom_minimum_size = Vector2(88.0 if compact else 110.0, 44.0 if short_landscape else touch_h)
		_review_button.custom_minimum_size.y = 44.0 if short_landscape else touch_h
		_confirm.custom_minimum_size.y = 44.0 if short_landscape else touch_h
		_quantity.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(fit)
	_basket_page.visibility_changed.connect(fit)
	fit.call()
	hide()


func _step_quantity(delta: int) -> void:
	if not _quantity.editable:
		UiJuice.pulse_denied(_qty_plus if delta > 0 else _qty_minus)
		return
	var next_val := clampi(int(_quantity.value) + delta, int(_quantity.min_value), int(_quantity.max_value))
	if next_val == int(_quantity.value):
		UiJuice.pulse_denied(_qty_plus if delta > 0 else _qty_minus)
		return
	_quantity_text_dirty = false
	_quantity.value = next_val


func _date_period_text() -> String:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var day := _session.clock.day
	var minute := int(_session.clock.minutes) % 1440
	var periods: Array = _text.data.get("hud", {}).get("icons", {}).get("day_periods", [])
	var period_label := ""
	if not periods.is_empty():
		var idx := 0
		for i in range(periods.size()):
			if minute >= int(periods[i].get("start_minute", 0)):
				idx = i
		var key := str(periods[idx].get("label", ""))
		if not key.is_empty():
			period_label = _text.text(key)
	var day_str := ("يوم %d" % day) if rtl else ("Day %d" % day)
	return (day_str + " · " + period_label) if not period_label.is_empty() else day_str


func _owned_count_for(definition_id: String) -> int:
	var def := _session.items.definition(StringName(definition_id))
	if not (str(def.get("kind", "")) in ["equipment", "furniture"]):
		return 0
	return _session.items.instances(StringName(definition_id)).size()


func present(market_selection: Variant = null) -> void:
	var route := _session.travel.route()
	var hub_navigation := market_selection != null and MarketHub.browsing(_session)
	if _hub_navigation != hub_navigation:
		_hub_navigation = hub_navigation
		UiText.bind_control(_back, "market.back" if _hub_navigation else "ui.journey_return")
	var shop_id := StringName(str(market_selection)) if _hub_navigation else StringName(str(route.get("shop_id", "")))
	var journey_id := str(_session.travel.journey.data.get("id", ""))
	if _session.travel.journey.data.get("phase") != "browsing":
		_baskets.clear()
		_basket = {}
		_known_offers.clear()
		_shop_id = &""
		_revision = -1
	visible = _session.travel.can_shop(shop_id)
	if not visible:
		_invalidate()
		return
	if journey_id != _journey_id:
		_journey_id = journey_id
		_baskets.clear()
		_known_offers.clear()
		_shop_id = &""
		_revision = -1
	if shop_id != _shop_id:
		_shop_id = shop_id
		if not _baskets.has(str(shop_id)):
			_baskets[str(shop_id)] = {}
		_basket = _baskets[str(shop_id)]
		_selected = {}
		_search.text = ""
		_invalidate()
		_revision = -1
		_set_basket_page(false)
	var revision := _session.shops.revision()
	var locale_revision := LocaleService.current.revision
	if revision != _revision:
		_revision = revision
		_offers = _session.shops.offers(_shop_id)
		_remember_offers()
		_invalidate()
		_refresh_selection()
		_render_cards()
		_update_details()
		_render_basket()
	if locale_revision != _locale_revision:
		_quantity.tooltip_text = _text.text("shop_quantity")
		_locale_revision = locale_revision
		_search.placeholder_text = OutingText.t("search")
		_render_cards()
		_update_details()
		_render_basket()
		UiText.refresh_tree(self)
	_heading.text = MarketHub.shop_title(_shop_id) if _hub_navigation else OutingText.route(route, str(_session.travel.journey.data.get("route_id", "")))
	_date_pill.text = _date_period_text()
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	_wallet.text = ("%.2f " % (_session.wallet.balance / 100.0)) + ("ج.م" if rtl else "EGP")
	var basket_title_lbl := _basket_band.get_meta("title_label") as Label
	if is_instance_valid(basket_title_lbl):
		basket_title_lbl.text = UiText.localized("shop.basket_header", {}, "سلة المشتريات ومراجعة الحساب" if rtl else "Shopping Basket & Quote Review")
	_update_total()


func _refresh_selection() -> void:
	var found := false
	for value in _offers:
		if value.id == _selected.get("id"):
			_selected = value
			found = true
			break
	if not found:
		_selected = _offers[0] if not _offers.is_empty() else {}


func _render_cards() -> void:
	SheetControls.clear(_cards)
	var count := 0
	for value in _offers:
		var original := str(value.label)
		var names := LocaleService.current.source_variants("shop." + str(_shop_id) + ".offer." + str(value.id) + ".label", original)
		if not _search.text.strip_edges().is_empty() and not _search.text.strip_edges().to_lower() in "\n".join(names).to_lower():
			continue
		count += 1
		var card := ProductCard.new()
		_cards.add_child(card)
		var first_def_id := str(value.contents[0].definition_id)
		var def := _session.items.definition(StringName(first_def_id))
		card.configure(value, def, _text, _shop_id, _owned_count_for(first_def_id))
		card.set_meta("offer_id", str(value.id))
		card.set_selected(value.id == _selected.get("id"))
		var offer_id := str(value.id)
		card.selected.connect(func(_id): _select(offer_id))
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	if is_instance_valid(_offers_badge):
		_offers_badge.text = UiText.localized("shop.offers_count", {"count": count}, ("%d معروض" % count) if rtl else ("%d items" % count))
	if count == 0:
		var empty_lbl := SheetControls.label(OutingText.t("empty_offers"))
		empty_lbl.theme_type_variation = "DuskMuted"
		_cards.add_child(empty_lbl)


func _select(id: String) -> void:
	for value in _offers:
		if value.id == id:
			if _selected.get("id") != id:
				_quantity_text_dirty = false
				_quantity.set_value_no_signal(1)
			_selected = value
			_update_details()
			_mark_selection()
			return


func _invalidate() -> void:
	_quote = null
	_last_result = null
	_bought = false
	if _confirm != null:
		_confirm.disabled = true


func _update_details() -> void:
	_update_feedback()
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	_art_frame.visible = not _selected.is_empty()
	_selection_art.visible = not _selected.is_empty()
	SheetControls.clear(_inspector_chips)
	var band_title := _inspector_band.get_meta("title_label") as Label
	var band_badge := _inspector_band.get_meta("badge_label") as Label
	if _selected.is_empty():
		if is_instance_valid(band_title):
			band_title.text = UiText.localized("cozy.product_details", {}, "Your selection")
		if is_instance_valid(band_badge):
			band_badge.visible = false
		_details.text = OutingText.t("choose_offer")
		_balance_preview.text = ""
		_balance_preview.get_parent().visible = false
		_quantity.editable = false
		_qty_minus.disabled = true
		_qty_plus.disabled = true
		_add.disabled = true
		return

	var selected_definition := str(_selected.contents[0].definition_id)
	var def := _session.items.definition(StringName(selected_definition))
	_selection_art.configure(def, selected_definition)

	var offer_name := OutingText.offer(_shop_id, _selected, "label")
	var available := int(_selected.available)
	if is_instance_valid(band_title):
		band_title.text = offer_name
	if is_instance_valid(band_badge):
		band_badge.text = UiText.localized("shop.stock_chip", {"count": available}, ("متاح %d" % available) if rtl else ("%d left" % available))
		band_badge.visible = true

	# Truthful inspector chips (owned, placement, capabilities — zero invented Lv.1)
	var owned := _owned_count_for(selected_definition)
	if owned > 0:
		var owned_lbl := UiText.label(UiText.localized("shop.owned_badge", {"count": owned}, ("مملوك ×%d" % owned) if rtl else ("Owned ×%d" % owned)))
		owned_lbl.theme_type_variation = "MintBadge"
		owned_lbl.add_theme_font_size_override("font_size", 11)
		_inspector_chips.add_child(owned_lbl)
	if def.has("footprint"):
		var place_lbl := UiText.label(
			UiText.localized("shop.placement_counter", {}, "على السطح" if rtl else "Counter") if bool(def.get("mountable", false))
			else UiText.localized("shop.placement_floor", {}, "أرضية" if rtl else "Floor")
		)
		place_lbl.theme_type_variation = "AmberBadge"
		place_lbl.add_theme_font_size_override("font_size", 11)
		_inspector_chips.add_child(place_lbl)
	for capability in _session.config.section("equipment").get(selected_definition, {}).get("capabilities", []):
		var cap_lbl := UiText.label(ItemText.capability(str(capability)))
		cap_lbl.theme_type_variation = "RecipeStepLater"
		cap_lbl.add_theme_font_size_override("font_size", 11)
		_inspector_chips.add_child(cap_lbl)

	var lines := PackedStringArray([
		offer_name,
		OutingText.offer(_shop_id, _selected, "description"),
		_text.text("shop_price", {"price": "%.2f" % (int(_selected.price_minor) / 100.0), "stock": available}),
	])
	for part in _selected.contents:
		var part_def := _session.items.definition(StringName(part.definition_id))
		lines.append(OutingText.t("contents", {"name": ItemText.definition(_session, str(part.definition_id)), "quantity": ItemText.quantity(_session, str(part.definition_id), part.quantity)}))
		if part_def.has("footprint"):
			lines.append(_text.text("shop_size", {"width": float(part_def.footprint[0]) * 0.25, "depth": float(part_def.footprint[1]) * 0.25}))
		if part_def.get("mountable", false):
			lines.append(_text.text("shop_requires_counter"))
		for capability in _session.config.section("equipment").get(part.definition_id, {}).get("capabilities", []):
			lines.append(ItemText.capability(str(capability)))
	_details.text = "\n".join(lines)

	var remaining := maxi(0, available - int(_basket.get(str(_selected.id), 0)))
	_updating = true
	_quantity.max_value = maxi(1, remaining)
	if int(_quantity.value) > remaining and remaining > 0:
		_quantity.value = remaining
	_quantity.editable = remaining > 0
	_updating = false
	_qty_minus.disabled = remaining <= 0 or int(_quantity.value) <= 1
	_qty_plus.disabled = remaining <= 0 or int(_quantity.value) >= remaining
	_add.disabled = remaining <= 0

	# Remaining-balance preview after current basket + chosen quantity
	var basket_total := _current_basket_total_minor()
	var add_cost := int(_selected.price_minor) * (int(_quantity.value) if remaining > 0 else 0)
	var after_minor := _session.wallet.balance - basket_total - add_cost
	var after_str := "%.2f" % (float(after_minor) / 100.0)
	_balance_preview.get_parent().visible = true
	_balance_preview.text = UiText.localized("shop.balance_after", {"amount": after_str}, ("المتبقي بعد الإضافة: %s ج.م" % after_str) if rtl else ("Balance after add: %s EGP" % after_str))
	_balance_preview.add_theme_color_override("font_color", CozyTheme.TERRACOTTA if after_minor < 0 else CozyTheme.NILE_DARK)


func _current_basket_total_minor() -> int:
	var total := 0
	for id in _basket:
		var offer := _offer(str(id))
		if not offer.is_empty():
			total += int(offer.price_minor) * int(_basket[id])
	return total


func _remember_offers() -> void:
	for offer in _offers:
		_known_offers[str(_shop_id) + ":" + str(offer.id)] = offer


func _offer(id: String) -> Dictionary:
	for offer in _offers:
		if str(offer.id) == id:
			return offer
	return {}


func _pop_basket_badge() -> void:
	if not is_instance_valid(_switch_page) or UiJuice.is_reduced_motion() or not _switch_page.is_inside_tree():
		return
	_switch_page.pivot_offset = _switch_page.size * 0.5
	var tw := _switch_page.create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_switch_page, "scale", Vector2(1.08, 1.08), 0.08)
	tw.tween_property(_switch_page, "scale", Vector2.ONE, 0.12)


func _add_selected() -> void:
	if not visible or _selected.is_empty():
		return
	# apply() on an unchanged SpinBox can parse its previous rendered text.
	# Only commit actual user edits, otherwise use the authoritative value.
	if _quantity_text_dirty:
		var raw := _quantity.get_line_edit().text.strip_edges()
		if not raw.is_valid_int() or int(raw) < 1 or int(raw) > int(_quantity.max_value):
			_last_result = ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"invalid_shop_quantity")
			_update_feedback()
			UiJuice.pulse_denied(_add)
			return
		_quantity.apply()
		_quantity_text_dirty = false
	var id := str(_selected.id)
	var before := int(_basket.get(id, 0))
	_set_quantity(id, before + int(_quantity.value))
	if int(_basket.get(id, 0)) > before:
		_pop_basket_badge()


func _set_quantity(id: String, quantity: int) -> void:
	if not visible:
		return
	var offer := _offer(id)
	if quantity > int(_basket.get(id, 0)) and (offer.is_empty() or quantity > int(offer.available)):
		_invalidate()
		_last_result = ActionResult.failure(ActionResult.Code.OUT_OF_STOCK, &"out_of_stock")
		_update_feedback()
		UiJuice.pulse_denied(_add)
		return
	_invalidate()
	if quantity <= 0:
		_basket.erase(id)
	else:
		_basket[id] = quantity
	_update_details()
	_render_basket()


func _toggle_basket() -> void:
	_set_basket_page(not _basket_page.visible)
	Soundscape.play_ui(&"ui_tab_paper")
	var target: Control = _basket_page if _basket_page.visible else _browse
	if not UiJuice.is_reduced_motion():
		target.modulate.a = 0.0
		var tw := target.create_tween()
		tw.tween_property(target, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		target.modulate.a = 1.0


func _set_basket_page(value: bool) -> void:
	_invalidate()
	_browse.visible = not value
	_basket_page.visible = value
	_render_basket()
	_update_feedback()


func _render_basket() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focus_key := str(focused.get_meta("basket_focus", "")) if is_instance_valid(focused) else ""
	SheetControls.clear(_basket_rows)
	var restore: Button
	for raw_id in _basket:
		var id := str(raw_id)
		var offer := _offer(id)
		var available := int(offer.get("available", 0))
		var known: Dictionary = offer if not offer.is_empty() else _known_offers.get(str(_shop_id) + ":" + id, {})
		var quantity := int(_basket[id])
		var card := SheetControls.card(_basket_rows)
		var row := HBoxContainer.new()
		row.theme_type_variation = "BannerRow"
		card.add_child(row)

		if not known.is_empty() and known.has("contents") and not known.contents.is_empty():
			var first_id := str(known.contents[0].definition_id)
			var thumb := ItemGlyph.new()
			thumb.configure(_session.items.definition(StringName(first_id)), first_id)
			thumb.custom_minimum_size = Vector2(36, 36)
			thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(thumb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var title := SheetControls.label(OutingText.offer(_shop_id, known, "label") if not known.is_empty() else id)
		title.add_theme_font_override("font", CozyTheme.display_font())
		info.add_child(title)
		var parts := PackedStringArray()
		for part in known.get("contents", []):
			parts.append(OutingText.t("contents", {"name": ItemText.definition(_session, str(part.definition_id)), "quantity": ItemText.quantity(_session, str(part.definition_id), int(part.quantity) * quantity)}))
		var details := SheetControls.label(" · ".join(parts) + " · " + _text.text("shop_price", {"price": "%.2f" % (int(known.get("price_minor", 0)) / 100.0), "stock": available}))
		SheetControls.muted(details)
		info.add_child(details)

		var step_ctrl := HBoxContainer.new()
		step_ctrl.add_theme_constant_override("separation", 4)
		step_ctrl.layout_direction = Control.LAYOUT_DIRECTION_LTR
		step_ctrl.set_meta("pin_ltr", true)
		row.add_child(step_ctrl)

		var minus := UiText.button("−", func(): _set_quantity(id, int(_basket.get(id, 0)) - 1))
		minus.custom_minimum_size = Vector2(44, 44)
		minus.theme_type_variation = "QuietButton"
		step_ctrl.add_child(minus)

		var amount := UiText.label(str(quantity))
		amount.custom_minimum_size.x = 32
		amount.add_theme_font_override("font", CozyTheme.mono_font())
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amount.set_meta("centered", true)
		step_ctrl.add_child(amount)

		var plus := UiText.button("+", func(): _set_quantity(id, int(_basket.get(id, 0)) + 1))
		plus.custom_minimum_size = Vector2(44, 44)
		plus.theme_type_variation = "QuietButton"
		plus.disabled = quantity >= available
		step_ctrl.add_child(plus)

		var subtotal := UiText.label("%.2f" % (quantity * int(known.get("price_minor", 0)) / 100.0))
		subtotal.add_theme_font_override("font", CozyTheme.mono_font())
		subtotal.custom_minimum_size.x = 62
		subtotal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtotal.set_meta("centered", true)
		subtotal.layout_direction = Control.LAYOUT_DIRECTION_LTR
		subtotal.set_meta("pin_ltr", true)
		row.add_child(subtotal)

		var remove := SheetControls.key_button(_text, "basket_remove", func(): _set_quantity(id, 0))
		SheetControls.danger(remove)
		# Keep this short action legible; let the button take its text minimum.
		remove.autowrap_mode = TextServer.AUTOWRAP_OFF
		remove.custom_minimum_size = Vector2(70, 44)
		row.add_child(remove)

		for pair in [[minus, "minus"], [plus, "plus"], [remove, "remove"]]:
			var button: Button = pair[0]
			var key := id + ":" + str(pair[1])
			button.set_meta("basket_focus", key)
			if key == focus_key and not button.disabled:
				restore = button
	if _basket.is_empty():
		var empty_lbl := SheetControls.label(_text.text("basket_empty"))
		SheetControls.muted(empty_lbl)
		_basket_rows.add_child(empty_lbl)
	_update_total()
	_update_feedback()
	UiText.refresh_tree(_basket_rows)
	if not focus_key.is_empty():
		if is_instance_valid(restore):
			restore.grab_focus.call_deferred()
		else:
			_review_button.grab_focus.call_deferred()


func _update_total() -> void:
	var total := 0
	var known := true
	for id in _basket:
		var offer := _offer(str(id))
		if offer.is_empty():
			known = false
			continue
		total += int(offer.price_minor) * int(_basket[id])
	if _quote != null:
		total = _quote.total_minor
	_basket_total.text = _text.text("basket_total", {"total": "%.2f" % (total / 100.0), "left": "%.2f" % ((_session.wallet.balance - total) / 100.0)}) if known else _text.text("basket_unavailable")
	if _quote != null:
		_basket_total.text = _text.text("basket_reviewed") + " · " + _basket_total.text
	_switch_page.text = _text.text("basket_browse") if _basket_page.visible else _text.text("basket_open", {"count": _basket.size()})
	_review_button.disabled = _basket.is_empty()
	var basket_badge := _basket_band.get_meta("badge_label") as Label
	if is_instance_valid(basket_badge):
		basket_badge.text = str(_basket.size())
		basket_badge.visible = not _basket.is_empty()


func _update_feedback() -> void:
	_confirm.disabled = _quote == null
	var has_error := _last_result != null and not _last_result.ok
	_feedback.visible = _bought or has_error
	if _bought:
		_feedback.theme_type_variation = "MintBadge"
		_feedback.text = _text.text("shop_bought")
	elif has_error:
		_feedback.theme_type_variation = "TerracottaBadge"
		_feedback.text = _text.outcome(_last_result)
	else:
		_feedback.text = ""


func _review() -> void:
	if not visible or not _basket_page.visible or _basket.is_empty():
		return
	_invalidate()
	var lines: Array[Dictionary] = []
	for id in _basket:
		lines.append({"offer_id": str(id), "quantity": int(_basket[id])})
	_last_result = _session.shops.quote(_shop_id, lines)
	if _last_result.ok:
		_quote = _last_result.details.quote
		_request_id = StringName("purchase:" + _quote.id)
		Soundscape.play_ui(&"ui_tab_paper")
		Haptics.light()
	else:
		UiJuice.pulse_denied(_review_button)
	_update_feedback()
	_update_total()


func _purchase() -> void:
	if not visible or not _basket_page.visible or _quote == null:
		return
	var quote := _quote
	_quote = null
	_confirm.disabled = true
	var result := _session.shops.purchase(quote, _request_id)
	if result.ok:
		_basket.clear()
		var rtl := LocaleService.current == null or LocaleService.current.rtl()
		UiJuice.stamp_receipt(self, UiText.localized("shop.receipt_paid", {}, "تم الشراء" if rtl else "Purchased"), &"paid")
		Soundscape.play_ui(&"coin_spend")
	else:
		UiJuice.pulse_denied(_confirm)
	_revision = _session.shops.revision()
	_offers = _session.shops.offers(_shop_id)
	_remember_offers()
	_refresh_selection()
	_render_cards()
	_last_result = result
	_bought = result.ok
	_update_details()
	_render_basket()


func _return() -> void:
	_invalidate()
	if _hub_navigation:
		hide()
		market_closed.emit()
		return
	var result := _session.travel.begin_return()
	if result.ok:
		_baskets.clear()
		_basket = {}
		_known_offers.clear()
		hide()
	else:
		_last_result = result
		_update_feedback()
		UiJuice.pulse_denied(_back)


func _mark_selection() -> void:
	for card in _cards.get_children():
		if card is ProductCard:
			card.set_selected(str(card.get_meta("offer_id", "")) == str(_selected.get("id", "")))
