class_name Hud
extends Control
signal consume_requested
signal supplier_requested
signal tuning_requested
signal clean_floor_requested
signal travel_requested(route_id: StringName)
signal menu_requested
signal inventory_requested
signal arrange_requested
signal save_requested
signal notebook_requested
signal diagnostics_requested
signal pause_requested
signal settings_requested

var dialogue: DialoguePanel
var sleep_panel: SleepPanel
var notebook: Notebook
var toast: ToastStack
var _session: GameSession
var _text: UiText
var _strip: StatusStrip
var _menu: PopupPanel
var _menu_tabs: TabContainer
var _prompt_panel: PanelContainer
var _prompt: Label
var _prompt_keycap: Label
var _chips_bar: HFlowContainer
var _station: Label
var _thought: Label
var _touch_controls: bool = false
var _external_prompt: Dictionary = {}

func set_touch_controls(value: bool) -> void:
	_touch_controls = value
	if not value:
		return
	_touch_prompt_layout()

func _touch_prompt_layout() -> void:
	if not is_instance_valid(_prompt_panel):
		return
	if _touch_controls:
		_prompt_panel.offset_bottom = -18.0
	else:
		_prompt_panel.offset_bottom = -14.0

func set_external_prompt(data: Dictionary) -> void:
	_external_prompt = data.duplicate(true)

func show_save_status(key: String) -> void:
	_strip.show_save_status(key)

