class_name InventoryPanel
extends PanelContainer
## Tactile Dusk/Papyrus bag & storage inventory with drag-and-drop container tabs,
## category filter pills, <=76px icon slots (freshness/mastery/mono qty),
## and a Warm Papyrus Inspector with 1-tap Move-To touch buttons.

const KINDS := ["", "purchase_bag", "dry", "cold", "storage", "retail_shelf", "retail_cooler"]
const CATEGORIES := ["all", "ingredient", "prepared", "equipment"]

var _session: GameSession
var _text: UiText
var _rows := VBoxContainer.new()
var _heading: Label
var _held := SheetControls.label()
var _held_strip: PanelContainer
var _held_icon: ItemGlyph
var _held_actions: HBoxContainer
var _search := LineEdit.new()
var _filter := OptionButton.new()
var _cat_row := HBoxContainer.new()
var _container_tabs := HFlowContainer.new()
var _grid_scroll: ScrollContainer
var _grid := HFlowContainer.new()
var _inspector_box := VBoxContainer.new()
var _inspector_panel: PanelContainer
var _split: BoxContainer
var _feedback := SheetControls.label()
var _last_result: ActionResult
var _dirty: bool = true
var _changing: bool = false
var _reset_scroll: bool = false
var _location: String = ""
var _age_labels: Array[Dictionary] = []
var _age_elapsed: float = 0.0
var _active_container_id: String = ""
var _selected_item_id: String = ""
var _active_category: String = "all"

# Stitch App-Shell chrome references
var _header_bar: PanelContainer
var _date_pill: Label
var _wallet_label: Label
var _inspector_band: PanelContainer
var _last_held_id: String = ""


# Internal drop-zone slot button helper
class SlotTile extends PanelContainer:
	signal picked(item_id: String)
	var item_data: Dictionary = {}
	var definition_data: Dictionary = {}
	var source_container_id: String = ""
	var selected: bool = false

	func _gui_input(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
			picked.emit(str(item_data.get("id", "")))
			accept_event()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if item_data.is_empty():
			return null
		var preview := ItemGlyph.new()
		preview.configure_item(definition_data, item_data)
		preview.custom_minimum_size = Vector2(56, 56)
		preview.size = Vector2(56, 56)
		set_drag_preview(preview)
		return {
			"kind": "inventory_item",
			"item_id": str(item_data.get("id", "")),
			"source_container_id": source_container_id,
			"definition_id": str(item_data.get("definition_id", "")),
			"item_kind": str(item_data.get("kind", "")),
		}


# Internal drop-target container tab
class ContainerTab extends PanelContainer:
	signal chosen(container_id: String)
	signal item_dropped(payload: Dictionary, target_container_id: String)
	var container_id: String = ""
	var container_kind: String = ""
	var is_active: bool = false
	var _base_style: String = "ItemSlot"
	var _btn: Button

	func setup(id: String, kind: String, title_text: String, active: bool, min_h: float = 44.0) -> void:
		container_id = id
		container_kind = kind
		is_active = active
		theme_type_variation = "SelectedItemSlot" if active else "ItemSlot"
		_base_style = theme_type_variation
		mouse_filter = Control.MOUSE_FILTER_STOP
		_btn = UiText.button(title_text, func(): chosen.emit(container_id))
		_btn.custom_minimum_size = Vector2(0, min_h)
		_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
		_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_btn.theme_type_variation = "PrimaryButton" if active else "QuietButton"
		_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_btn)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not (data is Dictionary) or str(data.get("kind", "")) != "inventory_item":
			return false
		if str(data.get("source_container_id", "")) == container_id:
			return false
		var can := container_kind in ["purchase_bag", "dry", "cold", "retail_shelf", "retail_cooler"]
		if can:
			theme_type_variation = "DropTargetSlot"
		return can

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			theme_type_variation = _base_style

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		theme_type_variation = _base_style
		if data is Dictionary:
			item_dropped.emit(data, container_id)


