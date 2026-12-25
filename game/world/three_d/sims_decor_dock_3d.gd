class_name SimsDecorDock3D
extends PanelContainer
## Mini Sims 4 Build & Decorate Dock for Kiosk on the Nile (3D presentation layer).
## Upgraded with crisp 48x48 visual thumbnail cards across all 3 tabs:
##   1. Furniture (فرش وأثاث): 11 procedural pixel-art furniture thumbnails, 0.5m grid deploy/move/rotate/remove.
##   2. Walls & Wallpapers (دهان وورق حائط): 13 real texture swatches (8 Cairo paints + 5 early-2000s wallpapers),
##      Single Wall (حائط واحد) OR Whole Room (غرفة كاملة).
##   3. Floors (الأرضيات والبلاط): 8 real tile/ceramic/parquet/terrazzo/andalusi/herringbone texture thumbnails.
## Plus Sims 3/4 unowned apartment lock & ownership toggle button.

const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")

const CATALOG_ITEMS := [
	{"id": &"salon_sofa",   "label": "كنبة صالون",  "path": "res://assets/three_d/modular/mod_salon_sofa_cairo.glb",   "radius": 0.95},
	{"id": &"armchair",     "label": "فوتيه",       "path": "res://assets/three_d/modular/mod_armchair_cairo.glb",     "radius": 0.55},
	{"id": &"dining_table", "label": "سفرة خشب",    "path": "res://assets/three_d/modular/mod_dining_table_cairo.glb", "radius": 0.72},
	{"id": &"tv_crt",       "label": "تلفزيون CRT", "path": "res://assets/three_d/modular/mod_tv_stand_crt_cairo.glb", "radius": 0.55},
	{"id": &"wardrobe",     "label": "دولاب",       "path": "res://assets/three_d/modular/mod_wardrobe_cairo.glb",     "radius": 0.72},
	{"id": &"bed",          "label": "سرير",        "path": "res://assets/three_d/modular/prop_bed_cairo.glb",         "radius": 0.95},
	{"id": &"kanaba",       "label": "كنبة بلدي",   "path": "res://assets/three_d/modular/prop_kanaba.glb",            "radius": 0.85},
	{"id": &"chair",        "label": "كرسي",        "path": "res://assets/three_d/kiosk/home_chair.glb",               "radius": 0.42},
	{"id": &"desk",         "label": "مكتب",        "path": "res://assets/three_d/kiosk/rooftop_desk.glb",             "radius": 0.65},
	{"id": &"fridge",       "label": "تلاجة",       "path": "res://assets/three_d/kiosk/fridge.glb",                   "radius": 0.55},
	{"id": &"plant",        "label": "زرعة",        "path": "res://assets/three_d/kiosk/rooftop_plant_pot.glb",        "radius": 0.35},
]

signal closed
signal apartment_ownership_toggled(apt_id: StringName, owned: bool)

static var _furn_thumb_cache: Dictionary = {}

var active_tab: StringName = &"furniture" # &"furniture", &"walls", &"floors"
var wall_scope: StringName = &"room"      # &"wall" (حائط واحد) or &"room" (غرفة كاملة)
var selected_wall_style: StringName = &"wp_damask_gold"
var selected_floor_style: StringName = &"floor_andalusi"
var selected_catalog_id: StringName = &""

var _surface_cat: CairoSurfaceCatalog3D
var _placed_root: Node3D
var _placed_items: Array[Dictionary] = []
var _selected_placed_idx: int = -1
var _selection_ring: MeshInstance3D
var _scene_cache: Dictionary = {}

var _tab_btns: Dictionary = {}
var _tab_pages: Dictionary = {}
var _furn_cards: Dictionary = {}
var _wall_cards: Dictionary = {}
var _floor_cards: Dictionary = {}
var _wall_scope_btn: Button
var _target_opt: OptionButton
var _apt2_toggle_btn: Button
var _status_lbl: Label
var _rotate_btn: Button
var _remove_btn: Button
var _current_floor_y: float = 0.0

func configure(surface_cat: CairoSurfaceCatalog3D, placed_root: Node3D) -> void:
	_surface_cat = surface_cat
	_placed_root = placed_root
	_build_selection_ring()
	_build_ui()
	hide()

