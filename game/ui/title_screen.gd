class_name TitleScreen
extends Control
signal new_requested
signal continue_requested
signal world_3d_toggled(enabled: bool)
signal mute_toggled(muted: bool)
signal quit_requested

const SCENERY_3D = preload("res://game/ui/title_scenery_3d.gd")

var _feedback := SheetControls.label()
var _error_card: PanelContainer
var _error_title: Label
var _error_preserved: Label
var _error: ActionResult
var _text: UiText
var _scenery: SCENERY_3D
var _masthead: VBoxContainer
var _masthead_card: PanelContainer
var _actions: PanelContainer
var _heading: Label
var _continue_button: Button
var _new_button: Button
var _world_3d_toggle: CheckButton
var _mute_btn: Button
var _quit_btn: Button
var _version_pill: PanelContainer
var _version_label: Label
var _is_muted: bool = false


class _MastheadFlourish extends Control:
	## Stitch Golden Diamond Flourish: two amber hairlines + 45-degree rotated amber diamond with ink border.
	func _init() -> void:
		custom_minimum_size = Vector2(190, 16)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		var amber := CozyTheme.AMBER
		var ink := CozyTheme.ESPRESSO_INK
		draw_line(Vector2(cx - 78.0, cy), Vector2(cx - 12.0, cy), Color(amber.r, amber.g, amber.b, 0.85), 2.0, true)
		draw_line(Vector2(cx + 12.0, cy), Vector2(cx + 78.0, cy), Color(amber.r, amber.g, amber.b, 0.85), 2.0, true)
		draw_circle(Vector2(cx - 78.0, cy), 2.2, amber)
		draw_circle(Vector2(cx + 78.0, cy), 2.2, amber)
		var outer := PackedVector2Array([
			Vector2(cx, cy - 7.0), Vector2(cx + 7.0, cy),
			Vector2(cx, cy + 7.0), Vector2(cx - 7.0, cy),
		])
		var inner := PackedVector2Array([
			Vector2(cx, cy - 4.8), Vector2(cx + 4.8, cy),
			Vector2(cx, cy + 4.8), Vector2(cx - 4.8, cy),
		])
		draw_colored_polygon(outer, ink)
		draw_colored_polygon(inner, amber)