func configure(text: UiText, session: GameSession) -> void:
	_session = session
	_text = text
	theme = text.make_theme()
	SheetControls.shell(self, 1080, 92, 12)
	theme_type_variation = "InventoryBag"

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)

	# Stitch App-Shell Top Bar (brass rivets, Terracotta Back, Title, skewed Amber Date pill, Wallet Pill)
	_header_bar = SheetControls.app_header("ui.inventory_title", "", hide, true)
	column.add_child(_header_bar)
	_heading = _header_bar.get_meta("title_label") as Label
	_date_pill = _header_bar.get_meta("date_pill") as Label
	_wallet_label = _header_bar.get_meta("wallet_label") as Label
	var back_btn := _header_bar.get_meta("back_button") as Button
	if is_instance_valid(back_btn):
		back_btn.custom_minimum_size = Vector2(82, 44)

	# Compact Held-item strip + Tools row (merges neatly on short landscape phones)
	_held_strip = PanelContainer.new()
	_held_strip.theme_type_variation = "DuskCard"
	column.add_child(_held_strip)

	var held_row := HBoxContainer.new()
	held_row.add_theme_constant_override("separation", 8)
	_held_strip.add_child(held_row)

	_held_icon = ItemGlyph.new()
	_held_icon.custom_minimum_size = Vector2(36, 36)
	_held_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	held_row.add_child(_held_icon)

	_held.theme_type_variation = "DuskLabel"
	_held.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_held.add_theme_font_size_override("font_size", 13)
	held_row.add_child(_held)

	_held_actions = HBoxContainer.new()
	_held_actions.add_theme_constant_override("separation", 6)
	held_row.add_child(_held_actions)

	# Toolbar: Search + 4 Category Filter Pills (keeps _filter hidden/synced for tests)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 6)
	column.add_child(toolbar)

	_search.custom_minimum_size = Vector2(120, 44)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_v): _dirty = true; _reset_scroll = true)
	toolbar.add_child(_search)

	_cat_row.add_theme_constant_override("separation", 4)
	toolbar.add_child(_cat_row)

	_filter.hide()
	_filter.item_selected.connect(func(_i): if not _changing: _dirty = true; _reset_scroll = true)
	column.add_child(_filter)

	# Container Tab Strip (real Drag-and-Drop drop targets incl. Stored Furniture)
	_container_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container_tabs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_container_tabs.add_theme_constant_override("h_separation", 6)
	_container_tabs.add_theme_constant_override("v_separation", 4)
	column.add_child(_container_tabs)

	# Main split: Dusk SlotTile Icon Grid (~62%) + Warm Papyrus Inspector (~38%)
	_split = BoxContainer.new()
	_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split.add_theme_constant_override("separation", 8)
	column.add_child(_split)

	var grid_tray := PanelContainer.new()
	grid_tray.theme_type_variation = "StorageTray"
	grid_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_tray.size_flags_stretch_ratio = 1.65
	_split.add_child(grid_tray)
	grid_tray.add_child(SheetControls.dusk_dot_grid())

	var grid_col := VBoxContainer.new()
	grid_col.add_theme_constant_override("separation", 6)
	grid_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_tray.add_child(grid_col)

	_grid_scroll = ScrollContainer.new()
	_grid_scroll.follow_focus = true
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_col.add_child(_grid_scroll)

	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid_scroll.add_child(_grid)

	# Keep _rows hidden inside grid_tray for legacy test lookups
	_rows.hide()
	grid_col.add_child(_rows)

	_inspector_panel = PanelContainer.new()
	_inspector_panel.theme_type_variation = "ItemDetail"
	_inspector_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_panel.size_flags_stretch_ratio = 1.0
	_inspector_panel.custom_minimum_size.x = 200
	_split.add_child(_inspector_panel)
	_inspector_panel.add_child(SheetControls.papyrus_ruled_lines(false))

	var inspector_outer := VBoxContainer.new()
	inspector_outer.add_theme_constant_override("separation", 6)
	inspector_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_panel.add_child(inspector_outer)

	_inspector_band = SheetControls.nile_ledger_band("")
	inspector_outer.add_child(_inspector_band)

	var insp_scroll := ScrollContainer.new()
	insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_outer.add_child(insp_scroll)

	_inspector_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_box.add_theme_constant_override("separation", 6)
	insp_scroll.add_child(_inspector_box)

	_feedback.theme_type_variation = "Notice"
	column.add_child(_feedback)

	session.items.changed.connect(func(_revision): _dirty = true)
	LocaleService.current.changed.connect(_refresh_language)
	resized.connect(_sync_split)
	get_viewport().size_changed.connect(func(): _dirty = true)
	_refresh_language()
	hide()


func _sync_split() -> void:
	var extent := get_viewport_rect().size
	var short_landscape := CozyTheme.short_landscape_for(extent)
	if is_instance_valid(_split):
		_split.vertical = _split.size.x < 560.0 and not short_landscape
	if is_instance_valid(_date_pill):
		_date_pill.visible = extent.x >= 760.0 and not short_landscape
	if is_instance_valid(_inspector_band):
		_inspector_band.visible = not short_landscape
	if is_instance_valid(_search):
		_search.custom_minimum_size.y = 40.0 if short_landscape else 44.0


