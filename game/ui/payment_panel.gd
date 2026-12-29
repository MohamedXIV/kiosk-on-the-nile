class_name PaymentPanel
extends PanelContainer
signal completed(result: ActionResult)
signal withdrawn(result: ActionResult)

var _session: GameSession
var _text: UiText
var _order_id: StringName
var _item_id: StringName
var _heading := SheetControls.label()
var _band_badge: Label
var _receipt_item_row: PanelContainer
var _receipt_item_label: Label
var _receipt_price_label: Label
var _receipt_quality_badge: Label
var _description := SheetControls.label()
var _feedback := SheetControls.label()
var _choices := VBoxContainer.new()
var _scroll: ScrollContainer
var _elapsed: float = 0
var _alternative_accepted: bool = false
var _alternative_declined: bool = false
var _remake_reply: String = ""
var _problem: StringName
var _confirm_withdraw: bool = false

func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.dialog(self, 580, 340)
	theme_type_variation = "ReceiptSheet"

	var rules := SheetControls.papyrus_ruled_lines(false)
	rules.name = "PapyrusLines"
	add_child(rules)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	# Nile-Teal Receipt Header Band + Close button
	var header_band := PanelContainer.new()
	header_band.theme_type_variation = "NileHeaderBand"
	box.add_child(header_band)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	header_band.add_child(head_row)

	head_row.add_child(CozyTheme.pixel_icon("money", 24.0))

	_heading.add_theme_font_override("font", CozyTheme.display_font())
	_heading.add_theme_font_size_override("font_size", 16)
	_heading.add_theme_color_override("font_color", Color.WHITE)
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(_heading)

	_band_badge = UiText.label("")
	_band_badge.theme_type_variation = "MintBadge"
	_band_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	_band_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_band_badge.visible = false
	head_row.add_child(_band_badge)

	var close_btn := text.key_button("close", hide)
	close_btn.custom_minimum_size = Vector2(76, 44)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	SheetControls.danger(close_btn)
	head_row.add_child(close_btn)

	# Scrollable Receipt Body: preserves _choices.get_parent().get_parent() == _scroll
	# AND _feedback.get_parent() == _description.get_parent()!
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 10)

	# Itemized Papyrus receipt slip (dish, freshness badge, tabular EGP total)
	_receipt_item_row = PanelContainer.new()
	_receipt_item_row.theme_type_variation = "PapyrusInset"
	summary.add_child(_receipt_item_row)

	var item_col := VBoxContainer.new()
	item_col.add_theme_constant_override("separation", 4)
	_receipt_item_row.add_child(item_col)

	var item_top := HBoxContainer.new()
	item_top.add_theme_constant_override("separation", 8)
	item_col.add_child(item_top)

	_receipt_item_label = SheetControls.label("")
	_receipt_item_label.add_theme_font_override("font", CozyTheme.display_font())
	_receipt_item_label.add_theme_font_size_override("font_size", 14)
	item_top.add_child(_receipt_item_label)

	_receipt_price_label = UiText.label("")
	_receipt_price_label.theme_type_variation = "MonoLabel"
	_receipt_price_label.add_theme_color_override("font_color", Color("#624900"))
	_receipt_price_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_receipt_price_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	item_top.add_child(_receipt_price_label)

	var item_meta := HBoxContainer.new()
	item_meta.add_theme_constant_override("separation", 6)
	item_col.add_child(item_meta)

	_receipt_quality_badge = UiText.label("")
	_receipt_quality_badge.theme_type_variation = "AmberBadge"
	_receipt_quality_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	_receipt_quality_badge.add_theme_font_size_override("font_size", 12)
	_receipt_quality_badge.visible = false
	item_meta.add_child(_receipt_quality_badge)

	summary.add_child(_description)

	_feedback.visible = false
	_feedback.add_theme_color_override("font_color", CozyTheme.TERRACOTTA)
	_feedback.add_theme_font_override("font", CozyTheme.display_font())
	summary.add_child(_feedback)

	_choices.add_theme_constant_override("separation", 8)
	summary.add_child(_choices)

	_scroll = SheetControls.scroll(summary)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)

	visibility_changed.connect(func():
		if not visible:
			_session.service.end_decision(_order_id)
	)
	LocaleService.current.changed.connect(func():
		if visible:
			_refresh()
	)
	hide()

