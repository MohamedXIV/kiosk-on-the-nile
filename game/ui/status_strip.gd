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
var _sun_moon_overlay: Control
var _clock: Label
var _money: Label
var _wallet_panel: PanelContainer
var _state: Label
var _state_panel: PanelContainer
var _period_panel: PanelContainer
var _period_label: Label
var _day_icon: TextureRect
var _day_period: int = -1
var _day_locale_revision: int = -1
var _periods: Array = []
var _held: Label
var _held_badge: PanelContainer
var _last_held_text: String = ""
var _bars: Dictionary = {}
var _needs_panel: PanelContainer
var _save_feedback: Label
var _menu_button: Button
var _shortcut_buttons: Dictionary = {}
var _notebook_unread_dot: Control
var _popup_anchor: Button
var _day: Label
var _density_initialized: bool = false
var _compact: bool = false
var _touch_compact: bool = false
var _left_row: HBoxContainer
var _right_row: HBoxContainer
var _last_wallet_minor: int = -1
var _last_open_state: int = -1 # -1 unset, 0 closed, 1 open, 2 warn
var _wallet_tween_locale: int = -1


class _SunMoonDialOverlay extends Control:
	## Draws a subtle live sun/moon position orb along the sky arc inside clock.svg.
	var day_progress: float = 0.35

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if size.x < 32.0 or size.y < 32.0:
			return
		var cx := size.x * 0.5
		var cy := size.y * 0.52
		var arc_r := minf(size.x, size.y) * 0.34
		var is_day := day_progress >= 0.25 and day_progress < 0.77
		var t: float
		if is_day:
			t = clampf((day_progress - 0.25) / 0.52, 0.0, 1.0)
		else:
			var night_p := day_progress - 0.77 if day_progress >= 0.77 else day_progress + 0.23
			t = clampf(night_p / 0.48, 0.0, 1.0)
		# Sweep along upper hemisphere from left (PI) to right (0)
		var angle := lerpf(PI * 0.88, PI * 0.12, t)
		var orb_pos := Vector2(cx + cos(angle) * arc_r, cy - sin(angle) * arc_r)
		var orb_r := maxf(3.2, minf(size.x, size.y) * 0.072)
		if is_day:
			draw_circle(orb_pos, orb_r + 2.0, Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.32))
			draw_circle(orb_pos, orb_r + 1.0, CozyTheme.ESPRESSO_INK)
			draw_circle(orb_pos, orb_r - 0.5, CozyTheme.AMBER)
			draw_circle(orb_pos + Vector2(-orb_r * 0.25, -orb_r * 0.25), orb_r * 0.32, CozyTheme.ON_AMBER_CONTAINER)
		else:
			draw_circle(orb_pos, orb_r + 1.8, Color(CozyTheme.NILE_LIGHT.r, CozyTheme.NILE_LIGHT.g, CozyTheme.NILE_LIGHT.b, 0.24))
			draw_circle(orb_pos, orb_r + 0.8, CozyTheme.ESPRESSO_INK)
			draw_circle(orb_pos, orb_r - 0.5, CozyTheme.DUSK_TEXT)
			draw_circle(orb_pos + Vector2(orb_r * 0.32, -orb_r * 0.18), orb_r * 0.55, CozyTheme.DUSK_LOW)


class _UnreadDot extends Control:
	## Golden unread indicator dot on the Kashkool shortcut button.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(12, 12)
		size = Vector2(12, 12)

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 5.5, CozyTheme.ESPRESSO_INK)
		draw_circle(c, 4.0, CozyTheme.AMBER)
		draw_circle(c + Vector2(-1.2, -1.2), 1.3, CozyTheme.IVORY)


