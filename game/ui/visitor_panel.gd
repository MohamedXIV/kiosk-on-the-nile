class_name VisitorPanel
extends PanelContainer
var _session: GameSession
var _text: UiText
var _visit_id: StringName
var _heading := SheetControls.label()
var _order := SheetControls.label()
var _order_badge: Label
var _recall: Button
var _talk: Button
var _free_chat: Button
var _topics := VBoxContainer.new()
var _topic_key := ""
var _elapsed: float = 0

func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.dialog(self, 620, 320)
	theme_type_variation = "VisitorNote"

	var rules := SheetControls.papyrus_ruled_lines(false)
	rules.name = "PapyrusLines"
	add_child(rules)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	var top_bar := PanelContainer.new()
	top_bar.theme_type_variation = "DuskBar"
	top_bar.add_child(SheetControls.brass_rivets())
	box.add_child(top_bar)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	top_bar.add_child(head_row)

	_heading.theme_type_variation = "DuskHeading"
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head_row.add_child(_heading)

	var close_btn := text.key_button("close", hide)
	close_btn.custom_minimum_size = Vector2(92, 48)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	SheetControls.danger(close_btn)
	head_row.add_child(close_btn)

	var order_card := SheetControls.card(box)
	order_card.get_parent().theme_type_variation = "OrderSlip"
	var order_band := SheetControls.nile_ledger_band("", "")
	_order_badge = order_band.get_meta("title_label") as Label
	order_card.add_child(order_band)
	order_card.add_child(_order)

	var scroll := SheetControls.scroll(_topics)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	var actions := SheetControls.columns(box, 560)
	actions.add_theme_constant_override("separation", 8)
	actions.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_talk = SheetControls.key_button(text, "personal_talk", _personal_talk)
	_talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talk.custom_minimum_size = Vector2(0, 48)
	SheetControls.primary(_talk)
	actions.add_child(_talk)

	_free_chat = SheetControls.button(_free_chat_label(), _start_free_chat)
	_free_chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_chat.custom_minimum_size = Vector2(0, 48)
	SheetControls.nile(_free_chat)
	actions.add_child(_free_chat)

	_recall = SheetControls.key_button(text, "recall_order", _recall_order)
	_recall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recall.custom_minimum_size = Vector2(0, 48)
	_recall.theme_type_variation = "QuietButton"
	actions.add_child(_recall)

	LocaleService.current.changed.connect(func():
		_topic_key = ""
		_free_chat.text = _free_chat_label()
		if visible:
			_refresh()
	)
	hide()

func present(visit_id: StringName) -> void:
	_visit_id = visit_id
	_topic_key = ""
	if not _valid():
		hide()
		return
	show()
	_refresh()

func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _elapsed < 0.25:
		return
	_elapsed = 0
	_refresh()

func _refresh() -> void:
	if not _valid():
		hide()
		return
	var visit: VisitState = _session.visitors.visits[str(_visit_id)]
	var actor_name := NotebookView.name(str(visit.character_id), str(_session.visitors.character(visit.character_id).name))
	_heading.text = _text.text("visitor_actions", {"name": actor_name})
	var busy := _session.narrative.speech_active(_visit_id)
	var order := _session.service.pending_for(_visit_id)
	var en := LocaleService.current != null and not LocaleService.current.rtl()
	if is_instance_valid(_order_badge):
		_order_badge.text = UiText.localized(
			"visitor.order_status_active" if order != null else "visitor.order_status_idle",
			{},
			("Current order" if order != null else "Sitting by the Corniche") if en else ("الطلب الحالي" if order != null else "قعدة هادية ع الكورنيش")
		)
	_order.text = OutingText.t("pending_order", {"food": OutingText.serving(_session, order.quote)}) if order != null else OutingText.t("no_order")
	_recall.disabled = order == null or busy
	_talk.disabled = not _session.narrative.can_talk(_visit_id)
	_free_chat.text = _free_chat_label()
	_free_chat.disabled = busy or not _session.narrative.can_cne_free_chat(_visit_id)
	var topics := _session.social_life.topics_for(_visit_id)
	var key := str(_visit_id) + JSON.stringify(topics) + str(busy) + str(LocaleService.current.revision)
	if key == _topic_key:
		return
	_topic_key = key
	SheetControls.clear(_topics)
	for topic in topics:
		var button := SheetControls.button(OutingText.topic(topic), _select.bind(str(topic.id)))
		button.disabled = busy
		button.custom_minimum_size = Vector2(0, 48)
		button.theme_type_variation = "QuietButton"
		_topics.add_child(button)
	if topics.is_empty():
		var empty := SheetControls.label(OutingText.t("no_topics"))
		SheetControls.muted(empty)
		_topics.add_child(empty)

func _select(id: String) -> void:
	hide()
	await _session.social_life.start_topic(_visit_id, id)

func _recall_order() -> void:
	hide()
	await _session.recall_order(_visit_id)

func _personal_talk() -> void:
	hide()
	await _session.talk(_visit_id)

func _start_free_chat() -> void:
	hide()
	await _session.start_free_chat(_visit_id)

func _free_chat_label() -> String:
	var en := LocaleService.current != null and LocaleService.current.locale == "en"
	return UiText.localized("ui.free_chat", {}, "Free chat" if en else "دردشة حرة")

func _valid() -> bool:
	if not _session.visitors.is_available(_visit_id):
		return false
	var visit: VisitState = _session.visitors.visits[str(_visit_id)]
	return _session.location_id == visit.pose.location_id and _session.player_ground.distance_to(visit.pose.ground) <= float(_session.config.section("visitors").interaction_radius)
