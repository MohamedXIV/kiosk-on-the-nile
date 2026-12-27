class_name TitleScreen
extends Control
signal new_requested
signal continue_requested
signal world_3d_toggled(enabled: bool)
signal mute_toggled(muted: bool)
signal quit_requested

const SCENERY_3D = preload("res://game/ui/title_scenery_3d.gd")

var _feedback := SheetControls.label()
var _error: ActionResult
var _text: UiText
var _scenery: SCENERY_3D
var _masthead: VBoxContainer
var _actions: PanelContainer
var _heading: Label
var _continue_button: Button
var _new_button: Button
var _world_3d_toggle: CheckButton
var _mute_btn: Button
var _quit_btn: Button
var _version_label: Label
var _is_muted: bool = false

class _MastheadFlourish extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(180, 12)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		var gold := Color("#e5b94e", 0.90)
		draw_line(Vector2(cx - 72.0, cy), Vector2(cx - 10.0, cy), Color(gold.r, gold.g, gold.b, 0.55), 1.6)
		draw_line(Vector2(cx + 10.0, cy), Vector2(cx + 72.0, cy), Color(gold.r, gold.g, gold.b, 0.55), 1.6)
		var diamond := PackedVector2Array([
			Vector2(cx, cy - 4.5), Vector2(cx + 5.5, cy),
			Vector2(cx, cy + 4.5), Vector2(cx - 5.5, cy),
		])
		draw_colored_polygon(diamond, gold)

func configure(text: UiText, can_continue: bool, config: SessionConfig = null, preview_session: GameSession = null, has_saved_state: bool = false) -> void:
	_text = text
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = text.make_theme()

	var background := ColorRect.new()
	background.color = Color("#132632")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	if config != null:
		_scenery = SCENERY_3D.new()
		add_child(_scenery)
		_scenery.configure(config, true, preview_session, has_saved_state)

	# Floating golden masthead over the dusk Nile & 3D Kiosk diorama
	_masthead = VBoxContainer.new()
	_masthead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_masthead.add_theme_constant_override("separation", 4)
	add_child(_masthead)

	var eyebrow := SheetControls.label(UiText.localized("cozy.title_eyebrow", {}, "A little life by the river"))
	UiText.bind_control(eyebrow, "cozy.title_eyebrow")
	_title_ink(eyebrow, Color("#f2c864"), 15)
	_masthead.add_child(eyebrow)

	_heading = text.key_label("title")
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_ink(_heading, Color("#fff6e3"), 46)
	_masthead.add_child(_heading)

	var subtitle := text.key_label("subtitle")
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_ink(subtitle, Color("#f0dec0"), 16)
	_masthead.add_child(subtitle)
	_masthead.add_child(_MastheadFlourish.new())

	# Warm compact Cairo menu card
	_actions = PanelContainer.new()
	_actions.theme_type_variation = "TitleTray"
	add_child(_actions)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	_actions.add_child(content)

	_continue_button = text.key_button("continue", func(): continue_requested.emit())
	_continue_button.disabled = not can_continue
	_new_button = text.key_button("new_game", func(): new_requested.emit())

	_setup_action_btn(_continue_button, "play")
	_setup_action_btn(_new_button, "sparkle")

	if can_continue:
		SheetControls.primary(_continue_button)
		content.add_child(_continue_button)
		content.add_child(_new_button)
	else:
		SheetControls.primary(_new_button)
		content.add_child(_new_button)
		content.add_child(_continue_button)

	# Clean thin divider line
	var sep := ColorRect.new()
	sep.color = Color("#ac8d66", 0.45)
	sep.custom_minimum_size = Vector2(0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(sep)

	# Language row
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation", 8)
	content.add_child(settings)
	var language := SheetControls.label(UiText.localized("cozy.language", {}, "Language"))
	UiText.bind_control(language, "cozy.language")
	SheetControls.muted(language)
	settings.add_child(language)
	var picker := LocaleService.current.picker()
	picker.custom_minimum_size.y = 44
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(picker)

	# Integrated clean 3D/2D world switch (3D ON by default, no floating beta pill)
	_world_3d_toggle = CheckButton.new()
	_world_3d_toggle.custom_minimum_size.y = 44
	_world_3d_toggle.button_pressed = true
	_world_3d_toggle.add_theme_font_size_override("font_size", 14)
	_world_3d_toggle.toggled.connect(func(on: bool):
		if is_instance_valid(_scenery):
			_scenery.set_mode_3d(on)
		world_3d_toggled.emit(on))
	content.add_child(_world_3d_toggle)
	_update_world_3d_label()

	# Bottom utility row: Mute toggle + Desktop Quit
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
		_quit_btn.theme_type_variation = "DangerButton"
		_quit_btn.icon = CozyTheme.icon_texture("close")
		_quit_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_quit_btn.expand_icon = true
		_quit_btn.add_theme_constant_override("icon_max_width", 18)
		util_row.add_child(_quit_btn)
		_update_quit_label()

	var hint := SheetControls.label(UiText.localized("cozy.title_hint", {}, "Take your time. The corniche has room for a quiet day."))
	UiText.bind_control(hint, "cozy.title_hint")
	SheetControls.muted(hint)
	hint.add_theme_font_size_override("font_size", 12)
	content.add_child(hint)

	_feedback.add_theme_color_override("font_color", Color("#864b3f"))
	content.add_child(_feedback)
	_feedback.hide()

	# Subtle non-interactive version stamp read from VERSION file
	var ver_text := _read_version()
	if not ver_text.is_empty():
		_version_label = Label.new()
		_version_label.text = "v" + ver_text
		_version_label.add_theme_font_size_override("font_size", 12)
		_version_label.add_theme_color_override("font_color", Color("#f5e8ce", 0.72))
		_version_label.add_theme_color_override("font_shadow_color", Color("#111f29", 0.85))
		_version_label.add_theme_constant_override("shadow_offset_y", 1)
		_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_version_label)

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
	_world_3d_toggle.text = "العالم ثلاثي الأبعاد (3D)" if rtl else "3D World Mode"