func _kind_label(kind: String) -> String:
	if kind == "":
		return ItemText.t("all_storage")
	if kind == "storage":
		return ItemText.t("furniture")
	if kind in ["retail_shelf", "retail_cooler"]:
		return ItemText.t(kind)
	return _text.text("inventory_bag" if kind == "purchase_bag" else "inventory_cold" if kind == "cold" else "inventory_furniture" if kind == "storage" else "inventory_dry")


func _refresh_language() -> void:
	_heading.text = _text.text("inventory_title")
	_search.placeholder_text = ItemText.t("inventory_search")
	var kind := str(_filter.get_selected_metadata()) if _filter.selected >= 0 else ""
	_changing = true
	_filter.clear()
	for value in KINDS:
		_filter.add_item(_kind_label(value))
		_filter.set_item_metadata(_filter.item_count - 1, value)
		if kind == value:
			_filter.select(_filter.item_count - 1)
	_changing = false
	_rebuild_category_pills()
	_dirty = true


func _rebuild_category_pills() -> void:
	SheetControls.clear(_cat_row)
	var icons := {"all": "cat_all", "ingredient": "cat_ingredient", "prepared": "cat_prepared", "equipment": "cat_equipment"}
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var tips := {
		"all": UiText.localized("inventory.category_all", {}, "الكل" if rtl else "All"),
		"ingredient": UiText.localized("inventory.category_ingredient", {}, "مكونات" if rtl else "Ingredients"),
		"prepared": UiText.localized("inventory.category_prepared", {}, "أكل جاهز" if rtl else "Dishes"),
		"equipment": UiText.localized("inventory.category_equipment", {}, "معدات وأثاث" if rtl else "Gear"),
	}
	for cat in CATEGORIES:
		var btn := UiText.button("", func():
			_active_category = cat
			_rebuild_category_pills()
			_dirty = true
			_reset_scroll = true
			Soundscape.play_ui(&"ui_tab_paper")
			Haptics.light())
		btn.custom_minimum_size = Vector2(44, 44)
		btn.tooltip_text = str(tips[cat])
		btn.theme_type_variation = "PrimaryButton" if _active_category == cat else "QuietButton"
		UiText.center_button_icon(btn, CozyTheme.icon_texture(str(icons[cat])), 22.0)
		_cat_row.add_child(btn)


func open() -> void:
	_render()
	show()
	Soundscape.play_ui(&"bag_open")
	Haptics.light()


func refresh() -> void:
	_dirty = true


func _process(delta: float) -> void:
	if not visible:
		return
	if _location != str(_session.location_id):
		_dirty = true
	if _dirty:
		_render()
	_age_elapsed += delta
	if _age_elapsed >= 0.5:
		_age_elapsed = 0.0
		for entry in _age_labels:
			if is_instance_valid(entry.label):
				entry.label.text = ItemText.item_details(_session, entry.item)
			if entry.has("discard") and is_instance_valid(entry.discard):
				entry.discard.disabled = bool(entry.reserved) or _session.items.raw_usable(entry.item)


func _item_matches_category(item: Dictionary) -> bool:
	if _active_category == "all":
		return true
	var k := str(item.get("kind", ""))
	if _active_category == "ingredient":
		return k in ["ingredient", "batch"]
	if _active_category == "prepared":
		return k == "prepared"
	if _active_category == "equipment":
		return k in ["equipment", "furniture"]
	return true


func _is_item_unservable(item: Dictionary) -> bool:
	var attrs: Variant = item.get("attributes", {})
	if not (attrs is Dictionary):
		return false
	if attrs.has("raw_freshness") and not _session.items.raw_usable(item):
		return true
	if attrs.has("freshness"):
		var age := FoodFreshness.view(attrs, _session.clock.world_minutes, _session.items.food_definitions)
		return not age.sellable
	return false


func _freshness_color(item: Dictionary) -> Color:
	var attrs: Variant = item.get("attributes", {})
	if not (attrs is Dictionary):
		return Color.TRANSPARENT
	if attrs.has("raw_freshness"):
		return CozyTheme.MINT if _session.items.raw_usable(item) else CozyTheme.TERRACOTTA
	if attrs.has("freshness"):
		var age := FoodFreshness.view(attrs, _session.clock.world_minutes, _session.items.food_definitions)
		if not age.sellable:
			return CozyTheme.TERRACOTTA
		var state_name := str(attrs.freshness.get("state", "fresh"))
		if state_name == "fresh":
			return CozyTheme.MINT
		if state_name == "declined":
			return CozyTheme.AMBER
		return CozyTheme.TERRACOTTA
	return Color.TRANSPARENT


