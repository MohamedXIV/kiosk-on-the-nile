class_name BuildFloatingBar
extends PanelContainer
## Warm Cairo world-anchored floating action pill positioned above the active
## build piece in 3D Build Mode. Compact >=44px touch targets for mobile first.

signal rotate_pressed
signal confirm_pressed
signal store_pressed
signal cancel_pressed

const MARGIN_PX := 8.0
const ANCHOR_GAP_PX := 46.0
const DOCK_GAP_PX := 8.0

static var _rotate_icon_cache: Texture2D

var _title_lbl: Label
var _badge_panel: PanelContainer
var _badge_lbl: Label
var _rotate_btn: Button
var _confirm_btn: Button
var _store_btn: Button
var _cancel_btn: Button
var _configured: bool = false


func configure() -> void:
	if _configured:
		return
	_configured = true
	theme = CozyTheme.make_compact()
	theme_type_variation = "Sheet"
	mouse_filter = Control.MOUSE_FILTER_STOP
	top_level = true
	z_index = 40

	var root_sb := CozyTheme.box(Color("#f7ebd4"), Color("#8e6b46"), 14, 6, true)
	root_sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", root_sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hbox)

	# Piece title + semantic status/price badge
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(info)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	_title_lbl.add_theme_font_size_override("font_size", 13)
	_title_lbl.add_theme_color_override("font_color", CozyTheme.INK)
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(_title_lbl)

	_badge_panel = PanelContainer.new()
	_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_lbl = Label.new()
	_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_badge_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	_badge_lbl.add_theme_font_size_override("font_size", 12)
	_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_panel.add_child(_badge_lbl)
	info.add_child(_badge_panel)

	# Action buttons (all >= 44x44 touch targets)
	_rotate_btn = _make_action_btn(_rotate_icon_texture(), "ui3d.bar_rotate", "لف", "Rotate", "Button", func(): rotate_pressed.emit())
	hbox.add_child(_rotate_btn)

	_confirm_btn = _make_action_btn(CozyTheme.icon_texture("check"), "ui3d.bar_confirm", "تثبيت", "Place", "PrimaryButton", func(): confirm_pressed.emit())
	hbox.add_child(_confirm_btn)

	_store_btn = _make_action_btn(CozyTheme.icon_texture("bag"), "ui3d.bar_store", "تخزين", "Store", "Button", func(): store_pressed.emit())
	hbox.add_child(_store_btn)

	_cancel_btn = _make_action_btn(CozyTheme.icon_texture("close"), "ui3d.bar_cancel", "إلغاء", "Cancel", "DangerButton", func(): cancel_pressed.emit())
	hbox.add_child(_cancel_btn)

	if LocaleService.current != null and not LocaleService.current.changed.is_connected(_refresh_locale):
		LocaleService.current.changed.connect(_refresh_locale)
	_refresh_locale()
	_apply_badge_tone(&"ok")
	hide()


func present_piece(title: String, badge_text: String, badge_tone: StringName, can_confirm: bool, can_store: bool, can_rotate: bool) -> void:
	if not _configured:
		configure()
	_title_lbl.text = title
	_title_lbl.visible = not title.is_empty()
	_badge_lbl.text = badge_text
	_badge_panel.visible = not badge_text.is_empty()
	_apply_badge_tone(badge_tone)

	_confirm_btn.disabled = not can_confirm
	_store_btn.visible = can_store
	_store_btn.disabled = not can_store
	_rotate_btn.disabled = not can_rotate

	reset_size()
	show()


func clear_piece() -> void:
	hide()


func set_screen_anchor(screen_pos: Vector2, dock_top_y: float) -> void:
	if not visible:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var bar_size := get_combined_minimum_size()
	if size.x > bar_size.x:
		bar_size.x = size.x
	if size.y > bar_size.y:
		bar_size.y = size.y
	var max_x := maxf(MARGIN_PX, vp.x - bar_size.x - MARGIN_PX)
	var max_y := maxf(MARGIN_PX, minf(vp.y, dock_top_y) - bar_size.y - DOCK_GAP_PX)
	var target_x := clampf(screen_pos.x - bar_size.x * 0.5, MARGIN_PX, max_x)
	var short_land := CozyTheme.short_landscape_for(vp)
	# Keep clear of the top StatusStrip and right-side CameraHudBar strip
	var base_min_y := 74.0 if short_land else 80.0
	var right_hud_clear_y := 134.0 if short_land else 142.0
	var overlaps_right_hud := (target_x + bar_size.x) > (vp.x - 420.0)
	var min_top_y := minf(right_hud_clear_y if overlaps_right_hud else base_min_y, max_y)
	var target_y := clampf(screen_pos.y - bar_size.y - ANCHOR_GAP_PX, min_top_y, max_y)
	position = Vector2(target_x, target_y)


func _make_action_btn(icon_tex: Texture2D, loc_key: String, ar_fallback: String, en_fallback: String, variation: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = variation
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(48, 44)
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.icon = icon_tex
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("icon_max_width", 20)
	btn.add_theme_constant_override("h_separation", 4)
	btn.add_theme_font_size_override("font_size", 12)
	btn.set_meta(&"loc_key", loc_key)
	btn.set_meta(&"ar_fb", ar_fallback)
	btn.set_meta(&"en_fb", en_fallback)
	btn.pressed.connect(callback)
	return btn


func _apply_badge_tone(tone: StringName) -> void:
	var bg := Color("#dcecd8")
	var border := Color("#4f8d63")
	var ink := Color("#234b31")
	match tone:
		&"warn":
			bg = Color("#f6dfd9")
			border = Color("#b84b3e")
			ink = Color("#74281f")
		&"gold":
			bg = Color("#f8ecc4")
			border = Color("#c89836")
			ink = Color("#614311")
		&"price":
			bg = Color("#efe1c6")
			border = Color("#9b7445")
			ink = Color("#593a1a")
	var sb := CozyTheme.box(bg, border, 8, 6)
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_badge_panel.add_theme_stylebox_override("panel", sb)
	_badge_lbl.add_theme_color_override("font_color", ink)


func _refresh_locale() -> void:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	for btn in [_rotate_btn, _confirm_btn, _store_btn, _cancel_btn]:
		if not is_instance_valid(btn):
			continue
		var loc_key := str(btn.get_meta(&"loc_key", ""))
		var fb := str(btn.get_meta(&"ar_fb" if rtl else &"en_fb", ""))
		btn.text = UiText.localized(loc_key, {}, fb)
		btn.tooltip_text = btn.text


static func _rotate_icon_texture() -> Texture2D:
	if _rotate_icon_cache != null:
		return _rotate_icon_cache
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 48 48'>" \
		+ "<path d='M36 22a13 13 0 1 1-4.5-9.8' fill='none' stroke='#543c2b' stroke-width='4.2' stroke-linecap='round'/>" \
		+ "<path d='M25 8l8 5-7 6' fill='none' stroke='#543c2b' stroke-width='4.2' stroke-linecap='round' stroke-linejoin='round'/>" \
		+ "</svg>"
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) == OK:
		_rotate_icon_cache = ImageTexture.create_from_image(img)
	else:
		_rotate_icon_cache = CozyTheme.icon_texture("arrow_swap")
	return _rotate_icon_cache