func open_for_floor(floor_y: float) -> void:
	_current_floor_y = floor_y
	_refresh_targets()
	_update_furniture_buttons()
	_sync_apt2_button()
	show()

func close_dock() -> void:
	_clear_selection()
	selected_catalog_id = &""
	_highlight_cards(_furn_cards, &"")
	hide()
	closed.emit()

func set_floor_y(floor_y: float) -> void:
	_current_floor_y = floor_y
	if visible:
		_refresh_targets()
		_update_selection_ring()
		_sync_apt2_button()

func sync_ownership_ui() -> void:
	_sync_apt2_button()
	_refresh_targets()

func rotate_selected() -> bool:
	if _selected_placed_idx < 0 or _selected_placed_idx >= _placed_items.size():
		return false
	var rec: Dictionary = _placed_items[_selected_placed_idx]
	rec.rot_steps = (int(rec.rot_steps) + 1) % 4
	(rec.node as Node3D).rotation.y = float(rec.rot_steps) * PI * 0.5
	_status_lbl.text = "تم لف القطعة %d°" % [int(rec.rot_steps) * 90]
	return true

func remove_selected() -> bool:
	if _selected_placed_idx < 0 or _selected_placed_idx >= _placed_items.size():
		return false
	var rec: Dictionary = _placed_items[_selected_placed_idx]
	if is_instance_valid(rec.node):
		(rec.node as Node3D).queue_free()
	_placed_items.remove_at(_selected_placed_idx)
	_selected_placed_idx = -1
	_update_selection_ring()
	_update_furniture_buttons()
	_status_lbl.text = "تم تخزين / إزالة القطعة."
	return true

func place_catalog_item(catalog_id: StringName, xz: Vector2, floor_y: float, rot_steps: int = 0) -> int:
	if _surface_cat != null and not _surface_cat.is_point_editable(xz, floor_y):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "الشقة دي مش ملكك حالياً — افتحها أو استأجرها الأول!"
		return -1
	var spec := _find_catalog(catalog_id)
	if spec.is_empty() or not is_instance_valid(_placed_root):
		return -1
	var scene: PackedScene = _load_scene(str(spec.path))
	if scene == null:
		return -1
	var snapped := Vector2(roundf(xz.x * 2.0) * 0.5, roundf(xz.y * 2.0) * 0.5)
	var inst: Node3D = scene.instantiate()
	inst.position = Vector3(snapped.x, floor_y + 0.02, snapped.y)
	inst.rotation.y = float(rot_steps % 4) * PI * 0.5
	_placed_root.add_child(inst)
	_placed_items.append({
		"catalog_id": catalog_id,
		"label": str(spec.label),
		"node": inst,
		"floor_y": floor_y,
		"pos": snapped,
		"rot_steps": rot_steps % 4,
		"radius": float(spec.radius),
	})
	_selected_placed_idx = _placed_items.size() - 1
	_update_selection_ring()
	_update_furniture_buttons()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "تم وضع %s — اضغط مكان تاني لتحريكه أو R للف" % [str(spec.label)]
	return _selected_placed_idx

