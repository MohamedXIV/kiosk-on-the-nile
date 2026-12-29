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
var _prompt_was_visible: bool = false
var _chips_bar: HFlowContainer
var _station: Label
var _last_chips_sig: String = ""
var _thought: Label
var _last_thought_text: String = ""
var _touch_controls: bool = false
var _external_prompt: Dictionary = {}
var _bottom_toolbar: PanelContainer
var _more_drawer: PanelContainer
var _more_button: Button
var _toolbar_buttons: Dictionary = {}
var _toolbar_unread_dot: Control
var _known_note_count: int = -1
var _notebook_unread: bool = false


class _ToolbarUnreadDot extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(11, 11)
		size = Vector2(11, 11)

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 5.0, CozyTheme.ESPRESSO_INK)
		draw_circle(c, 3.6, CozyTheme.AMBER)
		draw_circle(c + Vector2(-1.0, -1.0), 1.2, CozyTheme.IVORY)


func set_touch_controls(value: bool) -> void:
	_touch_controls = value
	_layout_floating_elements()


func _is_desktop_toolbar_allowed() -> bool:
	if _touch_controls:
		return false
	var extent := get_viewport_rect().size
	if extent.x <= 0.0 or extent.y <= 0.0:
		return false
	return not SheetControls.is_touch_compact(extent)


func _touch_prompt_layout() -> void:
	if not is_instance_valid(_prompt_panel):
		return
	var safe := SheetControls.safe_area_insets(get_viewport_rect().size)
	var bottom_safe := float(safe.get("bottom", 0.0))
	if _touch_controls:
		_prompt_panel.offset_bottom = -(18.0 + bottom_safe)
	elif is_instance_valid(_bottom_toolbar) and _bottom_toolbar.visible:
		_prompt_panel.offset_bottom = -(78.0 + bottom_safe)
	else:
		_prompt_panel.offset_bottom = -(16.0 + bottom_safe)


func set_external_prompt(data: Dictionary) -> void:
	_external_prompt = data.duplicate(true)


func show_save_status(key: String) -> void:
	_strip.show_save_status(key)


func notify_notebook_entry() -> void:
	_notebook_unread = true
	if is_instance_valid(_strip):
		_strip.set_notebook_unread(true, true)
	if is_instance_valid(_toolbar_unread_dot):
		_toolbar_unread_dot.visible = true


func clear_notebook_unread() -> void:
	if not _notebook_unread:
		return
	_notebook_unread = false
	if is_instance_valid(_strip):
		_strip.set_notebook_unread(false, false)
	if is_instance_valid(_toolbar_unread_dot):
		_toolbar_unread_dot.visible = false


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
	_station.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_station.hide()
	_chips_bar.add_child(_station)

	# Quick Gameplay Actions popup (Daily Actions + Outings; Settings in PauseMenu)
	_menu = PopupPanel.new()
	_menu.theme = theme
	_menu.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.DUSK_LOW, 4, CozyTheme.RADIUS_LG, 12, 10))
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
	dev_heading.theme_type_variation = "DuskMuted"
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
	LocaleService.current.changed.connect(_refresh_toolbar_labels)
	_menu.popup_hide.connect(func(): _strip.focus_menu())

	# Desktop-only Stitch Bottom Counter Toolbar + expandable More drawer
	_build_desktop_toolbar()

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
	prompt_row.add_theme_constant_override("separation", 8)
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_row)

	var key_badge := PanelContainer.new()
	key_badge.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.ESPRESSO_INK, 2, CozyTheme.RADIUS_SM, 7, 2, CozyTheme.ESPRESSO_INK, 1))
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_prompt_keycap = Label.new()
	_prompt_keycap.add_theme_font_override("font", CozyTheme.mono_font())
	_prompt_keycap.add_theme_font_size_override("font_size", 13)
	_prompt_keycap.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_prompt_keycap.set_meta("centered", true)
	key_badge.add_child(_prompt_keycap)
	prompt_row.add_child(key_badge)

	_prompt = UiText.label()
	_prompt.add_theme_font_override("font", CozyTheme.display_font())
	_prompt.add_theme_font_size_override("font_size", 14)
	_prompt.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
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
	notebook.visibility_changed.connect(func():
		if notebook.visible:
			clear_notebook_unread())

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


