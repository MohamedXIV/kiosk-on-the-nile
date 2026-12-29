class_name SupplierPanel
extends PanelContainer

var _session: GameSession
var _text: UiText
var _header_bar: PanelContainer
var _review_panel: PanelContainer
var _summary := RichTextLabel.new()
var _preview := RichTextLabel.new()
var _feedback := Label.new()
var _basket: Dictionary = {}
var _basket_labels: Dictionary = {}
var _days: Array[CheckBox] = []
var _hour := SpinBox.new()
var _minute := SpinBox.new()
var _destination := OptionButton.new()
var _mode := OptionButton.new()
var _leave := CheckBox.new()
var _once := CheckBox.new()
var _deposit := SpinBox.new()
var _quote_id: String = ""
var _accept: Button
var _summary_tick: int = -1
var _cash := VBoxContainer.new()

func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.shell(self)
	theme_type_variation = "SupplierLedger"

	var rules := SheetControls.papyrus_ruled_lines(false)
	rules.name = "PapyrusLines"
	add_child(rules)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_header_bar = SheetControls.app_header(
		"ui.supplier_title",
		"",
		func():
			session.contact.panel_requested = false
			hide(),
		true
	)
	var hdr_title := _header_bar.get_meta("title_label") as Label
	if is_instance_valid(hdr_title):
		hdr_title.autowrap_mode = TextServer.AUTOWRAP_OFF
		hdr_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hdr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_header_bar)

	var box := VBoxContainer.new()
	var scroll := SheetControls.scroll(box)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	var columns := SheetControls.columns(box, 820)
	columns.add_theme_constant_override("separation", 12)

	var account := VBoxContainer.new()
	account.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(account)

	var account_card := SheetControls.card(account)
	var account_panel := account_card.get_parent() as PanelContainer
	account_panel.theme_type_variation = "NotebookPage"
	account_panel.add_child(SheetControls.papyrus_ruled_lines(false))
	account_panel.move_child(account_panel.get_child(account_panel.get_child_count() - 1), 0)

	var en := LocaleService.current != null and not LocaleService.current.rtl()
	account_card.add_child(SheetControls.nile_ledger_band(
		UiText.localized("supply.account_band", {}, "Supplier Account" if en else "حساب المورد"),
		""
	))
	_readable(_summary)
	account_card.add_child(_summary)

	var funds := HFlowContainer.new()
	funds.add_theme_constant_override("h_separation", 8)
	funds.add_theme_constant_override("v_separation", 6)
	account_card.add_child(funds)

	_number(_deposit, 1, 1000, 10)
	_deposit.suffix = "ج.م"
	funds.add_child(_deposit)

	var deposit_btn := _button("deposit", func():
		var res := session.supply_transactions.deposit("fathi", roundi(_deposit.value * 100), "deposit:" + str(Time.get_ticks_usec()))
		_apply(res, res.ok)
	)
	SheetControls.nile(deposit_btn)
	funds.add_child(deposit_btn)

	var settle_btn := _button("settle", func():
		var res := session.supply_transactions.settle("settle:" + str(Time.get_ticks_usec()))
		_apply(res, res.ok)
	)
	SheetControls.primary(settle_btn)
	funds.add_child(settle_btn)

	account_card.add_child(_cash)

	var pause_btn := _button("pause", func():
		if session.contracts.state.active != "":
			_apply(session.contracts.pause(str(session.contracts.state.versions[session.contracts.state.active].contract_id), "pause:" + str(Time.get_ticks_usec())))
	)
	pause_btn.theme_type_variation = "QuietButton"
	account_card.add_child(pause_btn)

	var order := VBoxContainer.new()
	order.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order.add_theme_constant_override("separation", 10)
	columns.add_child(order)

	var basket_card := SheetControls.card(order)
	basket_card.get_parent().theme_type_variation = "PapyrusCard"
	basket_card.add_child(SheetControls.nile_ledger_band(_t("basket"), ""))

	var basket := HFlowContainer.new()
	basket.add_theme_constant_override("h_separation", 12)
	basket.add_theme_constant_override("v_separation", 10)
	basket_card.add_child(basket)

	for id in session.config.section("suppliers").catalog:
		var item_tile := PanelContainer.new()
		item_tile.theme_type_variation = "PapyrusInset"
		item_tile.custom_minimum_size.x = 128
		basket.add_child(item_tile)

		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		item_tile.add_child(column)

		var glyph := ItemGlyph.new()
		glyph.configure(session.items.definition(StringName(str(id))), str(id))
		glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(glyph)

		var item_label := _item_label(str(id))
		column.add_child(item_label)
		_basket_labels[id] = item_label

		var count := SpinBox.new()
		_number(count, 0, int(session.config.section("suppliers").catalog[id].daily_stock), 2 if id == "tea_portion" else 0)
		column.add_child(count)
		_basket[id] = count

	var schedule_card := SheetControls.card(order)
	schedule_card.get_parent().theme_type_variation = "PapyrusCard"
	var schedule := HFlowContainer.new()
	schedule.add_theme_constant_override("h_separation", 12)
	schedule.add_theme_constant_override("v_separation", 6)
	schedule_card.add_child(schedule)

	_number(_hour, 0, 23, int(session.config.section("suppliers").delivery_minute) / 60)
	_hour.suffix = "ساعة"
	schedule.add_child(_hour)

	_number(_minute, 0, 59, int(session.config.section("suppliers").delivery_minute) % 60)
	_minute.suffix = "دقيقة"
	schedule.add_child(_minute)

	var weekdays := HFlowContainer.new()
	weekdays.add_theme_constant_override("h_separation", 8)
	weekdays.add_theme_constant_override("v_separation", 6)
	schedule_card.add_child(weekdays)

	for index in range(7):
		var check := CheckBox.new()
		UiText.bind_control(check, "supply.day", {"day": index + 1})
		check.button_pressed = true
		check.custom_minimum_size = Vector2(80, 44)
		weekdays.add_child(check)
		_days.append(check)

	var week_help := _label("week_help")
	SheetControls.muted(week_help)
	schedule_card.add_child(week_help)

	_destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_destination.fit_to_longest_item = false
	_destination.custom_minimum_size.y = 44
	schedule_card.add_child(_destination)

	for label in ["رصيد مقدم", "آجل — وافق فتحي على سقف الحساب", "نقدي — حضور وتأكيد عند الموعد"]:
		_mode.add_item(label)
	_mode.fit_to_longest_item = false
	_mode.custom_minimum_size.y = 44
	schedule_card.add_child(_mode)

	_leave.button_pressed = true
	UiText.bind_control(_leave, "supply.leave")
	_leave.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leave.custom_minimum_size.y = 44
	schedule_card.add_child(_leave)

	UiText.bind_control(_once, "supply.once", {"minutes": float(session.config.section("suppliers").extra_delay_minutes)})
	_once.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_once.custom_minimum_size.y = 44
	schedule_card.add_child(_once)

	var quote_button := _button("quote", _quote)
	quote_button.custom_minimum_size.y = 48
	SheetControls.primary(quote_button)
	schedule_card.add_child(quote_button)

	var review := SheetControls.card(box)
	_review_panel = review.get_parent() as PanelContainer
	_review_panel.theme_type_variation = "ReceiptSheet"
	_review_panel.add_child(SheetControls.papyrus_ruled_lines(false))
	_review_panel.move_child(_review_panel.get_child(_review_panel.get_child_count() - 1), 0)

	review.add_child(SheetControls.nile_ledger_band(
		UiText.localized("supply.terms_band", {}, "Contract Terms & Agreement" if en else "بنود التوريد والاتفاق"),
		""
	))
	_readable(_preview)
	review.add_child(_preview)

	var review_actions := HFlowContainer.new()
	review_actions.add_theme_constant_override("h_separation", 8)
	review_actions.add_theme_constant_override("v_separation", 6)
	review.add_child(review_actions)

	_accept = _button("accept", _sign)
	_accept.custom_minimum_size.y = 48
	SheetControls.primary(_accept)
	_accept.disabled = true
	review_actions.add_child(_accept)

	var decline_btn := _button("decline", func():
		_quote_id = ""
		_accept.disabled = true
		_preview.text = _t("declined")
	)
	decline_btn.custom_minimum_size.y = 48
	SheetControls.danger(decline_btn)
	review_actions.add_child(decline_btn)

	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_override("font", CozyTheme.display_font())
	root.add_child(_feedback)

	var back_footer := _button("back", func():
		session.contact.panel_requested = false
		hide()
	)
	back_footer.theme_type_variation = "QuietButton"
	back_footer.custom_minimum_size.y = 44
	root.add_child(back_footer)

	LocaleService.current.changed.connect(_refresh_language)
	_refresh_language()
	hide()

