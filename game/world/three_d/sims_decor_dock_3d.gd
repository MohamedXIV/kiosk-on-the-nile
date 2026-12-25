class_name SimsDecorDock3D
extends PanelContainer
## Mini Sims 4 Build & Decorate Dock for Kiosk on the Nile (3D presentation layer).
## Three clean tabs:
##   1. Furniture: Deploy modular Cairo furniture onto 0.5m grid, click to pick up & move,
##      rotate 90 deg (R / button), or pack/remove — on Rooftop OR Lower Apartments!
##   2. Walls: Paint Single Wall (حائط واحد) OR Whole Room (غرفة كاملة) with 8 authentic Cairo finishes.
##   3. Floors: Re-tile any room with 6 patterns (Baladi, Checkerboard, Diamond, Terrazzo, Parquet, Concrete).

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

var active_tab: StringName = &"furniture" # &"furniture", &"walls", &"floors"
var wall_scope: StringName = &"room"      # &"wall" (حائط واحد) or &"room" (غرفة كاملة)
var selected_wall_style: StringName = &"warm_apricot"
var selected_floor_style: StringName = &"ceramic_checker"
var selected_catalog_id: StringName = &""

var _surface_cat: CairoSurfaceCatalog3D
var _placed_root: Node3D
var _placed_items: Array[Dictionary] = [] # {id, catalog_id, node, floor_y, pos, rot_steps, radius}
var _selected_placed_idx: int = -1
var _selection_ring: MeshInstance3D
var _scene_cache: Dictionary = {}

var _tab_btns: Dictionary = {}
var _tab_pages: Dictionary = {}
var _wall_scope_btn: Button
var _target_opt: OptionButton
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
	show()

func close_dock() -> void:
	_clear_selection()
	selected_catalog_id = &""
	hide()
	closed.emit()