func handle_world_click(world_xz: Vector2, floor_y: float) -> bool:
	if not visible:
		return false
	_current_floor_y = floor_y

	if _surface_cat != null and not _surface_cat.is_point_editable(world_xz, floor_y):
		_status_lbl.text = "الشقة دي مش ملكك حالياً — افتحها أو استأجرها الأول!"
		return true

	if active_tab == &"furniture":
		if not selected_catalog_id.is_empty():
			var cid := selected_catalog_id
			selected_catalog_id = &""
			_highlight_cards(_furn_cards, &"")
			place_catalog_item(cid, world_xz, floor_y, 0)
			return true
		var hit_idx := _pick_placed_at(world_xz, floor_y)
		if hit_idx >= 0:
			_selected_placed_idx = hit_idx
			_update_selection_ring()
			_update_furniture_buttons()
			_status_lbl.text = "مختار: %s — اضغط أي نقطة على الأرض لتحريكه أو R للف" % [str(_placed_items[hit_idx].label)]
			return true
		if _selected_placed_idx >= 0 and _selected_placed_idx < _placed_items.size():
			var rec: Dictionary = _placed_items[_selected_placed_idx]
			var snapped := Vector2(roundf(world_xz.x * 2.0) * 0.5, roundf(world_xz.y * 2.0) * 0.5)
			rec.pos = snapped
			rec.floor_y = floor_y
			(rec.node as Node3D).position = Vector3(snapped.x, floor_y + 0.02, snapped.y)
			_update_selection_ring()
			_status_lbl.text = "تم تحريك %s إلى (%.1f, %.1f)" % [str(rec.label), snapped.x, snapped.y]
			return true
		return false

	elif active_tab == &"walls":
		if _surface_cat == null:
			return false
		if wall_scope == &"wall":
			var wid := _surface_cat.wall_at_point(world_xz, floor_y, 1.15)
			if not wid.is_empty():
				if _surface_cat.apply_wall_paint(wid, selected_wall_style):
					_status_lbl.text = "تم تطبيق التصميم على الحائط (%s)" % [_surface_cat.wall_label(wid)]
				return true
		else:
			var rid := _surface_cat.room_at_point(world_xz, floor_y)
			if not rid.is_empty():
				if _surface_cat.apply_room_paint(rid, selected_wall_style):
					_status_lbl.text = "تم تطبيق التصميم على الغرفة (%s)" % [_surface_cat.room_label(rid)]
				return true
		return false

	elif active_tab == &"floors":
		if _surface_cat == null:
			return false
		var rid := _surface_cat.room_at_point(world_xz, floor_y)
		if not rid.is_empty():
			if _surface_cat.apply_room_floor(rid, selected_floor_style):
				_status_lbl.text = "تم تغيير أرضية (%s)" % [_surface_cat.room_label(rid)]
			return true
		return false

	return false

func _pick_placed_at(xz: Vector2, floor_y: float) -> int:
	var best := -1
	var best_d := 999.0
	for i in range(_placed_items.size()):
		var rec: Dictionary = _placed_items[i]
		if absf(float(rec.floor_y) - floor_y) > 1.2:
			continue
		var d := xz.distance_to(rec.pos as Vector2)
		if d <= float(rec.radius) + 0.25 and d < best_d:
			best_d = d
			best = i
	return best

func _find_catalog(cid: StringName) -> Dictionary:
	for item in CATALOG_ITEMS:
		if item.id == cid:
			return item
	return {}

func _load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	var res := load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res
	return null

func _build_selection_ring() -> void:
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "DecorSelectionRing"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.72
	cyl.bottom_radius = 0.76
	cyl.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.26, 0.78, 0.54, 0.55)
	cyl.material = mat
	_selection_ring.mesh = cyl
	_selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selection_ring.visible = false
	if is_instance_valid(_placed_root):
		_placed_root.add_child(_selection_ring)

func _update_selection_ring() -> void:
	if not is_instance_valid(_selection_ring):
		return
	if _selected_placed_idx < 0 or _selected_placed_idx >= _placed_items.size():
		_selection_ring.visible = false
		return
	var rec: Dictionary = _placed_items[_selected_placed_idx]
	var p: Vector2 = rec.pos
	_selection_ring.position = Vector3(p.x, float(rec.floor_y) + 0.035, p.y)
	var sc := clampf(float(rec.radius) / 0.65, 0.55, 1.55)
	_selection_ring.scale = Vector3(sc, 1.0, sc)
	_selection_ring.visible = true

func _clear_selection() -> void:
	_selected_placed_idx = -1
	_update_selection_ring()
	_update_furniture_buttons()

func _update_furniture_buttons() -> void:
	var has_sel := (_selected_placed_idx >= 0 and _selected_placed_idx < _placed_items.size())
	if is_instance_valid(_rotate_btn): _rotate_btn.disabled = not has_sel
	if is_instance_valid(_remove_btn): _remove_btn.disabled = not has_sel