func _update_header_meta() -> void:
	if not is_instance_valid(_header_bar) or _session == null:
		return
	var wallet_lbl := _header_bar.get_meta("wallet_label") as Label
	if is_instance_valid(wallet_lbl) and _session.wallet != null:
		var en := LocaleService.current != null and not LocaleService.current.rtl()
		var currency := UiText.localized("supply.currency", {}, "EGP" if en else "ج.م")
		wallet_lbl.text = "%s %s" % [NotebookView.money(_session.wallet.balance), currency]
	var date_pill := _header_bar.get_meta("date_pill") as Label
	if is_instance_valid(date_pill) and _session.clock != null:
		var en := LocaleService.current != null and not LocaleService.current.rtl()
		date_pill.text = ("Day %d" % _session.clock.day) if en else ("يوم %d" % _session.clock.day)
		date_pill.visible = true

func present() -> void:
	var was := visible
	visible = _session.contact.panel_requested and _session.contact.available()
	if not visible:
		return
	_update_header_meta()
	if not was:
		_feedback.text = ""
		_summary.text = SupplierText.summary(_session)
		_destinations()
		_cash_rows()
		_summary_tick = _session.clock.tick
	elif _session.clock.tick - _summary_tick >= 60:
		_summary.text = SupplierText.summary(_session)
		_cash_rows()
		_summary_tick = _session.clock.tick

