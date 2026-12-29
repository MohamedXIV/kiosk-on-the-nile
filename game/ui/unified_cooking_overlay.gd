class_name UnifiedCookingOverlay
extends PanelContainer
## Compact bottom-docked Dave-the-Diver style Unified Cooking Overlay.
## Keeps the 3D Kiosk & waiting customers visible above while replacing
## multi-tab station management forms with:
##   1) Order-First spotlight dish shelf (Egypt + Levant + North Africa + Med)
##   2) 3-Verb tactile mini-game stage (Pour / Rhythm / Timing) + CozyMastery
##   3) Inline World Cookbook unlock drawer & 1-click classic fallback toggle.

signal action_feedback(result: ActionResult)
signal cooking_feedback(kind: String)
signal classic_requested(instance_id: StringName)
signal overlay_visibility_changed(opened: bool, instance_id: StringName)

var _session: GameSession
var _text: UiText
var _catalog: WorldDishCatalog
var _instance_id: StringName = &""
var _filter_region: String = "all"
var _showing_cookbook: bool = false
var _shelf_page: int = 0
const SHELF_PAGE_SIZE := 5

var _title_label := Label.new()
var _stars_label := Label.new()
var _order_pills := HBoxContainer.new()
var _clean_btn := Button.new()
var _cookbook_btn := Button.new()
var _classic_btn := Button.new()
var _close_btn := Button.new()

var _filter_row := HBoxContainer.new()
var _shelf_scroll := ScrollContainer.new()
var _shelf_row := HBoxContainer.new()

var _stage_wrap := VBoxContainer.new()
var _stage := UnifiedCookingStage.new()
var _stage_hint := Label.new()
var _action_btn := Button.new()
var _back_to_shelf_btn := Button.new()
var _status_label := Label.new()

var _active_dish: Dictionary = {}
var _active_job_id: StringName = &""


func configure(text: UiText, session: GameSession, catalog: WorldDishCatalog = null) -> void:
	_text = text
	_session = session
	_catalog = catalog if catalog != null else WorldDishCatalog.new()
	theme = text.make_theme() if text != null else null
	_build_ui()
	hide()


func catalog() -> WorldDishCatalog:
	return _catalog


func stage() -> UnifiedCookingStage:
	return _stage


func _build_ui() -> void:
	anchor_left = 0.04
	anchor_right = 0.96
	anchor_top = 0.56
	anchor_bottom = 0.98
	offset_left = 0.0
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0
	clip_contents = true

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.10, 0.08, 0.94)
	bg.border_color = Color(0.84, 0.64, 0.34, 0.95)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(12)
	bg.set_content_margin_all(10)
	add_theme_stylebox_override("panel", bg)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	# Compact top header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	_title_label.add_theme_font_size_override("font_size", 17)
	_title_label.add_theme_color_override("font_color", Color(0.99, 0.92, 0.78))
	header.add_child(_title_label)

	_stars_label.add_theme_font_size_override("font_size", 13)
	_stars_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.36))
	header.add_child(_stars_label)

	_order_pills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_order_pills.add_theme_constant_override("separation", 6)
	header.add_child(_order_pills)

	for btn in [_clean_btn, _cookbook_btn, _classic_btn, _close_btn]:
		btn.custom_minimum_size = Vector2(44, 34)
		header.add_child(btn)

	_clean_btn.pressed.connect(_on_clean_pressed)
	_cookbook_btn.pressed.connect(_toggle_cookbook)
	_classic_btn.pressed.connect(func():
		hide()
		classic_requested.emit(_instance_id)
	)
	_close_btn.pressed.connect(func(): close_overlay())

	# Region filter pills row
	_filter_row.add_theme_constant_override("separation", 6)
	root.add_child(_filter_row)

	# Dish shelf (Order-first + spotlight cards)
	_shelf_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shelf_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shelf_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(_shelf_scroll)

	_shelf_row.add_theme_constant_override("separation", 10)
	_shelf_scroll.add_child(_shelf_row)

	# Active mini-game stage wrap (hidden until a dish is selected)
	_stage_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_wrap.add_theme_constant_override("separation", 6)
	_stage_wrap.hide()
	root.add_child(_stage_wrap)

	_stage_hint.add_theme_font_size_override("font_size", 13)
	_stage_hint.add_theme_color_override("font_color", Color(0.95, 0.86, 0.68))
	_stage_wrap.add_child(_stage_hint)
	_stage_wrap.add_child(_stage)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	_stage_wrap.add_child(controls)

	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.custom_minimum_size = Vector2(220, 44)
	_action_btn.button_down.connect(func(): _stage.set_holding(true))
	_action_btn.button_up.connect(func(): _stage.set_holding(false))
	controls.add_child(_action_btn)

	_back_to_shelf_btn.custom_minimum_size = Vector2(110, 44)
	_back_to_shelf_btn.pressed.connect(_show_shelf_mode)
	controls.add_child(_back_to_shelf_btn)

	_stage.step_hit.connect(_on_stage_step_hit)
	_stage.dish_completed.connect(_on_stage_dish_completed)

	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.84, 0.94, 0.72))
	root.add_child(_status_label)