func present(order_id: StringName) -> void:
	_session.service.end_decision(_order_id)
	_order_id = order_id
	_feedback.text = ""
	_feedback.visible = false
	_alternative_accepted = false
	_alternative_declined = false
	_remake_reply = ""
	_problem = &""
	_confirm_withdraw = false
	var item := _session.cooking.held_item()
	_item_id = item.id if item != null else &""
	if not _valid():
		hide()
		return
	_session.service.begin_decision(_order_id)
	_refresh()
	show()
	_scroll.scroll_vertical = 0

func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _elapsed < 0.25:
		return
	_elapsed = 0
	if not _valid():
		hide()
		return
	var order := _session.service.order(_order_id)
	if _session.service.recovery_reason(order, _session.cooking.held_item()) != _problem:
		_refresh()

func _valid() -> bool:
	var order := _session.service.order(_order_id)
	if order == null or not order.status in [&"pending", &"delivered"] or order.settlement != &"pending" or not _session.visitors.is_available(order.visit_id):
		return false
	if order.status == &"pending":
		var item := _session.cooking.held_item()
		if (item.id if item != null else &"") != _item_id:
			return false
	var visit: VisitState = _session.visitors.visits[str(order.visit_id)]
	return _session.location_id == visit.pose.location_id and _session.player_ground.distance_to(visit.pose.ground) <= float(_session.config.section("visitors").interaction_radius)

func _quality_badge_text(grade: int, en: bool) -> String:
	match clampi(grade, 0, 3):
		3: return UiText.localized("payment.fresh_best", {}, "Fresh & hot" if en else "طازة وسخن")
		2: return UiText.localized("payment.fresh_good", {}, "Warm & ready" if en else "دافي وجاهز")
		1: return UiText.localized("payment.fresh_okay", {}, "Still good" if en else "لسه كويس")
		_: return UiText.localized("payment.fresh_cool", {}, "Cooled down" if en else "برد شوية")

