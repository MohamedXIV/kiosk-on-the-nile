class_name MenuPanel
extends PanelContainer
## Stitch Menu Board (Screen 6):
## Shared App-Shell Top Bar, category filter pills, responsive 3+5+4 (desktop) -> 6+6 (mobile) board,
## Papyrus active menu strip + Dusk dish icon grid + Papyrus Price & Variant Inspector with 48x48 steppers.

const CATEGORIES := ["all", "food", "drink", "addition"]
const ADDITION_ICON_MAP := {
	"chili": "chili_sauce",
	"cheese": "cheese",
	"tahini": "tahini",
	"pickles": "pickles",
}

var _session: GameSession
var _text: UiText
var _rows := VBoxContainer.new()
var _heading := SheetControls.label()
var _feedback := SheetControls.label()
var _scroll: ScrollContainer
var _draft_prices: Dictionary = {}

# Stitch board layout & state
var _header_bar: PanelContainer
var _date_pill: Label
var _wallet_label: Label
var _subtitle_label: Label
var _cat_bar: HFlowContainer
var _zero_note: Label
var _board_row: HBoxContainer
var _active_strip_panel: PanelContainer
var _active_strip_band: PanelContainer
var _active_list := VBoxContainer.new()
var _grid_panel: PanelContainer
var _grid_flow := HFlowContainer.new()
var _inspector_panel: PanelContainer
var _inspector_band: PanelContainer
var _inspector_art: ItemGlyph
var _inspector_art_frame: PanelContainer
var _inspector_meta: Label

var _active_category: String = "all"
var _selected_kind: String = "food"
var _selected_id: String = ""


