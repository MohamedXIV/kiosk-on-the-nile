class_name SleepPanel
extends PanelContainer
signal confirmed(hours: int)

var _routine: DailyRoutine
var _session: GameSession
var _text: UiText
var _hours: SpinBox
var _minus_btn: Button
var _plus_btn: Button
var _preview: Label
var _confirm: Button
var _cancel: Button
var _timing := SheetControls.label()
var _care := SheetControls.label()
var _warnings := SheetControls.label()
var _day_pill: Label
var _recap_card: PanelContainer
var _recap_band: PanelContainer
var _recap_stats := VBoxContainer.new()
var _recap_key: String = ""

func configure(text: UiText, session: GameSession = null) -> void:
	_text = text
	_session = session
	theme = text.make_theme()
	SheetControls.dialog(self, 740, 320)
	theme_type_variation = "SleepCard"

	var dots := SheetControls.dusk_dot_grid()
	dots.name = "DuskDotGrid"
	add_child(dots)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# Compact Dusk Night Header with Brass Rivets
	var header_bar := PanelContainer.new()
	header_bar.theme_type_variation = "DuskBar"
	header_bar.add_child(SheetControls.brass_rivets())
	root.add_child(header_bar)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	header_bar.add_child(head_row)

	head_row.add_child(CozyTheme.pixel_icon("night", 24.0))

	var title_lbl := text.key_label("sleep_title")
	title_lbl.theme_type_variation = "DuskHeading"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head_row.add_child(title_lbl)

	_day_pill = UiText.label("")
	_day_pill.theme_type_variation = "AmberBadge"
	_day_pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	_day_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_day_pill.visible = false
	head_row.add_child(_day_pill)

	var close_btn := text.key_button("close", hide)
	close_btn.custom_minimum_size = Vector2(84, 44)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	SheetControls.danger(close_btn)
	head_row.add_child(close_btn)

	# 2-Column Spread on wide screens, stacked on very narrow screens
	var spread := SheetControls.columns(root, 560)
	spread.add_theme_constant_override("separation", 10)
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Left/Start: Real Read-Only Papyrus Daily Recap ("حسابات اليوم")
	_recap_card = PanelContainer.new()
	_recap_card.theme_type_variation = "PapyrusCard"
	_recap_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recap_card.size_flags_stretch_ratio = 1.05
	_recap_card.add_child(SheetControls.papyrus_ruled_lines(false))
	spread.add_child(_recap_card)

	var recap_col := VBoxContainer.new()
	recap_col.add_theme_constant_override("separation", 6)
	_recap_card.add_child(recap_col)

	_recap_band = SheetControls.nile_ledger_band("", "")
	recap_col.add_child(_recap_band)

	_recap_stats.add_theme_constant_override("separation", 4)
	_recap_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recap_col.add_child(_recap_stats)

	# Right/End: Dusk Sleep Stepper & Safety Warnings Card
	var sleep_card := PanelContainer.new()
	sleep_card.theme_type_variation = "DuskCard"
	sleep_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sleep_card.size_flags_stretch_ratio = 1.0
	spread.add_child(sleep_card)

	var duration := VBoxContainer.new()
	duration.add_theme_constant_override("separation", 6)
	sleep_card.add_child(duration)

	var stepper_row := HBoxContainer.new()
	stepper_row.add_theme_constant_override("separation", 6)
	stepper_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	stepper_row.set_meta("pin_ltr", true)
	duration.add_child(stepper_row)

	_minus_btn = UiText.button("−", func():
		if is_instance_valid(_hours):
			_hours.value = maxf(_hours.min_value, _hours.value - _hours.step)
	)
	_minus_btn.custom_minimum_size = Vector2(48, 48)
	_minus_btn.theme_type_variation = "QuietButton"
	stepper_row.add_child(_minus_btn)

	_hours = SpinBox.new()
	_hours.rounded = true
	_hours.update_on_text_changed = true
	_hours.suffix = text.text("sleep_hours_suffix")
	_hours.custom_minimum_size = Vector2(96, 48)
	_hours.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hours.get_line_edit().text_direction = Control.TEXT_DIRECTION_LTR
	_hours.value_changed.connect(func(_value):
		if visible and _routine:
			_refresh()
	)
	stepper_row.add_child(_hours)

	_plus_btn = UiText.button("+", func():
		if is_instance_valid(_hours):
			_hours.value = minf(_hours.max_value, _hours.value + _hours.step)
	)
	_plus_btn.custom_minimum_size = Vector2(48, 48)
	_plus_btn.theme_type_variation = "QuietButton"
	stepper_row.add_child(_plus_btn)

	_preview = SheetControls.label()
	_preview.add_theme_font_override("font", CozyTheme.display_font())
	_preview.add_theme_font_size_override("font_size", 14)
	_preview.add_theme_color_override("font_color", CozyTheme.AMBER)
	duration.add_child(_preview)

	_timing.theme_type_variation = "DuskLabel"
	_timing.add_theme_font_size_override("font_size", 13)
	duration.add_child(_timing)

	_care.theme_type_variation = "DuskMuted"
	duration.add_child(_care)

	_warnings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warnings.add_theme_font_override("font", CozyTheme.display_font())
	_warnings.add_theme_font_size_override("font_size", 12)
	_warnings.add_theme_color_override("font_color", CozyTheme.AMBER_HOVER)
	_warnings.visible = false
	duration.add_child(_warnings)

	# Footer actions
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(actions)

	_cancel = SheetControls.key_button(text, "sleep_cancel", hide)
	_cancel.theme_type_variation = "QuietButton"
	_cancel.custom_minimum_size = Vector2(110, 48)
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_cancel)

	_confirm = SheetControls.key_button(text, "sleep_confirm", func():
		_refresh()
		if not _confirm.disabled:
			Soundscape.play_ui(&"sleep_rest")
			Haptics.medium()
			confirmed.emit(int(_hours.value))
	)
	_confirm.custom_minimum_size = Vector2(130, 48)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	SheetControls.primary(_confirm)
	actions.add_child(_confirm)

	LocaleService.current.changed.connect(func():
		_hours.suffix = _text.text("sleep_hours_suffix")
		_recap_key = ""
		if visible and _routine:
			_refresh()
	)
	hide()