func present(instance_id: StringName) -> void:
	_instance_id = instance_id
	_showing_cookbook = false
	_active_dish = {}
	_active_job_id = &""
	_show_shelf_mode()
	_refresh_all()
	show()
	overlay_visibility_changed.emit(true, _instance_id)


func close_overlay() -> void:
	if visible:
		hide()
		overlay_visibility_changed.emit(false, _instance_id)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel"):
		if _stage_wrap.visible:
			_show_shelf_mode()
		else:
			close_overlay()
		get_viewport().set_input_as_handled()
		return
	if _stage_wrap.visible and event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		_stage.set_holding(event.pressed)
		get_viewport().set_input_as_handled()


func _toggle_cookbook() -> void:
	_showing_cookbook = not _showing_cookbook
	_show_shelf_mode()
	_refresh_all()


func _show_shelf_mode() -> void:
	_stage_wrap.hide()
	_filter_row.show()
	_shelf_scroll.show()


func _refresh_all() -> void:
	var ar := WorldDishCatalog.is_arabic()
	_title_label.text = ("مطبخ الكشك الموحد" if not _showing_cookbook else "أطباق العالم والمتوسط") if ar else ("Unified Kiosk Kitchen" if not _showing_cookbook else "World & Mediterranean Cookbook")
	_stars_label.text = "★ %d %s" % [_catalog.mastery_stars(), "نَفَس حلو" if ar else "Mastery"]
	_cookbook_btn.text = ("📖 المطبخ" if _showing_cookbook else "🌍 أطباق العالم") if ar else ("📖 Cook" if _showing_cookbook else "🌍 World Dishes")
	_classic_btn.text = "الكلاسيكي" if ar else "Classic"
	_close_btn.text = "✕"
	_back_to_shelf_btn.text = "رجوع للأطباق" if ar else "Back"

	_refresh_clean_button(ar)
	_refresh_order_pills(ar)
	_refresh_filters(ar)
	_refresh_dish_shelf(ar)


func _refresh_clean_button(ar: bool) -> void:
	_clean_btn.hide()
	if _session == null or _instance_id == &"":
		return
	var st := _session.workflow.station_status(_instance_id)
	var clean := float(st.get("cleanliness", 100.0))
	if clean < 85.0:
		_clean_btn.text = ("🧽 %d%%" % int(round(clean))) if ar else ("🧽 %d%%" % int(round(clean)))
		_clean_btn.show()


func _on_clean_pressed() -> void:
	if _session == null or _instance_id == &"":
		return
	var res: ActionResult = _session.call("clean_station", _instance_id) if _session.has_method("clean_station") else ActionResult.success()
	action_feedback.emit(res)
	_status_label.text = "✨ تم تنظيف المحطة!" if WorldDishCatalog.is_arabic() else "✨ Station sparkling clean!"
	_refresh_clean_button(WorldDishCatalog.is_arabic())


func _active_order_foods() -> PackedStringArray:
	var foods := PackedStringArray()
	if _session == null or _session.visitors == null:
		return foods
	if _session.visitors.has_method("active_orders"):
		for ord in _session.visitors.active_orders():
			if ord is Dictionary and ord.has("food_id"):
				foods.append(str(ord.food_id))
	return foods