func _destinations() -> void:
	var previous := str(_destination.get_selected_metadata()) if _destination.item_count > 0 else ""
	_destination.clear()
	for c in _session.items.snapshot().containers.values():
		if _session.contracts.destination_snapshot(str(c.id)).is_empty():
			continue
		_destination.add_item(_t(("cold_" if c.kind == "cold" else "dry_") + ("kiosk" if c.location_id == "kiosk" else "roof")))
		_destination.set_item_metadata(_destination.item_count - 1, str(c.id))
		if c.id == previous:
			_destination.select(_destination.item_count - 1)

func _quote() -> void:
	var basket: Dictionary = {}
	for id in _basket:
		if _basket[id].value > 0:
			basket[id] = int(_basket[id].value)
	var days: Array = []
	for index in range(_days.size()):
		if _days[index].button_pressed:
			days.append(index)
	var result := _session.contracts.quote({
		"basket": basket,
		"weekdays": days,
		"minute": int(_hour.value) * 60 + int(_minute.value),
		"destination": str(_destination.get_selected_metadata()),
		"mode": ["prepaid", "credit", "cash"][_mode.selected],
		"leave_goods": _leave.button_pressed,
		"once": _once.button_pressed,
	})
	if not result.ok:
		_feedback.text = _message(result)
		UiJuice.pulse_denied(self)
		return
	_quote_id = str(result.details.quote.id)
	_preview.text = SupplierText.terms(_session, result.details.quote)
	_accept.disabled = false
	_feedback.text = _t("offer_only")

func _sign() -> void:
	if _quote_id == "":
		return
	var active := str(_session.contracts.state.active)
	var q: Dictionary = _session.contracts.state.quotes[_quote_id]
	var request := "sign:" + _quote_id
	var result := _session.contracts.amend(str(_session.contracts.state.versions[active].contract_id), _quote_id, request) if active != "" and not q.once else _session.contracts.accept(_quote_id, request)
	if result.ok:
		_accept.disabled = true
	_apply(result, result.ok)