func configure(text: UiText) -> void:
	_text = text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)

	# Top-Start cluster: Illustrated Sun-and-Nile clock dial + Wallet + Status + Needs + Held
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
	_clock_dial.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_clock_dial.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clock_dial.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clock_dial.custom_minimum_size = Vector2(82, 82)
	_clock_dial.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clock_dial.mouse_filter = Control.MOUSE_FILTER_PASS
	_left_row.add_child(_clock_dial)

	_sun_moon_overlay = _SunMoonDialOverlay.new()
	_clock_dial.add_child(_sun_moon_overlay)

	var dial_stack := VBoxContainer.new()
	dial_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dial_stack.offset_left = 6
	dial_stack.offset_right = -6
	dial_stack.offset_top = 10
	dial_stack.offset_bottom = -6
	dial_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	dial_stack.add_theme_constant_override("separation", 1)
	dial_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_dial.add_child(dial_stack)

	_day_icon = TextureRect.new()
	_day_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_day_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_day_icon.custom_minimum_size = Vector2(16, 16)
	_day_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_day_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	dial_stack.add_child(_day_icon)

	_clock = UiText.label()
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_clock.set_meta("pin_ltr", true)
	_clock.set_meta("centered", true)
	_clock.add_theme_font_override("font", CozyTheme.mono_font())
	_clock.add_theme_font_size_override("font_size", 14)
	_clock.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_clock.add_theme_color_override("font_outline_color", CozyTheme.ESPRESSO_INK)
	_clock.add_theme_constant_override("outline_size", 4)
	dial_stack.add_child(_clock)

	_day = UiText.label()
	_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_day.add_theme_font_override("font", CozyTheme.display_font())
	_day.add_theme_font_size_override("font_size", 11)
	_day.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
	_day.add_theme_stylebox_override("normal", CozyTheme.flat_box(CozyTheme.AMBER, 2, CozyTheme.RADIUS_SM, 6, 1, CozyTheme.ESPRESSO_INK, 2))
	_day.set_meta("centered", true)
	dial_stack.add_child(_day)

	# Vertical info stack beside the clock:
	# Row 1: Wallet Pill + Open/Closed badge + Period badge
	# Row 2: Compact Needs pills + Held Item badge + Save feedback
	var info_stack := VBoxContainer.new()
	info_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_stack.add_theme_constant_override("separation", 4)
	_left_row.add_child(info_stack)

	var top_pills := HBoxContainer.new()
	top_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_pills.add_theme_constant_override("separation", 6)
	info_stack.add_child(top_pills)

	var wallet_row := _badge(top_pills, "WalletPill")
	wallet_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wallet_row.set_meta("pin_ltr", true)
	_wallet_panel = wallet_row.get_parent() as PanelContainer
	wallet_row.add_child(CozyTheme.pixel_icon("money", 20.0))
	_money = UiText.label()
	_money.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_money.set_meta("pin_ltr", true)
	_money.add_theme_font_override("font", CozyTheme.mono_font())
	_money.add_theme_font_size_override("font_size", 14)
	_money.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	wallet_row.add_child(_money)

	var state_row := _badge(top_pills, "HudBadge")
	_state_panel = state_row.get_parent() as PanelContainer
	_state = UiText.label()
	_state.add_theme_font_override("font", CozyTheme.display_font())
	_state.add_theme_font_size_override("font_size", 12)
	_state.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	state_row.add_child(_state)

	var period_row := _badge(top_pills, "HudBadge")
	_period_panel = period_row.get_parent() as PanelContainer
	_period_label = UiText.label()
	_period_label.add_theme_font_override("font", CozyTheme.display_font())
	_period_label.add_theme_font_size_override("font_size", 12)
	_period_label.add_theme_color_override("font_color", CozyTheme.DUSK_MUTED)
	period_row.add_child(_period_label)

	var bottom_pills := HBoxContainer.new()
	bottom_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_pills.add_theme_constant_override("separation", 6)
	info_stack.add_child(bottom_pills)

	var needs_row := _badge(bottom_pills, "HudBadge")
	_needs_panel = needs_row.get_parent() as PanelContainer
	var need_colors: Dictionary = {
		"hunger": CozyTheme.AMBER,
		"rest": CozyTheme.NILE_LIGHT,
		"mood": CozyTheme.MINT,
	}
	for key in ["hunger", "rest", "mood"]:
		var item := HBoxContainer.new()
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		item.add_theme_constant_override("separation", 4)
		needs_row.add_child(item)
		item.add_child(CozyTheme.pixel_icon(key, 18.0))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(36, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.add_theme_stylebox_override("fill", CozyTheme.flat_box(need_colors[key], 0, CozyTheme.RADIUS_PILL, 0, 0, Color.TRANSPARENT, 0))
		bar.add_theme_stylebox_override("background", CozyTheme.flat_box(CozyTheme.DUSK_LOW, 2, CozyTheme.RADIUS_PILL, 0, 0, CozyTheme.ESPRESSO_INK, 2))
		item.add_child(bar)
		_bars[key] = bar

	_held_badge = PanelContainer.new()
	_held_badge.theme_type_variation = "MiniStatusChip"
	_held_badge.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.DUSK_HIGH, 3, CozyTheme.RADIUS_PILL, 10, 4, CozyTheme.AMBER, 2))
	_held_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var held_row := HBoxContainer.new()
	held_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_row.add_theme_constant_override("separation", 4)
	_held_badge.add_child(held_row)
	held_row.add_child(CozyTheme.pixel_icon("sparkle", 14.0))
	_held = UiText.label()
	_held.add_theme_font_override("font", CozyTheme.display_font())
	_held.add_theme_font_size_override("font_size", 12)
	_held.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	held_row.add_child(_held)
	bottom_pills.add_child(_held_badge)
	_held_badge.hide()

	_save_feedback = UiText.label()
	_save_feedback.add_theme_font_override("font", CozyTheme.display_font())
	_save_feedback.add_theme_font_size_override("font_size", 11)
	_save_feedback.add_theme_color_override("font_color", CozyTheme.ON_MINT)
	_save_feedback.add_theme_stylebox_override("normal", CozyTheme.flat_box(CozyTheme.MINT, 2, CozyTheme.RADIUS_PILL, 8, 2))
	_save_feedback.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom_pills.add_child(_save_feedback)
	_save_feedback.hide()

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(spacer)

	# Top-End cluster: Compact Dusk icon shortcuts
	_right_row = HBoxContainer.new()
	_right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_right_row.add_theme_constant_override("separation", 5)
	add_child(_right_row)

	var shortcuts := HBoxContainer.new()
	shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortcuts.add_theme_constant_override("separation", 5)
	_right_row.add_child(shortcuts)
	_shortcut(shortcuts, "bag", func(): inventory_requested.emit())
	var nb_btn := _shortcut(shortcuts, "notebook", func(): notebook_requested.emit())
	_notebook_unread_dot = _UnreadDot.new()
	_notebook_unread_dot.name = "UnreadDot"
	_notebook_unread_dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_notebook_unread_dot.offset_left = -13.0
	_notebook_unread_dot.offset_right = -1.0
	_notebook_unread_dot.offset_top = 1.0
	_notebook_unread_dot.offset_bottom = 13.0
	_notebook_unread_dot.visible = false
	nb_btn.add_child(_notebook_unread_dot)
	_shortcut(shortcuts, "outings", func(): outings_requested.emit())
	_menu_button = _shortcut(shortcuts, "actions", func(): menu_requested.emit())
	_shortcut(shortcuts, "settings", func(): settings_requested.emit())
	_shortcut(shortcuts, "pause", func(): pause_requested.emit())
	_refresh_shortcuts()
	LocaleService.current.changed.connect(_refresh_shortcuts)


