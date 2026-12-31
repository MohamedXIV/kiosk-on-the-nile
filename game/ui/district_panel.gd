class_name DistrictPanel
extends PanelContainer

var _session: GameSession
var _text: UiText
var _header_bar: PanelContainer
var _record_panel: PanelContainer
var _details := RichTextLabel.new()
var _heading := SheetControls.label()
var _document := SheetControls.label()
var _feedback := Label.new()
var _quote_id: String = ""
var _pay: Button
var _feedback_key: String = ""
var _feedback_result: ActionResult

func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.shell(self, 940)
	theme_type_variation = "SupplierLedger"

	var rules := SheetControls.papyrus_ruled_lines(false)
	rules.name = "PapyrusLines"
	add_child(rules)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_header_bar = SheetControls.app_header("ui.district_title", "", func(): session.travel.begin_return(), true)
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

	var columns := SheetControls.columns(box, 740)
	columns.add_theme_constant_override("separation", 12)

	var offers := VBoxContainer.new()
	offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(offers)

	var choices_panel := PanelContainer.new()
	choices_panel.theme_type_variation = "DuskCard"
	choices_panel.add_child(SheetControls.dusk_dot_grid())
	offers.add_child(choices_panel)

	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	choices_panel.add_child(choices)

	var offers_band := SheetControls.nile_ledger_band(
		UiText.localized("district.offers_heading", {}, "إيجار الكشك والخصومات" if (LocaleService.current == null or LocaleService.current.rtl()) else "Rent & Advance Offers"),
		""
	)
	choices.add_child(offers_band)

	var settle_btn := _button("district.settle", func(): _quote("settle"))
	SheetControls.primary(settle_btn)
	settle_btn.custom_minimum_size.y = 48
	choices.add_child(settle_btn)

	for id in session.config.section("accounts").advance_offers:
		var offer: Dictionary = session.config.section("accounts").advance_offers[id]
		var offer_btn := _button("district.offer", func(): _quote(str(id)), {"periods": int(offer.periods), "discount": int(offer.discount_percent)})
		SheetControls.nile(offer_btn)
		offer_btn.custom_minimum_size.y = 48
		choices.add_child(offer_btn)

	var records := VBoxContainer.new()
	records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(records)

	var record := SheetControls.card(records)
	_record_panel = record.get_parent() as PanelContainer
	_record_panel.theme_type_variation = "ReceiptSheet"
	_record_panel.add_child(SheetControls.papyrus_ruled_lines(false))
	_record_panel.move_child(_record_panel.get_child(_record_panel.get_child_count() - 1), 0)

	record.add_child(SheetControls.nile_ledger_band(
		UiText.localized("district.ledger_heading", {}, "بيان السداد والإيصال" if (LocaleService.current == null or LocaleService.current.rtl()) else "Statement & Official Receipt"),
		""
	))

	SheetControls.title(_heading)
	record.add_child(_heading)
	SheetControls.muted(_document)
	record.add_child(_document)

	_details.fit_content = true
	_details.scroll_active = false
	_details.selection_enabled = true
	_details.text_direction = Control.TEXT_DIRECTION_AUTO
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	record.add_child(_details)

	_pay = _button("district.pay", func():
		var result := session.district.pay()
		_feedback_key = "district.paid" if result.ok else ""
		_feedback_result = null if result.ok else result
		_refresh_feedback()
		if result.ok:
			_pay.disabled = true
			var en := LocaleService.current != null and not LocaleService.current.rtl()
			var stamp_text := UiText.localized("district.stamp_paid", {}, "PAID" if en else "تم السداد")
			UiJuice.stamp_receipt(_record_panel, stamp_text, &"paid")
			_refresh()
		else:
			UiJuice.pulse_denied(_pay)
	)
	_pay.custom_minimum_size.y = 48
	SheetControls.primary(_pay)
	record.add_child(_pay)

	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_override("font", CozyTheme.display_font())
	root.add_child(_feedback)

	var return_btn := SheetControls.key_button(text, "journey_return", func(): session.travel.begin_return())
	return_btn.theme_type_variation = "QuietButton"
	return_btn.custom_minimum_size.y = 48
	root.add_child(return_btn)

	if LocaleService.current:
		LocaleService.current.changed.connect(_refresh_language)
	_update_header_meta()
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

func _quote(id: String) -> void:
	var result := _session.district.quote(id)
	_feedback_key = ""
	_feedback_result = null if result.ok else result
	_refresh_feedback()
	if not result.ok:
		if is_instance_valid(_record_panel):
			UiJuice.pulse_denied(_record_panel)
	_quote_id = ""
	_refresh()

func present() -> void:
	var was_visible := visible
	visible = _session.district.available()
	if not visible:
		return
	_session.district.open()
	if not was_visible or str(_session.district.state.quote_id) != _quote_id:
		_refresh()

func _refresh() -> void:
	_update_header_meta()
	_quote_id = str(_session.district.state.quote_id)
	var q: Dictionary = _session.accounts.state.quotes.get(_quote_id, {})
	_pay.disabled = q.is_empty()
	if q.is_empty():
		_heading.text = ""
		_document.text = ""
		NotebookView.readable_text(_details, NotebookView.accounts(_session))
		return
	var paid_id := str(_session.accounts.state.requests.get(str(_session.district.state.request_id), ""))
	var receipt: Dictionary = _session.accounts.state.receipts.get(paid_id, {})
	_heading.text = UiText.localized("district.heading", {"name": str(q.creditor_name), "amount": NotebookView.money(int(q.net))})
	_document.text = UiText.localized("district.receipt", {"id": paid_id.trim_prefix("account_receipt_"), "date": SupplierText.date(float(receipt.at))}) if not receipt.is_empty() else UiText.localized("district.expires", {"date": SupplierText.date(float(q.expires))})
	_document.theme_type_variation = &"Heading" if not receipt.is_empty() else &"Muted"
	var lines := PackedStringArray()
	for line in q.lines:
		lines.append(UiText.localized("district.line", {"start": SupplierText.date(float(line.start)), "end": SupplierText.date(float(line.end)), "gross": NotebookView.money(int(line.gross)), "discount": NotebookView.money(int(line.discount)), "net": NotebookView.money(int(line.net))}))
	NotebookView.readable_text(_details, "\n\n".join(lines))
	if not receipt.is_empty():
		_pay.disabled = true
		_feedback_key = "district.already_paid"
		_feedback_result = null
		_refresh_feedback()

func _button(id: String, action: Callable, args: Dictionary = {}) -> Button:
	var control := SheetControls.button(UiText.localized(id, args), action)
	UiText.bind_control(control, id, args)
	return control

func _refresh_feedback() -> void:
	_feedback.text = UiText.localized(_feedback_key) if not _feedback_key.is_empty() else _text.outcome(_feedback_result) if _feedback_result != null else ""

func _refresh_language() -> void:
	UiText.refresh_tree(self)
	if is_instance_valid(_header_bar):
		var back_btn := _header_bar.get_meta("back_button") as Button
		if is_instance_valid(back_btn):
			var back_label := UiText.localized("ui.back", {}, "رجوع")
			back_btn.text = back_label if SheetControls.is_touch_compact(get_viewport_rect().size) else ("[Esc] " + back_label)
	_refresh()
	_refresh_feedback()