func _cash_rows() -> void:
	for child in _cash.get_children():
		_cash.remove_child(child)
		child.queue_free()
	for o in _session.deliveries.cash_waiting():
		var id := str(o.id)
		var cash_btn := _button("confirm_cash", func():
			var res := _session.supply_transactions.deliver(id, true)
			_apply(res, res.ok)
		)
		SheetControls.primary(cash_btn)
		_cash.add_child(cash_btn)

func _apply(result: ActionResult, stamp_on_ok: bool = false) -> void:
	_feedback.text = _t("done") if result.ok else _message(result)
	_summary.text = SupplierText.summary(_session)
	_cash_rows()
	_update_header_meta()
	if result.ok and stamp_on_ok:
		var en := LocaleService.current != null and not LocaleService.current.rtl()
		var stamp_text := UiText.localized("supply.stamp_signed", {}, "AGREED" if en else "تم الاتفاق")
		UiJuice.stamp_receipt(_review_panel if is_instance_valid(_review_panel) else self, stamp_text, &"paid")
	elif not result.ok:
		UiJuice.pulse_denied(self)

func _message(result: ActionResult) -> String:
	var key: String = {
		"supplier_storage_invalid": "storage_invalid",
		"invalid_supplier_basket": "invalid_basket",
		"insufficient_funds": "insufficient",
		"stale_supplier_quote": "stale",
		"supplier_contact_required": "contact",
		"nothing_due": "nothing_due",
	}.get(str(result.message_key), "")
	return _t(str(key)) if key != "" else _text.outcome(result)

func _t(key: String, args: Dictionary = {}) -> String:
	return UiText.localized("supply." + key, args, key)

func _label(key: String) -> Label:
	var label := SheetControls.label(_t(key))
	UiText.bind_control(label, "supply." + key)
	return label

func _item_label(id: String) -> Label:
	var label := SheetControls.label(ItemText.definition(_session, id))
	label.set_meta("item_definition", id)
	return label

func _button(key: String, action: Callable) -> Button:
	var button := SheetControls.button(_t(key), action)
	UiText.bind_control(button, "supply." + key)
	return button

func _refresh_language() -> void:
	if _session == null:
		return
	UiText.refresh_tree(self)
	if is_instance_valid(_header_bar):
		var back_btn := _header_bar.get_meta("back_button") as Button
		if is_instance_valid(back_btn):
			var back_label := UiText.localized("ui.back", {}, "رجوع")
			back_btn.text = back_label if SheetControls.is_touch_compact(get_viewport_rect().size) else ("[Esc] " + back_label)
	for id in _basket:
		var label: Label = _basket_labels[id]
		var entry: Dictionary = _session.config.section("suppliers").catalog[id]
		label.text = ItemText.definition(_session, str(id)) + " · " + ItemText.quantity(_session, str(id), entry.get("net_amount", 1)) + " · " + ("%.2f" % (float(entry.price_minor) / 100.0))
	_hour.suffix = _t("hour")
	_minute.suffix = _t("minute")
	_deposit.suffix = _t("currency")
	var selected := _mode.selected
	_mode.clear()
	for id in ["prepaid", "credit", "cash"]:
		_mode.add_item(_t(id))
	_mode.select(maxi(0, selected))
	_destinations()
	_summary.text = SupplierText.summary(_session)
	if _quote_id != "":
		_preview.text = SupplierText.terms(_session, _session.contracts.state.quotes[_quote_id])
	_cash_rows()
	_update_header_meta()

func _readable(control: RichTextLabel) -> void:
	control.fit_content = true
	control.scroll_active = false
	control.selection_enabled = true
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.text_direction = Control.TEXT_DIRECTION_AUTO

func _number(control: SpinBox, minimum: float, maximum: float, initial: float) -> void:
	control.min_value = minimum
	control.max_value = maximum
	control.value = initial
	control.step = 1
	control.update_on_text_changed = true
	control.custom_minimum_size = Vector2(104, 44)
	control.get_line_edit().text_direction = Control.TEXT_DIRECTION_LTR