func configure(text: UiText) -> void:
	_text = text
	theme = text.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var margin := maxf(8.0, float(text.data.hud.margin) * 0.75)
	_strip = StatusStrip.new()
	_strip.anchor_right = 1
	_strip.offset_left = margin
	_strip.offset_right = -margin
	_strip.offset_top = margin
	add_child(_strip)
	_strip.configure(text)
	_strip.menu_requested.connect(func(): _open_menu(0))
	_strip.inventory_requested.connect(func(): inventory_requested.emit())
	_strip.notebook_requested.connect(func(): notebook_requested.emit())
	_strip.outings_requested.connect(func(): _open_menu(1))
	_strip.settings_requested.connect(func(): settings_requested.emit())
	_strip.pause_requested.connect(func(): pause_requested.emit())

	# Slim Mini Status Chips row for active cooking / cleaning / mood info
	_chips_bar = HFlowContainer.new()
	_chips_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips_bar.anchor_left = 0.0
	_chips_bar.anchor_right = 0.65
	_chips_bar.offset_left = margin
	_chips_bar.offset_top = 60.0
	_chips_bar.add_theme_constant_override("h_separation", 6)
	_chips_bar.add_theme_constant_override("v_separation", 4)
	add_child(_chips_bar)
	_station = UiText.label()
	_station.add_theme_font_size_override("font_size", 12)
	_station.hide()
	_chips_bar.add_child(_station)

	# Quick Gameplay Actions popup (Daily Actions + Outings; Settings moved to PauseMenu)
	_menu = PopupPanel.new()
	_menu.theme = theme
	add_child(_menu)
	var tabs := TabContainer.new()
	_menu_tabs = tabs
	tabs.custom_minimum_size = Vector2(300, 200)
	tabs.get_tab_bar().theme_type_variation = "NotebookTabs"
	_menu.add_child(tabs)
	var pages: Array[String] = ["cozy.daily", "cozy.outings"]
	var columns: Array[VBoxContainer] = []
	for page in pages:
		var actions := VBoxContainer.new()
		var scroll := SheetControls.scroll(actions)
		tabs.add_child(scroll)
		tabs.set_tab_title(tabs.get_tab_count() - 1, UiText.localized(page))
		columns.append(actions)
	var daily := GridContainer.new()
	daily.columns = 2
	daily.add_theme_constant_override("h_separation", 6)
	daily.add_theme_constant_override("v_separation", 6)
	columns[0].add_child(daily)
	for entry in [
		{"key": "inventory", "action": func(): inventory_requested.emit()},
		{"key": "notebook", "action": func(): notebook_requested.emit()},
		{"key": "menu_prices", "action": func(): menu_requested.emit()},
		{"key": "arrange", "action": func(): arrange_requested.emit()},
		{"key": "clean_floor", "action": func(): clean_floor_requested.emit()},
		{"key": "consume", "action": func(): consume_requested.emit()},
		{"key": "save", "action": func(): save_requested.emit()},
	]:
		var callback: Callable = entry.action
		var button := text.key_button(entry.key, func(): _menu.hide(); callback.call())
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 46
		daily.add_child(button)
	var dev_row := VBoxContainer.new()
	dev_row.name = "DeveloperTools"
	columns[0].add_child(dev_row)
	var dev_heading := SheetControls.label(UiText.localized("cozy.developer"))
	UiText.bind_control(dev_heading, "cozy.developer")
	SheetControls.muted(dev_heading)
	dev_row.add_child(dev_heading)
	var dev_btns := HBoxContainer.new()
	dev_row.add_child(dev_btns)
	dev_btns.add_child(text.key_button("tuning", func(): _menu.hide(); tuning_requested.emit()))
	dev_btns.add_child(text.key_button("diagnostics", func(): _menu.hide(); diagnostics_requested.emit()))

	var outings := GridContainer.new()
	outings.columns = 2
	outings.add_theme_constant_override("h_separation", 8)
	outings.add_theme_constant_override("v_separation", 8)
	columns[1].add_child(outings)
	_destination_tile(outings, "supplier", "supplier_phone", func(): supplier_requested.emit())
	for entry in [
		{"id": "district", "key": "district_trip"},
		{"id": "market", "key": "shop_market"},
		{"id": "appliances", "key": "shop_appliances"},
		{"id": "homewares", "key": "shop_homewares"},
	]:
		var route_id := StringName(entry.id)
		_destination_tile(outings, str(route_id), str(entry.key), func(): travel_requested.emit(route_id))
	LocaleService.current.changed.connect(_refresh_menu_titles)
	_menu.popup_hide.connect(func(): _strip.focus_menu())

	# Compact shrink-to-content Interaction Pill at bottom-center
	var prompt_panel := PanelContainer.new()
	_prompt_panel = prompt_panel
	prompt_panel.theme_type_variation = "InteractionPill"
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_panel.anchor_left = 0.5
	prompt_panel.anchor_right = 0.5
	prompt_panel.anchor_top = 1.0
	prompt_panel.anchor_bottom = 1.0
	prompt_panel.offset_bottom = -14.0
	add_child(prompt_panel)

	var prompt_row := HBoxContainer.new()
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_row.add_theme_constant_override("separation", 7)
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_row)

	var key_badge := PanelContainer.new()
	key_badge.theme_type_variation = "MasteryBadge"
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_prompt_keycap = Label.new()
	_prompt_keycap.add_theme_font_size_override("font_size", 13)
	_prompt_keycap.add_theme_color_override("font_color", CozyTheme.INK)
	_prompt_keycap.set_meta("centered", true)
	key_badge.add_child(_prompt_keycap)
	prompt_row.add_child(key_badge)

	_prompt = UiText.label()
	_prompt.add_theme_font_size_override("font_size", 14)
	_prompt.text_direction = Control.TEXT_DIRECTION_AUTO
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt.set_meta("preserve_alignment", true)
	prompt_row.add_child(_prompt)
	prompt_panel.hide()

	dialogue = DialoguePanel.new()
	dialogue.anchor_left = 1.0 - float(text.data.hud.dialogue_width_ratio)
	dialogue.anchor_right = 0.98
	dialogue.anchor_top = 0
	dialogue.anchor_bottom = 0
	add_child(dialogue)
	dialogue.configure(text)

	notebook = Notebook.new()
	add_child(notebook)
	notebook.configure(text)

	var sleep_scrim := ColorRect.new()
	sleep_scrim.color = Color(text.data.sleep_dim_color)
	sleep_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sleep_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	sleep_scrim.hide()
	add_child(sleep_scrim)
	sleep_panel = SleepPanel.new()
	add_child(sleep_panel)
	sleep_panel.configure(text)
	sleep_panel.visibility_changed.connect(func(): sleep_scrim.visible = sleep_panel.visible)

	# Centered shrink-to-content animated ToastStack above the interaction pill
	toast = ToastStack.new()
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.anchor_top = 1.0
	toast.anchor_bottom = 1.0
	toast.offset_bottom = -68.0
	toast.duration = float(text.data.toasts.duration)
	add_child(toast)
	resized.connect(_layout_floating_elements)
	_layout_floating_elements()

