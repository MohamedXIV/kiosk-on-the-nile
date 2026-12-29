class_name SheetControls
extends RefCounted
## Native Stitch tactile presentation builders. Services remain the only owners of gameplay state.

# ---------------------------------------------------------------------------
# Lightweight Zero-Shader Stitch Backdrops & Accents (static _draw, zero allocs)
# ---------------------------------------------------------------------------
class DuskDotGrid extends Control:
	## 16x16 subtle cream dot-matrix pattern for Deep Corniche Dusk boards.
	var dot_spacing: float = 16.0
	var dot_radius: float = 1.15
	var dot_color: Color = Color(0.992, 0.957, 0.863, 0.06)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0 or dot_spacing < 4.0:
			return
		var y := dot_spacing * 0.5
		while y < size.y:
			var x := dot_spacing * 0.5
			while x < size.x:
				draw_circle(Vector2(x, y), dot_radius, dot_color)
				x += dot_spacing
			y += dot_spacing


class PapyrusRuledLines extends Control:
	## 28px horizontal notebook ruling for Warm Papyrus ledgers & Kashkool pages.
	var line_spacing: float = 28.0
	var line_color: Color = Color(0.125, 0.106, 0.047, 0.06)
	var show_margin_rule: bool = false
	var margin_color: Color = Color(0.655, 0.224, 0.114, 0.14)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if size.x <= 0.0 or size.y <= 0.0 or line_spacing < 8.0:
			return
		var y := line_spacing
		while y < size.y:
			draw_line(Vector2(0.0, y), Vector2(size.x, y), line_color, 1.0)
			y += line_spacing
		if show_margin_rule and size.x > 64.0:
			var mx := size.x - 28.0 if is_layout_rtl() else 28.0
			draw_line(Vector2(mx, 0.0), Vector2(mx, size.y), margin_color, 1.5)


class BrassRivets extends Control:
	## 8x8 Amber Lantern corner brass rivets pinned into top corners of headers/frames.
	var inset: float = 8.0
	var radius: float = 4.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if size.x < inset * 2.0 + radius * 4.0 or size.y < inset + radius * 2.0:
			return
		for cx in [inset, size.x - inset]:
			var center := Vector2(cx, inset)
			draw_circle(center, radius, CozyTheme.ESPRESSO_INK)
			draw_circle(center, radius - 1.25, CozyTheme.AMBER)
			draw_circle(center + Vector2(-1.0, -1.0), 1.0, CozyTheme.IVORY)


static func dusk_dot_grid() -> DuskDotGrid:
	return DuskDotGrid.new()

static func papyrus_ruled_lines(show_margin: bool = false) -> PapyrusRuledLines:
	var lines := PapyrusRuledLines.new()
	lines.show_margin_rule = show_margin
	return lines

static func brass_rivets() -> BrassRivets:
	return BrassRivets.new()

# ---------------------------------------------------------------------------
# Responsive Touch & Display Safe-Area Helpers
# ---------------------------------------------------------------------------
static func is_touch_compact(viewport_size: Vector2 = Vector2.ZERO) -> bool:
	if OS.has_feature("mobile"):
		return true
	if viewport_size != Vector2.ZERO and (CozyTheme.compact_for(viewport_size) or CozyTheme.short_landscape_for(viewport_size)):
		return true
	return DisplayServer.is_touchscreen_available() and viewport_size != Vector2.ZERO and viewport_size.y < 600.0

static func min_touch_height(viewport_size: Vector2 = Vector2.ZERO) -> float:
	return 48.0 if is_touch_compact(viewport_size) else 44.0

static func safe_area_insets(viewport_size: Vector2) -> Dictionary:
	var zero := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if DisplayServer.get_name() == "headless" or not OS.has_feature("mobile") or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return zero
	var screen_size := DisplayServer.screen_get_size()
	if screen_size.x <= 0 or screen_size.y <= 0:
		return zero
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return zero
	var sx := viewport_size.x / float(screen_size.x)
	var sy := viewport_size.y / float(screen_size.y)
	var max_x := viewport_size.x * 0.12
	var max_y := viewport_size.y * 0.10
	return {
		"left": clampf(float(safe.position.x) * sx, 0.0, max_x),
		"top": clampf(float(safe.position.y) * sy, 0.0, max_y),
		"right": clampf(float(screen_size.x - safe.end.x) * sx, 0.0, max_x),
		"bottom": clampf(float(screen_size.y - safe.end.y) * sy, 0.0, max_y),
	}