func _build_desktop_toolbar() -> void:
	# Expandable secondary drawer floating above the bottom counter toolbar
	_more_drawer = PanelContainer.new()
	_more_drawer.name = "MoreDrawer"
	_more_drawer.theme_type_variation = "DuskBar"
	_more_drawer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_more_drawer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_more_drawer.anchor_left = 0.5
	_more_drawer.anchor_right = 0.5
	_more_drawer.anchor_top = 1.0
	_more_drawer.anchor_bottom = 1.0
	_more_drawer.offset_bottom = -74.0
	_more_drawer.hide()
	add_child(_more_drawer)

	var drawer_row := HBoxContainer.new()
	drawer_row.add_theme_constant_override("separation", 6)
	_more_drawer.add_child(drawer_row)
	for entry in [
		{"id": "clean_floor", "key": "clean_floor", "icon": "check", "action": func(): clean_floor_requested.emit()},
		{"id": "arrange", "key": "arrange", "icon": "decor", "action": func(): arrange_requested.emit()},
		{"id": "consume", "key": "consume", "icon": "hunger", "action": func(): consume_requested.emit()},
		{"id": "supplier", "key": "supplier_phone", "icon": "outings", "action": func(): supplier_requested.emit()},
		{"id": "save", "key": "save", "icon": "save", "action": func(): save_requested.emit()},
	]:
		var cb: Callable = entry.action
		var b := _text.key_button(str(entry.key), func():
			_more_drawer.hide()
			cb.call())
		b.theme_type_variation = "QuietButton"
		b.custom_minimum_size = Vector2(0, 44)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.icon = CozyTheme.icon_texture(str(entry.icon))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 18)
		drawer_row.add_child(b)

	# Bottom Counter Toolbar (Stitch Screen 1 desktop dock)
	_bottom_toolbar = PanelContainer.new()
	_bottom_toolbar.name = "BottomCounterToolbar"
	_bottom_toolbar.theme_type_variation = "DuskPanel"
	_bottom_toolbar.add_theme_stylebox_override("panel", CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.95), 4, CozyTheme.RADIUS_LG, 10, 6))
	_bottom_toolbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bottom_toolbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_toolbar.anchor_left = 0.5
	_bottom_toolbar.anchor_right = 0.5
	_bottom_toolbar.anchor_top = 1.0
	_bottom_toolbar.anchor_bottom = 1.0
	_bottom_toolbar.offset_bottom = -12.0
	add_child(_bottom_toolbar)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 6)
	bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_toolbar.add_child(bar_row)

	var bag_btn := _toolbar_btn("bag", func(): _more_drawer.hide(); inventory_requested.emit())
	bar_row.add_child(bag_btn)
	_toolbar_buttons["bag"] = bag_btn

	var nb_btn := _toolbar_btn("notebook", func(): _more_drawer.hide(); notebook_requested.emit())
	_toolbar_unread_dot = _ToolbarUnreadDot.new()
	_toolbar_unread_dot.name = "ToolbarUnreadDot"
	_toolbar_unread_dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toolbar_unread_dot.offset_left = -12.0
	_toolbar_unread_dot.offset_right = -1.0
	_toolbar_unread_dot.offset_top = 1.0
	_toolbar_unread_dot.offset_bottom = 12.0
	_toolbar_unread_dot.visible = false
	nb_btn.add_child(_toolbar_unread_dot)
	bar_row.add_child(nb_btn)
	_toolbar_buttons["notebook"] = nb_btn

	var out_btn := _toolbar_btn("outings", func(): _more_drawer.hide(); _open_menu(1))
	bar_row.add_child(out_btn)
	_toolbar_buttons["outings"] = out_btn

	var menu_btn := _toolbar_btn("actions", func(): _more_drawer.hide(); menu_requested.emit())
	bar_row.add_child(menu_btn)
	_toolbar_buttons["menu"] = menu_btn

	_more_button = _toolbar_btn("info", func():
		_more_drawer.visible = not _more_drawer.visible
		if _more_drawer.visible:
			_fit_bottom_dock_positions()
			if not UiJuice.is_reduced_motion():
				UiJuice.animate_tab_content(_more_drawer, 1))
	SheetControls.primary(_more_button)
	bar_row.add_child(_more_button)
	_toolbar_buttons["more"] = _more_button

	_refresh_toolbar_labels()