func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.shell(self, 1120, 92, 12)
	theme_type_variation = "MenuBoard"

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	# Shared Stitch App-Shell Top Bar
	_header_bar = SheetControls.app_header("", "", hide, true)
	column.add_child(_header_bar)
	_heading = _header_bar.get_meta("title_label") as Label
	UiText.bind_control(_heading, "menu.title")
	_subtitle_label = _header_bar.get_meta("subtitle_label") as Label
	UiText.bind_control(_subtitle_label, "menu.price_hint")
	_subtitle_label.visible = true
	_date_pill = _header_bar.get_meta("date_pill") as Label
	_wallet_label = _header_bar.get_meta("wallet_label") as Label
	var back_btn := _header_bar.get_meta("back_button") as Button
	if is_instance_valid(back_btn):
		back_btn.custom_minimum_size = Vector2(82, 44)

	# Category filter pills + truthful zero-price badge
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	column.add_child(filter_row)

	_cat_bar = HFlowContainer.new()
	_cat_bar.add_theme_constant_override("h_separation", 6)
	_cat_bar.add_theme_constant_override("v_separation", 4)
	_cat_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(_cat_bar)

	_zero_note = UiText.label("")
	_zero_note.theme_type_variation = "AmberBadge"
	_zero_note.add_theme_font_size_override("font_size", 11)
	_zero_note.autowrap_mode = TextServer.AUTOWRAP_OFF
	_zero_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	filter_row.add_child(_zero_note)

	# Responsive Menu Board: 3+5+4 on Desktop (>=920px) -> 6+6 on Compact/Mobile (<920px)
	_board_row = HBoxContainer.new()
	_board_row.add_theme_constant_override("separation", 8)
	_board_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_board_row)

	# Column 1 (3 cols on desktop): Warm Papyrus "منيو النهارده" active strip
	_active_strip_panel = PanelContainer.new()
	_active_strip_panel.theme_type_variation = "RecipePaper"
	_active_strip_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_strip_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_active_strip_panel.size_flags_stretch_ratio = 3.0
	_board_row.add_child(_active_strip_panel)
	_active_strip_panel.add_child(SheetControls.papyrus_ruled_lines(false))

	var active_outer := VBoxContainer.new()
	active_outer.add_theme_constant_override("separation", 6)
	active_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_active_strip_panel.add_child(active_outer)

	_active_strip_band = SheetControls.nile_ledger_band("")
	active_outer.add_child(_active_strip_band)

	var active_scroll := SheetControls.scroll(_active_list)
	active_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	active_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	active_outer.add_child(active_scroll)

	# Column 2 (5 cols desktop / 6 cols mobile): Dusk dot-matrix icon dish grid
	_grid_panel = PanelContainer.new()
	_grid_panel.theme_type_variation = "StorageTray"
	_grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_panel.size_flags_stretch_ratio = 5.0
	_board_row.add_child(_grid_panel)
	_grid_panel.add_child(SheetControls.dusk_dot_grid())

	var grid_scroll := ScrollContainer.new()
	grid_scroll.follow_focus = true
	grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_panel.add_child(grid_scroll)

	_grid_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_flow.add_theme_constant_override("h_separation", 6)
	_grid_flow.add_theme_constant_override("v_separation", 6)
	grid_scroll.add_child(_grid_flow)

	# Column 3 (4 cols desktop / 6 cols mobile): Warm Papyrus Price & Variant Inspector
	_inspector_panel = PanelContainer.new()
	_inspector_panel.theme_type_variation = "ItemDetail"
	_inspector_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_panel.size_flags_stretch_ratio = 4.0
	_board_row.add_child(_inspector_panel)
	_inspector_panel.add_child(SheetControls.papyrus_ruled_lines(false))

	var insp_outer := VBoxContainer.new()
	insp_outer.add_theme_constant_override("separation", 6)
	insp_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_panel.add_child(insp_outer)

	_inspector_band = SheetControls.nile_ledger_band("")
	insp_outer.add_child(_inspector_band)

	var insp_top := HBoxContainer.new()
	insp_top.add_theme_constant_override("separation", 8)
	insp_outer.add_child(insp_top)

	_inspector_art_frame = PanelContainer.new()
	_inspector_art_frame.theme_type_variation = "PapyrusCard"
	_inspector_art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	insp_top.add_child(_inspector_art_frame)
	_inspector_art_frame.add_child(SheetControls.brass_rivets())

	_inspector_art = ItemGlyph.new()
	_inspector_art.custom_minimum_size = Vector2(52, 52)
	_inspector_art_frame.add_child(_inspector_art)

	_inspector_meta = SheetControls.label("")
	SheetControls.muted(_inspector_meta)
	_inspector_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_top.add_child(_inspector_meta)

	_scroll = SheetControls.scroll(_rows)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_outer.add_child(_scroll)

	_feedback.theme_type_variation = "MintBadge"
	column.add_child(_feedback)
	_feedback.hide()

	LocaleService.current.changed.connect(_render)
	resized.connect(_sync_responsive)
	get_viewport().size_changed.connect(_sync_responsive)
	_sync_responsive()
	hide()


func open() -> void:
	_render()
	show()


func _sync_responsive() -> void:
	var extent := get_viewport_rect().size
	var desktop := extent.x >= 920.0 and not CozyTheme.short_landscape_for(extent)
	var short_landscape := CozyTheme.short_landscape_for(extent)
	if is_instance_valid(_active_strip_panel):
		_active_strip_panel.visible = desktop
	if is_instance_valid(_grid_panel):
		_grid_panel.size_flags_stretch_ratio = 5.0 if desktop else 6.0
	if is_instance_valid(_inspector_panel):
		_inspector_panel.size_flags_stretch_ratio = 4.0 if desktop else 6.0
	if is_instance_valid(_zero_note):
		_zero_note.visible = extent.x >= 880.0 and not short_landscape
	if is_instance_valid(_date_pill):
		_date_pill.visible = extent.x >= 760.0 and not short_landscape
	if is_instance_valid(_subtitle_label):
		_subtitle_label.visible = not short_landscape and extent.x >= 680.0
	if is_instance_valid(_inspector_art_frame):
		_inspector_art_frame.visible = not short_landscape
	if is_instance_valid(_inspector_band):
		_inspector_band.visible = not short_landscape


func _food_category(food_id: String) -> String:
	var food_def := _session.cooking.foods.definition(StringName(food_id))
	var cat := str(food_def.get("category", "meal"))
	return "drink" if cat == "drink" else "food"