func _resolved_session() -> GameSession:
	if _session != null:
		return _session
	var parent := get_parent()
	if parent != null:
		var candidate: Variant = parent.get("_session")
		if candidate is GameSession:
			return candidate as GameSession
	return null

func present(routine: DailyRoutine, session: GameSession = null) -> void:
	_routine = routine
	if session != null:
		_session = session
	_recap_key = ""
	var settings := routine.policy.sleep_settings()
	_hours.min_value = int(settings.minimum_hours)
	_hours.max_value = int(settings.maximum_hours)
	_hours.step = int(settings.step_hours)
	_hours.value = int(settings.default_hours)
	show()
	_refresh()
	_cancel.grab_focus()

func _process(_delta: float) -> void:
	if visible and _routine:
		_refresh()

func _refresh() -> void:
	var result := _routine.preview(int(_hours.value))
	_confirm.disabled = not result.ok
	_minus_btn.disabled = _hours.value <= _hours.min_value
	_plus_btn.disabled = _hours.value >= _hours.max_value

	var en := LocaleService.current != null and not LocaleService.current.rtl()
	var current_day := _routine.clock.day if _routine.clock != null else 1
	_day_pill.text = ("Day %d" % current_day) if en else ("يوم %d" % current_day)
	_day_pill.visible = true

	var active_session := _resolved_session()
	var recap := NotebookView.daily_recap(active_session)
	_render_recap(recap, current_day, en)

	if not result.ok:
		_preview.text = _text.outcome(result)
		_timing.text = ""
		_care.text = ""
		_warnings.visible = false
		return

	var data: Dictionary = result.details
	var minute := int(data.wake_minutes)
	_preview.text = _text.text("sleep_preview", {"hours": data.requested_hours, "day": data.wake_day, "hour": "%02d" % (minute / 60), "minute": "%02d" % (minute % 60)})
	_timing.text = (_text.text("sleep_oversleep", {"hours": data.extra_hours}) if data.extra_hours > 0 else _text.text("sleep_on_time"))
	_care.text = _text.text("sleep_recovery")

	var warn_lines := PackedStringArray()
	if float(data.get("rest_multiplier", 1.0)) < 1.0:
		warn_lines.append(_text.text("sleep_dirty_bed"))
	var fan_on := bool(recap.get("fan_bonus", false)) or (_routine.home != null and _routine.home.has_fan and _routine.home.fan_on)
	if fan_on:
		warn_lines.append(UiText.localized("sleep.fan_bonus", {}, "Fan is on — extra restful sleep." if en else "المروحة شغالة — نوم أريح الليلة."))
	if bool(recap.get("has_unattended_stove", false)):
		warn_lines.append(UiText.localized("sleep.stove_warning", {}, "Heads up: something is still heating on the kiosk stove." if en else "خلي بالك: فيه حاجة لسه شغالة على النار في الكشك."))

	_warnings.text = "\n".join(warn_lines)
	_warnings.visible = not warn_lines.is_empty()