func _toolbar_btn(icon_key: String, action: Callable) -> Button:
	var btn := UiText.button("", action)
	btn.theme_type_variation = "QuietButton"
	btn.custom_minimum_size = Vector2(0, 44)
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.icon = CozyTheme.icon_texture(icon_key)
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 20)
	btn.add_theme_constant_override("h_separation", 6)
	return btn


func _refresh_toolbar_labels() -> void:
	if _toolbar_buttons.is_empty():
		return
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	if _toolbar_buttons.has("bag"):
		_toolbar_buttons["bag"].text = _text.text("inventory") + " [B]"
	if _toolbar_buttons.has("notebook"):
		_toolbar_buttons["notebook"].text = _text.text("notebook") + " [N]"
	if _toolbar_buttons.has("outings"):
		_toolbar_buttons["outings"].text = UiText.localized("cozy.outings", {}, "السوق والخروجات" if rtl else "Outings") + " [M]"
	if _toolbar_buttons.has("menu"):
		_toolbar_buttons["menu"].text = _text.text("menu_prices")
	if _toolbar_buttons.has("more"):
		_toolbar_buttons["more"].text = UiText.localized("hud.more", {}, "المزيد" if rtl else "More")
	_fit_bottom_dock_positions()


func _fit_bottom_dock_positions() -> void:
	var extent := get_viewport_rect().size
	var safe := SheetControls.safe_area_insets(extent)
	var bottom_safe := float(safe.get("bottom", 0.0))
	if is_instance_valid(_bottom_toolbar) and _bottom_toolbar.visible:
		_bottom_toolbar.reset_size()
		var bs := _bottom_toolbar.get_combined_minimum_size()
		_bottom_toolbar.offset_left = -bs.x * 0.5
		_bottom_toolbar.offset_right = bs.x * 0.5
		_bottom_toolbar.offset_bottom = -(12.0 + bottom_safe)
		_bottom_toolbar.offset_top = _bottom_toolbar.offset_bottom - bs.y
	if is_instance_valid(_more_drawer) and _more_drawer.visible:
		_more_drawer.reset_size()
		var ms := _more_drawer.get_combined_minimum_size()
		_more_drawer.offset_left = -ms.x * 0.5
		_more_drawer.offset_right = ms.x * 0.5
		var base_b := _bottom_toolbar.offset_top - 8.0 if (is_instance_valid(_bottom_toolbar) and _bottom_toolbar.visible) else -(74.0 + bottom_safe)
		_more_drawer.offset_bottom = base_b
		_more_drawer.offset_top = base_b - ms.y


func _layout_floating_elements() -> void:
	var extent := get_viewport_rect().size
	var safe := SheetControls.safe_area_insets(extent)
	var base_margin := maxf(8.0, float(_text.data.hud.margin) * 0.75) if _text != null else 10.0
	var pad_left := maxf(base_margin, float(safe.get("left", 0.0)) + 6.0)
	var pad_right := maxf(base_margin, float(safe.get("right", 0.0)) + 6.0)
	var pad_top := maxf(base_margin, float(safe.get("top", 0.0)) + 4.0)
	var pad_bottom := float(safe.get("bottom", 0.0))
	if is_instance_valid(_strip):
		_strip.offset_left = pad_left
		_strip.offset_right = -pad_right
		_strip.offset_top = pad_top
	if is_instance_valid(_chips_bar):
		_chips_bar.offset_left = pad_left
		_chips_bar.offset_top = maxf(88.0, top_occupied_height())
	if is_instance_valid(_bottom_toolbar):
		var show_bar := _is_desktop_toolbar_allowed() and (not is_instance_valid(dialogue) or not dialogue.visible)
		_bottom_toolbar.visible = show_bar
		if not show_bar and is_instance_valid(_more_drawer):
			_more_drawer.hide()
		_fit_bottom_dock_positions()
	_touch_prompt_layout()
	if is_instance_valid(toast):
		if _touch_controls:
			toast.offset_bottom = -(82.0 + pad_bottom)
		elif is_instance_valid(_bottom_toolbar) and _bottom_toolbar.visible:
			toast.offset_bottom = -(130.0 + pad_bottom)
		else:
			toast.offset_bottom = -(70.0 + pad_bottom)