func _layout_floating_elements() -> void:
	if is_instance_valid(_chips_bar):
		_chips_bar.offset_top = maxf(88.0, top_occupied_height())
	if is_instance_valid(toast):
		toast.offset_bottom = -70.0 if not _touch_controls else -82.0
	_touch_prompt_layout()

func bind(session: GameSession) -> void:
	var dev_node := _menu.find_child("DeveloperTools", true, false)
	if dev_node != null:
		dev_node.visible = session.config.section("tuning").dev_panel_enabled
	_session = session
	notebook.bind_session(session)
	_thought = UiText.label("")
	_thought.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_thought.add_theme_stylebox_override("normal", CozyTheme.texture_box(3, 10, 6, 8))
	_thought.anchor_left = 0.04
	_thought.anchor_right = 0.42
	_thought.anchor_top = 0.68
	_thought.anchor_bottom = 0.80
	_thought.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_thought)

func present(target: InteractionTarget) -> void:
	if _session == null:
		return
	_strip.present(_session)
	dialogue.top_inset = top_occupied_height()
	_chips_bar.offset_top = top_occupied_height()

	# Build compact Interaction Pill (never full-screen stretched)
	var key_text := "A" if _touch_controls else str(_text.data.input.interact_primary[0])
	var prompt_text := ""
	if target != null:
		prompt_text = str(target.primary)
		var secondary: String = target.secondary
		if secondary.is_empty() and _session.cooking.held_item():
			secondary = _text.text("consume")
		if not secondary.is_empty():
			var sec_key := "B" if _touch_controls else str(_text.data.input.interact_secondary[0])
			prompt_text += "  ·  [%s] %s" % [sec_key, secondary]
	elif not _external_prompt.is_empty():
		key_text = str(_external_prompt.get("key", key_text))
		prompt_text = str(_external_prompt.get("label", ""))
	elif _session.cooking.held_item():
		key_text = "B" if _touch_controls else str(_text.data.input.interact_secondary[0])
		prompt_text = _text.text("consume")

	_prompt_keycap.text = key_text
	_prompt.text = prompt_text
	var max_prompt_w := maxf(240.0, get_viewport_rect().size.x * 0.62)
	if _touch_controls:
		max_prompt_w = maxf(180.0, get_viewport_rect().size.x - MobileControls.ACTION_SIZE.x * 2.0 - MobileControls.MARGIN * 4.0)
	_prompt_panel.visible = not prompt_text.is_empty()
	if _prompt_panel.visible:
		# Measure single-line text width BEFORE enabling autowrap so Godot never
		# collapses the Label inside an unsized PanelContainer to 1 letter/line.
		var prompt_font: Font = _prompt.get_theme_font("font")
		var prompt_fs: int = _prompt.get_theme_font_size("font_size")
		var single_w := 0.0
		if prompt_font != null:
			single_w = prompt_font.get_string_size(prompt_text, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt_fs).x
		else:
			single_w = float(prompt_text.length()) * 9.0
		var chrome_w := 76.0
		var avail_text_w := maxf(160.0, max_prompt_w - chrome_w)
		if single_w > avail_text_w:
			_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_prompt.custom_minimum_size.x = avail_text_w
		else:
			_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
			_prompt.custom_minimum_size.x = 0.0
		_prompt_panel.custom_minimum_size = Vector2(0.0, 36.0)
		_prompt_panel.reset_size()
		var ps := _prompt_panel.get_combined_minimum_size()
		_prompt_panel.offset_left = -ps.x * 0.5
		_prompt_panel.offset_right = ps.x * 0.5
		_prompt_panel.offset_top = _prompt_panel.offset_bottom - ps.y

	# Render compact Mini Status Chips for active stations, cleaning & mood penalty
	_rebuild_status_chips()

	var focused := _session.narrative.focused_session()
	if notebook.visible or sleep_panel.visible:
		dialogue.hide()
	elif _session.personal.active():
		dialogue.present_personal(_session.personal.view(), _session.narrative)
	else:
		var speaker_name := ""
		if focused != null and focused.context_extra.has("peer_id"):
			var actor := str(focused.current.speaker_id)
			speaker_name = LocalizedNarrative.speaker(actor, _session.tuning.display_name(actor, str(_session.presence.profile(StringName(actor)).get("name", actor))))
		dialogue.present(focused, _session.narrative.choices(focused), speaker_name)
	if dialogue.visible:
		_prompt_panel.hide()
	var thought := _session.inner.view()
	_thought.text = "" if thought.is_empty() else _text.text("thought_name") + ": " + str(thought.text)
	_thought.visible = not thought.is_empty() and not _session.personal.active() and focused == null and not notebook.visible and not sleep_panel.visible

