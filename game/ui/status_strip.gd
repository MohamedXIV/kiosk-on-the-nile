class_name StatusStrip
extends HBoxContainer
signal menu_requested
signal inventory_requested
signal notebook_requested
signal outings_requested
signal settings_requested
signal pause_requested

const CLOCK_ART = preload("res://assets/ui/nile/clock.svg")

var _text: UiText
var _clock_dial: TextureRect
var _clock: Label
var _money: Label
var _state: Label
var _state_panel: PanelContainer
var _day_icon: TextureRect
var _day_period: int = -1
var _day_locale_revision: int = -1
var _periods: Array = []
var _held: Label
var _held_badge: PanelContainer
var _bars: Dictionary = {}
var _save_feedback: Label
var _menu_button: Button
var _shortcut_buttons: Dictionary = {}
var _popup_anchor: Button
var _day: Label
var _density_initialized: bool = false
var _compact: bool = false
var _left_row: HBoxContainer
var _right_row: HBoxContainer

func configure(text: UiText) -> void:
	_text = text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)

	# Left cluster: restored circular brass Nile clock dial + stacked wallet/state pills
	_left_row = HBoxContainer.new()
	_left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_row.add_theme_constant_override("separation", 8)
	_left_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_left_row)

	var settings: Dictionary = text.data.hud
	var icons: Dictionary = settings.get("icons", {})
	_periods = icons.get("day_periods", [])

	_clock_dial = TextureRect.new()
	_clock_dial.texture = CLOCK_ART
	_clock_dial.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clock_dial.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clock_dial.custom_minimum_size = Vector2(82, 82)
	_clock_dial.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clock_dial.mouse_filter = Control.MOUSE_FILTER_PASS
	_left_row.add_child(_clock_dial)

	var dial_stack := VBoxContainer.new()
	dial_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dial_stack.offset_left = 8
	dial_stack.offset_right = -8
	dial_stack.offset_top = 12
	dial_stack.offset_bottom = -8
	dial_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	dial_stack.add_theme_constant_override("separation", 0)
	dial_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_dial.add_child(dial_stack)

	_day_icon = TextureRect.new()
	_day_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_day_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_day_icon.custom_minimum_size = Vector2(18, 18)
	_day_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_day_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	dial_stack.add_child(_day_icon)

	_clock = UiText.label()
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.add_theme_font_size_override("font_size", 15)
	_clock.add_theme_color_override("font_color", CozyTheme.INK)
	_clock.set_meta("centered", true)
	dial_stack.add_child(_clock)

	_day = UiText.label()
	_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day.add_theme_font_size_override("font_size", 11)
	_day.add_theme_color_override("font_color", CozyTheme.MUTED)
	_day.set_meta("centered", true)
	dial_stack.add_child(_day)

	# Vertical mini stack beside the clock: wallet + kiosk open/closed + optional held/save line
	var info_stack := VBoxContainer.new()
	info_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_stack.add_theme_constant_override("separation", 3)
	_left_row.add_child(info_stack)

	var wallet_pill := _badge(info_stack)
	wallet_pill.add_child(CozyTheme.pixel_icon("money", 22.0))
	_money = UiText.label()
	_money.add_theme_font_size_override("font_size", 14)
	wallet_pill.add_child(_money)

	var state_row := _badge(info_stack)
	_state_panel = state_row.get_parent() as PanelContainer
	_state = UiText.label()
	_state.add_theme_font_size_override("font_size", 12)
	state_row.add_child(_state)

	_held_badge = PanelContainer.new()
	_held_badge.theme_type_variation = "MiniStatusChip"
	_held_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held = UiText.label()
	_held.add_theme_font_size_override("font_size", 11)
	_held_badge.add_child(_held)
	info_stack.add_child(_held_badge)
	_held_badge.hide()

	_save_feedback = UiText.label()
	_save_feedback.add_theme_font_size_override("font_size", 11)
	_save_feedback.add_theme_color_override("font_color", CozyTheme.SAGE)
	info_stack.add_child(_save_feedback)
	_save_feedback.hide()

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(spacer)

	# Right cluster: crisp illustrated need icons + bars + 46x46 shortcut buttons
	_right_row = HBoxContainer.new()
	_right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_right_row.add_theme_constant_override("separation", 6)
	add_child(_right_row)

	var needs_pill := _badge(_right_row)
	var colors: Dictionary = {"hunger": "#c28238", "rest": "#37818a", "mood": "#6c8a43"}
	for key in ["hunger", "rest", "mood"]:
		var item := HBoxContainer.new()
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		item.add_theme_constant_override("separation", 4)
		needs_pill.add_child(item)
		item.add_child(CozyTheme.pixel_icon(key, 24.0))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(36, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.add_theme_stylebox_override("fill", CozyTheme.box(Color(colors[key]), Color.TRANSPARENT, 3, 0))
		bar.add_theme_stylebox_override("background", CozyTheme.box(Color("#d9c29e"), Color.TRANSPARENT, 3, 0))
		item.add_child(bar)
		_bars[key] = bar

	var shortcuts := HBoxContainer.new()
	shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortcuts.add_theme_constant_override("separation", 4)
	_right_row.add_child(shortcuts)
	_shortcut(shortcuts, "bag", func(): inventory_requested.emit())
	_shortcut(shortcuts, "notebook", func(): notebook_requested.emit())
	_shortcut(shortcuts, "outings", func(): outings_requested.emit())
	_menu_button = _shortcut(shortcuts, "actions", func(): menu_requested.emit())
	_shortcut(shortcuts, "pause", func(): pause_requested.emit())
	_refresh_shortcuts()
	LocaleService.current.changed.connect(_refresh_shortcuts)

func _badge(parent: Control) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "HudBadge"
	panel.custom_minimum_size.y = 32
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	return row

func _shortcut(parent: HBoxContainer, key: String, action: Callable) -> Button:
	var button := UiText.button("", func(): pass)
	button.custom_minimum_size = Vector2(46, 46)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.theme_type_variation = "QuietButton"
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if CozyTheme.NILE_ICON_INDEX.has(key) else CanvasItem.TEXTURE_FILTER_NEAREST
	UiText.center_button_icon(button, CozyTheme.icon_texture(key), 28.0)
	button.pressed.connect(func():
		_popup_anchor = button
		action.call())
	parent.add_child(button)
	_shortcut_buttons[key] = button
	return button

func _refresh_shortcuts() -> void:
	_shortcut_buttons.bag.tooltip_text = _text.text("inventory")
	_shortcut_buttons.notebook.tooltip_text = _text.text("notebook")
	_shortcut_buttons.outings.tooltip_text = UiText.localized("cozy.outings", {}, "Outings")
	_shortcut_buttons.actions.tooltip_text = _text.text("menu")
	_shortcut_buttons.pause.tooltip_text = UiText.localized("pause.title", {}, "Pause" if not LocaleService.current.rtl() else "إيقاف مؤقت")

func menu_anchor() -> Rect2:
	return (_popup_anchor if is_instance_valid(_popup_anchor) else _menu_button).get_global_rect()

func show_save_status(key: String) -> void:
	_save_feedback.visible = not key.is_empty()
	if not key.is_empty():
		_save_feedback.text = _text.text(key)
		UiText.bind_control(_save_feedback, "ui." + key)

func present(session: GameSession) -> void:
	var extent := get_viewport_rect().size
	var compact := CozyTheme.compact_for(extent)
	var narrow := extent.x < 740.0
	_fit_density(compact, narrow)
	var minute := int(session.clock.minutes) % 1440
	_clock.text = "%02d:%02d" % [minute / 60, minute % 60]
	_day.text = ("ي%s" if LocaleService.current.rtl() else "D%s") % session.clock.day if compact else ("اليوم %s" if LocaleService.current.rtl() else "Day %s") % session.clock.day
	_clock_dial.tooltip_text = _text.text("day_time", {"day": session.clock.day, "hour": "%02d" % (minute / 60), "minute": "%02d" % (minute % 60)})
	_clock.tooltip_text = _clock_dial.tooltip_text
	if _day_icon != null and not _periods.is_empty():
		var period_index: int = 0
		for index in _periods.size():
			if minute >= int(_periods[index].start_minute):
				period_index = index
		var locale_revision: int = LocaleService.current.revision if LocaleService.current else 0
		if period_index != _day_period or locale_revision != _day_locale_revision:
			_day_locale_revision = locale_revision
			_day_period = period_index
			var period_data: Dictionary = _periods[period_index]
			var icon_path := str(period_data.get("icon", ""))
			if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
				_day_icon.texture = load(icon_path) as Texture2D
				_day_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			else:
				_day_icon.texture = CozyTheme.icon_texture("morning")
			var label_key: String = str(period_data.get("label", ""))
			_day_icon.tooltip_text = _text.text(label_key)
			_day.tooltip_text = _day_icon.tooltip_text
	_money.text = _text.text("money", {"amount": "%.2f" % (session.wallet.balance / 100.0)})
	_state.text = _text.text("open") if session.kiosk_open else _text.text("closed")
	if not session.accounts.business_allowed():
		_state.text += " · " + _text.text("hud_business_suspended")
	if not session.actions.preview(&"personal_focus").ok:
		_state.text += " · " + _text.text("hud_needs_sleep")
	elif session.needs.rest < session.tuning.value("fatigue_warning"):
		_state.text += " · " + _text.text("hud_tired")
	_state.tooltip_text = _text.text("hud_focus", {"rest": "%.1f" % session.needs.rest, "focus": "%.1f" % session.alertness.effective_focus()})
	if session.fatigue.visual_scale < 1:
		_state.tooltip_text += " · " + _text.text("hud_fatigue_visual", {"percent": "%.0f" % (session.fatigue.visual_scale * 100)})
	var held := session.items.get_item(session.inventory.held_id())
	_held.text = _text.text("held", {"item": ItemText.instance(session, held)}) if not held.is_empty() else ""
	_held.tooltip_text = _held.text
	_held_badge.visible = not held.is_empty()
	for key in _bars:
		_bars[key].value = session.needs.get(key)
		_bars[key].tooltip_text = _text.text(key)

func _fit_density(compact: bool, narrow: bool = false) -> void:
	var desired_theme := CozyTheme.for_viewport(get_viewport_rect().size)
	if theme != desired_theme:
		theme = desired_theme
	if is_instance_valid(_state_panel):
		_state_panel.visible = not narrow
	if _shortcut_buttons.has("outings"):
		_shortcut_buttons.outings.visible = not narrow
	if _shortcut_buttons.has("notebook"):
		_shortcut_buttons.notebook.visible = not narrow
	if is_instance_valid(_clock_dial):
		var dial_size := 66.0 if compact else 82.0
		_clock_dial.custom_minimum_size = Vector2(dial_size, dial_size)
	if is_instance_valid(_clock):
		_clock.add_theme_font_size_override("font_size", 13 if compact else 15)
	if is_instance_valid(_day_icon):
		_day_icon.visible = not compact
	if _density_initialized and _compact == compact:
		return
	_density_initialized = true
	_compact = compact
	for key in _bars:
		_bars[key].custom_minimum_size = Vector2(20 if compact else 36, 8)

func focus_menu() -> void:
	var origin := _popup_anchor if is_instance_valid(_popup_anchor) else _menu_button
	if is_instance_valid(origin) and origin.is_visible_in_tree():
		origin.grab_focus()