func bind(session: GameSession) -> void:
	var dev_node := _menu.find_child("DeveloperTools", true, false)
	if dev_node != null:
		dev_node.visible = session.config.section("tuning").dev_panel_enabled
	_session = session
	_known_note_count = _read_knowledge_note_count()
	notebook.bind_session(session)
	_thought = UiText.label("")
	_thought.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_thought.add_theme_font_override("font", CozyTheme.body_font())
	_thought.add_theme_font_size_override("font_size", 14)
	_thought.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_thought.add_theme_stylebox_override("normal", CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.92), 4, CozyTheme.RADIUS_MD, 14, 10, CozyTheme.AMBER, 2))
	_thought.anchor_left = 0.04
	_thought.anchor_right = 0.42
	_thought.anchor_top = 0.68
	_thought.anchor_bottom = 0.80
	_thought.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_thought)


func _read_knowledge_note_count() -> int:
	if _session == null or _session.knowledge == null:
		return 0
	var notes_val: Variant = _session.knowledge.get("notes")
	if notes_val is Array:
		return (notes_val as Array).size()
	if notes_val is Dictionary:
		return (notes_val as Dictionary).size()
	return 0


func present(target: InteractionTarget) -> void:
	if _session == null:
		return
	_strip.present(_session)
	dialogue.top_inset = top_occupied_height()
	_chips_bar.offset_top = top_occupied_height()

	# Detect newly recorded Kashkool notes for unread golden dot + pen scribble cue
	var note_count := _read_knowledge_note_count()
	if _known_note_count >= 0 and note_count > _known_note_count and not notebook.visible:
		notify_notebook_entry()
	_known_note_count = note_count

	# Update Desktop Bottom Counter Toolbar visibility before laying out prompts
	var focused := _session.narrative.focused_session()
	var dlg_active := (not notebook.visible and not sleep_panel.visible) and (_session.personal.active() or focused != null)
	if is_instance_valid(_bottom_toolbar):
		var show_bar := _is_desktop_toolbar_allowed() and not dlg_active and not notebook.visible and not sleep_panel.visible
		if _bottom_toolbar.visible != show_bar:
			_bottom_toolbar.visible = show_bar
			if not show_bar and is_instance_valid(_more_drawer):
				_more_drawer.hide()
			_layout_floating_elements()
		elif show_bar:
			_fit_bottom_dock_positions()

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
	var should_show_prompt := not prompt_text.is_empty()
	_prompt_panel.visible = should_show_prompt
	if should_show_prompt:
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
		_prompt_panel.custom_minimum_size = Vector2(0.0, 38.0)
		_prompt_panel.reset_size()
		var ps := _prompt_panel.get_combined_minimum_size()
		_prompt_panel.offset_left = -ps.x * 0.5
		_prompt_panel.offset_right = ps.x * 0.5
		_prompt_panel.offset_top = _prompt_panel.offset_bottom - ps.y
		if not _prompt_was_visible and not UiJuice.is_reduced_motion():
			_prompt_panel.pivot_offset = ps * 0.5
			_prompt_panel.modulate.a = 0.0
			_prompt_panel.scale = Vector2(0.94, 0.94)
			var target_b := _prompt_panel.offset_bottom
			_prompt_panel.offset_bottom = target_b + 8.0
			_prompt_panel.offset_top = _prompt_panel.offset_bottom - ps.y
			var tw := _prompt_panel.create_tween()
			tw.set_parallel(true)
			tw.tween_property(_prompt_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_prompt_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_prompt_panel, "offset_bottom", target_b, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(_prompt_panel, "offset_top", target_b - ps.y, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_prompt_was_visible = should_show_prompt

	# Render compact Mini Status Chips for active stations, cleaning & mood penalty
	_rebuild_status_chips()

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
		_prompt_was_visible = false

	# Dreamy fade on inner monologue
	var thought := _session.inner.view()
	var next_thought := "" if thought.is_empty() else _text.text("thought_name") + ": " + str(thought.text)
	var show_thought := not thought.is_empty() and not _session.personal.active() and focused == null and not notebook.visible and not sleep_panel.visible
	_thought.text = next_thought
	if show_thought and (not _thought.visible or next_thought != _last_thought_text):
		_thought.visible = true
		if not UiJuice.is_reduced_motion():
			_thought.modulate.a = 0.0
			var tw_t := _thought.create_tween()
			tw_t.tween_property(_thought, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			_thought.modulate.a = 1.0
	elif not show_thought:
		_thought.visible = false
	_last_thought_text = next_thought if show_thought else ""


func _is_station_ready(station_id: StringName, status_text: String) -> bool:
	var job := _session.cooking.job(station_id)
	if job != null and job.stage in [&"READY", &"DONE", &"SERVABLE", &"HOLDING"]:
		return true
	var lower := status_text.to_lower()
	return lower.contains("ready") or status_text.contains("جاهز")


func _rebuild_status_chips() -> void:
	var chips_data: Array[Dictionary] = []
	var station_labels := PackedStringArray()
	var key_str := "A" if _touch_controls else str(_text.data.input.interact_primary[0])
	for id in _session.cooking.station_ids():
		var sid := StringName(id)
		var status := StationController.new(_session.cooking, key_str).status_label(sid, true)
		if not status.is_empty():
			station_labels.append(status)
			var ready := _is_station_ready(sid, status)
			chips_data.append({"icon": "sparkle" if ready else "flame_med", "text": status, "ready": ready})
	var cleaning := _session.hygiene.active_action()
	if not cleaning.is_empty():
		var mins := ceili(maxf(0, float(cleaning.required_minutes) - float(cleaning.completed_minutes)))
		chips_data.append({"icon": "check", "text": _text.text("clean_progress", {"minutes": mins}), "ready": false})
	var penalty := _session.mood_policy.quality_penalty(_session.needs.mood)
	if penalty > 0 and not station_labels.is_empty():
		chips_data.append({"icon": "warn", "text": _text.text("work_mood_hint", {"penalty": penalty}), "ready": false})

	_station.text = "  ·  ".join(station_labels)
	var sig_parts := PackedStringArray()
	for entry in chips_data:
		sig_parts.append("%s|%s|%s" % [entry.icon, entry.text, str(entry.ready)])
	var next_sig := ";;".join(sig_parts)
	if next_sig == _last_chips_sig:
		_chips_bar.visible = not chips_data.is_empty()
		return
	_last_chips_sig = next_sig

	for child in _chips_bar.get_children():
		if child != _station:
			UiJuice.stop_ready_badge(child)
			_chips_bar.remove_child(child)
			child.queue_free()
	for entry in chips_data:
		_add_chip(str(entry.icon), str(entry.text), bool(entry.ready))
	_chips_bar.visible = _chips_bar.get_child_count() > 1


func _add_chip(icon_key: String, caption: String, is_ready: bool = false) -> void:
	var chip := PanelContainer.new()
	chip.theme_type_variation = "MiniStatusChip"
	if is_ready:
		chip.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.DUSK_HIGH, 3, CozyTheme.RADIUS_SM, 10, 5, CozyTheme.AMBER, 2))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	chip.add_child(row)
	row.add_child(CozyTheme.pixel_icon(icon_key, 15.0))
	var lbl := Label.new()
	lbl.text = caption
	lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", CozyTheme.display_font())
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", CozyTheme.ON_AMBER_CONTAINER if is_ready else CozyTheme.DUSK_TEXT)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	_chips_bar.add_child(chip)
	if is_ready:
		UiJuice.pulse_ready_badge(chip)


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
		_prompt_was_visible = false
	if is_instance_valid(_thought):
		_thought.hide()
	if is_instance_valid(_more_drawer):
		_more_drawer.hide()
