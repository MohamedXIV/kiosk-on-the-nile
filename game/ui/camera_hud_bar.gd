class_name CameraHudBar
extends Control
## Stitch Deep Corniche Dusk floating top-right 3D camera & view control strip.
## Mobile-first (>=44-48px touch targets), bilingual (ar_EG / en), RTL/LTR aware.

signal build_toggled
signal anchor_cycled
signal recenter_pressed
signal walls_cycled
signal floor_toggled
signal zoom_in_pressed
signal zoom_out_pressed

const TOUCH_MIN := Vector2(44, 44)
const COMPACT_TOUCH_MIN := Vector2(48, 48)
const ICON_SIZE := 18

var _configured: bool = false
var _panel: PanelContainer
var _row: HBoxContainer
var _build_btn: Button
var _walls_btn: Button
var _floor_btn: Button
var _anchor_btn: Button
var _recenter_btn: Button
var _zoom_out_btn: Button
var _zoom_in_btn: Button

var _loc_id: StringName = &"kiosk"
var _is_market: bool = false
var _anchor: StringName = &"iso"
var _walls_mode: String = "auto"
var _floor_lower: bool = false
var _build_active: bool = false
var _suppressed: bool = false
var _locale_connected: bool = false


class _CrosshairIcon extends Control:
	var ink_color: Color = CozyTheme.DUSK_TEXT

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.28
		draw_arc(c, r, 0.0, TAU, 24, ink_color, 1.8, true)
		var outer := r * 1.65
		var inner := r * 0.55
		draw_line(c + Vector2(-outer, 0.0), c + Vector2(-inner, 0.0), ink_color, 1.8, true)
		draw_line(c + Vector2(inner, 0.0), c + Vector2(outer, 0.0), ink_color, 1.8, true)
		draw_line(c + Vector2(0.0, -outer), c + Vector2(0.0, -inner), ink_color, 1.8, true)
		draw_line(c + Vector2(0.0, inner), c + Vector2(0.0, outer), ink_color, 1.8, true)
		draw_circle(c, 1.8, ink_color)


func configure() -> void:
	if _configured:
		return
	_configured = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = CozyTheme.for_gameplay(Vector2(1280, 720))
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_END
	offset_right = -10.0
	offset_top = 80.0

	_panel = PanelContainer.new()
	_panel.theme_type_variation = "HudBadge"
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_panel)

	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 5)
	_row.alignment = BoxContainer.ALIGNMENT_END
	_panel.add_child(_row)

	_build_btn = _make_button("decor", func():
		Soundscape.play_ui(&"ui_confirm")
		build_toggled.emit())
	_walls_btn = _make_button("walls", func():
		Soundscape.play_ui(&"camera_click")
		walls_cycled.emit())
	_floor_btn = _make_button("floor", func():
		Soundscape.play_ui(&"floor_switch")
		floor_toggled.emit())
	_anchor_btn = _make_button("camera", func():
		Soundscape.play_ui(&"camera_click")
		anchor_cycled.emit())

	_recenter_btn = _make_icon_button(func():
		Soundscape.play_ui(&"camera_click")
		recenter_pressed.emit())
	var crosshair := _CrosshairIcon.new()
	crosshair.name = "CrosshairIcon"
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -11.0
	crosshair.offset_right = 11.0
	crosshair.offset_top = -12.5
	crosshair.offset_bottom = 9.5
	_recenter_btn.add_child(crosshair)

	_zoom_out_btn = _make_glyph_button("-", func():
		Soundscape.play_ui(&"camera_click")
		zoom_out_pressed.emit())
	_zoom_in_btn = _make_glyph_button("+", func():
		Soundscape.play_ui(&"camera_click")
		zoom_in_pressed.emit())

	for btn in [_build_btn, _walls_btn, _floor_btn, _anchor_btn, _recenter_btn, _zoom_out_btn, _zoom_in_btn]:
		_row.add_child(btn)

	_connect_locale()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_fit_top_margin):
		get_viewport().size_changed.connect(_fit_top_margin)
	_fit_top_margin()
	_apply_visibility()
	_refresh_labels()


func _fit_top_margin() -> void:
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var short_land := CozyTheme.short_landscape_for(vp)
	var safe := SheetControls.safe_area_insets(vp)
	offset_top = (76.0 if short_land else 84.0) + float(safe.get("top", 0.0))
	offset_right = -(10.0 + float(safe.get("right", 0.0)))
	var btn_min := COMPACT_TOUCH_MIN if SheetControls.is_touch_compact(vp) else TOUCH_MIN
	for btn in [_build_btn, _walls_btn, _floor_btn, _anchor_btn, _recenter_btn, _zoom_out_btn, _zoom_in_btn]:
		if is_instance_valid(btn):
			btn.custom_minimum_size = btn_min


func _exit_tree() -> void:
	if _locale_connected and LocaleService.current != null:
		if LocaleService.current.changed.is_connected(_refresh_labels):
			LocaleService.current.changed.disconnect(_refresh_labels)
	_locale_connected = false


func _connect_locale() -> void:
	if _locale_connected or LocaleService.current == null:
		return
	if not LocaleService.current.changed.is_connected(_refresh_labels):
		LocaleService.current.changed.connect(_refresh_labels)
	_locale_connected = true


func set_location_mode(loc_id: StringName, is_market: bool) -> void:
	_loc_id = loc_id
	_is_market = is_market
	_apply_visibility()
	_refresh_labels()