func _refresh() -> void:
	if not _valid():
		hide()
		return
	var en := LocaleService.current != null and not LocaleService.current.rtl()
	var order := _session.service.order(_order_id)
	var visit: VisitState = _session.visitors.visits[str(order.visit_id)]
	var actor_name := NotebookView.name(str(visit.character_id), str(_session.visitors.character(visit.character_id).name))
	_heading.text = _text.text("payment_heading", {"name": actor_name})
	var already_served := order.status == &"delivered"

	var currency := UiText.localized("supply.currency", {}, "EGP" if en else "ج.م")
	var item := _session.cooking.held_item()
	var quality: int = int(_session.cooking.freshness(item).grade) if order.status == &"pending" and item != null else order.served_quality
	var amount: int = order.base_price + int(order.tips[clampi(quality, 0, 3)])

	_receipt_item_label.text = OutingText.serving(_session, order.quote)
	if order.gift_promised:
		_receipt_price_label.text = UiText.localized("payment.on_the_house_tag", {}, "On the house" if en else "على حسابنا")
		_band_badge.text = UiText.localized("payment.promised_badge", {}, "Promised" if en else "ضيافة موعودة")
		_band_badge.theme_type_variation = "AmberBadge"
	else:
		_receipt_price_label.text = "%s %s" % [NotebookView.money(amount), currency]
		_band_badge.text = UiText.localized(
			"payment.served_badge" if already_served else "payment.ready_badge",
			{},
			("Served" if already_served else "Ready") if en else ("اتقدّم" if already_served else "جاهز للحساب")
		)
		_band_badge.theme_type_variation = "MintBadge"
	_band_badge.visible = true

	if (already_served or item != null) and quality >= 0:
		_receipt_quality_badge.text = _quality_badge_text(quality, en)
		_receipt_quality_badge.theme_type_variation = "MintBadge" if quality >= 2 else "AmberBadge"
		_receipt_quality_badge.visible = true
	else:
		_receipt_quality_badge.visible = false

	var description := "payment_unsettled_promised" if order.gift_promised else "payment_unsettled"
	if not already_served:
		description = "payment_promised" if order.gift_promised else "payment_choose"
	_description.text = _text.text(description, {"food": OutingText.serving(_session, order.quote)})
	SheetControls.clear(_choices)

	var touch_h := SheetControls.min_touch_height(get_viewport_rect().size)
	var problem := _session.service.recovery_reason(order, item)
	if problem != _problem:
		_alternative_accepted = false
		_alternative_declined = false
		_remake_reply = ""
		_feedback.visible = false
		_confirm_withdraw = false
		_problem = problem

	if _confirm_withdraw and not already_served and not order.gift_promised:
		_description.text = _text.text("payment_withdraw_confirm", {"food": OutingText.serving(_session, order.quote)})
		var yes_btn := _withdraw_button("payment_withdraw_yes", _withdraw_order, touch_h)
		SheetControls.danger(yes_btn)
		var back_btn := _withdraw_button("payment_withdraw_back", _back_from_withdraw, touch_h)
		back_btn.theme_type_variation = "QuietButton"
		UiText.refresh_tree(self)
		return

	if not already_served and item == null:
		_description.text = _text.text("payment_requested_food", {"food": OutingText.serving(_session, order.quote)})
		_add_withdraw(order, touch_h)
		var later_empty := SheetControls.button(_text.text("payment_later"), hide)
		later_empty.theme_type_variation = "QuietButton"
		later_empty.custom_minimum_size = Vector2(0, touch_h)
		_choices.add_child(later_empty)
		UiText.refresh_tree(self)
		return

	if problem != &"":
		_description.text = _text.text("payment_requested_food", {"food": OutingText.serving(_session, order.quote)})
		_description.text += "\n" + _text.text("payment_actual_food", {"food": OutingText.serving(_session, item.snapshot())})
		if not _remake_reply.is_empty():
			_description.text += "\n" + _text.text("payment_remake_keep_food")
			_feedback.text = _text.text(_remake_reply, {"name": actor_name})
			_feedback.visible = true
			var remake_done := SheetControls.button(_text.text("payment_remake"), hide)
			SheetControls.primary(remake_done)
			remake_done.custom_minimum_size = Vector2(0, touch_h)
			_choices.add_child(remake_done)
			UiText.refresh_tree(self)
			_scroll.ensure_control_visible.call_deferred(_feedback)
			return
		var bread_offer := problem == &"wrong_order" and _session.menu.bread_alternative(item, order.quote)
		if not (_alternative_accepted and bread_offer and _session.service.can_substitute(order, item)):
			_alternative_accepted = false
			if problem == &"food_unservable":
				_description.text += "\n" + _text.text("payment_recovery_unservable")
			elif problem == &"personal_food":
				_description.text += "\n" + _text.text("payment_recovery_personal")
			elif not bread_offer:
				_description.text += "\n" + _text.text("payment_alternative_wrong")
			if _alternative_declined and bread_offer:
				_feedback.text = _text.text("payment_alternative_declined")
				_feedback.visible = true
			if bread_offer and not _alternative_declined:
				var alt_btn := SheetControls.button(_text.text("payment_offer_alternative"), _ask_alternative)
				SheetControls.primary(alt_btn)
				alt_btn.custom_minimum_size = Vector2(0, touch_h)
				_choices.add_child(alt_btn)
			var remake_btn := SheetControls.button(_text.text("payment_apologize_remake"), _apologize_remake)
			SheetControls.nile(remake_btn)
			remake_btn.custom_minimum_size = Vector2(0, touch_h)
			_choices.add_child(remake_btn)
			_add_withdraw(order, touch_h)
			if not bread_offer or _alternative_declined:
				var later_rec := SheetControls.button(_text.text("payment_later"), hide)
				later_rec.theme_type_variation = "QuietButton"
				later_rec.custom_minimum_size = Vector2(0, touch_h)
				_choices.add_child(later_rec)
			UiText.refresh_tree(self)
			return
		_description.text += "\n" + _text.text("payment_alternative_accepted", {"name": actor_name})

	if not order.gift_promised:
		var paid := SheetControls.button(_text.text("payment_paid_settle" if already_served else "payment_paid", {"amount": NotebookView.money(amount)}), _choose.bind(&"paid"))
		SheetControls.primary(paid)
		_choices.add_child(paid)
		var discount := OrderState.voluntary_discount(order.base_price)
		if discount > 0:
			var disc_btn := SheetControls.button(_text.text("payment_discount_settle" if already_served else "payment_discount", {"percent": OrderState.VOLUNTARY_DISCOUNT_PERCENT, "amount": NotebookView.money(amount - discount)}), _choose.bind(&"paid", true))
			SheetControls.nile(disc_btn)
			_choices.add_child(disc_btn)
	if order.gift_promised or _session.can_offer_hospitality(order.visit_id):
		var gift_btn := SheetControls.button(_text.text("payment_gift_settle" if already_served else "payment_gift"), _choose.bind(&"gift"))
		if order.gift_promised:
			SheetControls.primary(gift_btn)
		else:
			SheetControls.nile(gift_btn)
		_choices.add_child(gift_btn)
	_add_withdraw(order, touch_h)
	var later := SheetControls.button(_text.text("payment_later"), hide)
	later.theme_type_variation = "QuietButton"
	_choices.add_child(later)
	for button in _choices.get_children():
		button.custom_minimum_size = Vector2(0, touch_h)
	UiText.refresh_tree(self)