# ---------------------------------------------------------------------------
# Reusable Stitch Chrome: App-Shell Top Bar & Nile Ledger Header Band
# ---------------------------------------------------------------------------
static func nile_ledger_band(title_text: String, badge_text: String = "") -> PanelContainer:
	var band := PanelContainer.new()
	band.name = "NileLedgerBand"
	band.theme_type_variation = "NileHeaderBand"
	band.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	band.add_child(row)

	var title_lbl := UiText.label(title_text)
	title_lbl.name = "TitleLabel"
	title_lbl.add_theme_font_override("font", CozyTheme.display_font())
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_lbl)

	var badge_lbl := UiText.label(badge_text)
	badge_lbl.name = "BadgeLabel"
	badge_lbl.theme_type_variation = "AmberBadge"
	badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_lbl.visible = not badge_text.is_empty()
	row.add_child(badge_lbl)

	band.set_meta("title_label", title_lbl)
	band.set_meta("badge_label", badge_lbl)
	return band

static func _bind_or_set_label(lbl: Label, ref_or_text: String) -> void:
	if ref_or_text.is_empty():
		lbl.text = ""
		return
	var in_catalog: bool = LocaleService.current != null and (
		bool(LocaleService.current._catalogs.get(LocaleService.current.locale, {}).has(ref_or_text))
		or bool(LocaleService.current._catalogs.get("ar_EG", {}).has(ref_or_text))
	)
	if ref_or_text.begins_with("ui.") or in_catalog:
		UiText.bind_control(lbl, ref_or_text)
	else:
		lbl.text = ref_or_text

static func app_header(title_ref: String, subtitle_ref: String, on_back: Callable, show_wallet: bool = true) -> PanelContainer:
	## Shared Stitch Dusk Top Bar with 8x8 brass rivets, Terracotta Back button
	## (hiding [Esc] keycap on touch/mobile), title, skewed amber date pill, and wallet pill.
	var bar := PanelContainer.new()
	bar.name = "AppHeader"
	bar.theme_type_variation = "DuskBar"
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var rivets := brass_rivets()
	rivets.name = "BrassRivets"
	bar.add_child(rivets)

	var row := HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", 10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(row)

	var hide_keycaps := is_touch_compact()
	var back_label := UiText.localized("ui.back", {}, "رجوع")
	var back_btn := UiText.button(back_label if hide_keycaps else "[Esc] " + back_label, on_back)
	back_btn.name = "BackButton"
	back_btn.custom_minimum_size = Vector2(88, 48)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	danger(back_btn)
	row.add_child(back_btn)

	var title_box := VBoxContainer.new()
	title_box.name = "TitleBox"
	title_box.add_theme_constant_override("separation", 2)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title_box)

	var title_top := HBoxContainer.new()
	title_top.add_theme_constant_override("separation", 8)
	title_box.add_child(title_top)

	var title_lbl := UiText.label()
	title_lbl.name = "TitleLabel"
	title_lbl.theme_type_variation = "DuskHeading"
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bind_or_set_label(title_lbl, title_ref)
	title_top.add_child(title_lbl)

	var date_pill := UiText.label()
	date_pill.name = "DatePill"
	date_pill.theme_type_variation = "AmberBadge"
	date_pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	date_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	date_pill.visible = false
	title_top.add_child(date_pill)

	var subtitle_lbl := UiText.label()
	subtitle_lbl.name = "SubtitleLabel"
	subtitle_lbl.theme_type_variation = "DuskMuted"
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_or_set_label(subtitle_lbl, subtitle_ref)
	subtitle_lbl.visible = not subtitle_ref.is_empty()
	title_box.add_child(subtitle_lbl)

	var actions_row := HBoxContainer.new()
	actions_row.name = "ActionsRow"
	actions_row.add_theme_constant_override("separation", 8)
	actions_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(actions_row)

	var wallet_pill := PanelContainer.new()
	wallet_pill.name = "WalletPill"
	wallet_pill.theme_type_variation = "WalletPill"
	wallet_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_pill.visible = show_wallet
	row.add_child(wallet_pill)

	var wallet_row := HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 6)
	wallet_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wallet_row.set_meta("pin_ltr", true)
	wallet_pill.add_child(wallet_row)

	var coin_icon := CozyTheme.pixel_icon("money", 20.0)
	wallet_row.add_child(coin_icon)

	var wallet_lbl := UiText.label("0.00")
	wallet_lbl.name = "WalletLabel"
	wallet_lbl.theme_type_variation = "DuskMonoLabel"
	wallet_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	wallet_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	wallet_lbl.set_meta("pin_ltr", true)
	wallet_row.add_child(wallet_lbl)

	bar.set_meta("back_button", back_btn)
	bar.set_meta("title_label", title_lbl)
	bar.set_meta("subtitle_label", subtitle_lbl)
	bar.set_meta("date_pill", date_pill)
	bar.set_meta("actions_row", actions_row)
	bar.set_meta("wallet_pill", wallet_pill)
	bar.set_meta("wallet_label", wallet_lbl)
	return bar