func _update_mute_button() -> void:
	if not is_instance_valid(_mute_btn):
		return
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_mute_btn.icon = CozyTheme.icon_texture("mute" if _is_muted else "sound")
	_mute_btn.text = ("كتم" if _is_muted else "الصوت") if rtl else ("Muted" if _is_muted else "Sound")

func _update_quit_label() -> void:
	if not is_instance_valid(_quit_btn):
		return
	var rtl := LocaleService.current != null and LocaleService.current.rtl()
	_quit_btn.text = "خروج" if rtl else "Quit"

func _read_version() -> String:
	if not FileAccess.file_exists("res://VERSION"):
		return ""
	return FileAccess.get_file_as_string("res://VERSION").strip_edges()

func _title_ink(label: Label, ink: Color, point_size: int) -> void:
	label.set_meta("centered", true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color("#0d1a22"))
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
	var title_width := minf(extent.x - 40, 720)
	_heading.add_theme_font_size_override("font_size", 34 if compact else 46)
	_masthead.position = Vector2((extent.x - title_width) * 0.5, 18 if compact else 28)
	_masthead.size = Vector2(title_width, 0)
	var width := minf(336, extent.x - 32)
	_actions.size = Vector2(width, _actions.get_combined_minimum_size().y)
	var x := (extent.x - width) * 0.5 if compact else (28.0 if LocaleService.current.rtl() else extent.x - width - 28.0)
	_actions.position = Vector2(x, maxf(_masthead.position.y + _masthead.size.y + 12, extent.y - _actions.size.y - 24))
	_fit_version(extent)

func _fit_short_landscape(extent: Vector2) -> void:
	var margin := 16.0
	var gap := 18.0
	var action_width := minf(306.0, extent.x * 0.42)
	var title_width := extent.x - margin * 2 - gap - action_width
	var rtl := LocaleService.current.rtl()
	_heading.add_theme_font_size_override("font_size", 32)
	_masthead.size = Vector2(title_width, 0)
	_actions.size = Vector2(action_width, _actions.get_combined_minimum_size().y)
	_masthead.position = Vector2(margin + action_width + gap if rtl else margin, maxf(margin, (extent.y - _masthead.size.y) * 0.5))
	_actions.position = Vector2(margin if rtl else extent.x - margin - action_width, maxf(margin, (extent.y - _actions.size.y) * 0.5))
	_fit_version(extent)

func _fit_version(extent: Vector2) -> void:
	if not is_instance_valid(_version_label):
		return
	var vs := _version_label.get_combined_minimum_size()
	_version_label.size = vs
	var vx := extent.x - vs.x - 14.0 if LocaleService.current.rtl() else 14.0
	_version_label.position = Vector2(maxf(8.0, vx), maxf(8.0, extent.y - vs.y - 10.0))

func show_error(result: ActionResult) -> void:
	_error = result
	_update_error()

func _update_error() -> void:
	if _error == null:
		return
	_feedback.text = _text.outcome(_error) if _text.data.get("errors", {}).has(str(_error.message_key)) else _text.text("load_failed")
	_feedback.show()

static func boot(parent: Node) -> Label:
	var status := Label.new()
	status.theme = CozyTheme.make()
	status.text = "بنجهّز القعدة…\nGetting things ready…"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 24)
	status.add_theme_stylebox_override("normal", CozyTheme.box(Color("#f5e8ce"), Color.TRANSPARENT, 0, 20))
	parent.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return status