func _badge(parent: Control, variation: String = "HudBadge") -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	panel.custom_minimum_size.y = 30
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
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UiText.center_button_icon(button, CozyTheme.icon_texture(key), 24.0)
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
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	_shortcut_buttons.settings.tooltip_text = UiText.localized("pause.settings", {}, "الإعدادات" if rtl else "Settings")
	_shortcut_buttons.pause.tooltip_text = UiText.localized("pause.title", {}, "إيقاف مؤقت" if rtl else "Pause")


func set_notebook_unread(unread: bool, play_cue: bool = false) -> void:
	if not is_instance_valid(_notebook_unread_dot):
		return
	var was_unread := _notebook_unread_dot.visible
	_notebook_unread_dot.visible = unread
	if unread and not was_unread:
		if play_cue:
			Soundscape.play_ui(&"pen_scribble")
		if is_instance_valid(_shortcut_buttons.get("notebook")) and not UiJuice.is_reduced_motion():
			var btn: Control = _shortcut_buttons["notebook"]
			btn.pivot_offset = btn.size * 0.5
			var tw := btn.create_tween()
			tw.tween_property(btn, "scale", Vector2(1.10, 1.10), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func menu_anchor() -> Rect2:
	return (_popup_anchor if is_instance_valid(_popup_anchor) else _menu_button).get_global_rect()


func show_save_status(key: String) -> void:
	_save_feedback.visible = not key.is_empty()
	if not key.is_empty():
		_save_feedback.text = _text.text(key)
		UiText.bind_control(_save_feedback, "ui." + key)
		var is_warn := key == "save_unconfirmed" or key == "save_failed"
		_save_feedback.add_theme_color_override("font_color", CozyTheme.ON_TERRACOTTA if is_warn else CozyTheme.ON_MINT)
		_save_feedback.add_theme_stylebox_override("normal", CozyTheme.flat_box(CozyTheme.TERRACOTTA if is_warn else CozyTheme.MINT, 2, CozyTheme.RADIUS_PILL, 8, 2))


func _format_money(amount_major: float) -> String:
	return _text.text("money", {"amount": "%.2f" % amount_major})


func present(session: GameSession) -> void:
	var extent := get_viewport_rect().size
	var compact := CozyTheme.compact_for(extent)
	var narrow := extent.x < 740.0
	var touch_compact := SheetControls.is_touch_compact(extent)
	_fit_density(compact, narrow, touch_compact)

	var minute := int(session.clock.minutes) % 1440
	if is_instance_valid(_sun_moon_overlay):
		var next_prog := float(minute) / 1440.0
		if absf((_sun_moon_overlay as _SunMoonDialOverlay).day_progress - next_prog) > 0.002:
			(_sun_moon_overlay as _SunMoonDialOverlay).day_progress = next_prog
			_sun_moon_overlay.queue_redraw()
	_clock.text = "%02d:%02d" % [minute / 60, minute % 60]
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_day.text = ("ي %s" if rtl else "D%s") % session.clock.day if compact else ("يوم %s" if rtl else "Day %s") % session.clock.day
	_clock_dial.tooltip_text = _text.text("day_time", {"day": session.clock.day, "hour": "%02d" % (minute / 60), "minute": "%02d" % (minute % 60)})
	_clock.tooltip_text = _clock_dial.tooltip_text

	var locale_revision: int = LocaleService.current.revision if LocaleService.current else 0
	if _day_icon != null and not _periods.is_empty():
		var period_index: int = 0
		for index in _periods.size():
			if minute >= int(_periods[index].start_minute):
				period_index = index
		if period_index != _day_period or locale_revision != _day_locale_revision:
			_day_locale_revision = locale_revision
			_day_period = period_index
			var period_data: Dictionary = _periods[period_index]
			var icon_path := str(period_data.get("icon", period_data.get("path", "")))
			if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
				_day_icon.texture = load(icon_path) as Texture2D
				_day_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			else:
				_day_icon.texture = CozyTheme.icon_texture("morning")
			var label_key: String = str(period_data.get("label", ""))
			var period_text := _text.text(label_key)
			_day_icon.tooltip_text = period_text
			_day.tooltip_text = period_text
			if is_instance_valid(_period_label):
				_period_label.text = period_text

	# Wallet Pill with rolling counter + floating delta pill + coin SFX
	var cur_minor: int = session.wallet.balance
	if _last_wallet_minor < 0 or _wallet_tween_locale != locale_revision:
		_last_wallet_minor = cur_minor
		_wallet_tween_locale = locale_revision
		_money.text = _format_money(cur_minor / 100.0)
	elif cur_minor != _last_wallet_minor:
		var prev_minor := _last_wallet_minor
		var delta_minor := cur_minor - prev_minor
		_last_wallet_minor = cur_minor
		UiJuice.animate_money(_money, prev_minor / 100.0, cur_minor / 100.0, _format_money)
		var sign_prefix := "+" if delta_minor > 0 else "-"
		var delta_str := sign_prefix + _format_money(absf(float(delta_minor)) / 100.0)
		UiJuice.spawn_delta_pill(_wallet_panel, delta_str, delta_minor > 0)
		Soundscape.play_ui(&"coin_gain" if delta_minor > 0 else &"coin_spend")

	# Kiosk Open / Closed / Warning Pill
	var state_text := _text.text("open") if session.kiosk_open else _text.text("closed")
	var has_warn := false
	if not session.accounts.business_allowed():
		state_text += " · " + _text.text("hud_business_suspended")
		has_warn = true
	if not session.actions.preview(&"personal_focus").ok:
		state_text += " · " + _text.text("hud_needs_sleep")
		has_warn = true
	elif session.needs.rest < session.tuning.value("fatigue_warning"):
		state_text += " · " + _text.text("hud_tired")
	_state.text = state_text
	var desired_state_mode := 2 if has_warn else (1 if session.kiosk_open else 0)
	if desired_state_mode != _last_open_state and is_instance_valid(_state_panel):
		_last_open_state = desired_state_mode
		if desired_state_mode == 2:
			_state_panel.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.TERRACOTTA, 3, CozyTheme.RADIUS_PILL, 10, 4))
			_state.add_theme_color_override("font_color", CozyTheme.ON_TERRACOTTA)
		elif desired_state_mode == 1:
			_state_panel.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.MINT, 3, CozyTheme.RADIUS_PILL, 10, 4))
			_state.add_theme_color_override("font_color", CozyTheme.ON_MINT)
		else:
			_state_panel.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.DUSK_CONTAINER, 3, CozyTheme.RADIUS_PILL, 10, 4))
			_state.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)

	_state.tooltip_text = _text.text("hud_focus", {"rest": "%.1f" % session.needs.rest, "focus": "%.1f" % session.alertness.effective_focus()})
	if session.fatigue.visual_scale < 1:
		_state.tooltip_text += " · " + _text.text("hud_fatigue_visual", {"percent": "%.0f" % (session.fatigue.visual_scale * 100)})

	# Held Item Badge with pop animation on change
	var held := session.items.get_item(session.inventory.held_id())
	var next_held_text := _text.text("held", {"item": ItemText.instance(session, held)}) if not held.is_empty() else ""
	_held.text = next_held_text
	_held.tooltip_text = next_held_text
	_held_badge.visible = not next_held_text.is_empty()
	if next_held_text != _last_held_text:
		_last_held_text = next_held_text
		if _held_badge.visible and not UiJuice.is_reduced_motion():
			_held_badge.pivot_offset = _held_badge.get_combined_minimum_size() * 0.5
			_held_badge.scale = Vector2(0.84, 0.84)
			var tw := _held_badge.create_tween()
			tw.tween_property(_held_badge, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	for key in _bars:
		_bars[key].value = session.needs.get(key)
		_bars[key].tooltip_text = _text.text(key)


func _fit_density(compact: bool, narrow: bool = false, touch_compact: bool = false) -> void:
	var extent := get_viewport_rect().size
	var desired_theme := CozyTheme.for_viewport(extent)
	if theme != desired_theme:
		theme = desired_theme
	if is_instance_valid(_state_panel):
		_state_panel.visible = not narrow
	if is_instance_valid(_period_panel):
		_period_panel.visible = (not compact) and (not narrow)
	# Desktop mounts the Bottom Counter Toolbar (Bag, Kashkool, Outings, Menu, More),
	# so Top-End stays airy (Actions + Settings + Pause).
	# Touch/compact phones hide the bottom toolbar so shortcuts live cleanly in Top-End!
	var show_top_shortcuts := touch_compact or compact
	if _shortcut_buttons.has("bag"):
		_shortcut_buttons.bag.visible = show_top_shortcuts
	if _shortcut_buttons.has("notebook"):
		_shortcut_buttons.notebook.visible = show_top_shortcuts and not narrow
	if _shortcut_buttons.has("outings"):
		_shortcut_buttons.outings.visible = show_top_shortcuts and not narrow
	if _shortcut_buttons.has("settings"):
		_shortcut_buttons.settings.visible = not narrow and not touch_compact
	if _shortcut_buttons.has("actions"):
		_shortcut_buttons.actions.visible = true
	if _shortcut_buttons.has("pause"):
		_shortcut_buttons.pause.visible = true

	var btn_extent := 48.0 if touch_compact else 46.0
	for btn_key in _shortcut_buttons:
		var b: Button = _shortcut_buttons[btn_key]
		if is_instance_valid(b):
			b.custom_minimum_size = Vector2(btn_extent, btn_extent)

	if is_instance_valid(_clock_dial):
		var dial_size := 66.0 if compact else 82.0
		_clock_dial.custom_minimum_size = Vector2(dial_size, dial_size)
	if is_instance_valid(_clock):
		_clock.add_theme_font_size_override("font_size", 12 if compact else 14)
	if is_instance_valid(_day_icon):
		_day_icon.visible = not compact
	if _density_initialized and _compact == compact and _touch_compact == touch_compact:
		return
	_density_initialized = true
	_compact = compact
	_touch_compact = touch_compact
	for key in _bars:
		_bars[key].custom_minimum_size = Vector2(22 if compact else 36, 9 if compact else 10)


func focus_menu() -> void:
	var origin := _popup_anchor if is_instance_valid(_popup_anchor) else _menu_button
	if is_instance_valid(origin) and origin.is_visible_in_tree():
		origin.grab_focus()