func configure(text: UiText, can_continue: bool, config: SessionConfig = null, preview_session: GameSession = null, has_saved_state: bool = false) -> void:
	_text = text
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_meta("pin_ltr", true)
	theme = text.make_theme()

	var background := ColorRect.new()
	background.color = CozyTheme.DUSK_SURFACE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	if config != null:
		_scenery = SCENERY_3D.new()
		add_child(_scenery)
		_scenery.configure(config, true, preview_session, has_saved_state)

	# Stitch Floating Dusk Golden Masthead over the dusk Nile & 3D Kiosk diorama
	_masthead = VBoxContainer.new()
	_masthead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_masthead.add_theme_constant_override("separation", 0)
	add_child(_masthead)

	_masthead_card = PanelContainer.new()
	_masthead_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_masthead_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_masthead_card.add_theme_stylebox_override("panel", CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.88), 4, CozyTheme.RADIUS_LG, 22, 12))
	_masthead.add_child(_masthead_card)

	var mast_rivets := SheetControls.brass_rivets()
	_masthead_card.add_child(mast_rivets)

	var mast_col := VBoxContainer.new()
	mast_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mast_col.add_theme_constant_override("separation", 4)
	_masthead_card.add_child(mast_col)

	var eyebrow := SheetControls.label(UiText.localized("cozy.title_eyebrow", {}, "A little life by the river"))
	UiText.bind_control(eyebrow, "cozy.title_eyebrow")
	eyebrow.add_theme_font_override("font", CozyTheme.display_font())
	_title_ink(eyebrow, CozyTheme.AMBER, 14)
	mast_col.add_child(eyebrow)

	_heading = text.key_label("title")
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heading.add_theme_font_override("font", CozyTheme.display_font())
	_title_ink(_heading, CozyTheme.DUSK_TEXT, 44)
	mast_col.add_child(_heading)

	var subtitle := text.key_label("subtitle")
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_override("font", CozyTheme.body_font())
	_title_ink(subtitle, CozyTheme.DUSK_MUTED, 15)
	mast_col.add_child(subtitle)
	mast_col.add_child(_MastheadFlourish.new())

	# Compact Cairo Menu Card (TitleTray with DuskDotGrid backdrop & brass rivets)
	_actions = PanelContainer.new()
	_actions.theme_type_variation = "TitleTray"
	add_child(_actions)

	var dot_grid := SheetControls.dusk_dot_grid()
	dot_grid.name = "DuskDotGrid"
	_actions.add_child(dot_grid)

	var tray_rivets := SheetControls.brass_rivets()
	tray_rivets.name = "BrassRivets"
	_actions.add_child(tray_rivets)

	var content := VBoxContainer.new()
	content.name = "MenuContent"
	content.add_theme_constant_override("separation", 8)
	_actions.add_child(content)

	_continue_button = text.key_button("continue", func(): continue_requested.emit())
	_continue_button.disabled = not can_continue
	_new_button = text.key_button("new_game", func(): new_requested.emit())

	_setup_action_btn(_continue_button, "play")
	_setup_action_btn(_new_button, "morning")

	if can_continue:
		SheetControls.primary(_continue_button)
		SheetControls.nile(_new_button)
		content.add_child(_continue_button)
		content.add_child(_new_button)
	else:
		SheetControls.primary(_new_button)
		SheetControls.nile(_continue_button)
		content.add_child(_new_button)
		content.add_child(_continue_button)

	# Crisp thin divider line
	var sep := ColorRect.new()
	sep.color = Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.30)
	sep.custom_minimum_size = Vector2(0, 2)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(sep)

	# Language row
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation", 8)
	content.add_child(settings)
	var language := SheetControls.label(UiText.localized("cozy.language", {}, "Language"))
	UiText.bind_control(language, "cozy.language")
	language.theme_type_variation = "DuskMuted"
	settings.add_child(language)
	var picker := LocaleService.current.picker()
	picker.custom_minimum_size.y = 44
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(picker)

	# Integrated 3D/2D world toggle styled cleanly on Dusk card
	_world_3d_toggle = CheckButton.new()
	_world_3d_toggle.custom_minimum_size.y = 44
	_world_3d_toggle.button_pressed = true
	_world_3d_toggle.add_theme_font_override("font", CozyTheme.display_font())
	_world_3d_toggle.add_theme_font_size_override("font_size", 14)
	_world_3d_toggle.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_world_3d_toggle.add_theme_color_override("font_hover_color", CozyTheme.DUSK_TEXT)
	_world_3d_toggle.add_theme_color_override("font_pressed_color", CozyTheme.AMBER)
	_world_3d_toggle.add_theme_color_override("font_hover_pressed_color", CozyTheme.AMBER_HOVER)
	_world_3d_toggle.add_theme_color_override("font_focus_color", CozyTheme.DUSK_TEXT)
	var toggle_box := CozyTheme.flat_box(CozyTheme.DUSK_CONTAINER, 3, CozyTheme.RADIUS_SM, 10, 6)
	var toggle_hover := CozyTheme.flat_box(CozyTheme.DUSK_HIGH, 3, CozyTheme.RADIUS_SM, 10, 6)
	var toggle_press := CozyTheme.pressed_flat_box(CozyTheme.DUSK_LOW, CozyTheme.RADIUS_SM, 10, 6)
	_world_3d_toggle.add_theme_stylebox_override("normal", toggle_box)
	_world_3d_toggle.add_theme_stylebox_override("hover", toggle_hover)
	_world_3d_toggle.add_theme_stylebox_override("hover_pressed", toggle_hover)
	_world_3d_toggle.add_theme_stylebox_override("pressed", toggle_press)
	_world_3d_toggle.toggled.connect(func(on: bool):
		if is_instance_valid(_scenery):
			_scenery.set_mode_3d(on)
		Soundscape.play_ui(&"ui_tap_wood")
		world_3d_toggled.emit(on))
	content.add_child(_world_3d_toggle)
	_update_world_3d_label()

	# Bottom utility row: Mute toggle + Desktop Quit (hidden on Web & Mobile)
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 6)
	content.add_child(util_row)

	_mute_btn = UiText.button("", func():
		_is_muted = not _is_muted
		_update_mute_button()
		mute_toggled.emit(_is_muted))
	_mute_btn.custom_minimum_size = Vector2(44, 44)
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.theme_type_variation = "QuietButton"
	_mute_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mute_btn.expand_icon = true
	_mute_btn.add_theme_constant_override("icon_max_width", 20)
	util_row.add_child(_mute_btn)
	_update_mute_button()

	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		_quit_btn = UiText.button("", func(): quit_requested.emit())
		_quit_btn.custom_minimum_size = Vector2(44, 44)
		_quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SheetControls.danger(_quit_btn)
		_quit_btn.icon = CozyTheme.icon_texture("close")
		_quit_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_quit_btn.expand_icon = true
		_quit_btn.add_theme_constant_override("icon_max_width", 18)
		util_row.add_child(_quit_btn)
		_update_quit_label()

	var hint := SheetControls.label(UiText.localized("cozy.title_hint", {}, "Take your time. The corniche has room for a quiet day."))
	UiText.bind_control(hint, "cozy.title_hint")
	hint.theme_type_variation = "DuskMuted"
	hint.add_theme_font_size_override("font_size", 12)
	content.add_child(hint)

	# Dedicated Warm Papyrus Corrupt/Unsupported Save Notice Card (never deletes saves!)
	_error_card = PanelContainer.new()
	_error_card.name = "SaveNoticeCard"
	_error_card.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.PAPYRUS, 4, CozyTheme.RADIUS_DEFAULT, 12, 8, CozyTheme.TERRACOTTA, 2))
	var err_col := VBoxContainer.new()
	err_col.add_theme_constant_override("separation", 4)
	_error_card.add_child(err_col)

	var err_head := HBoxContainer.new()
	err_head.add_theme_constant_override("separation", 6)
	err_col.add_child(err_head)
	err_head.add_child(CozyTheme.pixel_icon("warn", 18.0))
	_error_title = SheetControls.label("")
	_error_title.add_theme_font_override("font", CozyTheme.display_font())
	_error_title.add_theme_font_size_override("font_size", 13)
	_error_title.add_theme_color_override("font_color", CozyTheme.TERRACOTTA)
	err_head.add_child(_error_title)

	_feedback.add_theme_color_override("font_color", CozyTheme.INK)
	_feedback.add_theme_font_size_override("font_size", 12)
	err_col.add_child(_feedback)

	_error_preserved = SheetControls.label("")
	_error_preserved.add_theme_color_override("font_color", CozyTheme.MUTED)
	_error_preserved.add_theme_font_size_override("font_size", 11)
	err_col.add_child(_error_preserved)

	content.add_child(_error_card)
	_error_card.hide()

	# Dynamic VERSION stamp pill read from res://VERSION
	var ver_text := _read_version()
	if not ver_text.is_empty():
		_version_pill = PanelContainer.new()
		_version_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_version_pill.add_theme_stylebox_override("panel", CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.88), 3, CozyTheme.RADIUS_PILL, 10, 4))
		add_child(_version_pill)
		_version_label = Label.new()
		_version_label.text = "v" + ver_text
		_version_label.layout_direction = Control.LAYOUT_DIRECTION_LTR
		_version_label.set_meta("pin_ltr", true)
		_version_label.add_theme_font_override("font", CozyTheme.mono_font())
		_version_label.add_theme_font_size_override("font_size", 12)
		_version_label.add_theme_color_override("font_color", CozyTheme.DUSK_MUTED)
		_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_version_pill.add_child(_version_label)

	LocaleService.current.changed.connect(_update_error)
	LocaleService.current.changed.connect(_update_world_3d_label)
	LocaleService.current.changed.connect(_update_mute_button)
	LocaleService.current.changed.connect(_update_quit_label)
	LocaleService.current.changed.connect(_fit)
	resized.connect(_fit)
	_actions.minimum_size_changed.connect(_fit)
	_fit.call_deferred()
	(_continue_button if can_continue else _new_button).call_deferred("grab_focus")