func _pop_held_strip() -> void:
	if not is_instance_valid(_held_strip) or UiJuice.is_reduced_motion() or not _held_strip.is_inside_tree():
		return
	_held_strip.pivot_offset = _held_strip.size * 0.5
	var tw := _held_strip.create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_held_strip, "scale", Vector2(1.03, 1.03), 0.08)
	tw.tween_property(_held_strip, "scale", Vector2.ONE, 0.12)


func _render() -> void:
	_dirty = false
	_location = str(_session.location_id)
	var extent := get_viewport_rect().size
	var compact := CozyTheme.compact_for(extent)
	var short_landscape := CozyTheme.short_landscape_for(extent)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var focus_key := _focused_key()
	var scroll := 0.0 if _reset_scroll else _grid_scroll.get_v_scroll_bar().value
	_reset_scroll = false
	_age_labels.clear()
	_sync_split()

	# Sync header metadata
	_heading.text = _text.text("inventory_title")
	if is_instance_valid(_date_pill):
		_date_pill.text = ("يوم %d" % _session.clock.day) if rtl else ("Day %d" % _session.clock.day)
	if is_instance_valid(_wallet_label):
		_wallet_label.text = ("%.2f " % (_session.wallet.balance / 100.0)) + ("ج.م" if rtl else "EGP")

	var state := _session.items.storage_view()
	var held := _session.items.get_item(_session.inventory.held_id())
	_render_held_strip(held)
	if is_instance_valid(_held_strip):
		_held_strip.visible = (not short_landscape) or (not held.is_empty())

	var reserved: Dictionary = {}
	for lines in state.reservations.values():
		for line in lines:
			reserved[line.item_id] = int(reserved.get(line.item_id, 0)) + int(line.quantity)

	var containers: Array = []
	var totals: Dictionary = {}
	for container in state.containers.values():
		if container.location_id != _location and container.kind != "purchase_bag":
			continue
		if not (container.kind in KINDS):
			continue
		if container.kind in ["retail_shelf", "retail_cooler"] and _session.spaces.placement(StringName(container.host_id)).is_empty():
			continue
		containers.append(container)
		totals[container.kind] = int(totals.get(container.kind, 0)) + 1
	containers.sort_custom(func(a, b): return str(a.id) < str(b.id))

	# Keep active container valid
	var filter_kind := str(_filter.get_selected_metadata()) if _filter.selected >= 0 else ""
	if filter_kind != "":
		containers = containers.filter(func(c): return str(c.kind) == filter_kind)

	var active_container: Dictionary = {}
	for c in containers:
		if str(c.id) == _active_container_id:
			active_container = c
			break
	if active_container.is_empty() and not containers.is_empty():
		active_container = containers[0]
		_active_container_id = str(active_container.id)

	# Build Container Tabs (real Drag-and-Drop drop targets!)
	SheetControls.clear(_container_tabs)
	var tab_min_h := 34.0 if short_landscape else 44.0
	var ordinals: Dictionary = {}
	for container in containers:
		ordinals[container.kind] = int(ordinals.get(container.kind, 0)) + 1
		var used := 0
		for item in state.items.values():
			if item.container_id == container.id:
				used += _session.items.storage_load(StringName(item.definition_id), item.quantity)
		var label_str := _kind_label(str(container.kind))
		if int(totals.get(container.kind, 1)) > 1:
			label_str += " %d" % int(ordinals[container.kind])
		label_str += " (%d/%d)" % [used, int(container.capacity)]
		var tab := ContainerTab.new()
		var cid := str(container.id)
		tab.setup(cid, str(container.kind), label_str, cid == _active_container_id, tab_min_h)
		tab.chosen.connect(func(target_id):
			_active_container_id = target_id
			_dirty = true
			_reset_scroll = true
			Soundscape.play_ui(&"ui_tab_paper")
			Haptics.light())
		tab.item_dropped.connect(func(payload, target_id): _handle_drop_to_container(payload, target_id, state))
		_container_tabs.add_child(tab)

	# Populate Compact Icon Grid for active container (SlotTile strictly <= 76x76!)
	SheetControls.clear(_grid)
	SheetControls.clear(_rows)
	SheetControls.clear(_inspector_box)
	var query := _search.text.strip_edges().to_lower()
	var entries: Array[Dictionary] = []
	if not active_container.is_empty():
		for item in state.items.values():
			if item.container_id != active_container.id:
				continue
			if not _item_matches_category(item):
				continue
			if query == "" or query in ItemText.search_names(_session, item):
				entries.append(item)
		entries.sort_custom(func(a, b): return str(a.id) < str(b.id))

	if active_container.is_empty() or entries.is_empty():
		var empty_lbl := SheetControls.label(ItemText.t("empty_container" if not active_container.is_empty() else "no_items"))
		empty_lbl.theme_type_variation = "DuskMuted"
		_grid.add_child(empty_lbl)
		_render_empty_inspector(active_container, held)
	else:
		var chosen: Dictionary = {}
		for item in entries:
			if str(item.id) == _selected_item_id:
				chosen = item
				break
		if chosen.is_empty():
			chosen = entries[0]
			_selected_item_id = str(chosen.id)

		var slot_side := 60.0 if compact else 72.0
		var qty_style := CozyTheme.flat_box(CozyTheme.ESPRESSO_INK, 2, 4, 4, 1, CozyTheme.ESPRESSO_INK, 1)
		for item in entries:
			var item_id := str(item.id)
			var def := _session.items.definition(StringName(str(item.definition_id)))
			var tile := SlotTile.new()
			tile.item_data = item
			tile.definition_data = def
			tile.source_container_id = str(active_container.id)
			tile.selected = (item_id == _selected_item_id)
			tile.theme_type_variation = "SelectedItemSlot" if tile.selected else "ItemSlot"
			tile.custom_minimum_size = Vector2(slot_side, slot_side)
			tile.tooltip_text = ItemText.instance(_session, item)
			tile.set_meta("inventory_focus", "slot:" + item_id)
			tile.picked.connect(func(picked_id):
				_selected_item_id = picked_id
				_dirty = true
				Soundscape.play_ui(&"ui_tap_wood")
				Haptics.light())
			_grid.add_child(tile)

			var overlay := Control.new()
			overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(overlay)

			var glyph := ItemGlyph.new()
			glyph.configure_item(def, item)
			glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			glyph.offset_left = 4
			glyph.offset_right = -4
			glyph.offset_top = 4
			glyph.offset_bottom = -8
			glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(glyph)

			# Tabular Space Mono corner quantity badge
			var qty_badge := Label.new()
			qty_badge.text = str(ItemText.quantity(_session, str(item.definition_id), item.quantity))
			qty_badge.add_theme_font_override("font", CozyTheme.mono_font())
			qty_badge.add_theme_font_size_override("font_size", 10)
			qty_badge.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
			qty_badge.add_theme_stylebox_override("normal", qty_style)
			qty_badge.layout_direction = Control.LAYOUT_DIRECTION_LTR
			qty_badge.set_meta("pin_ltr", true)
			qty_badge.anchor_left = 1.0
			qty_badge.anchor_right = 1.0
			qty_badge.anchor_top = 1.0
			qty_badge.anchor_bottom = 1.0
			qty_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			qty_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
			qty_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(qty_badge)

			# Top-right freshness dot
			var pip_col := _freshness_color(item)
			if pip_col.a > 0.0:
				var pip_panel := PanelContainer.new()
				pip_panel.add_theme_stylebox_override("panel", CozyTheme.flat_box(pip_col, 1, 99, 0, 0, CozyTheme.ESPRESSO_INK, 1))
				pip_panel.custom_minimum_size = Vector2(9, 9)
				pip_panel.size = Vector2(9, 9)
				pip_panel.anchor_left = 1.0
				pip_panel.anchor_right = 1.0
				pip_panel.offset_left = -11
				pip_panel.offset_right = -2
				pip_panel.offset_top = 2
				pip_panel.offset_bottom = 11
				pip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
				overlay.add_child(pip_panel)

			# Top-left golden sparkle for Cozy Mastery ("نَفَس حلو")
			if item.attributes is Dictionary and bool(item.attributes.get("craft_mastery", false)):
				var star := CozyTheme.pixel_icon("sparkle", 14.0)
				star.position = Vector2(1, 1)
				overlay.add_child(star)
			elif int(reserved.get(item.id, 0)) > 0:
				var res_dot := PanelContainer.new()
				res_dot.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.AMBER, 1, 99, 0, 0, CozyTheme.ESPRESSO_INK, 1))
				res_dot.custom_minimum_size = Vector2(8, 8)
				res_dot.size = Vector2(8, 8)
				res_dot.position = Vector2(2, 2)
				res_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				overlay.add_child(res_dot)

		_render_item_details(_inspector_box, chosen, active_container, held, reserved, containers)

	# Keep container quick actions (store bowl / unpack bag) inside Inspector when present
	if not active_container.is_empty():
		var cid := StringName(str(active_container.id))
		if active_container.kind == "cold" and held.get("kind") in ["batch", "prepared"]:
			var store := _action(_text.text("recipe_store_bowl"), "store:" + str(cid), func(): _apply(_session.inventory.store_held(cid), &"drop"))
			SheetControls.primary(store)
			_inspector_box.add_child(store)
		if active_container.kind == "purchase_bag":
			var bag_has_items := false
			for item in state.items.values():
				if item.container_id == active_container.id:
					bag_has_items = true
					break
			if bag_has_items:
				var unpack := _action(_text.text("inventory_unpack"), "unpack:" + str(cid), func(): _apply(_session.inventory.unpack_purchase_bag(cid, _session.location_id), &"drop"))
				SheetControls.primary(unpack)
				_inspector_box.add_child(unpack)

	if _last_result:
		_feedback.text = _text.text("inventory_partial") if _last_result.ok and not _last_result.details.get("remaining", []).is_empty() else ItemText.missing(_session, _text, _last_result)
		_feedback.theme_type_variation = "MintBadge" if _last_result.ok else "TerracottaBadge"
	_feedback.visible = not _feedback.text.is_empty()
	_grid_scroll.get_v_scroll_bar().set_deferred("value", scroll)
	_restore_focus(focus_key)