func _add_withdraw(order: OrderState, touch_h: float = 44.0) -> void:
	if order.status == &"pending" and not order.gift_promised:
		var btn := _withdraw_button("payment_withdraw", _ask_withdraw, touch_h)
		SheetControls.danger(btn)

func _withdraw_button(key: String, action: Callable, touch_h: float = 44.0) -> Button:
	var button := SheetControls.button(_text.text(key), action)
	button.custom_minimum_size = Vector2(0, touch_h)
	_choices.add_child(button)
	return button

func _ask_withdraw() -> void:
	if not _valid():
		hide()
		return
	var order := _session.service.order(_order_id)
	if order.status != &"pending" or order.gift_promised:
		return
	_confirm_withdraw = true
	_feedback.visible = false
	_refresh()
	_scroll.scroll_vertical = 0

func _back_from_withdraw() -> void:
	_confirm_withdraw = false
	_refresh()
	_scroll.scroll_vertical = 0

func _withdraw_order() -> void:
	if not _valid():
		hide()
		return
	if not _confirm_withdraw:
		return
	var result := _session.withdraw_order(_order_id)
	if not result.ok:
		_feedback.text = _text.outcome(result)
		_feedback.visible = true
		UiJuice.pulse_denied(self)
		return
	_confirm_withdraw = false
	hide()
	withdrawn.emit(result)

func _ask_alternative() -> void:
	if not _valid():
		hide()
		return
	if _confirm_withdraw or not _remake_reply.is_empty() or _alternative_declined:
		return
	var order := _session.service.order(_order_id)
	var item := _session.cooking.held_item()
	if item == null or item.id != _item_id:
		hide()
		return
	if _session.service.recovery_reason(order, item) != &"wrong_order" or not _session.menu.bread_alternative(item, order.quote):
		_refresh()
		return
	if not _session.service.can_substitute(order, item):
		_alternative_declined = true
		_refresh()
		return
	_alternative_accepted = true
	_feedback.visible = false
	_refresh()

func _apologize_remake() -> void:
	if not _valid():
		hide()
		return
	if _confirm_withdraw or not _remake_reply.is_empty():
		return
	var result := _session.apologize_and_remake(_order_id, _item_id)
	if not result.ok:
		_feedback.text = _text.outcome(result)
		_feedback.visible = true
		UiJuice.pulse_denied(self)
		return
	_alternative_accepted = false
	_alternative_declined = false
	_problem = StringName(result.details.reason)
	_remake_reply = "payment_remake_reply_familiar" if result.details.familiar else "payment_remake_reply_fresh" if result.details.reason == "food_unservable" else "payment_remake_reply"
	_refresh()

func _choose(mode: StringName, discounted: bool = false) -> void:
	if not _valid():
		hide()
		return
	if _confirm_withdraw or not _remake_reply.is_empty() or _alternative_declined:
		return
	var result := _session.complete_service(_order_id, mode, _item_id, _alternative_accepted, discounted)
	if not result.ok:
		_refresh()
		_feedback.text = _text.outcome(result)
		_feedback.visible = true
		UiJuice.pulse_denied(self)
		return
	var en := LocaleService.current != null and not LocaleService.current.rtl()
	var is_gift := mode == &"gift"
	var stamp_text := UiText.localized(
		"payment.stamp_gift" if is_gift else "payment.stamp_paid",
		{},
		("ON THE HOUSE" if is_gift else "PAID") if en else ("خليها علينا" if is_gift else "تم الحساب")
	)
	var stamp_host: Control = (get_parent() as Control) if get_parent() is Control else self
	UiJuice.stamp_receipt(stamp_host, stamp_text, &"gift" if is_gift else &"paid")
	hide()
	completed.emit(result)