func _collect_catalog(state: Dictionary) -> Dictionary:
	var food_order: Array[String] = []
	var food_variants: Dictionary = {}
	for variant in state.prices:
		var v_str := str(variant)
		var food_id := v_str.get_slice("/", 0)
		if not food_variants.has(food_id):
			food_variants[food_id] = []
			food_order.append(food_id)
		food_variants[food_id].append(v_str)
	var additions: Array[String] = []
	for addition in state.addition_prices:
		additions.append(str(addition))
	return {"food_order": food_order, "food_variants": food_variants, "additions": additions}


func _entry_matches_category(kind: String, id: String) -> bool:
	if _active_category == "all":
		return true
	if _active_category == "addition":
		return kind == "addition"
	if kind != "food":
		return false
	return _food_category(id) == _active_category


func _configure_glyph(glyph: ItemGlyph, kind: String, id: String) -> void:
	if kind == "food":
		glyph.configure({"kind": "prepared", "food_id": id}, id)
	else:
		var def_id := str(ADDITION_ICON_MAP.get(id, id))
		glyph.configure(_session.items.definition(StringName(def_id)), def_id)


func _display_name(kind: String, id: String) -> String:
	if kind == "food":
		return UiText.localized("menu.food." + id, {}, OutingText.order(_session, StringName(id)))
	return UiText.localized("addition." + id, {}, id)


func _render() -> void:
	if _session == null:
		return
	_sync_responsive()
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var scroll_offset := _scroll.get_v_scroll_bar().value
	var focused := get_viewport().gui_get_focus_owner()
	var focus_key := str(focused.get_meta("price_focus", "")) if focused != null and is_ancestor_of(focused) else ""

	_heading.text = UiText.localized("menu.title", {}, "المنيو والأسعار" if rtl else "Menu and prices")
	_subtitle_label.text = UiText.localized("menu.price_hint", {}, "الأسعار بتتطبق على الطلبات الجديدة، والطلبات المقبولة بتفضل على سعرها." if rtl else "Prices apply to new orders. Accepted orders keep their quote.")
	_date_pill.text = ("يوم %d" % _session.clock.day) if rtl else ("Day %d" % _session.clock.day)
	_wallet_label.text = ("%.2f " % (_session.wallet.balance / 100.0)) + ("ج.م" if rtl else "EGP")
	_zero_note.text = UiText.localized("menu.zero_note", {}, "الصفر سعر معلن · الضيافة منفصلة" if rtl else "Zero is advertised · Hospitality is separate")

	var state := _session.menu.snapshot()
	var catalog := _collect_catalog(state)
	var food_order: Array = catalog["food_order"]
	var food_variants: Dictionary = catalog["food_variants"]
	var additions: Array = catalog["additions"]

	# Build visible entries according to category filter (always foods first so open() defaults to a food!)
	var entries: Array[Dictionary] = []
	for food_id in food_order:
		if _entry_matches_category("food", food_id):
			entries.append({"kind": "food", "id": food_id})
	for add_id in additions:
		if _entry_matches_category("addition", add_id):
			entries.append({"kind": "addition", "id": add_id})

	# Ensure valid selection (defaults to first food so _rows immediately holds food SpinBoxes!)
	var valid_sel := false
	for e in entries:
		if e["kind"] == _selected_kind and e["id"] == _selected_id:
			valid_sel = true
			break
	if not valid_sel and not entries.is_empty():
		_selected_kind = str(entries[0]["kind"])
		_selected_id = str(entries[0]["id"])

	# Render category filter pills
	_render_category_pills(food_order, additions)

	# Render Column 1: Warm Papyrus "منيو النهارده" active strip
	_render_active_strip(food_order, food_variants, state)

	# Render Column 2: Dusk Dish & Addition Icon Grid
	_render_dish_grid(entries, food_variants, state)

	# Render Column 3: Warm Papyrus Price & Variant Inspector (populates _rows!)
	_render_inspector(food_variants, state)

	_scroll.get_v_scroll_bar().set_deferred("value", scroll_offset)
	if not focus_key.is_empty():
		for control in _rows.find_children("*", "Control", true, false):
			if str(control.get_meta("price_focus", "")) == focus_key:
				control.call_deferred("grab_focus")
				break