func _sync_apt2_button() -> void:
	if not is_instance_valid(_apt2_toggle_btn) or _surface_cat == null:
		return
	var is_lower := _current_floor_y < -1.0
	_apt2_toggle_btn.visible = is_lower
	var owned := _surface_cat.is_apartment_owned(&"apt2")
	_apt2_toggle_btn.text = "شقة ٢: مفتوحة" if owned else "شقة ٢: مقفولة"

func _make_card_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.28, 0.24, 0.19, 0.96) if selected else Color(0.20, 0.18, 0.15, 0.92)
	sb.border_color = Color("#e8b85c") if selected else Color("#5e5140")
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(4)
	return sb

func _build_thumbnail_card(tex: Texture2D, label_text: String, on_click: Callable) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(78, 76)
	btn.add_theme_stylebox_override("normal", _make_card_style(false))
	btn.add_theme_stylebox_override("hover", _make_card_style(true))
	btn.add_theme_stylebox_override("pressed", _make_card_style(true))
	btn.pressed.connect(on_click)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 4
	vbox.offset_right = -4
	vbox.offset_top = 4
	vbox.offset_bottom = -3
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	btn.add_child(vbox)

	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(46, 46)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tr)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#f2eadb"))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(lbl)

	return btn

func _highlight_cards(cards: Dictionary, active_id: StringName) -> void:
	for k in cards.keys():
		var b: Button = cards[k]
		if is_instance_valid(b):
			b.add_theme_stylebox_override("normal", _make_card_style(k == active_id))

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 18
	offset_right = -18
	offset_top = -208
	offset_bottom = -10

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.12, 0.10, 0.94)
	sb.border_color = Color(0.78, 0.65, 0.44, 0.88)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 6)
	add_child(root_v)

	# Top bar: 3 Tabs + Status + Apt2 Lock Toggle + Close
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	root_v.add_child(top)

	for tab_spec in [
		{"id": &"furniture", "label": "فرش وأثاث"},
		{"id": &"walls",     "label": "دهان وورق حائط"},
		{"id": &"floors",    "label": "الأرضيات والبلاط"},
	]:
		var btn := Button.new()
		btn.text = tab_spec.label
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(120, 30)
		var tid: StringName = tab_spec.id
		btn.pressed.connect(func(): _switch_tab(tid))
		top.add_child(btn)
		_tab_btns[tid] = btn

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.text = "اختر قطعة أثاث أو ورق حائط أو بلاط من القائمة بالصور:"
	_status_lbl.clip_text = true
	top.add_child(_status_lbl)

	_apt2_toggle_btn = Button.new()
	_apt2_toggle_btn.text = "شقة ٢: مقفولة"
	_apt2_toggle_btn.focus_mode = Control.FOCUS_NONE
	_apt2_toggle_btn.custom_minimum_size = Vector2(114, 30)
	_apt2_toggle_btn.pressed.connect(func():
		if _surface_cat == null:
			return
		var next_owned := not _surface_cat.is_apartment_owned(&"apt2")
		apartment_ownership_toggled.emit(&"apt2", next_owned)
	)
	top.add_child(_apt2_toggle_btn)

	var close_btn := Button.new()
	close_btn.text = "إغلاق ✕"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(72, 30)
	close_btn.pressed.connect(close_dock)
	top.add_child(close_btn)

	# Page 1: Furniture (48x48 Pixel-Art Thumbnail Cards!)
	var p_furn := VBoxContainer.new()
	p_furn.add_theme_constant_override("separation", 6)
	root_v.add_child(p_furn)
	_tab_pages[&"furniture"] = p_furn

	var furn_scroll := ScrollContainer.new()
	furn_scroll.custom_minimum_size.y = 84
	furn_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_furn.add_child(furn_scroll)
	var furn_row := HBoxContainer.new()
	furn_row.add_theme_constant_override("separation", 6)
	furn_scroll.add_child(furn_row)
	for item in CATALOG_ITEMS:
		var cid: StringName = item.id
		var lbl: String = str(item.label)
		var card := _build_thumbnail_card(_get_furniture_thumbnail(cid), lbl, func():
			selected_catalog_id = cid
			_highlight_cards(_furn_cards, cid)
			_status_lbl.text = "اضغط في أي مكان على الأرض لوضع: %s" % [lbl]
		)
		furn_row.add_child(card)
		_furn_cards[cid] = card

	var furn_actions := HBoxContainer.new()
	furn_actions.add_theme_constant_override("separation", 6)
	p_furn.add_child(furn_actions)
	_rotate_btn = Button.new()
	_rotate_btn.text = "لف 90° (R)"
	_rotate_btn.focus_mode = Control.FOCUS_NONE
	_rotate_btn.custom_minimum_size = Vector2(110, 30)
	_rotate_btn.pressed.connect(rotate_selected)
	furn_actions.add_child(_rotate_btn)

	_remove_btn = Button.new()
	_remove_btn.text = "تخزين / إزالة"
	_remove_btn.focus_mode = Control.FOCUS_NONE
	_remove_btn.custom_minimum_size = Vector2(120, 30)
	_remove_btn.pressed.connect(remove_selected)
	furn_actions.add_child(_remove_btn)

	# Page 2: Walls & Wallpapers (13 Real Swatch/Wallpaper Thumbnail Cards!)
	var p_walls := VBoxContainer.new()
	p_walls.add_theme_constant_override("separation", 6)
	root_v.add_child(p_walls)
	_tab_pages[&"walls"] = p_walls

	var wall_top := HBoxContainer.new()
	wall_top.add_theme_constant_override("separation", 8)
	p_walls.add_child(wall_top)

	_wall_scope_btn = Button.new()
	_wall_scope_btn.text = "الوضع: غرفة كاملة"
	_wall_scope_btn.focus_mode = Control.FOCUS_NONE
	_wall_scope_btn.custom_minimum_size = Vector2(148, 30)
	_wall_scope_btn.pressed.connect(func():
		wall_scope = &"wall" if wall_scope == &"room" else &"room"
		_wall_scope_btn.text = "الوضع: حائط واحد" if wall_scope == &"wall" else "الوضع: غرفة كاملة"
		_refresh_targets()
	)
	wall_top.add_child(_wall_scope_btn)

	_target_opt = OptionButton.new()
	_target_opt.focus_mode = Control.FOCUS_NONE
	_target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_opt.custom_minimum_size.y = 30
	wall_top.add_child(_target_opt)

	var apply_wall_btn := Button.new()
	apply_wall_btn.text = "طبّق التصميم"
	apply_wall_btn.focus_mode = Control.FOCUS_NONE
	apply_wall_btn.custom_minimum_size = Vector2(110, 30)
	apply_wall_btn.pressed.connect(_apply_selected_wall_dropdown)
	wall_top.add_child(apply_wall_btn)

	var wall_scroll := ScrollContainer.new()
	wall_scroll.custom_minimum_size.y = 84
	wall_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_walls.add_child(wall_scroll)
	var swatch_row := HBoxContainer.new()
	swatch_row.add_theme_constant_override("separation", 6)
	wall_scroll.add_child(swatch_row)
	for sid in SurfaceCatalog.WALL_STYLES.keys():
		var spec: Dictionary = SurfaceCatalog.WALL_STYLES[sid]
		var style_id: StringName = sid
		var card := _build_thumbnail_card(SurfaceCatalog.get_wall_texture(style_id), str(spec.label_ar), func():
			selected_wall_style = style_id
			_highlight_cards(_wall_cards, style_id)
			_apply_selected_wall_dropdown()
		)
		swatch_row.add_child(card)
		_wall_cards[style_id] = card

	# Page 3: Floors (8 Real Tile/Ceramic/Parquet/Andalusi/Herringbone Thumbnail Cards!)
	var p_floors := VBoxContainer.new()
	p_floors.add_theme_constant_override("separation", 6)
	root_v.add_child(p_floors)
	_tab_pages[&"floors"] = p_floors

	var floor_hint := Label.new()
	floor_hint.text = "اختر نقشة الأرضية أو السيراميك أو الباركيه ثم اضغط على أي غرفة:"
	p_floors.add_child(floor_hint)

	var floor_scroll := ScrollContainer.new()
	floor_scroll.custom_minimum_size.y = 84
	floor_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_floors.add_child(floor_scroll)
	var floor_row := HBoxContainer.new()
	floor_row.add_theme_constant_override("separation", 6)
	floor_scroll.add_child(floor_row)
	for fid in SurfaceCatalog.FLOOR_STYLES.keys():
		var fspec: Dictionary = SurfaceCatalog.FLOOR_STYLES[fid]
		var fl_id: StringName = fid
		var card := _build_thumbnail_card(SurfaceCatalog.get_floor_texture(fl_id), str(fspec.label_ar), func():
			selected_floor_style = fl_id
			_highlight_cards(_floor_cards, fl_id)
			if _surface_cat != null and _target_opt.selected >= 0 and wall_scope == &"room":
				var rid := StringName(str(_target_opt.get_item_metadata(_target_opt.selected)))
				if not rid.is_empty():
					if _surface_cat.apply_room_floor(rid, fl_id):
						_status_lbl.text = "تم تغيير أرضية (%s) إلى %s" % [_surface_cat.room_label(rid), str(fspec.label_ar)]
						return
			_status_lbl.text = "اضغط داخل أي غرفة لتطبيق: %s" % [str(fspec.label_ar)]
		)
		floor_row.add_child(card)
		_floor_cards[fl_id] = card

	_highlight_cards(_wall_cards, selected_wall_style)
	_highlight_cards(_floor_cards, selected_floor_style)
	_switch_tab(&"furniture")