func _render_recap(recap: Dictionary, day: int, en: bool) -> void:
	var key := str(LocaleService.current.revision if LocaleService.current else 0) + ":" + str(day) + ":" + JSON.stringify(recap)
	if key == _recap_key:
		return
	_recap_key = key

	var title_lbl := _recap_band.get_meta("title_label") as Label
	var badge_lbl := _recap_band.get_meta("badge_label") as Label
	if is_instance_valid(title_lbl):
		title_lbl.text = UiText.localized("sleep.daily_recap_title", {"day": day}, ("Day %d Recap" % day) if en else ("حسابات يوم %d" % day))

	SheetControls.clear(_recap_stats)
	var currency := UiText.localized("supply.currency", {}, "EGP" if en else "ج.م")

	if not bool(recap.get("available", false)):
		# Standalone preview (no GameSession bound): stay 100% truthful with DailyRoutine state
		if is_instance_valid(badge_lbl):
			badge_lbl.visible = false
		var rest_pct := int(round(_routine.needs.rest)) if _routine.needs != null else 0
		_add_recap_row(
			UiText.localized("sleep.current_rest", {}, "Current rest" if en else "النشاط الحالي"),
			"%d%%" % rest_pct,
			CozyTheme.NILE_DARK
		)
		var quiet_lbl := SheetControls.label(
			UiText.localized("sleep.quiet_night_note", {}, "Wind down for the night and start fresh tomorrow." if en else "خد قسطك من الراحة وابدأ يوم جديد على مهل.")
		)
		SheetControls.muted(quiet_lbl)
		_recap_stats.add_child(quiet_lbl)
		return

	var orders := int(recap.orders_served)
	var sales := int(recap.sales_minor)
	var expenses := int(recap.expenses_minor)
	var net := int(recap.net_minor)
	var hospitality := int(recap.hospitality_count)
	var met := int(recap.people_met)

	if is_instance_valid(badge_lbl):
		badge_lbl.text = UiText.localized("sleep.orders_badge", {"count": orders}, ("%d served" % orders) if en else ("%d طلب" % orders))
		badge_lbl.visible = orders > 0

	if orders == 0 and sales == 0 and expenses == 0:
		var calm := SheetControls.label(
			UiText.localized("sleep.quiet_day_recap", {}, "A calm day by the Nile — quiet hours count too." if en else "يوم هادي ع النيل — القعدة الهادية ليها قيمتها برضه.")
		)
		calm.add_theme_color_override("font_color", CozyTheme.INK)
		_recap_stats.add_child(calm)
	else:
		_add_recap_row(
			UiText.localized("sleep.sales_today", {}, "Sales" if en else "المبيعات"),
			"+%s %s" % [NotebookView.money(sales), currency],
			CozyTheme.NILE_DARK
		)
		_add_recap_row(
			UiText.localized("sleep.expenses_today", {}, "Purchases & bills" if en else "المشتريات والمصاريف"),
			"-%s %s" % [NotebookView.money(expenses), currency],
			CozyTheme.TERRACOTTA if expenses > 0 else CozyTheme.MUTED
		)
		var net_prefix := "+" if net >= 0 else "-"
		_add_recap_row(
			UiText.localized("sleep.net_today", {}, "Today's net" if en else "صافي اليوم"),
			"%s%s %s" % [net_prefix, NotebookView.money(absi(net)), currency],
			CozyTheme.NILE_DARK if net >= 0 else CozyTheme.TERRACOTTA
		)

	if hospitality > 0:
		_add_recap_row(
			UiText.localized("sleep.hospitality_today", {}, "On the house" if en else "ضيافة على حسابنا"),
			str(hospitality),
			Color("#624900")
		)
	if met > 0:
		_add_recap_row(
			UiText.localized("sleep.people_today", {}, "Corniche chats" if en else "ناس اتكلمت معاهم"),
			str(met),
			CozyTheme.NILE_DARK
		)

func _add_recap_row(label_text: String, value_text: String, value_color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_recap_stats.add_child(row)

	var left := SheetControls.label(label_text)
	left.add_theme_font_size_override("font_size", 13)
	left.add_theme_color_override("font_color", CozyTheme.INK)
	row.add_child(left)

	var right := UiText.label(value_text)
	right.add_theme_font_override("font", CozyTheme.mono_font())
	right.add_theme_font_size_override("font_size", 13)
	right.add_theme_color_override("font_color", value_color)
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(right)