func set_anchor_state(anchor: StringName) -> void:
	_anchor = anchor
	_refresh_labels()


func set_walls_mode(mode: String) -> void:
	if mode == "full" or mode == "cut":
		_walls_mode = mode
	else:
		_walls_mode = "auto"
	_refresh_labels()


func set_floor_lower(lower: bool) -> void:
	_floor_lower = lower
	_refresh_labels()


func set_build_active(active: bool) -> void:
	_build_active = active
	if is_instance_valid(_build_btn):
		_build_btn.theme_type_variation = "PrimaryButton" if _build_active else "QuietButton"
	_refresh_labels()


func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed
	visible = not _suppressed


func _apply_visibility() -> void:
	if not _configured:
		return
	if is_instance_valid(_walls_btn):
		_walls_btn.visible = not _is_market
	if is_instance_valid(_floor_btn):
		_floor_btn.visible = (not _is_market) and (_loc_id == &"rooftop" or _loc_id == &"apartments")
	if is_instance_valid(_build_btn):
		_build_btn.icon = CozyTheme.icon_texture("bag" if _is_market else "decor")
	visible = not _suppressed


func _refresh_labels() -> void:
	if not _configured:
		return
	var rtl := _is_rtl()
	layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	if is_instance_valid(_build_btn):
		if _is_market:
			_build_btn.text = _loc("camera_hud.shop", "سوق" if rtl else "Shop")
			_build_btn.tooltip_text = _loc("camera_hud.shop_tip", "سوق الأثاث والدهانات" if rtl else "Furniture and paint shop")
		else:
			_build_btn.text = _loc("camera_hud.build", "فرش" if rtl else "Build")
			_build_btn.tooltip_text = _loc("camera_hud.build_tip", "فرش وديكور" if rtl else "Build and decorate")
	if is_instance_valid(_walls_btn):
		match _walls_mode:
			"full":
				_walls_btn.text = _loc("camera_hud.walls_full", "كامل" if rtl else "Full")
			"cut":
				_walls_btn.text = _loc("camera_hud.walls_cut", "مقطوع" if rtl else "Cut")
			_:
				_walls_btn.text = _loc("camera_hud.walls_auto", "تلقائي" if rtl else "Auto")
		_walls_btn.tooltip_text = _loc("camera_hud.walls_tip", "إظهار الجدران" if rtl else "Wall cutaway")
	if is_instance_valid(_floor_btn):
		if _floor_lower:
			_floor_btn.text = _loc("camera_hud.floor_apt", "الشقة" if rtl else "Apt")
		else:
			_floor_btn.text = _loc("camera_hud.floor_roof", "السطح" if rtl else "Roof")
		_floor_btn.tooltip_text = _loc("camera_hud.floor_tip", "تبديل الدور" if rtl else "Switch floor")
	if is_instance_valid(_anchor_btn):
		match _anchor:
			&"front":
				_anchor_btn.text = _loc("camera_hud.anchor_front", "واجهة" if rtl else "Front")
			&"build_top":
				_anchor_btn.text = _loc("camera_hud.anchor_top", "فوق" if rtl else "Top")
			_:
				_anchor_btn.text = _loc("camera_hud.anchor_iso", "زاوية" if rtl else "Iso")
		_anchor_btn.tooltip_text = _loc("camera_hud.anchor_tip", "زاوية الكاميرا" if rtl else "Camera angle")
	if is_instance_valid(_recenter_btn):
		_recenter_btn.tooltip_text = _loc("camera_hud.recenter", "توسيط" if rtl else "Center")
	if is_instance_valid(_zoom_out_btn):
		_zoom_out_btn.tooltip_text = _loc("camera_hud.zoom_out", "تصغير" if rtl else "Zoom out")
	if is_instance_valid(_zoom_in_btn):
		_zoom_in_btn.tooltip_text = _loc("camera_hud.zoom_in", "تكبير" if rtl else "Zoom in")


func _make_button(icon_key: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = "QuietButton"
	btn.custom_minimum_size = TOUCH_MIN
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	btn.text_direction = Control.TEXT_DIRECTION_AUTO
	btn.clip_text = false
	btn.focus_mode = Control.FOCUS_ALL
	btn.icon = CozyTheme.icon_texture(icon_key)
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", ICON_SIZE)
	btn.add_theme_constant_override("h_separation", 4)
	btn.pressed.connect(callback)
	UiJuice.attach_button(btn, &"default")
	return btn


func _make_icon_button(callback: Callable) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = "QuietButton"
	btn.custom_minimum_size = TOUCH_MIN
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.focus_mode = Control.FOCUS_ALL
	btn.pressed.connect(callback)
	UiJuice.attach_button(btn, &"default")
	return btn


func _make_glyph_button(glyph: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = "QuietButton"
	btn.text = glyph
	btn.custom_minimum_size = TOUCH_MIN
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	btn.text_direction = Control.TEXT_DIRECTION_LTR
	btn.layout_direction = Control.LAYOUT_DIRECTION_LTR
	btn.set_meta("pin_ltr", true)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_override("font", CozyTheme.mono_font())
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(callback)
	UiJuice.attach_button(btn, &"default")
	return btn


func _is_rtl() -> bool:
	return LocaleService.current.rtl() if LocaleService.current != null else true


func _loc(id: String, fallback: String) -> String:
	return UiText.localized(id, {}, fallback)