func _setup_action_btn(btn: Button, icon_key: String) -> void:
	btn.custom_minimum_size.y = 48
	btn.icon = CozyTheme.icon_texture(icon_key)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 22)


func set_world_3d(enabled: bool) -> void:
	if is_instance_valid(_world_3d_toggle):
		_world_3d_toggle.set_pressed_no_signal(enabled)
	if is_instance_valid(_scenery):
		_scenery.set_mode_3d(enabled)


func set_preview_session(session: GameSession, has_saved_state: bool = false) -> void:
	if is_instance_valid(_scenery):
		_scenery.set_preview_session(session, has_saved_state)


func set_muted(muted: bool) -> void:
	_is_muted = muted
	_update_mute_button()


func set_can_continue(can_continue: bool) -> void:
	if is_instance_valid(_continue_button):
		_continue_button.disabled = not can_continue


func _update_world_3d_label() -> void:
	if not is_instance_valid(_world_3d_toggle):
		return
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_world_3d_toggle.text = UiText.localized("title.world_3d", {}, "العالم ثلاثي الأبعاد (3D)" if rtl else "3D World Mode")


func _update_mute_button() -> void:
	if not is_instance_valid(_mute_btn):
		return
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_mute_btn.icon = CozyTheme.icon_texture("mute" if _is_muted else "sound")
	if _is_muted:
		_mute_btn.text = UiText.localized("title.muted", {}, "مكتوم" if rtl else "Muted")
	else:
		_mute_btn.text = UiText.localized("title.sound", {}, "الصوت" if rtl else "Sound")