func set_floor_y(floor_y: float) -> void:
	_current_floor_y = floor_y
	if visible:
		_refresh_targets()
		_update_selection_ring()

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

	if active_tab == &"furniture":
		# 1. If deploying a new catalog item, place it right at the clicked 0.5m grid cell!
		if not selected_catalog_id.is_empty():
			var cid := selected_catalog_id
			selected_catalog_id = &""
			place_catalog_item(cid, world_xz, floor_y, 0)
			return true
		# 2. Check if user clicked an existing placed furniture piece to pick it up
		var hit_idx := _pick_placed_at(world_xz, floor_y)
		if hit_idx >= 0:
			_selected_placed_idx = hit_idx
			_update_selection_ring()
			_update_furniture_buttons()
			_status_lbl.text = "مختار: %s — اضغط أي نقطة على الأرض لتحريكه أو R للف" % [str(_placed_items[hit_idx].label)]
			return true
		# 3. Otherwise, move the currently selected furniture piece to the clicked 0.5m grid cell!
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
				_surface_cat.apply_wall_paint(wid, selected_wall_style)
				_status_lbl.text = "تم دهان الحائط (%s)" % [_surface_cat.wall_label(wid)]
				return true
		else:
			var rid := _surface_cat.room_at_point(world_xz, floor_y)
			if not rid.is_empty():
				_surface_cat.apply_room_paint(rid, selected_wall_style)
				_status_lbl.text = "تم دهان الغرفة بالكامل (%s)" % [_surface_cat.room_label(rid)]
				return true
		return false

	elif active_tab == &"floors":
		if _surface_cat == null:
			return false
		var rid := _surface_cat.room_at_point(world_xz, floor_y)
		if not rid.is_empty():
			_surface_cat.apply_room_floor(rid, selected_floor_style)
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

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 18
	offset_right = -18
	offset_top = -186
	offset_bottom = -10

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.14, 0.12, 0.92)
	sb.border_color = Color(0.76, 0.64, 0.44, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 6)
	add_child(root_v)

	# Top bar: 3 Tabs + Status + Close
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	root_v.add_child(top)

	for tab_spec in [
		{"id": &"furniture", "label": "فرش وأثاث"},
		{"id": &"walls",     "label": "دهان الحوائط"},
		{"id": &"floors",    "label": "الأرضيات والبلاط"},
	]:
		var btn := Button.new()
		btn.text = tab_spec.label
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(118, 30)
		var tid: StringName = tab_spec.id
		btn.pressed.connect(func(): _switch_tab(tid))
		top.add_child(btn)
		_tab_btns[tid] = btn

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.text = "اختر قطعة أثاث لوضعها، أو اضغط على أي حائط/أرضية لتخصيصها."
	_status_lbl.clip_text = true
	top.add_child(_status_lbl)

	var close_btn := Button.new()
	close_btn.text = "إغلاق ✕"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(74, 30)
	close_btn.pressed.connect(close_dock)
	top.add_child(close_btn)

	# Page 1: Furniture
	var p_furn := VBoxContainer.new()
	p_furn.add_theme_constant_override("separation", 6)
	root_v.add_child(p_furn)
	_tab_pages[&"furniture"] = p_furn

	var furn_scroll := ScrollContainer.new()
	furn_scroll.custom_minimum_size.y = 44
	furn_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_furn.add_child(furn_scroll)
	var furn_row := HBoxContainer.new()
	furn_row.add_theme_constant_override("separation", 5)
	furn_scroll.add_child(furn_row)
	for item in CATALOG_ITEMS:
		var ib := Button.new()
		ib.text = "+ " + str(item.label)
		ib.focus_mode = Control.FOCUS_NONE
		ib.custom_minimum_size = Vector2(94, 34)
		var cid: StringName = item.id
		var lbl: String = str(item.label)
		ib.pressed.connect(func():
			selected_catalog_id = cid
			_status_lbl.text = "اضغط في أي مكان على الأرض لوضع: %s" % [lbl]
		)
		furn_row.add_child(ib)

	var furn_actions := HBoxContainer.new()
	furn_actions.add_theme_constant_override("separation", 6)
	p_furn.add_child(furn_actions)
	_rotate_btn = Button.new()
	_rotate_btn.text = "لف 90° (R)"
	_rotate_btn.focus_mode = Control.FOCUS_NONE
	_rotate_btn.custom_minimum_size = Vector2(110, 32)
	_rotate_btn.pressed.connect(rotate_selected)
	furn_actions.add_child(_rotate_btn)

	_remove_btn = Button.new()
	_remove_btn.text = "تخزين / إزالة"
	_remove_btn.focus_mode = Control.FOCUS_NONE
	_remove_btn.custom_minimum_size = Vector2(120, 32)
	_remove_btn.pressed.connect(remove_selected)
	furn_actions.add_child(_remove_btn)

	# Page 2: Walls (Single Wall vs Whole Room + 8 Paint Swatches + Dropdown Target)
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
	_wall_scope_btn.custom_minimum_size = Vector2(150, 32)
	_wall_scope_btn.pressed.connect(func():
		wall_scope = &"wall" if wall_scope == &"room" else &"room"
		_wall_scope_btn.text = "الوضع: حائط واحد" if wall_scope == &"wall" else "الوضع: غرفة كاملة"
		_refresh_targets()
	)
	wall_top.add_child(_wall_scope_btn)

	_target_opt = OptionButton.new()
	_target_opt.focus_mode = Control.FOCUS_NONE
	_target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_opt.custom_minimum_size.y = 32
	wall_top.add_child(_target_opt)

	var apply_wall_btn := Button.new()
	apply_wall_btn.text = "طبّق الدهان"
	apply_wall_btn.focus_mode = Control.FOCUS_NONE
	apply_wall_btn.custom_minimum_size = Vector2(110, 32)
	apply_wall_btn.pressed.connect(_apply_selected_wall_dropdown)
	wall_top.add_child(apply_wall_btn)

	var swatch_row := HBoxContainer.new()
	swatch_row.add_theme_constant_override("separation", 5)
	p_walls.add_child(swatch_row)
	for sid in SurfaceCatalog.WALL_STYLES.keys():
		var spec: Dictionary = SurfaceCatalog.WALL_STYLES[sid]
		var sw := Button.new()
		sw.text = str(spec.label_ar)
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size.y = 34
		var c: Color = spec.color
		var sw_sb := StyleBoxFlat.new()
		sw_sb.bg_color = c
		sw_sb.set_corner_radius_all(5)
		sw_sb.border_color = Color("#2e261f")
		sw_sb.set_border_width_all(1)
		sw.add_theme_stylebox_override("normal", sw_sb)
		sw.add_theme_color_override("font_color", Color("#1e1a16"))
		var style_id: StringName = sid
		sw.pressed.connect(func():
			selected_wall_style = style_id
			_apply_selected_wall_dropdown()
		)
		swatch_row.add_child(sw)

	# Page 3: Floors (6 Real Tile / Ceramic / Parquet / Terrazzo Patterns)
	var p_floors := VBoxContainer.new()
	p_floors.add_theme_constant_override("separation", 6)
	root_v.add_child(p_floors)
	_tab_pages[&"floors"] = p_floors

	var floor_hint := Label.new()
	floor_hint.text = "اختر نوع الأرضية أو البلاط ثم اضغط على أي غرفة لتغيير أرضيتها فورًا:"
	p_floors.add_child(floor_hint)

	var floor_row := HBoxContainer.new()
	floor_row.add_theme_constant_override("separation", 6)
	p_floors.add_child(floor_row)
	for fid in SurfaceCatalog.FLOOR_STYLES.keys():
		var fspec: Dictionary = SurfaceCatalog.FLOOR_STYLES[fid]
		var fb := Button.new()
		fb.text = str(fspec.label_ar)
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size.y = 38
		var fl_id: StringName = fid
		fb.pressed.connect(func():
			selected_floor_style = fl_id
			if _surface_cat != null and _target_opt.selected >= 0 and wall_scope == &"room":
				var rid := StringName(str(_target_opt.get_item_metadata(_target_opt.selected)))
				if not rid.is_empty():
					_surface_cat.apply_room_floor(rid, fl_id)
					_status_lbl.text = "تم تغيير أرضية (%s) إلى %s" % [_surface_cat.room_label(rid), str(fspec.label_ar)]
					return
			_status_lbl.text = "اضغط داخل أي غرفة لتطبيق: %s" % [str(fspec.label_ar)]
		)
		floor_row.add_child(fb)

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
		for wid in _surface_cat.wall_ids_for_floor(_current_floor_y):
			_target_opt.add_item(_surface_cat.wall_label(wid))
			_target_opt.set_item_metadata(_target_opt.item_count - 1, str(wid))
	else:
		for rid in _surface_cat.room_ids_for_floor(_current_floor_y):
			_target_opt.add_item(_surface_cat.room_label(rid))
			_target_opt.set_item_metadata(_target_opt.item_count - 1, str(rid))

func _apply_selected_wall_dropdown() -> void:
	if _surface_cat == null or _target_opt.selected < 0:
		return
	var tid := StringName(str(_target_opt.get_item_metadata(_target_opt.selected)))
	if tid.is_empty():
		return
	if wall_scope == &"wall":
		_surface_cat.apply_wall_paint(tid, selected_wall_style)
		_status_lbl.text = "تم دهان الحائط: %s" % [_surface_cat.wall_label(tid)]
	else:
		_surface_cat.apply_room_paint(tid, selected_wall_style)
		_status_lbl.text = "تم دهان الغرفة: %s" % [_surface_cat.room_label(tid)]