func _render_held_strip(held: Dictionary) -> void:
	SheetControls.clear(_held_actions)
	var held_id := str(held.get("id", ""))
	if held_id != _last_held_id and not _last_held_id.is_empty():
		_pop_held_strip()
	elif not held_id.is_empty() and _last_held_id.is_empty():
		_pop_held_strip()
	_last_held_id = held_id

	if held.is_empty():
		_held_icon.visible = false
		_held.text = ItemText.t("hands_empty")
		return
	var def := _session.items.definition(StringName(str(held.definition_id)))
	_held_icon.visible = true
	_held_icon.configure_item(def, held)
	_held.text = ItemText.t("held", {"item": ItemText.instance(_session, held)})
	if held.attributes.has("freshness") and held.get("kind") in ["prepared", "ingredient"]:
		var discard := _action(UiText.localized("ui.discard_held", {}, "Discard"), "discard", func(): _apply(_session.inventory.discard_held(), &"tap"))
		SheetControls.danger(discard)
		discard.size_flags_horizontal = Control.SIZE_SHRINK_END
		discard.custom_minimum_size = Vector2(88, 40)
		_held_actions.add_child(discard)


func _render_empty_inspector(container: Dictionary, _held: Dictionary) -> void:
	var band_title := _inspector_band.get_meta("title_label") as Label
	var band_badge := _inspector_band.get_meta("badge_label") as Label
	if is_instance_valid(band_title):
		band_title.text = _kind_label(str(container.get("kind", ""))) if not container.is_empty() else _text.text("inventory_title")
	if is_instance_valid(band_badge):
		band_badge.visible = false
	var note := SheetControls.label(ItemText.t("empty_container") if not container.is_empty() else ItemText.t("no_items"))
	SheetControls.muted(note)
	_inspector_box.add_child(note)


