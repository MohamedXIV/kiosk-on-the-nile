class_name StovetopStage
extends VBoxContainer
## Tactile visual stovetop burner + draggable cookware shelf.
## Lets the player physically drag a frying pan, teapot, or ful pot onto
## the burner grate (with tap fallback for accessibility/mobile speed).
signal cooking_feedback(kind: String)

var _burner: BurnerCanvas
var _shelf: PanelContainer
var _mounted_glyph: ItemGlyph
var _remove_btn: Button
var _mounted_pill: PanelContainer
var _mounted_lbl: Label
var _hint_lbl: Label

class BurnerCanvas extends CookingFeedbackSurface:
	signal cookware_dropped(data: Dictionary)
	var accepts: Callable
	var is_mounted: bool = false
	var _hover_accept: bool = false
	var _breath: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 174)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		super._ready()
		visibility_changed.connect(func(): set_process(is_visible_in_tree() and (not is_mounted or ambient_heat or feedback_remaining > 0.0 or mastery_remaining > 0.0)))
		set_process(is_visible_in_tree() and not is_mounted)

	func set_mounted(mounted: bool) -> void:
		is_mounted = mounted
		_hover_accept = false
		set_process(is_visible_in_tree() and (not is_mounted or ambient_heat or feedback_remaining > 0.0 or mastery_remaining > 0.0))
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_mounted:
			_breath = fmod(_breath + delta * 3.0, TAU)
			queue_redraw()
		super._process(delta)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		var ok: bool = accepts.is_valid() and data is Dictionary and bool(accepts.call(data))
		if _hover_accept != ok:
			_hover_accept = ok
			queue_redraw()
		return ok

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END and _hover_accept:
			_hover_accept = false
			queue_redraw()

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		var ok: bool = accepts.is_valid() and data is Dictionary and bool(accepts.call(data))
		_hover_accept = false
		if ok:
			cookware_dropped.emit(data)
			pulse("clink")
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		# 1. Stitch Dusk-framed brushed stainless stovetop stage (#201B0C 2px ink outline + 4px bottom lip)
		draw_style_box(CozyTheme.flat_box(Color("#c4c7be"), 4, CozyTheme.RADIUS_DEFAULT, 0, 0, CozyTheme.ESPRESSO_INK, 2), Rect2(Vector2.ZERO, size))
		# Soft top reflection sheen
		draw_rect(Rect2(10.0, 5.0, w - 20.0, 8.0), Color("#eceee7", 0.55))
		# Recessed lower bezel lip
		draw_rect(Rect2(2.0, h - 20.0, w - 4.0, 16.0), Color("#8e9289"))
		draw_line(Vector2(2.0, h - 20.0), Vector2(w - 2.0, h - 20.0), CozyTheme.ESPRESSO_INK, 2.0)

		# Small brass stove control knob on the bottom bezel
		var knob_pos := Vector2(w - 42.0, h - 12.0)
		draw_circle(knob_pos, 10.0, CozyTheme.ESPRESSO_INK)
		draw_circle(knob_pos, 7.5, CozyTheme.AMBER)
		draw_line(knob_pos + Vector2(0, -6), knob_pos + Vector2(0, 6), CozyTheme.ESPRESSO_INK, 2.0)

		# 2. Central cast-iron burner eye + 4 sturdy grate prongs
		var center := Vector2(w * 0.5, (h - 16.0) * 0.5)
		var ring_r := minf(w * 0.24, 62.0)
		# Dark recessed drip tray beneath grate
		draw_set_transform(center, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, ring_r + 12.0, Color("#5f635c"))
		draw_circle(Vector2.ZERO, ring_r + 8.0, Color("#323437"))
		# Cast-iron outer burner grate ring
		draw_arc(Vector2.ZERO, ring_r + 6.0, 0.0, TAU, 36, Color("#242527"), 7.0)
		# Inner gas diffuser cap
		draw_circle(Vector2.ZERO, ring_r * 0.42, Color("#484a4f"))
		draw_arc(Vector2.ZERO, ring_r * 0.42, 0.0, TAU, 24, Color("#222325"), 3.0)
		draw_circle(Vector2.ZERO, ring_r * 0.22, Color("#2a2b2e"))
		# Subtle blue pilot dots around gas ring
		for i in range(10):
			var a := float(i) * TAU / 10.0
			var p := Vector2.from_angle(a) * (ring_r * 0.46)
			draw_circle(p, 2.2, Color("#52aee8", 0.55 if is_mounted else 0.30))
		# 4 grate arms pointing inward
		for i in range(4):
			var ang := float(i) * (PI * 0.5) + PI * 0.25
			var p0 := Vector2.from_angle(ang) * (ring_r + 14.0)
			var p1 := Vector2.from_angle(ang) * (ring_r * 0.50)
			draw_line(p0, p1, Color("#1f2022"), 6.5)
			draw_line(p0, p1, Color("#585a5e"), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Pulsing drop highlight ring when burner is empty or hovering cookware
		if not is_mounted or _hover_accept:
			var pulse_a := 0.85 if _hover_accept else (0.45 + 0.35 * sin(_breath))
			var ring_col := Color("#e5b94e", 0.95) if _hover_accept else Color("#37818a", pulse_a)
			var r_draw := ring_r + (18.0 if _hover_accept else 12.0 + sin(_breath) * 3.0)
			draw_set_transform(center, 0.0, Vector2(1.0, 0.64))
			if _hover_accept:
				draw_circle(Vector2.ZERO, r_draw, Color("#ffe28a", 0.18))
			draw_arc(Vector2.ZERO, r_draw, 0.0, TAU, 36, ring_col, 3.5 if _hover_accept else 2.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4. Feedback ripple when utensil lands with a clink
		var clink_frac := pulse_fraction("clink")
		if clink_frac > 0.0:
			draw_feedback_ripple(center, ring_r + 28.0, clink_frac)

		# 5. Subtle grounding shadow when cookware sits on the grate
		if is_mounted:
			draw_set_transform(center + Vector2(0, 12.0), 0.0, Vector2(1.0, 0.42))
			draw_circle(Vector2.ZERO, 44.0, Color(0.08, 0.06, 0.05, 0.38))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func configure(session: GameSession, station: StringName, location: StringName, required: Array[String], apply_cb: Callable) -> void:
	name = "StovetopStage"
	add_theme_constant_override("separation", 8)
	var mounted := CookwareBinding.mounted(session.items, station)
	var busy := session.equipment.is_busy(station)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()

	var choices: Array[Dictionary] = []
	if mounted.is_empty():
		for utensil in required:
			choices.append_array(CookwareBinding.available(session.items, utensil, str(location)))

	# Interactive stovetop burner canvas (acts as the real drop target!)
	_burner = BurnerCanvas.new()
	_burner.name = "StovetopBurnerDrop"
	_burner.set_meta("recipe_focus", "cookware:drop_stove" if mounted.is_empty() else "cookware:mounted")
	_burner.set_mounted(not mounted.is_empty())
	_burner.feedback_started.connect(cooking_feedback.emit)
	add_child(_burner)

	var matches_drag := func(data: Dictionary, item: Dictionary) -> bool:
		if data.get("kind") != "cookware" or data.get("item_id") != item.id or data.get("definition_id") != item.definition_id or data.get("station_id") != str(station) or data.get("location_id") != str(location) or data.get("from_container") != item.container_id:
			return false
		return session.items.get_item(StringName(item.id)).get("container_id") == item.container_id

	if not mounted.is_empty():
		_burner.accepts = func(_data): return false
		# Centered physical cookware mounted directly onto the grate
		var center_holder := CenterContainer.new()
		center_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center_holder.offset_bottom = -20.0
		center_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_burner.add_child(center_holder)

		_mounted_glyph = ItemGlyph.new()
		_mounted_glyph.configure_item(session.items.definition(StringName(str(mounted.definition_id))), mounted)
		_mounted_glyph.custom_minimum_size = Vector2(96, 96)
		_mounted_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_holder.add_child(_mounted_glyph)

		# Small pill label on bottom center of stove
		_mounted_pill = PanelContainer.new()
		_mounted_pill.theme_type_variation = "MiniStatusChip"
		_mounted_pill.anchor_left = 0.5
		_mounted_pill.anchor_right = 0.5
		_mounted_pill.anchor_top = 1.0
		_mounted_pill.anchor_bottom = 1.0
		_mounted_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_mounted_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_mounted_pill.offset_bottom = -22.0
		_mounted_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_burner.add_child(_mounted_pill)
		_mounted_lbl = Label.new()
		_mounted_lbl.text = ItemText.instance(session, mounted)
		_mounted_lbl.add_theme_font_override("font", CozyTheme.display_font())
		_mounted_lbl.add_theme_font_size_override("font_size", 13)
		_mounted_lbl.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
		_mounted_lbl.set_meta("centered", true)
		_mounted_pill.add_child(_mounted_lbl)

		# Quiet corner button to return cookware to shelf (also supports drag-out test key)
		var remove_btn := CookingDragButton.new()
		remove_btn.name = "RemoveCookwareBtn"
		remove_btn.text = UiText.localized("cooking.cookware_remove", {}, "شيل الأداة" if rtl else "Remove")
		remove_btn.set_meta("recipe_focus", "cookware:remove")
		remove_btn.theme_type_variation = "DangerButton"
		remove_btn.custom_minimum_size = Vector2(96, 48)
		remove_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		remove_btn.anchor_left = 0.0
		remove_btn.anchor_top = 0.0
		remove_btn.offset_left = 10.0
		remove_btn.offset_top = 10.0
		remove_btn.payload = {"kind": "cookware", "item_id": mounted.id, "definition_id": mounted.definition_id, "from_container": mounted.container_id, "station_id": str(station), "location_id": str(location)}
		remove_btn.preview_definition = session.items.definition(StringName(str(mounted.definition_id)))
		remove_btn.accepts = func(data): return bool(matches_drag.call(data, mounted))
		remove_btn.transfer = func(_data):
			Soundscape.play_ui(&"cookware_clank")
			Haptics.light()
			apply_cb.call(session.workflow.unmount_cookware(station, location))
		remove_btn.pressed.connect(func():
			Soundscape.play_ui(&"cookware_clank")
			Haptics.light()
			apply_cb.call(session.workflow.unmount_cookware(station, location)))
		remove_btn.disabled = busy
		UiText.attach_juice(remove_btn, &"danger")
		_burner.add_child(remove_btn)
		_remove_btn = remove_btn
		return

	# Burner is EMPTY: configure real drag-and-drop mount receiver + Cookware Shelf below
	_burner.set_meta("recipe_focus", "cookware:drop_stove")
	_burner.accepts = func(data): return not busy and choices.any(func(item): return bool(matches_drag.call(data, item)))
	_burner.cookware_dropped.connect(func(data):
		apply_cb.call(session.workflow.mount_cookware(station, StringName(data.item_id), location)))

	_hint_lbl = Label.new()
	_hint_lbl.text = UiText.localized("cooking.cookware_drag_hint", {}, "اسحب الطاسة أو البراد وحطه على العين، أو اضغط عليه تحت" if rtl else "Drag a pan or pot onto the burner, or tap one below")
	_hint_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.set_meta("centered", true)
	_hint_lbl.add_theme_font_override("font", CozyTheme.display_font())
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
	_hint_lbl.anchor_left = 0.0
	_hint_lbl.anchor_right = 1.0
	_hint_lbl.anchor_top = 1.0
	_hint_lbl.anchor_bottom = 1.0
	_hint_lbl.offset_top = -42.0
	_hint_lbl.offset_bottom = -20.0
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_burner.add_child(_hint_lbl)

	# Visual Cookware Shelf tray underneath
	_shelf = PanelContainer.new()
	_shelf.theme_type_variation = "StorageTray"
	add_child(_shelf)

	var shelf_col := VBoxContainer.new()
	shelf_col.add_theme_constant_override("separation", 6)
	_shelf.add_child(shelf_col)

	var shelf_title := SheetControls.label(UiText.localized("cooking.cookware_shelf", {}, "رف الأواني" if rtl else "Cookware Shelf"))
	shelf_title.theme_type_variation = "DuskMuted"
	shelf_title.add_theme_font_override("font", CozyTheme.display_font())
	shelf_title.add_theme_font_size_override("font_size", 13)
	shelf_col.add_child(shelf_title)

	if choices.is_empty():
		var empty_lbl := SheetControls.label(ItemText.t("no_cookware_in_storage"))
		empty_lbl.theme_type_variation = "DuskLabel"
		shelf_col.add_child(empty_lbl)
		return

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	shelf_col.add_child(flow)

	for idx in range(choices.size()):
		var item: Dictionary = choices[idx]
		var id := StringName(str(item.id))
		var def := session.items.definition(StringName(str(item.definition_id)))
		var tile := CookingDragButton.new()
		tile.name = "CookwareTile_" + str(id)
		tile.set_meta("recipe_focus", "cookware:mount:" + str(id))
		tile.custom_minimum_size = Vector2(132, 102)
		tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tile.theme_type_variation = "QuietButton"
		tile.payload = {"kind": "cookware", "item_id": item.id, "definition_id": item.definition_id, "from_container": item.container_id, "station_id": str(station), "location_id": str(location)}
		tile.preview_definition = def
		tile.tooltip_text = UiText.localized("cooking.cookware_tile_tip", {}, "اسحب للبوتاجاز أو اضغط للتركيب" if rtl else "Drag onto burner or tap to place")
		tile.disabled = busy
		tile.pressed.connect(func():
			if is_instance_valid(_burner):
				_burner.pulse("clink")
			apply_cb.call(session.workflow.mount_cookware(station, id, location)))
		UiText.attach_juice(tile, &"default")

		var inner := VBoxContainer.new()
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 6
		inner.offset_right = -6
		inner.offset_top = 6
		inner.offset_bottom = -6
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 2)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(inner)

		var glyph := ItemGlyph.new()
		glyph.configure_item(def, item)
		glyph.custom_minimum_size = Vector2(56, 56)
		glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(glyph)

		var caption := Label.new()
		caption.text = ItemText.instance(session, item)
		if choices.size() > 1:
			caption.text += " · " + str(idx + 1)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.text_direction = Control.TEXT_DIRECTION_AUTO
		caption.add_theme_font_override("font", CozyTheme.display_font())
		caption.add_theme_font_size_override("font_size", 12)
		caption.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
		caption.set_meta("centered", true)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(caption)

		flow.add_child(tile)