func _switch_tab(tab: StringName) -> void:
	active_tab = tab
	for k in _tab_pages.keys():
		(_tab_pages[k] as Control).visible = (k == tab)
	if tab == &"walls" or tab == &"floors":
		_refresh_targets()

func _refresh_targets() -> void:
	if _surface_cat == null or not is_instance_valid(_target_opt):
		return
	_target_opt.clear()
	if wall_scope == &"wall" and active_tab == &"walls":
		for wid in _surface_cat.wall_ids_for_floor(_current_floor_y, true):
			_target_opt.add_item(_surface_cat.wall_label(wid))
			_target_opt.set_item_metadata(_target_opt.item_count - 1, str(wid))
	else:
		for rid in _surface_cat.room_ids_for_floor(_current_floor_y, true):
			_target_opt.add_item(_surface_cat.room_label(rid))
			_target_opt.set_item_metadata(_target_opt.item_count - 1, str(rid))

func _apply_selected_wall_dropdown() -> void:
	if _surface_cat == null or _target_opt.selected < 0:
		return
	var tid := StringName(str(_target_opt.get_item_metadata(_target_opt.selected)))
	if tid.is_empty():
		return
	if wall_scope == &"wall":
		if _surface_cat.apply_wall_paint(tid, selected_wall_style):
			_status_lbl.text = "تم تطبيق التصميم على الحائط: %s" % [_surface_cat.wall_label(tid)]
	else:
		if _surface_cat.apply_room_paint(tid, selected_wall_style):
			_status_lbl.text = "تم تطبيق التصميم على الغرفة: %s" % [_surface_cat.room_label(tid)]