func _rebuild_status_chips() -> void:
	for child in _chips_bar.get_children():
		if child != _station:
			_chips_bar.remove_child(child)
			child.queue_free()
	var station_labels := PackedStringArray()
	var key_str := "A" if _touch_controls else str(_text.data.input.interact_primary[0])
	for id in _session.cooking.station_ids():
		var status := StationController.new(_session.cooking, key_str).status_label(StringName(id), true)
		if not status.is_empty():
			station_labels.append(status)
			_add_chip("flame_med", status)
	var cleaning := _session.hygiene.active_action()
	if not cleaning.is_empty():
		var mins := ceili(maxf(0, float(cleaning.required_minutes) - float(cleaning.completed_minutes)))
		_add_chip("sparkle", _text.text("clean_progress", {"minutes": mins}))
	var penalty := _session.mood_policy.quality_penalty(_session.needs.mood)
	if penalty > 0 and not station_labels.is_empty():
		_add_chip("warn", _text.text("work_mood_hint", {"penalty": penalty}))
	_station.text = "  ·  ".join(station_labels)
	_chips_bar.visible = _chips_bar.get_child_count() > 1

func _add_chip(icon_key: String, caption: String) -> void:
	var chip := PanelContainer.new()
	chip.theme_type_variation = "MiniStatusChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	chip.add_child(row)
	row.add_child(CozyTheme.pixel_icon(icon_key, 15.0))
	var lbl := Label.new()
	lbl.text = caption
	lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", CozyTheme.INK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	_chips_bar.add_child(chip)

func _destination_tile(parent: GridContainer, route: String, key: String, action: Callable) -> void:
	var button := _text.key_button(key, func(): _menu.hide(); action.call())
	button.icon = DestinationArt.texture(route)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 78)
	button.theme_type_variation = "QuietButton"
	button.custom_minimum_size = Vector2(120, 88)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)

func _open_menu(page: int = 0) -> void:
	_menu_tabs.current_tab = clampi(page, 0, _menu_tabs.get_tab_count() - 1)
	var extent := get_viewport_rect().size
	var anchor := _strip.menu_anchor()
	var popup_size := Vector2i(int(minf(460, extent.x - 24)), int(minf(420, maxf(220, extent.y - anchor.end.y - 20))))
	var pos := Vector2i(int(clampf(anchor.get_center().x - popup_size.x * 0.5, 12, extent.x - popup_size.x - 12)), int(clampf(anchor.end.y + 6, 8, extent.y - popup_size.y - 8)))
	_menu.popup(Rect2i(pos, popup_size))

func _refresh_menu_titles() -> void:
	var pages: Array[String] = ["cozy.daily", "cozy.outings"]
	for index in pages.size():
		if index < _menu_tabs.get_tab_count():
			_menu_tabs.set_tab_title(index, UiText.localized(pages[index]))

func top_occupied_height() -> float:
	if not is_instance_valid(_strip):
		return 64.0
	return _strip.position.y + maxf(48.0, _strip.size.y) + 6.0

func suppress_prompts() -> void:
	if is_instance_valid(_prompt_panel):
		_prompt_panel.hide()
	if is_instance_valid(_thought):
		_thought.hide()