func _update_quit_label() -> void:
	if not is_instance_valid(_quit_btn):
		return
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_quit_btn.text = UiText.localized("pause.quit", {}, "خروج" if rtl else "Quit")


func _read_version() -> String:
	if not FileAccess.file_exists("res://VERSION"):
		return ""
	return FileAccess.get_file_as_string("res://VERSION").strip_edges()


func _title_ink(label: Label, ink: Color, point_size: int) -> void:
	label.set_meta("centered", true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", CozyTheme.ESPRESSO_INK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_font_size_override("font_size", point_size)


func _fit() -> void:
	if not is_instance_valid(_actions):
		return
	var extent := size
	if extent.x < 100 or extent.y < 100:
		return
	var compact := CozyTheme.compact_for(extent)
	var desired_theme := CozyTheme.for_viewport(extent)
	if theme != desired_theme:
		theme = desired_theme
	if CozyTheme.short_landscape_for(extent):
		_fit_short_landscape(extent)
		return
	var safe := SheetControls.safe_area_insets(extent)
	var pad_left := maxf(24.0, float(safe.get("left", 0.0)) + 12.0)
	var pad_right := maxf(24.0, float(safe.get("right", 0.0)) + 12.0)
	var pad_top := maxf(18.0 if compact else 28.0, float(safe.get("top", 0.0)) + 12.0)
	var pad_bottom := maxf(20.0, float(safe.get("bottom", 0.0)) + 12.0)

	var title_width := minf(extent.x - pad_left - pad_right, 680.0)
	_heading.add_theme_font_size_override("font_size", 32 if compact else 44)
	_masthead.custom_minimum_size.x = title_width
	_masthead.size = Vector2(title_width, _masthead.get_combined_minimum_size().y)
	_masthead.position = Vector2((extent.x - title_width) * 0.5, pad_top)

	var width := minf(344.0, extent.x - pad_left - pad_right)
	_actions.custom_minimum_size.x = width
	_actions.size = Vector2(width, _actions.get_combined_minimum_size().y)
	var x := (extent.x - width) * 0.5 if compact else (pad_left if LocaleService.current.rtl() else extent.x - width - pad_right)
	_actions.position = Vector2(x, maxf(_masthead.position.y + _masthead.size.y + 12.0, extent.y - _actions.size.y - pad_bottom))
	_fit_version(extent)


func _fit_short_landscape(extent: Vector2) -> void:
	var safe := SheetControls.safe_area_insets(extent)
	var margin_l := maxf(14.0, float(safe.get("left", 0.0)) + 10.0)
	var margin_r := maxf(14.0, float(safe.get("right", 0.0)) + 10.0)
	var margin_v := maxf(12.0, float(safe.get("top", 0.0)) + 8.0)
	var gap := 16.0
	var avail_w := extent.x - margin_l - margin_r - gap
	var action_width := minf(318.0, avail_w * 0.46)
	var title_width := maxf(220.0, avail_w - action_width)
	var rtl := LocaleService.current.rtl()

	_heading.add_theme_font_size_override("font_size", 30)
	_masthead.size = Vector2(title_width, _masthead.get_combined_minimum_size().y)
	_actions.size = Vector2(action_width, minf(extent.y - margin_v * 2.0, _actions.get_combined_minimum_size().y))

	if rtl:
		_actions.position = Vector2(margin_l, maxf(margin_v, (extent.y - _actions.size.y) * 0.5))
		_masthead.position = Vector2(margin_l + action_width + gap, maxf(margin_v, (extent.y - _masthead.size.y) * 0.5))
	else:
		_masthead.position = Vector2(margin_l, maxf(margin_v, (extent.y - _masthead.size.y) * 0.5))
		_actions.position = Vector2(extent.x - margin_r - action_width, maxf(margin_v, (extent.y - _actions.size.y) * 0.5))
	_fit_version(extent)


func _fit_version(extent: Vector2) -> void:
	if not is_instance_valid(_version_pill):
		return
	var vs := _version_pill.get_combined_minimum_size()
	_version_pill.size = vs
	var safe := SheetControls.safe_area_insets(extent)
	var pad_x := maxf(14.0, float(safe.get("right" if LocaleService.current.rtl() else "left", 0.0)) + 8.0)
	var pad_y := maxf(10.0, float(safe.get("bottom", 0.0)) + 8.0)
	var vx := extent.x - vs.x - pad_x if LocaleService.current.rtl() else pad_x
	_version_pill.position = Vector2(maxf(8.0, vx), maxf(8.0, extent.y - vs.y - pad_y))


func show_error(result: ActionResult) -> void:
	_error = result
	_update_error()
	if is_instance_valid(_error_card):
		Soundscape.play_ui(&"ui_denied")
		_fit.call_deferred()


func _update_error() -> void:
	if _error == null:
		return
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	_error_title.text = UiText.localized("title.save_notice_title", {}, "تعذّر فتح الحفظ السابق" if rtl else "Could Not Open Saved Game")
	_feedback.text = _text.outcome(_error) if _text.data.get("errors", {}).has(str(_error.message_key)) else _text.text("load_failed")
	_error_preserved.text = UiText.localized("title.save_preserved_note", {}, "ملف الحفظ محفوظ زي ما هو ولم يتم مسحه." if rtl else "Your save file was kept intact and was not deleted.")
	_feedback.show()
	if is_instance_valid(_error_card):
		_error_card.show()


static func boot(parent: Node) -> Label:
	var status := Label.new()
	status.theme = CozyTheme.make()
	status.text = "بنجهّز القعدة…\nGetting things ready…"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_override("font", CozyTheme.display_font())
	status.add_theme_font_size_override("font_size", 24)
	status.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	status.add_theme_stylebox_override("normal", CozyTheme.flat_box(CozyTheme.DUSK_SURFACE, 0, 0, 20, 20, Color.TRANSPARENT, 0))
	parent.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return status