# ---------------------------------------------------------------------------
# Core Sheet & Control Builders (preserved API + UiJuice integration)
# ---------------------------------------------------------------------------
static func label(value: String = "") -> Label:
	var control := UiText.label(value)
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return control

static func badge_label(value: String, size_px: int = 13) -> Label:
	var control := Label.new()
	control.text = value
	control.text_direction = Control.TEXT_DIRECTION_AUTO
	control.autowrap_mode = TextServer.AUTOWRAP_OFF
	control.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.add_theme_font_override("font", CozyTheme.display_font())
	control.add_theme_font_size_override("font_size", size_px)
	control.add_theme_color_override("font_color", CozyTheme.INK)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control

static func button(value: String, action: Callable) -> Button:
	var control := UiText.button(value, action)
	control.focus_mode = Control.FOCUS_ALL
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.custom_minimum_size.x = 120
	control.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiText.attach_juice(control, &"default")
	return control

static func clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func card(parent: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Card"
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.theme_type_variation = "ContentStack"
	panel.add_child(column)
	return column

static func scroll(column: VBoxContainer) -> ScrollContainer:
	var control := ScrollContainer.new()
	control.follow_focus = true
	control.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.theme_type_variation = "ScrollStack"
	control.add_child(column)
	return control

static func banner(parent: VBoxContainer, icon_key: String, kind: String) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = kind
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.theme_type_variation = "BannerRow"
	panel.add_child(row)
	var art := TextureRect.new()
	art.texture = CozyTheme.icon_texture(icon_key)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(36, 36)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	return row

static func header(parent: VBoxContainer, heading: Label, text: UiText, close: Callable, icon_key: String = "", banner_kind: String = "") -> void:
	var row: HBoxContainer
	if not banner_kind.is_empty() and not icon_key.is_empty():
		row = banner(parent, icon_key, banner_kind)
	else:
		row = HBoxContainer.new()
		parent.add_child(row)
	title(heading)
	if not banner_kind.is_empty():
		heading.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	var close_button := text.key_button("close", close)
	close_button.custom_minimum_size.x = 96
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.theme_type_variation = "DangerButton" if not banner_kind.is_empty() else "QuietButton"
	close_button.focus_mode = Control.FOCUS_ALL
	UiText.attach_juice(close_button, &"danger" if not banner_kind.is_empty() else &"default")
	row.add_child(close_button)

static func key_button(text: UiText, key: String, action: Callable) -> Button:
	var control := text.key_button(key, action)
	control.focus_mode = Control.FOCUS_ALL
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return control

static func title(control: Label) -> void:
	control.theme_type_variation = "Heading"
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func muted(control: Label) -> void:
	control.theme_type_variation = "Muted"

static func primary(control: Button) -> void:
	control.theme_type_variation = "PrimaryButton"
	UiText.attach_juice(control, &"primary")

static func danger(control: Button) -> void:
	control.theme_type_variation = "DangerButton"
	UiText.attach_juice(control, &"danger")

static func nile(control: Button) -> void:
	control.theme_type_variation = "NileButton"
	UiText.attach_juice(control, &"primary")

static func shell(panel: Control, width: float = 1100, top: float = 92, bottom: float = 14) -> void:
	panel.theme_type_variation = "Sheet"
	panel.set_meta("sheet_width", width)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var reference: WeakRef = weakref(panel)
	var queue_fit := func(): _queue_sheet_fit(reference, width, top, bottom)
	panel.get_viewport().size_changed.connect(queue_fit)
	panel.minimum_size_changed.connect(queue_fit)
	panel.visibility_changed.connect(queue_fit)
	queue_fit.call()

static func dialog(panel: Control, max_width: float = 560, min_height: float = 180) -> void:
	panel.theme_type_variation = "CompactDialog"
	panel.set_meta("sheet_width", max_width)
	panel.set_meta("compact_dialog", true)
	panel.set_meta("dialog_min_height", min_height)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var reference: WeakRef = weakref(panel)
	var queue_fit := func(): _queue_sheet_fit(reference, max_width, 92, 16)
	panel.get_viewport().size_changed.connect(queue_fit)
	panel.minimum_size_changed.connect(queue_fit)
	panel.visibility_changed.connect(queue_fit)
	queue_fit.call()

static func _queue_sheet_fit(reference: WeakRef, width: float, top: float, bottom: float) -> void:
	var panel: Control = reference.get_ref()
	if not is_instance_valid(panel) or not panel.is_inside_tree() or panel.get_meta("sheet_fit_pending", false):
		return
	panel.set_meta("sheet_fit_pending", true)
	_fit_sheet.call_deferred(reference, width, top, bottom)

static func _fit_sheet(reference: WeakRef, width: float, top: float, bottom: float) -> void:
	var panel: Control = reference.get_ref()
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	panel.set_meta("sheet_fit_pending", false)
	var extent := panel.get_viewport_rect().size
	if panel.get_meta("gameplay_overlay", false):
		var gameplay_theme := CozyTheme.for_gameplay(extent)
		if panel.theme != gameplay_theme:
			panel.theme = gameplay_theme
		var envelope := gameplay_rect(extent)
		panel.position = envelope.position
		panel.size = envelope.size
		return
	var compact := CozyTheme.compact_for(extent)
	var desired_theme := CozyTheme.for_viewport(extent)
	if panel.theme != desired_theme:
		panel.theme = desired_theme
	var safe := safe_area_insets(extent)
	var margin := 8.0 if compact else 16.0
	var pad_left := maxf(margin, float(safe.get("left", 0.0)))
	var pad_right := maxf(margin, float(safe.get("right", 0.0)))
	var pad_top := float(safe.get("top", 0.0))
	var pad_bottom := float(safe.get("bottom", 0.0))
	var available := minf(width, maxf(120.0, extent.x - pad_left - pad_right))
	var x_pos := pad_left + maxf(0.0, (extent.x - pad_left - pad_right - available) * 0.5)
	if panel.get_meta("compact_dialog", false):
		var top_cap := maxf(pad_top + 8.0, CozyTheme.COMPACT_HUD_CLEARANCE if compact else 92.0)
		var max_h := maxf(140.0, extent.y - top_cap - maxf(16.0, pad_bottom + 8.0))
		var natural_h := panel.get_combined_minimum_size().y
		var min_h := float(panel.get_meta("dialog_min_height", 180.0))
		var h := clampf(natural_h, minf(min_h, max_h), max_h)
		panel.position = Vector2(x_pos, top_cap + (max_h - h) * 0.5)
		panel.size = Vector2(available, h)
		return
	var inset := maxf(pad_top + 8.0, minf(top, CozyTheme.COMPACT_HUD_CLEARANCE) if compact else minf(top, extent.y * 0.18))
	var lower_margin := maxf(pad_bottom + 6.0, minf(bottom, 10.0) if compact else bottom)
	panel.position = Vector2(x_pos, inset)
	panel.size = Vector2(available, maxf(120.0, extent.y - inset - lower_margin))

static func columns(parent: Control, collapse_width: float = 760) -> BoxContainer:
	var row := BoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	row.resized.connect(func(): row.vertical = row.size.x < collapse_width)
	return row

static func focus_first(root: Control) -> void:
	if not root.is_visible_in_tree():
		return
	for child in root.get_children():
		if child is Control and child.is_visible_in_tree():
			if child.focus_mode == Control.FOCUS_ALL and not child is ScrollContainer and not (child is BaseButton and child.disabled):
				child.grab_focus()
				return
			focus_first(child)
			var owner := root.get_viewport().gui_get_focus_owner()
			if owner != null and root.is_ancestor_of(owner):
				return

# Both core interactions use this area budget, including their frame and header.
# Leave a small rounding/layout allowance; 25% is the acceptance ceiling.
const GAMEPLAY_AREA_LIMIT := 0.25
const GAMEPLAY_AREA_TARGET := 0.24
const GAMEPLAY_EDGE := 8.0
const GAMEPLAY_MAX_WIDTH := 760.0
const GAMEPLAY_MAX_HEIGHT := 220.0

static func gameplay_rect(extent: Vector2, top_clearance: float = 0.0) -> Rect2:
	var width_ratio := 0.54 if CozyTheme.short_landscape_for(extent) else 0.70 if CozyTheme.compact_for(extent) else 0.80
	var width := floorf(maxf(1.0, minf(GAMEPLAY_MAX_WIDTH, minf(extent.x - GAMEPLAY_EDGE * 2, extent.x * width_ratio))))
	var available_height := maxf(1.0, extent.y - top_clearance - GAMEPLAY_EDGE)
	var height := floorf(minf(GAMEPLAY_MAX_HEIGHT, minf(available_height, extent.x * extent.y * GAMEPLAY_AREA_TARGET / width)))
	return Rect2(Vector2(floorf((extent.x - width) * 0.5), extent.y - height - GAMEPLAY_EDGE), Vector2(width, height))

static func gameplay_area_ratio(rect: Rect2, extent: Vector2) -> float:
	return rect.size.x * rect.size.y / maxf(1.0, extent.x * extent.y)