func _refresh_order_pills(ar: bool) -> void:
	for c in _order_pills.get_children():
		c.queue_free()
	var orders := _active_order_foods()
	if orders.is_empty():
		var hint := Label.new()
		hint.text = "جاهز لأي طلب ✨" if ar else "Ready to cook ✨"
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", Color(0.74, 0.70, 0.62))
		_order_pills.add_child(hint)
		return
	for fid in orders:
		var pill := Label.new()
		var d := _catalog.dish(fid)
		var nm := WorldDishCatalog.localized_name(d, ar) if not d.is_empty() else fid
		pill.text = ("🔔 طلب: %s" % nm) if ar else ("🔔 Order: %s" % nm)
		pill.add_theme_font_size_override("font_size", 12)
		pill.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
		_order_pills.add_child(pill)


func _refresh_filters(ar: bool) -> void:
	for c in _filter_row.get_children():
		c.queue_free()
	var tabs := [
		["all", "المميزة" if ar else "Featured"],
		["egypt", "مصر" if ar else "Egypt"],
		["levant", "الشام" if ar else "Levant"],
		["north_africa", "شمال أفريقيا" if ar else "North Africa"],
		["mediterranean", "المتوسط" if ar else "Mediterranean"],
		["classic_local", "شعبي محلي" if ar else "Local Classics"],
	]
	for pair in tabs:
		var fid: String = pair[0]
		var lbl: String = pair[1]
		var b := Button.new()
		b.text = lbl
		b.custom_minimum_size = Vector2(0, 30)
		b.disabled = (_filter_region == fid)
		b.pressed.connect(func():
			_filter_region = fid
			_shelf_page = 0
			_refresh_all()
		)
		_filter_row.add_child(b)


func _refresh_dish_shelf(ar: bool) -> void:
	for c in _shelf_row.get_children():
		c.queue_free()
	var include_local := (_filter_region == "classic_local")
	var dishes := _catalog.dishes_sorted(_filter_region, include_local, _active_order_foods())
	var total_pages := maxi(1, int(ceil(float(dishes.size()) / float(SHELF_PAGE_SIZE))))
	_shelf_page = clampi(_shelf_page, 0, total_pages - 1)
	if total_pages > 1:
		var prev_btn := Button.new()
		prev_btn.text = "◀"
		prev_btn.custom_minimum_size = Vector2(36, 118)
		prev_btn.disabled = (_shelf_page <= 0)
		prev_btn.pressed.connect(func():
			_shelf_page = maxi(0, _shelf_page - 1)
			_refresh_dish_shelf(WorldDishCatalog.is_arabic())
		)
		_shelf_row.add_child(prev_btn)
	var start_idx := _shelf_page * SHELF_PAGE_SIZE
	var end_idx := mini(dishes.size(), start_idx + SHELF_PAGE_SIZE)
	for i in range(start_idx, end_idx):
		_shelf_row.add_child(_make_dish_card(dishes[i], ar))
	if total_pages > 1:
		var next_btn := Button.new()
		next_btn.text = "▶"
		next_btn.custom_minimum_size = Vector2(36, 118)
		next_btn.disabled = (_shelf_page >= total_pages - 1)
		next_btn.pressed.connect(func():
			_shelf_page = mini(total_pages - 1, _shelf_page + 1)
			_refresh_dish_shelf(WorldDishCatalog.is_arabic())
		)
		_shelf_row.add_child(next_btn)


func _make_dish_card(d: Dictionary, ar: bool) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(168, 128)
	var unlocked := bool(d.get("unlocked", false))
	var ordered := bool(d.get("is_ordered", false))

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.24, 0.18, 0.12, 0.96) if unlocked else Color(0.16, 0.14, 0.13, 0.85)
	sb.border_color = Color(1.0, 0.84, 0.30) if ordered else (Color(d.get("color_hex", "#D98A3C")) if unlocked else Color(0.42, 0.38, 0.34))
	sb.set_border_width_all(2 if ordered else 1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", sb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)

	var glyph := ItemGlyph.new()
	glyph.custom_minimum_size = Vector2(32, 32)
	glyph.configure({}, str(d.get("icon_id", "tea")))
	top.add_child(glyph)

	var verb := str(d.get("verb", "pour"))
	var verb_badge := Label.new()
	var v_ar := "صبّ" if verb == "pour" else ("إيقاع" if verb == "rhythm" else "توقيت")
	var v_en := "Pour" if verb == "pour" else ("Rhythm" if verb == "rhythm" else "Timing")
	verb_badge.text = ("🔔 " if ordered else "") + (v_ar if ar else v_en)
	verb_badge.add_theme_font_size_override("font_size", 11)
	verb_badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	verb_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	verb_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(verb_badge)

	var title := Label.new()
	title.text = WorldDishCatalog.localized_name(d, ar)
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 34)
	if unlocked:
		btn.text = "اطبخ الآن!" if ar else "Cook Now!"
		btn.pressed.connect(func(): start_cooking_dish(d))
	else:
		var cost := int(d.get("unlock_cost_egp", 0))
		var stars := int(d.get("unlock_stars", 0))
		btn.text = ("🔓 %d ج / ★%d" % [cost, stars]) if ar else ("🔓 %d EGP / ★%d" % [cost, stars])
		btn.pressed.connect(func(): _try_unlock_dish(d))
	col.add_child(btn)
	return card