func _render_category_pills(food_order: Array, additions: Array) -> void:
	SheetControls.clear(_cat_bar)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var counts := {"all": food_order.size() + additions.size(), "food": 0, "drink": 0, "addition": additions.size()}
	for fid in food_order:
		var fc := _food_category(str(fid))
		counts[fc] = int(counts.get(fc, 0)) + 1

	var labels := {
		"all": UiText.localized("menu.cat_all", {}, "الكل" if rtl else "All"),
		"food": UiText.localized("menu.cat_food", {}, "أكلات" if rtl else "Meals"),
		"drink": UiText.localized("menu.cat_drink", {}, "مشروبات" if rtl else "Drinks"),
		"addition": UiText.localized("menu.cat_addition", {}, "إضافات" if rtl else "Additions"),
	}
	var short_landscape := CozyTheme.short_landscape_for(get_viewport_rect().size)
	for cat in CATEGORIES:
		var title_txt := "%s (%d)" % [str(labels[cat]), int(counts[cat])]
		var btn := UiText.button(title_txt, func():
			_active_category = cat
			Soundscape.play_ui(&"ui_tab_paper")
			Haptics.light()
			_render())
		btn.custom_minimum_size = Vector2(72, 40 if short_landscape else 44)
		btn.autowrap_mode = TextServer.AUTOWRAP_OFF
		btn.theme_type_variation = "PrimaryButton" if _active_category == cat else "QuietButton"
		_cat_bar.add_child(btn)


func _render_active_strip(food_order: Array, food_variants: Dictionary, state: Dictionary) -> void:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var band_title := _active_strip_band.get_meta("title_label") as Label
	var band_badge := _active_strip_band.get_meta("badge_label") as Label
	if is_instance_valid(band_title):
		band_title.text = UiText.localized("menu.todays_menu", {}, "منيو النهارده" if rtl else "Today's Menu")
	if is_instance_valid(band_badge):
		band_badge.text = str(food_order.size())
		band_badge.visible = true

	SheetControls.clear(_active_list)
	for food_id in food_order:
		var fid := str(food_id)
		var variants: Array = food_variants.get(fid, [])
		var base_minor := int(state.prices[variants[0]]) if not variants.is_empty() else 0
		var is_sel := (_selected_kind == "food" and _selected_id == fid)

		var btn := UiText.button("", func():
			_selected_kind = "food"
			_selected_id = fid
			Soundscape.play_ui(&"ui_tap_wood")
			Haptics.light()
			_render())
		btn.custom_minimum_size = Vector2(0, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.theme_type_variation = "PrimaryButton" if is_sel else "Button"
		_active_list.add_child(btn)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.offset_top = 4
		row.offset_bottom = -6
		btn.add_child(row)

		var glyph := ItemGlyph.new()
		_configure_glyph(glyph, "food", fid)
		glyph.custom_minimum_size = Vector2(30, 30)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(glyph)

		var lbl := UiText.label(_display_name("food", fid))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_override("font", CozyTheme.display_font())
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

		var price_lbl := UiText.label("%.2f" % (float(base_minor) / 100.0))
		price_lbl.add_theme_font_override("font", CozyTheme.mono_font())
		price_lbl.add_theme_font_size_override("font_size", 12)
		price_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
		price_lbl.set_meta("pin_ltr", true)
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(price_lbl)


func _render_dish_grid(entries: Array[Dictionary], food_variants: Dictionary, state: Dictionary) -> void:
	SheetControls.clear(_grid_flow)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var compact := CozyTheme.compact_for(get_viewport_rect().size)
	var tile_w := 108.0 if compact else 128.0
	var tile_h := 132.0 if compact else 148.0

	for entry in entries:
		var kind := str(entry["kind"])
		var id := str(entry["id"])
		var is_sel := (_selected_kind == kind and _selected_id == id)
		var price_minor := 0
		if kind == "food":
			var variants: Array = food_variants.get(id, [])
			if not variants.is_empty():
				price_minor = int(state.prices[variants[0]])
		else:
			price_minor = int(state.addition_prices.get(id, 0))

		var tile := PanelContainer.new()
		tile.theme_type_variation = "SelectedItemSlot" if is_sel else "ItemSlot"
		tile.custom_minimum_size = Vector2(tile_w, tile_h)
		_grid_flow.add_child(tile)

		var btn := UiText.button("", func():
			_selected_kind = kind
			_selected_id = id
			Soundscape.play_ui(&"ui_tap_wood")
			Haptics.light()
			_render())
		btn.theme_type_variation = "PrimaryButton" if is_sel else "QuietButton"
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.clip_contents = true
		btn.custom_minimum_size = Vector2(tile_w - 10.0, tile_h - 10.0)
		tile.add_child(btn)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 2)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.offset_left = 6
		vbox.offset_right = -6
		vbox.offset_top = 6
		vbox.offset_bottom = -8
		btn.add_child(vbox)

		var chip := UiText.label(
			UiText.localized("menu.badge_active", {}, "نشط" if rtl else "Active") if kind == "food"
			else UiText.localized("menu.badge_addition", {}, "إضافة" if rtl else "Extra")
		)
		chip.theme_type_variation = "MintBadge" if kind == "food" else "AmberBadge"
		chip.add_theme_font_size_override("font_size", 10)
		chip.autowrap_mode = TextServer.AUTOWRAP_OFF
		chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(chip)

		var glyph := ItemGlyph.new()
		_configure_glyph(glyph, kind, id)
		glyph.custom_minimum_size = Vector2(32 if compact else 40, 32 if compact else 40)
		glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vbox.add_child(glyph)

		var name_lbl := UiText.label(_display_name(kind, id))
		name_lbl.add_theme_font_override("font", CozyTheme.display_font())
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK if is_sel else CozyTheme.DUSK_TEXT)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.set_meta("centered", true)
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(name_lbl)

		var price_lbl := UiText.label(("%.2f " % (float(price_minor) / 100.0)) + ("ج.م" if rtl else "EGP"))
		price_lbl.add_theme_font_override("font", CozyTheme.mono_font())
		price_lbl.add_theme_font_size_override("font_size", 11)
		price_lbl.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK if is_sel else CozyTheme.AMBER)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_lbl.set_meta("centered", true)
		price_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
		price_lbl.set_meta("pin_ltr", true)
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(price_lbl)