func _render_item_details(parent: VBoxContainer, item: Dictionary, container: Dictionary, held: Dictionary, reserved: Dictionary, all_containers: Array) -> void:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	var def := _session.items.definition(StringName(str(item.definition_id)))
	var item_title := ItemText.instance(_session, item)
	var qty_text := ItemText.quantity(_session, str(item.definition_id), item.quantity)

	var band_title := _inspector_band.get_meta("title_label") as Label
	var band_badge := _inspector_band.get_meta("badge_label") as Label
	if is_instance_valid(band_title):
		band_title.text = item_title
	if is_instance_valid(band_badge):
		band_badge.text = _kind_label(str(container.kind))
		band_badge.visible = true

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	parent.add_child(top)

	var art_frame := PanelContainer.new()
	art_frame.theme_type_variation = "PapyrusCard"
	art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(art_frame)
	art_frame.add_child(SheetControls.brass_rivets())

	var big_glyph := ItemGlyph.new()
	big_glyph.configure_item(def, item)
	big_glyph.custom_minimum_size = Vector2(56, 56)
	art_frame.add_child(big_glyph)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 3)
	top.add_child(title_col)

	var title := SheetControls.label(item_title)
	title.theme_type_variation = "NotebookSection"
	title_col.add_child(title)

	var qty_lbl := SheetControls.label(qty_text)
	qty_lbl.add_theme_font_override("font", CozyTheme.mono_font())
	qty_lbl.add_theme_font_size_override("font_size", 13)
	SheetControls.muted(qty_lbl)
	title_col.add_child(qty_lbl)

	# Status badges row (Mastery / Reserved / Spoiled-Unservable)
	var status_row := HFlowContainer.new()
	status_row.add_theme_constant_override("h_separation", 4)
	status_row.add_theme_constant_override("v_separation", 4)
	var has_status := false

	if item.attributes is Dictionary and bool(item.attributes.get("craft_mastery", false)):
		has_status = true
		var badge := PanelContainer.new()
		badge.theme_type_variation = "MasteryBadge"
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 4)
		badge.add_child(brow)
		brow.add_child(CozyTheme.pixel_icon("sparkle", 14.0))
		brow.add_child(SheetControls.badge_label(UiText.localized("cooking.mastery_badge", {}, "نَفَس حلو" if rtl else "Crafted with Love"), 12))
		status_row.add_child(badge)

	var count := int(reserved.get(item.id, 0))
	if count > 0:
		has_status = true
		var res_badge := UiText.label(ItemText.t("reserved", {"count": ItemText.quantity(_session, str(item.definition_id), count)}))
		res_badge.theme_type_variation = "TerracottaBadge"
		res_badge.add_theme_font_size_override("font_size", 11)
		status_row.add_child(res_badge)

	if _is_item_unservable(item):
		has_status = true
		var spoiled_badge := UiText.label(UiText.localized("inventory.spoiled_badge", {}, "غير صالح للتقديم" if rtl else "Unservable"))
		spoiled_badge.theme_type_variation = "TerracottaBadge"
		spoiled_badge.add_theme_font_size_override("font_size", 11)
		status_row.add_child(spoiled_badge)

	if has_status:
		parent.add_child(status_row)
	else:
		status_row.free()

	var description := ItemText.item_details(_session, item)
	if not description.is_empty():
		var age_label := SheetControls.label(description)
		SheetControls.muted(age_label)
		parent.add_child(age_label)
		if item.attributes.has("freshness") or item.attributes.has("raw_freshness"):
			_age_labels.append({"label": age_label, "item": item})

	var retail_price: int = int(def.get("retail_price_minor", 0))
	if retail_price > 0 and container.kind in ["retail_shelf", "retail_cooler"]:
		var retail_lbl := SheetControls.label(ItemText.t("retail_unit_price", {"price": "%.2f" % (float(retail_price) / 100.0)}))
		retail_lbl.add_theme_font_override("font", CozyTheme.mono_font())
		parent.add_child(retail_lbl)
	if container.kind in ["retail_shelf", "retail_cooler"] and _session.service != null:
		var latest_sales := _session.service.latest_retail_sales()
		if latest_sales.has(container.host_id):
			var receipt: Dictionary = latest_sales[container.host_id]
			var summary := SheetControls.label(ItemText.t("retail_last_sale", {"item": ItemText.definition(_session, receipt.product_id), "price": "%.2f" % (float(receipt.payment) / 100.0)}))
			SheetControls.muted(summary)
			parent.add_child(summary)

	# 1-Tap "Move To..." & Action Buttons (Android touch-friendly alongside Drag-and-Drop)
	var item_id := StringName(str(item.id))
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	parent.add_child(actions)

	var move_header := SheetControls.label(UiText.localized("inventory.move_to_header", {}, "نقل سريع إلى..." if rtl else "Quick Move To..."))
	move_header.theme_type_variation = "ShopHeading"
	move_header.add_theme_font_size_override("font_size", 12)
	actions.add_child(move_header)

	if item.kind in ["batch", "prepared"] and container.kind == "cold":
		var take := _action(_text.text("recipe_take_bowl"), "take:" + str(item_id), func(): _apply(_session.inventory.pick_up_storage(item_id), &"tap"))
		SheetControls.primary(take)
		take.disabled = not held.is_empty()
		actions.add_child(take)
	elif container.kind != "purchase_bag":
		var pack := _action(_text.text("inventory_pack"), "pack:" + str(item_id), func(): _apply(_session.inventory.pack(item_id), &"tap"))
		SheetControls.nile(pack)
		pack.disabled = count > 0
		actions.add_child(pack)

	if def.has("retail_display") and container.kind in ["dry", "purchase_bag"]:
		var options := _session.inventory.display_restock_options(item, container)
		if options.is_empty():
			var nearby := SheetControls.label(ItemText.t("retail_nearby"))
			SheetControls.muted(nearby)
			actions.add_child(nearby)
		for option in options:
			var target := StringName(option.container_id)
			var source_id := StringName(container.id)
			var count_to_stock := int(option.quantity)
			var host := _session.items.get_item(StringName(option.host_id))
			var name := ItemText.instance(_session, host)
			var ordinal := 0
			for candidate in _session.items.instances(StringName(host.definition_id)):
				if not _session.spaces.placement(StringName(candidate.id)).is_empty() and str(candidate.id) <= str(host.id):
					ordinal += 1
			name += " · " + str(ordinal)
			var stock := _action(ItemText.t("retail_restock", {"name": name, "count": count_to_stock}), "stock:" + str(item_id) + ":" + str(target), func(): _apply(_session.inventory.restock_display(item_id, source_id, target, count_to_stock), &"drop"))
			SheetControls.primary(stock)
			actions.add_child(stock)

	if item.attributes.has("raw_freshness") and container.kind in ["cold", "purchase_bag"]:
		var discard := _action(UiText.localized("raw_lot.discard"), "discard_raw:" + str(item_id), func(): _apply(_session.inventory.discard_expired_raw(item_id), &"tap"))
		SheetControls.danger(discard)
		discard.disabled = count > 0 or _session.items.raw_usable(item)
		actions.add_child(discard)
		if not _age_labels.is_empty():
			_age_labels[-1]["discard"] = discard
			_age_labels[-1]["reserved"] = count > 0

	# Hint line for Drag-and-Drop
	if all_containers.size() > 1:
		var hint := SheetControls.label(UiText.localized("inventory.drag_hint", {}, "اسحب الأيقونة لتبويب حاوية أخرى للنقل." if rtl else "Drag an item onto another container tab to transfer."))
		SheetControls.muted(hint)
		hint.add_theme_font_size_override("font_size", 11)
		parent.add_child(hint)