func _try_unlock_dish(d: Dictionary) -> void:
	var ar := WorldDishCatalog.is_arabic()
	var cash := 9999.0
	if _session != null and _session.economy != null and _session.economy.has_method("balance"):
		cash = float(_session.economy.balance(&"cash")) / 100.0
	var res := _catalog.unlock_dish(str(d.get("id", "")), cash)
	if bool(res.get("ok", false)):
		cooking_feedback.emit("mastery")
		_status_label.text = ("🎉 تم فتح طبق %s!" % WorldDishCatalog.localized_name(d, ar)) if ar else ("🎉 Unlocked %s!" % WorldDishCatalog.localized_name(d, ar))
		_refresh_all()
	else:
		var reason := str(res.get("reason", ""))
		if reason == "needs_stars":
			_status_label.text = ("محتاج ★%d نَفَس حلو لفتح الطبق" % int(res.get("required_stars", 1))) if ar else ("Needs ★%d Cozy Mastery stars to unlock" % int(res.get("required_stars", 1)))
		else:
			_status_label.text = ("الرصيد غير كافٍ (%d ج)" % int(d.get("unlock_cost_egp", 0))) if ar else ("Needs %d EGP to unlock" % int(d.get("unlock_cost_egp", 0)))


func start_cooking_dish(d: Dictionary) -> void:
	_active_dish = d.duplicate(true)
	_active_job_id = &""
	var ar := WorldDishCatalog.is_arabic()

	# If canonical recipe exists in session.workflow and is eligible, start real job seamlessly
	var canonical_recipe := str(d.get("canonical_recipe_id", ""))
	if _session != null and not canonical_recipe.is_empty() and _instance_id != &"":
		var loc: StringName = _session.location_id
		var res := _session.workflow.start(StringName(canonical_recipe), loc, PackedStringArray([str(_instance_id)]))
		if res.ok and res.details.has("job_id"):
			_active_job_id = StringName(str(res.details.job_id))

	_filter_row.hide()
	_shelf_scroll.hide()
	_stage_wrap.show()

	var verb := str(d.get("verb", "pour"))
	var vinfo := _catalog.verb_info(verb)
	_stage_hint.text = "%s — %s" % [
		WorldDishCatalog.localized_name(d, ar),
		str(vinfo.get("hint_ar", "") if ar else vinfo.get("hint_en", ""))
	]
	if verb == "pour":
		_action_btn.text = "اضغط واستمر للصبّ (Space)" if ar else "Hold to Pour (Space)"
	elif verb == "rhythm":
		_action_btn.text = "اضغط على الإيقاع! (Space)" if ar else "Tap on the Beat! (Space)"
	else:
		_action_btn.text = "ارفع في اللحظة الذهبية! (Space)" if ar else "Pull in Golden Zone! (Space)"

	_stage.start_dish(d)
	_status_label.text = ""


func _on_stage_step_hit(sweet_spot: bool, _combo: int) -> void:
	cooking_feedback.emit("mastery" if sweet_spot else "step")
	if _session != null and _active_job_id != &"":
		var job := _session.workflow.job(_active_job_id)
		if not job.is_empty():
			CozyMastery.record(job, sweet_spot)


func _on_stage_dish_completed(dish: Dictionary, mastery_hits: int, _quality_tier: int) -> void:
	var ar := WorldDishCatalog.is_arabic()
	if mastery_hits >= 1:
		_catalog.add_mastery_star(1)
	cooking_feedback.emit("complete")
	var name_s := WorldDishCatalog.localized_name(dish, ar)
	_status_label.text = ("✨ %s جاهز للتقديم! (+★ نَفَس حلو)" % name_s) if ar else ("✨ %s ready to serve! (+★ Mastery)" % name_s)
	_refresh_all()
	_show_shelf_mode()