func _render_inspector(food_variants: Dictionary, state: Dictionary) -> void:
	SheetControls.clear(_rows)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var band_title := _inspector_band.get_meta("title_label") as Label
	var band_badge := _inspector_band.get_meta("badge_label") as Label

	if _selected_id.is_empty():
		if is_instance_valid(band_title):
			band_title.text = _heading.text
		if is_instance_valid(band_badge):
			band_badge.visible = false
		return

	var name_str := _display_name(_selected_kind, _selected_id)
	_configure_glyph(_inspector_art, _selected_kind, _selected_id)

	if is_instance_valid(band_title):
		band_title.text = name_str

	if _selected_kind == "food":
		var variants: Array = food_variants.get(_selected_id, [])
		if is_instance_valid(band_badge):
			band_badge.text = UiText.localized("menu.variants_count", {"count": variants.size()}, ("%d أصناف" % variants.size()) if rtl else ("%d options" % variants.size()))
			band_badge.visible = true
		_inspector_meta.text = name_str + " · " + UiText.localized("menu.variants_count", {"count": variants.size()}, ("%d أصناف" % variants.size()) if rtl else ("%d options" % variants.size()))
		for v in variants:
			var variant := str(v)
			var id := StringName(variant)
			var label := UiText.localized("serving." + variant.get_slice("/", 1), {}, variant.get_slice("/", 1)) + " · " + UiText.localized("serving." + variant.get_slice("/", 2), {}, variant.get_slice("/", 2))
			_price_row(_rows, label, "food:" + variant, int(state.prices[variant]), func(value): return _session.menu.set_price(id, value))
	else:
		if is_instance_valid(band_badge):
			band_badge.text = UiText.localized("menu.badge_addition", {}, "إضافة" if rtl else "Extra")
			band_badge.visible = true
		_inspector_meta.text = name_str
		var add_id := StringName(_selected_id)
		_price_row(_rows, name_str, "addition:" + _selected_id, int(state.addition_prices.get(_selected_id, 0)), func(value): return _session.menu.set_addition_price(add_id, value))