func _handle_drop_to_container(payload: Dictionary, target_id: String, state: Dictionary) -> void:
	var item_id_str := str(payload.get("item_id", ""))
	var source_id_str := str(payload.get("source_container_id", ""))
	if item_id_str.is_empty() or source_id_str == target_id:
		return
	var target: Dictionary = state.containers.get(target_id, {})
	var source: Dictionary = state.containers.get(source_id_str, {})
	var item: Dictionary = state.items.get(item_id_str, {})
	if target.is_empty() or source.is_empty() or item.is_empty():
		return
	var item_id := StringName(item_id_str)
	var target_kind := str(target.kind)
	if target_kind == "purchase_bag" and str(source.kind) != "purchase_bag":
		_apply(_session.inventory.pack(item_id), &"drop")
	elif str(source.kind) == "purchase_bag" and target_kind in ["dry", "cold"]:
		_apply(_session.inventory.unpack_purchase_bag(StringName(source_id_str), _session.location_id), &"drop")
	elif target_kind in ["retail_shelf", "retail_cooler"]:
		var opts := _session.inventory.display_restock_options(item, source)
		for opt in opts:
			if str(opt.container_id) == target_id:
				_apply(_session.inventory.restock_display(item_id, StringName(source_id_str), StringName(target_id), int(opt.quantity)), &"drop")
				return


func _apply(result: ActionResult, sound_kind: StringName = &"tap") -> void:
	_last_result = result
	_dirty = true
	if result != null and result.ok:
		if sound_kind == &"drop":
			Soundscape.play_ui(&"build_place_thud")
			Haptics.medium()
		else:
			Soundscape.play_ui(&"ui_tap_wood")
			Haptics.light()
	elif result != null and not result.ok:
		UiJuice.pulse_denied(_feedback)


func _action(value: String, key: String, action: Callable) -> Button:
	var button := SheetControls.button(value, action)
	button.set_meta("inventory_focus", key)
	button.custom_minimum_size = Vector2(0, SheetControls.min_touch_height(get_viewport_rect().size))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _focused_key() -> String:
	var focused := get_viewport().gui_get_focus_owner()
	return str(focused.get_meta("inventory_focus", "")) if focused != null and is_ancestor_of(focused) else ""


func _restore_focus(key: String) -> void:
	if key.is_empty():
		return
	for control in find_children("*", "Button", true, false):
		if str(control.get_meta("inventory_focus", "")) == key and not control.disabled:
			control.call_deferred("grab_focus")
			return