# --- Crisp 48x48 Procedural Pixel-Art Furniture Thumbnails ---
static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(img.get_width(), x0 + w)):
			img.set_pixel(x, y, col)

static func _get_furniture_thumbnail(cid: StringName) -> Texture2D:
	if _furn_thumb_cache.has(cid):
		return _furn_thumb_cache[cid]
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color("#2b2620"))
	# Subtle floor shadow oval
	_fill_rect(img, 8, 38, 32, 4, Color("#1f1b17"))

	var wood := Color("#7d4f2a")
	var wood_lt := Color("#a26b3c")
	var cream := Color("#e6d8be")
	var teal := Color("#356d65")
	var crimson := Color("#8e342d")
	var gold := Color("#d4a44a")
	var slate := Color("#545b63")

	match cid:
		&"salon_sofa":
			_fill_rect(img, 6, 16, 36, 14, wood)
			_fill_rect(img, 8, 18, 32, 10, crimson)
			_fill_rect(img, 8, 28, 32, 8, Color("#a84339"))
			_fill_rect(img, 6, 24, 5, 14, wood_lt)
			_fill_rect(img, 37, 24, 5, 14, wood_lt)
			_fill_rect(img, 10, 20, 6, 6, gold)
			_fill_rect(img, 32, 20, 6, 6, gold)
		&"armchair":
			_fill_rect(img, 12, 14, 24, 15, wood)
			_fill_rect(img, 14, 16, 20, 12, teal)
			_fill_rect(img, 14, 27, 20, 9, Color("#44857a"))
			_fill_rect(img, 10, 23, 5, 15, wood_lt)
			_fill_rect(img, 33, 23, 5, 15, wood_lt)
		&"dining_table":
			_fill_rect(img, 6, 18, 36, 6, wood_lt)
			_fill_rect(img, 8, 24, 32, 3, wood)
			_fill_rect(img, 10, 27, 4, 13, wood)
			_fill_rect(img, 34, 27, 4, 13, wood)
			_fill_rect(img, 18, 14, 12, 4, cream)
		&"tv_crt":
			_fill_rect(img, 10, 26, 28, 13, wood)
			_fill_rect(img, 12, 29, 24, 3, Color("#56351c"))
			_fill_rect(img, 13, 11, 22, 15, slate)
			_fill_rect(img, 15, 13, 18, 11, Color("#7ba6b0"))
			_fill_rect(img, 18, 7, 2, 4, Color("#a8b2b8"))
			_fill_rect(img, 28, 7, 2, 4, Color("#a8b2b8"))
		&"wardrobe":
			_fill_rect(img, 11, 7, 26, 33, wood)
			_fill_rect(img, 13, 9, 10, 28, wood_lt)
			_fill_rect(img, 25, 9, 10, 28, wood_lt)
			_fill_rect(img, 21, 21, 2, 4, gold)
			_fill_rect(img, 25, 21, 2, 4, gold)
		&"bed":
			_fill_rect(img, 6, 15, 36, 10, wood)
			_fill_rect(img, 8, 23, 32, 13, cream)
			_fill_rect(img, 10, 20, 10, 5, Color("#f4eee0"))
			_fill_rect(img, 28, 20, 10, 5, Color("#f4eee0"))
			_fill_rect(img, 8, 28, 32, 9, teal)
			_fill_rect(img, 6, 34, 36, 5, wood_lt)
		&"kanaba":
			_fill_rect(img, 6, 19, 36, 10, wood_lt)
			_fill_rect(img, 8, 21, 32, 7, Color("#c68642"))
			_fill_rect(img, 8, 28, 32, 8, crimson)
			_fill_rect(img, 8, 36, 4, 4, wood)
			_fill_rect(img, 36, 36, 4, 4, wood)
		&"chair":
			_fill_rect(img, 15, 11, 18, 15, wood_lt)
			_fill_rect(img, 18, 14, 12, 9, Color("#2b2620"))
			_fill_rect(img, 14, 26, 20, 4, wood)
			_fill_rect(img, 15, 30, 3, 10, wood)
			_fill_rect(img, 30, 30, 3, 10, wood)
		&"desk":
			_fill_rect(img, 7, 17, 34, 5, wood_lt)
			_fill_rect(img, 9, 22, 4, 18, wood)
			_fill_rect(img, 27, 22, 12, 18, wood)
			_fill_rect(img, 29, 25, 8, 5, wood_lt)
			_fill_rect(img, 29, 32, 8, 5, wood_lt)
		&"fridge":
			_fill_rect(img, 14, 7, 20, 33, Color("#dce3e2"))
			_fill_rect(img, 14, 19, 20, 2, Color("#98a4a6"))
			_fill_rect(img, 30, 12, 2, 5, slate)
			_fill_rect(img, 30, 23, 2, 7, slate)
		&"plant":
			_fill_rect(img, 16, 27, 16, 13, Color("#b66341"))
			_fill_rect(img, 14, 25, 20, 4, Color("#c9734e"))
			_fill_rect(img, 18, 11, 12, 14, Color("#497e48"))
			_fill_rect(img, 12, 15, 8, 8, Color("#5b9454"))
			_fill_rect(img, 28, 14, 8, 9, Color("#3c6b3d"))

	var tex := ImageTexture.create_from_image(img)
	_furn_thumb_cache[cid] = tex
	return tex