func _price_row(parent: VBoxContainer, label_text: String, key: String, amount: int, apply: Callable) -> void:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var card := PanelContainer.new()
	card.theme_type_variation = "PapyrusCard"
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# Variant header + current saved price in Space Mono
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	vbox.add_child(top_row)

	var lbl := SheetControls.label(label_text)
	lbl.add_theme_font_override("font", CozyTheme.display_font())
	lbl.add_theme_font_size_override("font_size", 13)
	top_row.add_child(lbl)

	var cur_lbl := UiText.label(("%.2f " % (float(amount) / 100.0)) + ("ج.م" if rtl else "EGP"))
	cur_lbl.add_theme_font_override("font", CozyTheme.mono_font())
	cur_lbl.add_theme_font_size_override("font_size", 12)
	cur_lbl.add_theme_color_override("font_color", CozyTheme.NILE_DARK)
	cur_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cur_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	cur_lbl.set_meta("pin_ltr", true)
	top_row.add_child(cur_lbl)

	# Tactile 48x48dp - / + steppers synced with SpinBox
	var stepper_row := HBoxContainer.new()
	stepper_row.add_theme_constant_override("separation", 4)
	stepper_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	stepper_row.set_meta("pin_ltr", true)
	vbox.add_child(stepper_row)

	var price := SpinBox.new()
	price.min_value = 0.0
	price.max_value = float(MenuService.LIMIT) / 100.0
	price.step = 0.01
	price.value = float(_draft_prices.get(key, amount)) / 100.0
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.custom_minimum_size = Vector2(72, 48)
	price.get_line_edit().text_direction = Control.TEXT_DIRECTION_LTR
	price.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.get_line_edit().set_meta("price_focus", key + ":edit")
	price.value_changed.connect(func(value): _draft_prices[key] = roundi(value * 100.0))

	var minus := UiText.button("−", func():
		var next_val := maxf(0.0, price.value - 1.0)
		if is_equal_approx(next_val, price.value):
			UiJuice.pulse_denied(price)
		else:
			price.value = next_val)
	minus.custom_minimum_size = Vector2(48, 48)
	minus.theme_type_variation = "QuietButton"
	minus.set_meta("price_focus", key + ":minus")
	stepper_row.add_child(minus)

	stepper_row.add_child(price)

	var plus := UiText.button("+", func():
		var next_val := minf(float(MenuService.LIMIT) / 100.0, price.value + 1.0)
		if is_equal_approx(next_val, price.value):
			UiJuice.pulse_denied(price)
		else:
			price.value = next_val)
	plus.custom_minimum_size = Vector2(48, 48)
	plus.theme_type_variation = "QuietButton"
	plus.set_meta("price_focus", key + ":plus")
	stepper_row.add_child(plus)

	# Full-width Amber CTA button ("تثبيت السعر" / "Set price")
	var set_price := SheetControls.button(UiText.localized("menu.apply", {}, "تثبيت السعر" if rtl else "Set price"), func():
		var minor := roundi(price.value * 100.0)
		var result: ActionResult = apply.call(minor)
		if result.ok:
			_feedback.theme_type_variation = "MintBadge"
			_feedback.text = UiText.localized("menu.saved_price", {}, "تم تثبيت السعر" if rtl else "Price updated")
			_feedback.show()
			Soundscape.play_ui(&"ui_confirm")
			Haptics.medium()
			_pulse_confirm(card)
			_render()
		else:
			_feedback.theme_type_variation = "TerracottaBadge"
			_feedback.text = _text.outcome(result)
			_feedback.show()
			UiJuice.pulse_denied(card))
	set_price.custom_minimum_size = Vector2(0, 48)
	set_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_price.set_meta("price_focus", key + ":apply")
	SheetControls.primary(set_price)
	vbox.add_child(set_price)


func _pulse_confirm(control: Control) -> void:
	if not is_instance_valid(control) or UiJuice.is_reduced_motion() or not control.is_inside_tree():
		return
	var tw := control.create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "self_modulate", Color(0.92, 1.06, 0.94, 1.0), 0.12)
	tw.tween_property(control, "self_modulate", Color.WHITE, 0.24)
