class_name SimsDecorDock3D
extends PanelContainer
## Mini Sims 4 Build & Decorate Dock with Purchase-Gated Build-Mode Household Inventory,
## Official EGP Apartment Leasing, Expanded Early-2000s Cairo Modular Kit, and Kiosk/Corniche Mode.

const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")
const KioskVisual = preload("res://game/world/three_d/kiosk_visual_3d.gd")
const WorldTween = preload("res://game/world/three_d/world_tween_3d.gd")

const APT2_LEASE_MINOR := 24000 # 240.00 EGP official apartment lease

const CATALOG_ITEMS := [
	{"id": &"chair",         "label": "كرسي",          "path": "res://assets/three_d/kiosk/home_chair.glb",                "radius": 0.42, "price_minor": 3500},
	{"id": &"plant",         "label": "زرعة",          "path": "res://assets/three_d/kiosk/rooftop_plant_pot.glb",         "radius": 0.35, "price_minor": 1500},
	{"id": &"wall_frame",    "label": "برواز نيل",     "path": "res://assets/three_d/modular/mod_wall_frame_cairo.glb",    "radius": 0.40, "price_minor": 4500},
	{"id": &"kilim_rug",     "label": "سجادة كليم",    "path": "res://assets/three_d/modular/mod_kilim_rug_cairo.glb",     "radius": 0.85, "price_minor": 6500},
	{"id": &"floor_lamp",    "label": "أباجورة صالون", "path": "res://assets/three_d/modular/mod_floor_lamp_cairo.glb",    "radius": 0.38, "price_minor": 7500},
	{"id": &"desk",          "label": "مكتب",          "path": "res://assets/three_d/kiosk/rooftop_desk.glb",              "radius": 0.65, "price_minor": 8500},
	{"id": &"balcony_table", "label": "ترابيزة كافيه", "path": "res://assets/three_d/modular/mod_balcony_set_cairo.glb",   "radius": 0.62, "price_minor": 9500},
	{"id": &"armchair",      "label": "فوتيه",         "path": "res://assets/three_d/modular/mod_armchair_cairo.glb",      "radius": 0.55, "price_minor": 11000},
	{"id": &"kanaba",        "label": "كنبة بلدي",     "path": "res://assets/three_d/modular/prop_kanaba.glb",             "radius": 0.85, "price_minor": 12000},
	{"id": &"dining_table",  "label": "سفرة خشب",      "path": "res://assets/three_d/modular/mod_dining_table_cairo.glb",  "radius": 0.72, "price_minor": 14000},
	{"id": &"wardrobe",      "label": "دولاب",         "path": "res://assets/three_d/modular/mod_wardrobe_cairo.glb",      "radius": 0.72, "price_minor": 18000},
	{"id": &"bed",           "label": "سرير",          "path": "res://assets/three_d/modular/prop_bed_cairo.glb",          "radius": 0.95, "price_minor": 20000},
	{"id": &"tv_crt",        "label": "تلفزيون CRT",   "path": "res://assets/three_d/modular/mod_tv_stand_crt_cairo.glb",  "radius": 0.55, "price_minor": 22000},
	{"id": &"gas_stove",     "label": "بوتاجاز ٤ شعلة","path": "res://assets/three_d/modular/mod_gas_stove_cairo.glb",     "radius": 0.55, "price_minor": 24000},
	{"id": &"salon_sofa",    "label": "كنبة صالون",    "path": "res://assets/three_d/modular/mod_salon_sofa_cairo.glb",    "radius": 0.95, "price_minor": 26000},
	{"id": &"fridge",        "label": "تلاجة",         "path": "res://assets/three_d/kiosk/fridge.glb",                    "radius": 0.55, "price_minor": 32000},
]

signal closed
signal apartment_ownership_toggled(apt_id: StringName, owned: bool)
signal kiosk_paint_selected(paint_id: StringName)
signal state_changed

static var _furn_thumb_cache: Dictionary = {}
static var _kiosk_swatch_cache: Dictionary = {}

var active_tab: StringName = &"furniture"   # &"furniture", &"walls", &"floors", &"shop", &"kiosk_paint"
var shop_filter: StringName = &"furniture"  # &"furniture", &"walls", &"floors"
var wall_scope: StringName = &"room"        # &"wall" or &"room"
var location_mode: StringName = &"rooftop"  # &"rooftop", &"kiosk", &"market"
var selected_wall_style: StringName = &"cream_limestone"
var selected_floor_style: StringName = &"baladi_white"
var selected_kiosk_paint: StringName = &"classic_green"
var selected_catalog_id: StringName = &""

var _surface_cat: CairoSurfaceCatalog3D
var _placed_root: Node3D
var _rooftop_placed_root: Node3D
var _kiosk_placed_root: Node3D
var _session: GameSession
var _placed_items: Array[Dictionary] = []
var _selected_placed_idx: int = -1
var _selection_ring: MeshInstance3D
var _scene_cache: Dictionary = {}

var _tab_btns: Dictionary = {}
var _tab_pages: Dictionary = {}
var _furn_cards: Dictionary = {}
var _wall_cards: Dictionary = {}
var _floor_cards: Dictionary = {}
var _kiosk_paint_cards: Dictionary = {}
var _shop_row: HBoxContainer
var _shop_balance_lbl: Label
var _wall_scope_btn: Button
var _target_opt: OptionButton
var _apt2_lease_btn: Button
var _status_lbl: Label
var _rotate_btn: Button
var _remove_btn: Button
var _current_floor_y: float = 0.0

func configure(surface_cat: CairoSurfaceCatalog3D, rooftop_placed_root: Node3D, session: GameSession = null, kiosk_placed_root: Node3D = null) -> void:
	_surface_cat = surface_cat
	_rooftop_placed_root = rooftop_placed_root
	_kiosk_placed_root = kiosk_placed_root
	_placed_root = rooftop_placed_root
	_session = session
	_build_selection_ring()
	_build_ui()
	hide()

func set_session(session: GameSession) -> void:
	_session = session
	_refresh_all_badges()

func open_for_floor(floor_y: float) -> void:
	location_mode = &"rooftop"
	_placed_root = _rooftop_placed_root
	_reparent_selection_ring()
	_current_floor_y = floor_y
	_sync_mode_tabs()
	_refresh_targets()
	_update_furniture_buttons()
	_sync_apt2_button()
	_refresh_all_badges()
	if active_tab == &"kiosk_paint":
		_switch_tab(&"furniture")
	show()

func open_for_kiosk(current_paint_id: StringName = &"classic_green") -> void:
	location_mode = &"kiosk"
	selected_kiosk_paint = current_paint_id
	_placed_root = _kiosk_placed_root if is_instance_valid(_kiosk_placed_root) else _rooftop_placed_root
	_reparent_selection_ring()
	_current_floor_y = 0.0
	_sync_mode_tabs()
	_update_furniture_buttons()
	_sync_apt2_button()
	_refresh_all_badges()
	_switch_tab(&"kiosk_paint")
	show()

func open_shop_only() -> void:
	location_mode = &"market"
	_sync_mode_tabs()
	_sync_apt2_button()
	_refresh_all_badges()
	_switch_tab(&"shop")
	show()

func close_dock() -> void:
	_clear_selection()
	selected_catalog_id = &""
	_highlight_cards(_furn_cards, &"")
	hide()
	closed.emit()

func set_floor_y(floor_y: float) -> void:
	_current_floor_y = floor_y
	if visible and location_mode == &"rooftop":
		_refresh_targets()
		_update_selection_ring()
		_sync_apt2_button()

func sync_ownership_ui() -> void:
	_sync_apt2_button()
	_refresh_targets()

func get_placed_items() -> Array[Dictionary]:
	return _placed_items


func get_seat_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var idx := 0
	for rec in _placed_items:
		idx += 1
		var cid: StringName = rec.get("catalog_id", &"")
		if not (cid in [&"salon_sofa", &"armchair", &"kanaba"]):
			continue
		if absf(float(rec.get("floor_y", 0.0))) > 0.5:
			continue
		var loc_str := str(rec.get("loc", &"rooftop"))
		var anchor: Vector2 = rec.get("pos", Vector2.ZERO) as Vector2
		var rot_steps := int(rec.get("rot", 0)) % 4
		var yaw := float(rot_steps) * PI * 0.5
		var facing := Vector2(sin(yaw), cos(yaw)).normalized()
		var access := anchor + facing * 0.78
		var seat_h := 0.46 if cid == &"kanaba" else 0.44
		var item_id := "decor_%s_%d" % [str(cid), idx]
		out.append({
			"id": item_id + ":seat",
			"item_id": item_id,
			"location_id": loc_str,
			"access": access,
			"anchor": anchor,
			"facing": facing,
			"height": seat_h,
			"table_id": "",
		})
	return out

func export_placed_items(loc_filter: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in _placed_items:
		if StringName(rec.get("loc", &"rooftop")) != loc_filter:
			continue
		var p: Vector2 = rec.pos
		out.append({
			"catalog_id": str(rec.catalog_id),
			"x": p.x,
			"z": p.y,
			"floor_y": float(rec.floor_y),
			"rot_steps": int(rec.rot_steps),
		})
	return out

func restore_placed_items(items: Array, loc_tag: StringName, target_root: Node3D) -> void:
	if not is_instance_valid(target_root):
		return
	# Clear existing items for this location tag before restoring.
	for i in range(_placed_items.size() - 1, -1, -1):
		if StringName(_placed_items[i].get("loc", &"rooftop")) == loc_tag:
			if is_instance_valid(_placed_items[i].node):
				(_placed_items[i].node as Node3D).queue_free()
			_placed_items.remove_at(i)
	_selected_placed_idx = -1
	for entry in items:
		if not (entry is Dictionary):
			continue
		var cid := StringName(str(entry.get("catalog_id", "")))
		var spec := _find_catalog(cid)
		if spec.is_empty():
			continue
		var scene: PackedScene = _load_scene(str(spec.path))
		if scene == null:
			continue
		var snapped := Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)))
		var fy := float(entry.get("floor_y", 0.0))
		var rot := int(entry.get("rot_steps", 0)) % 4
		var inst: Node3D = scene.instantiate()
		inst.position = Vector3(snapped.x, fy + 0.02, snapped.y)
		inst.rotation.y = float(rot) * PI * 0.5
		if cid in [&"kilim_rug", &"wall_frame"]: _disable_shadows_recursive(inst)
		target_root.add_child(inst)
		_placed_items.append({
			"catalog_id": cid,
			"label": str(spec.label),
			"node": inst,
			"floor_y": fy,
			"pos": snapped,
			"rot_steps": rot,
			"radius": float(spec.radius),
			"loc": loc_tag,
		})
	_update_selection_ring()
	_update_furniture_buttons()

# --- Official EGP Apartment Lease ---
func lease_apartment(apt_id: StringName) -> bool:
	if _surface_cat == null:
		return false
	if _surface_cat.is_apartment_owned(apt_id):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "شقة ٢ مؤجرة بالفعل ومفتوحة للفرش!"
		return true
	if not _try_spend_egp(APT2_LEASE_MINOR, "استئجار شقة ٢"):
		return false
	apartment_ownership_toggled.emit(apt_id, true)
	_refresh_all_badges()
	_sync_apt2_button()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "مبروك! تم استئجار شقة ٢ بـ %d ج.م — انفتحت بالكامل للفرش والسكن!" % [APT2_LEASE_MINOR / 100]
	state_changed.emit()
	return true

# --- Real EGP Purchase API (deducts from GameSession.wallet -> Build-Mode Household Inventory!) ---
func buy_furniture(catalog_id: StringName) -> bool:
	var spec := _find_catalog(catalog_id)
	if spec.is_empty() or _surface_cat == null:
		return false
	var price := int(spec.get("price_minor", 0))
	if not _try_spend_egp(price, str(spec.label)):
		return false
	var next_count := _surface_cat.add_furniture_to_inventory(catalog_id, 1)
	_refresh_all_badges()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "تم شراء %s بـ %d ج.م — متاح في مخزون الفرش: ×%d" % [str(spec.label), price / 100, next_count]
	state_changed.emit()
	return true

func buy_wall_style(style_id: StringName) -> bool:
	if _surface_cat == null or not SurfaceCatalog.WALL_STYLES.has(style_id):
		return false
	if _surface_cat.is_wall_unlocked(style_id):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "التصميم (%s) مفتوح بالفعل!" % [str(SurfaceCatalog.WALL_STYLES[style_id].label_ar)]
		return true
	var spec: Dictionary = SurfaceCatalog.WALL_STYLES[style_id]
	var price := int(spec.get("price_minor", 0))
	if not _try_spend_egp(price, str(spec.label_ar)):
		return false
	_surface_cat.unlock_wall_style(style_id)
	selected_wall_style = style_id
	_refresh_all_badges()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "تم فتح (%s) بـ %d ج.م — جاهز للاستخدام في دهان الحوائط!" % [str(spec.label_ar), price / 100]
	state_changed.emit()
	return true

func buy_floor_style(floor_id: StringName) -> bool:
	if _surface_cat == null or not SurfaceCatalog.FLOOR_STYLES.has(floor_id):
		return false
	if _surface_cat.is_floor_unlocked(floor_id):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "الأرضية (%s) مفتوحة بالفعل!" % [str(SurfaceCatalog.FLOOR_STYLES[floor_id].label_ar)]
		return true
	var spec: Dictionary = SurfaceCatalog.FLOOR_STYLES[floor_id]
	var price := int(spec.get("price_minor", 0))
	if not _try_spend_egp(price, str(spec.label_ar)):
		return false
	_surface_cat.unlock_floor_style(floor_id)
	selected_floor_style = floor_id
	_refresh_all_badges()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "تم فتح (%s) بـ %d ج.م — جاهزة للاستخدام في الأرضيات!" % [str(spec.label_ar), price / 100]
	state_changed.emit()
	return true

func _try_spend_egp(price_minor: int, item_label: String) -> bool:
	if price_minor <= 0:
		return true
	if _session == null or _session.wallet == null:
		return true
	var res: ActionResult = _session.wallet.try_spend(price_minor)
	if not res.ok:
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "رصيدك لا يكفي لـ %s (تحتاج %d ج.م)!" % [item_label, price_minor / 100]
		return false
	return true

func rotate_selected() -> bool:
	if _selected_placed_idx < 0 or _selected_placed_idx >= _placed_items.size():
		return false
	var rec: Dictionary = _placed_items[_selected_placed_idx]
	rec.rot_steps = (int(rec.rot_steps) + 1) % 4
	(rec.node as Node3D).rotation.y = float(rec.rot_steps) * PI * 0.5
	_status_lbl.text = "تم لف القطعة %d°" % [int(rec.rot_steps) * 90]
	state_changed.emit()
	return true

func remove_selected() -> bool:
	if _selected_placed_idx < 0 or _selected_placed_idx >= _placed_items.size():
		return false
	var rec: Dictionary = _placed_items[_selected_placed_idx]
	var cid: StringName = rec.catalog_id
	var lbl: String = str(rec.label)
	if is_instance_valid(rec.node):
		(rec.node as Node3D).queue_free()
	_placed_items.remove_at(_selected_placed_idx)
	_selected_placed_idx = -1
	var next_count := 0
	if _surface_cat != null:
		next_count = _surface_cat.add_furniture_to_inventory(cid, 1)
	_update_selection_ring()
	_update_furniture_buttons()
	_refresh_all_badges()
	_status_lbl.text = "تم تخزين (%s) في مخزون البناء (المتاح الآن: ×%d)" % [lbl, next_count]
	state_changed.emit()
	return true

func place_catalog_item(catalog_id: StringName, xz: Vector2, floor_y: float, rot_steps: int = 0) -> int:
	if location_mode == &"rooftop" and _surface_cat != null and not _surface_cat.is_point_editable(xz, floor_y):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "الشقة دي مش ملكك حالياً — استأجرها الأول!"
		return -1
	var spec := _find_catalog(catalog_id)
	var target_root := _kiosk_placed_root if (location_mode == &"kiosk" and is_instance_valid(_kiosk_placed_root)) else _rooftop_placed_root
	if spec.is_empty() or not is_instance_valid(target_root):
		return -1
	if _surface_cat != null and not _surface_cat.consume_furniture_from_inventory(catalog_id):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "لا يوجد (%s) في مخزون الفرش! اشتريه من (السوق والشراء) الأول." % [str(spec.label)]
		return -1
	var scene: PackedScene = _load_scene(str(spec.path))
	if scene == null:
		if _surface_cat != null:
			_surface_cat.add_furniture_to_inventory(catalog_id, 1)
		return -1
	var snapped := Vector2(roundf(xz.x * 2.0) * 0.5, roundf(xz.y * 2.0) * 0.5)
	var inst: Node3D = scene.instantiate()
	inst.position = Vector3(snapped.x, floor_y + 0.02, snapped.y)
	inst.rotation.y = float(rot_steps % 4) * PI * 0.5
	if catalog_id in [&"kilim_rug", &"wall_frame"]: _disable_shadows_recursive(inst)
	target_root.add_child(inst)
	WorldTween.pop_in(inst)
	_placed_items.append({
		"catalog_id": catalog_id,
		"label": str(spec.label),
		"node": inst,
		"floor_y": floor_y,
		"pos": snapped,
		"rot_steps": rot_steps % 4,
		"radius": float(spec.radius),
		"loc": location_mode if location_mode == &"kiosk" else &"rooftop",
	})
	_selected_placed_idx = _placed_items.size() - 1
	_update_selection_ring()
	_update_furniture_buttons()
	_refresh_all_badges()
	var rem := _surface_cat.get_furniture_count(catalog_id) if _surface_cat != null else 0
	if rem <= 0 and selected_catalog_id == catalog_id:
		selected_catalog_id = &""
		_highlight_cards(_furn_cards, &"")
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "تم وضع %s (المتبقي بالمخزون: ×%d) — R للف أو تخزين للمخزون" % [str(spec.label), rem]
	state_changed.emit()
	return _selected_placed_idx

func handle_world_click(world_xz: Vector2, floor_y: float) -> bool:
	if not visible or location_mode == &"market":
		return false
	_current_floor_y = floor_y

	if location_mode == &"rooftop" and _surface_cat != null and not _surface_cat.is_point_editable(world_xz, floor_y):
		_status_lbl.text = "الشقة دي مش ملكك حالياً — استأجرها الأول!"
		return true

	if active_tab == &"furniture":
		if not selected_catalog_id.is_empty():
			var cid := selected_catalog_id
			var placed := place_catalog_item(cid, world_xz, floor_y, 0)
			return placed >= 0
		var hit_idx := _pick_placed_at(world_xz, floor_y)
		if hit_idx >= 0:
			_selected_placed_idx = hit_idx
			_update_selection_ring()
			_update_furniture_buttons()
			_status_lbl.text = "مختار: %s — اضغط نقطة لتحريكه، R للف، أو تخزينه في المخزون" % [str(_placed_items[hit_idx].label)]
			return true
		if _selected_placed_idx >= 0 and _selected_placed_idx < _placed_items.size():
			var rec: Dictionary = _placed_items[_selected_placed_idx]
			var snapped := Vector2(roundf(world_xz.x * 2.0) * 0.5, roundf(world_xz.y * 2.0) * 0.5)
			rec.pos = snapped
			rec.floor_y = floor_y
			(rec.node as Node3D).position = Vector3(snapped.x, floor_y + 0.02, snapped.y)
			_update_selection_ring()
			_status_lbl.text = "تم تحريك %s إلى (%.1f, %.1f)" % [str(rec.label), snapped.x, snapped.y]
			state_changed.emit()
			return true
		return false

	elif active_tab == &"walls" and location_mode == &"rooftop":
		if _surface_cat == null:
			return false
		if not _surface_cat.is_wall_unlocked(selected_wall_style):
			_status_lbl.text = "الدهان/ورق الحائط مقفول — اشتريه من (السوق والشراء) الأول!"
			return true
		if wall_scope == &"wall":
			var wid := _surface_cat.wall_at_point(world_xz, floor_y, 1.15)
			if not wid.is_empty():
				if _surface_cat.apply_wall_paint(wid, selected_wall_style, true):
					_status_lbl.text = "تم تطبيق التصميم على الحائط (%s)" % [_surface_cat.wall_label(wid)]
					state_changed.emit()
				return true
		else:
			var rid := _surface_cat.room_at_point(world_xz, floor_y)
			if not rid.is_empty():
				if _surface_cat.apply_room_paint(rid, selected_wall_style, true):
					_status_lbl.text = "تم تطبيق التصميم على الغرفة (%s)" % [_surface_cat.room_label(rid)]
					state_changed.emit()
				return true
		return false

	elif active_tab == &"floors" and location_mode == &"rooftop":
		if _surface_cat == null:
			return false
		if not _surface_cat.is_floor_unlocked(selected_floor_style):
			_status_lbl.text = "نقشة الأرضية دي مقفولة — اشتريها من (السوق والشراء) الأول!"
			return true
		var rid := _surface_cat.room_at_point(world_xz, floor_y)
		if not rid.is_empty():
			if _surface_cat.apply_room_floor(rid, selected_floor_style, true):
				_status_lbl.text = "تم تغيير أرضية (%s)" % [_surface_cat.room_label(rid)]
				state_changed.emit()
			return true
		return false

	return false

func _pick_placed_at(xz: Vector2, floor_y: float) -> int:
	var best := -1
	var best_d := 999.0
	var loc_tag := location_mode if location_mode == &"kiosk" else &"rooftop"
	for i in range(_placed_items.size()):
		var rec: Dictionary = _placed_items[i]
		if StringName(rec.get("loc", &"rooftop")) != loc_tag:
			continue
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

func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_shadows_recursive(c)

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

func _reparent_selection_ring() -> void:
	if not is_instance_valid(_selection_ring) or not is_instance_valid(_placed_root):
		return
	if _selection_ring.get_parent() != _placed_root:
		if _selection_ring.get_parent() != null:
			_selection_ring.get_parent().remove_child(_selection_ring)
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

func _sync_mode_tabs() -> void:
	var is_roof := (location_mode == &"rooftop")
	var is_kiosk := (location_mode == &"kiosk")
	var is_market := (location_mode == &"market")
	if _tab_btns.has(&"furniture"): (_tab_btns[&"furniture"] as Button).visible = not is_market
	if _tab_btns.has(&"walls"): (_tab_btns[&"walls"] as Button).visible = is_roof
	if _tab_btns.has(&"floors"): (_tab_btns[&"floors"] as Button).visible = is_roof
	if _tab_btns.has(&"kiosk_paint"): (_tab_btns[&"kiosk_paint"] as Button).visible = is_kiosk
	if _tab_btns.has(&"shop"): (_tab_btns[&"shop"] as Button).visible = true

func _sync_apt2_button() -> void:
	if not is_instance_valid(_apt2_lease_btn) or _surface_cat == null:
		return
	var is_lower := (location_mode == &"rooftop" and _current_floor_y < -1.0)
	_apt2_lease_btn.visible = is_lower
	var owned := _surface_cat.is_apartment_owned(&"apt2")
	_apt2_lease_btn.text = "شقة ٢: مؤجرة ✓" if owned else ("استئجار شقة ٢ (%d ج)" % [APT2_LEASE_MINOR / 100])
	_apt2_lease_btn.disabled = owned

func _make_card_style(selected: bool, locked: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if locked:
		sb.bg_color = Color("#dfd3be")
		sb.border_color = Color("#b5a58d")
	else:
		sb.bg_color = Color("#fff2cf") if selected else Color("#f5e8ce")
		sb.border_color = Color("#e5b94e") if selected else Color("#b48a5d")
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(4)
	return sb

func _build_thumbnail_card(tex: Texture2D, label_text: String, badge_text: String, on_click: Callable) -> Dictionary:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(82, 82)
	btn.add_theme_stylebox_override("normal", _make_card_style(false))
	btn.add_theme_stylebox_override("hover", _make_card_style(true))
	btn.add_theme_stylebox_override("pressed", _make_card_style(true))
	btn.pressed.connect(on_click)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 4
	vbox.offset_right = -4
	vbox.offset_top = 3
	vbox.offset_bottom = -3
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	btn.add_child(vbox)

	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(44, 44)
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
	lbl.add_theme_color_override("font_color", CozyTheme.INK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(lbl)

	var badge := Label.new()
	badge.text = badge_text
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", Color("#8c5e23"))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(badge)

	return {"btn": btn, "badge": badge, "thumb": tr}

func _highlight_cards(cards: Dictionary, active_id: StringName) -> void:
	for k in cards.keys():
		var rec: Dictionary = cards[k]
		var b: Button = rec.btn
		if is_instance_valid(b):
			var locked := bool(b.get_meta(&"locked", false))
			b.add_theme_stylebox_override("normal", _make_card_style(k == active_id and not locked, locked))

func _refresh_all_badges() -> void:
	if _surface_cat == null:
		return
	for item in CATALOG_ITEMS:
		var cid: StringName = item.id
		if _furn_cards.has(cid):
			var cnt := _surface_cat.get_furniture_count(cid)
			var rec: Dictionary = _furn_cards[cid]
			var locked := cnt <= 0
			(rec.btn as Button).set_meta(&"locked", locked)
			(rec.thumb as TextureRect).modulate = Color(0.52, 0.52, 0.52, 0.72) if locked else Color.WHITE
			(rec.badge as Label).text = ("×%d متاح" % cnt) if cnt > 0 else "مقفول (0)"
			(rec.badge as Label).add_theme_color_override("font_color", Color("#7be088") if cnt > 0 else Color("#a68872"))
	_highlight_cards(_furn_cards, selected_catalog_id)

	for sid in SurfaceCatalog.WALL_STYLES.keys():
		if _wall_cards.has(sid):
			var unlocked := _surface_cat.is_wall_unlocked(sid)
			var price := int(SurfaceCatalog.WALL_STYLES[sid].get("price_minor", 0)) / 100
			var rec: Dictionary = _wall_cards[sid]
			(rec.btn as Button).set_meta(&"locked", not unlocked)
			(rec.thumb as TextureRect).modulate = Color.WHITE if unlocked else Color(0.45, 0.45, 0.45, 0.75)
			(rec.badge as Label).text = "متاح ✓" if unlocked else ("مقفول %d ج" % price)
			(rec.badge as Label).add_theme_color_override("font_color", Color("#7be088") if unlocked else Color("#e09b6c"))
	_highlight_cards(_wall_cards, selected_wall_style)

	for fid in SurfaceCatalog.FLOOR_STYLES.keys():
		if _floor_cards.has(fid):
			var unlocked := _surface_cat.is_floor_unlocked(fid)
			var price := int(SurfaceCatalog.FLOOR_STYLES[fid].get("price_minor", 0)) / 100
			var rec: Dictionary = _floor_cards[fid]
			(rec.btn as Button).set_meta(&"locked", not unlocked)
			(rec.thumb as TextureRect).modulate = Color.WHITE if unlocked else Color(0.45, 0.45, 0.45, 0.75)
			(rec.badge as Label).text = "متاح ✓" if unlocked else ("مقفول %d ج" % price)
			(rec.badge as Label).add_theme_color_override("font_color", Color("#7be088") if unlocked else Color("#e09b6c"))
	_highlight_cards(_floor_cards, selected_floor_style)
	_highlight_cards(_kiosk_paint_cards, selected_kiosk_paint)

	if is_instance_valid(_shop_balance_lbl):
		var bal := float(_session.wallet.balance) / 100.0 if (_session != null and _session.wallet != null) else 0.0
		_shop_balance_lbl.text = "رصيدك: %.2f ج.م" % [bal]
	if is_instance_valid(_shop_row):
		_rebuild_shop_cards()

func _rebuild_shop_cards() -> void:
	if not is_instance_valid(_shop_row) or _surface_cat == null:
		return
	for c in _shop_row.get_children():
		c.queue_free()
	if shop_filter == &"furniture":
		for item in CATALOG_ITEMS:
			var cid: StringName = item.id
			var price := int(item.price_minor) / 100
			var owned := _surface_cat.get_furniture_count(cid)
			var badge := "%d ج (×%d)" % [price, owned]
			var card := _build_thumbnail_card(_get_furniture_thumbnail(cid), str(item.label), badge, func(): buy_furniture(cid))
			_shop_row.add_child(card.btn)
	elif shop_filter == &"walls":
		for sid in SurfaceCatalog.WALL_STYLES.keys():
			var spec: Dictionary = SurfaceCatalog.WALL_STYLES[sid]
			var price := int(spec.get("price_minor", 0)) / 100
			if price <= 0:
				continue
			var unlocked := _surface_cat.is_wall_unlocked(sid)
			var badge := "تم الشراء ✓" if unlocked else ("شراء %d ج" % price)
			var style_id: StringName = sid
			var card := _build_thumbnail_card(SurfaceCatalog.get_wall_texture(style_id), str(spec.label_ar), badge, func(): buy_wall_style(style_id))
			if unlocked:
				(card.badge as Label).add_theme_color_override("font_color", Color("#7be088"))
			_shop_row.add_child(card.btn)
	elif shop_filter == &"floors":
		for fid in SurfaceCatalog.FLOOR_STYLES.keys():
			var fspec: Dictionary = SurfaceCatalog.FLOOR_STYLES[fid]
			var price := int(fspec.get("price_minor", 0)) / 100
			if price <= 0:
				continue
			var unlocked := _surface_cat.is_floor_unlocked(fid)
			var badge := "تم الشراء ✓" if unlocked else ("شراء %d ج" % price)
			var fl_id: StringName = fid
			var card := _build_thumbnail_card(SurfaceCatalog.get_floor_texture(fl_id), str(fspec.label_ar), badge, func(): buy_floor_style(fl_id))
			if unlocked:
				(card.badge as Label).add_theme_color_override("font_color", Color("#7be088"))
			_shop_row.add_child(card.btn)

func _build_ui() -> void:
	theme = CozyTheme.make()
	theme_type_variation = "Sheet"
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 14
	offset_right = -14
	offset_top = -238
	offset_bottom = -10

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 6)
	add_child(root_v)

	# Top bar: Tabs + Status + Official Apt2 Lease + Close (all >= 44px touch targets)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	root_v.add_child(top)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()

	for tab_spec in [
		{"id": &"furniture",   "label": UiText.localized("ui3d.tab_furniture", {}, "مخزون الفرش" if rtl else "Furniture")},
		{"id": &"walls",       "label": UiText.localized("ui3d.tab_walls", {}, "دهان وورق حائط" if rtl else "Walls")},
		{"id": &"floors",      "label": UiText.localized("ui3d.tab_floors", {}, "الأرضيات والبلاط" if rtl else "Floors")},
		{"id": &"kiosk_paint", "label": UiText.localized("ui3d.tab_kiosk_paint", {}, "دهان الكشك" if rtl else "Kiosk Paint")},
		{"id": &"shop",        "label": UiText.localized("ui3d.tab_shop", {}, "السوق والشراء" if rtl else "Decor Shop")},
	]:
		var btn := Button.new()
		btn.text = tab_spec.label
		btn.focus_mode = Control.FOCUS_ALL
		btn.custom_minimum_size = Vector2(96, 44)
		var tid: StringName = tab_spec.id
		btn.pressed.connect(func(): _switch_tab(tid))
		top.add_child(btn)
		_tab_btns[tid] = btn

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.text = UiText.localized("ui3d.dock_hint", {}, "اشترِ الأثاث والدهانات من السوق أولاً ثم افرشهم هنا." if rtl else "Buy furniture and paints from the shop first, then place them here.")
	_status_lbl.clip_text = true
	top.add_child(_status_lbl)

	_apt2_lease_btn = Button.new()
	_apt2_lease_btn.text = UiText.localized("ui3d.lease_apt2", {}, "استئجار شقة ٢ (240 ج)" if rtl else "Lease Apt 2 (240 EGP)")
	_apt2_lease_btn.focus_mode = Control.FOCUS_ALL
	_apt2_lease_btn.custom_minimum_size = Vector2(142, 44)
	_apt2_lease_btn.pressed.connect(func(): lease_apartment(&"apt2"))
	top.add_child(_apt2_lease_btn)

	var close_btn := Button.new()
	close_btn.text = UiText.localized("ui.close", {}, "اقفل" if rtl else "Close")
	close_btn.theme_type_variation = "QuietButton"
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.custom_minimum_size = Vector2(84, 44)
	close_btn.pressed.connect(close_dock)
	top.add_child(close_btn)

	# Page 1: Furniture Build-Mode Household Inventory
	var p_furn := VBoxContainer.new()
	p_furn.add_theme_constant_override("separation", 6)
	root_v.add_child(p_furn)
	_tab_pages[&"furniture"] = p_furn

	var furn_scroll := ScrollContainer.new()
	furn_scroll.custom_minimum_size.y = 88
	furn_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_furn.add_child(furn_scroll)
	var furn_row := HBoxContainer.new()
	furn_row.add_theme_constant_override("separation", 6)
	furn_scroll.add_child(furn_row)
	for item in CATALOG_ITEMS:
		var cid: StringName = item.id
		var lbl: String = str(item.label)
		var card := _build_thumbnail_card(_get_furniture_thumbnail(cid), lbl, "مقفول (0)", func():
			if _surface_cat != null and _surface_cat.get_furniture_count(cid) <= 0:
				_status_lbl.text = "(%s) غير متوفر — اشتريه من (السوق والشراء) أولاً!" % [lbl]
				return
			selected_catalog_id = cid
			_highlight_cards(_furn_cards, cid)
			_status_lbl.text = "اضغط على الأرض لوضع (%s) — المتاح بالمخزون: ×%d" % [lbl, _surface_cat.get_furniture_count(cid)]
		)
		furn_row.add_child(card.btn)
		_furn_cards[cid] = card

	var furn_actions := HBoxContainer.new()
	furn_actions.add_theme_constant_override("separation", 6)
	p_furn.add_child(furn_actions)
	_rotate_btn = Button.new()
	_rotate_btn.text = UiText.localized("ui3d.rotate", {}, "لف 90° (R)" if rtl else "Rotate 90° (R)")
	_rotate_btn.focus_mode = Control.FOCUS_ALL
	_rotate_btn.custom_minimum_size = Vector2(120, 44)
	_rotate_btn.pressed.connect(rotate_selected)
	furn_actions.add_child(_rotate_btn)

	_remove_btn = Button.new()
	_remove_btn.text = UiText.localized("ui3d.store", {}, "تخزين" if rtl else "Store")
	_remove_btn.focus_mode = Control.FOCUS_ALL
	_remove_btn.custom_minimum_size = Vector2(120, 44)
	_remove_btn.pressed.connect(remove_selected)
	furn_actions.add_child(_remove_btn)

	# Page 2: Walls & Wallpapers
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
	wall_scroll.custom_minimum_size.y = 88
	wall_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_walls.add_child(wall_scroll)
	var swatch_row := HBoxContainer.new()
	swatch_row.add_theme_constant_override("separation", 6)
	wall_scroll.add_child(swatch_row)
	for sid in SurfaceCatalog.WALL_STYLES.keys():
		var spec: Dictionary = SurfaceCatalog.WALL_STYLES[sid]
		var style_id: StringName = sid
		var card := _build_thumbnail_card(SurfaceCatalog.get_wall_texture(style_id), str(spec.label_ar), "متاح", func():
			if _surface_cat != null and not _surface_cat.is_wall_unlocked(style_id):
				_status_lbl.text = "(%s) مقفول — اشتريه من (السوق والشراء) أولاً!" % [str(spec.label_ar)]
				return
			selected_wall_style = style_id
			_highlight_cards(_wall_cards, style_id)
			_apply_selected_wall_dropdown()
		)
		swatch_row.add_child(card.btn)
		_wall_cards[style_id] = card

	# Page 3: Floors
	var p_floors := VBoxContainer.new()
	p_floors.add_theme_constant_override("separation", 6)
	root_v.add_child(p_floors)
	_tab_pages[&"floors"] = p_floors

	var floor_hint := Label.new()
	floor_hint.text = "اختر نقشة الأرضية المفتوحة ثم اضغط على أي غرفة لتطبيقها:"
	p_floors.add_child(floor_hint)

	var floor_scroll := ScrollContainer.new()
	floor_scroll.custom_minimum_size.y = 88
	floor_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_floors.add_child(floor_scroll)
	var floor_row := HBoxContainer.new()
	floor_row.add_theme_constant_override("separation", 6)
	floor_scroll.add_child(floor_row)
	for fid in SurfaceCatalog.FLOOR_STYLES.keys():
		var fspec: Dictionary = SurfaceCatalog.FLOOR_STYLES[fid]
		var fl_id: StringName = fid
		var card := _build_thumbnail_card(SurfaceCatalog.get_floor_texture(fl_id), str(fspec.label_ar), "متاح", func():
			if _surface_cat != null and not _surface_cat.is_floor_unlocked(fl_id):
				_status_lbl.text = "(%s) مقفولة — اشتريها من (السوق والشراء) أولاً!" % [str(fspec.label_ar)]
				return
			selected_floor_style = fl_id
			_highlight_cards(_floor_cards, fl_id)
			if _surface_cat != null and _target_opt.selected >= 0 and wall_scope == &"room":
				var rid := StringName(str(_target_opt.get_item_metadata(_target_opt.selected)))
				if not rid.is_empty():
					if _surface_cat.apply_room_floor(rid, fl_id, true):
						_status_lbl.text = "تم تغيير أرضية (%s) إلى %s" % [_surface_cat.room_label(rid), str(fspec.label_ar)]
						state_changed.emit()
						return
			_status_lbl.text = "اضغط داخل أي غرفة لتطبيق: %s" % [str(fspec.label_ar)]
		)
		floor_row.add_child(card.btn)
		_floor_cards[fl_id] = card

	# Page 4: Kiosk Paint (Kiosk & Corniche Customization)
	var p_kiosk := VBoxContainer.new()
	p_kiosk.add_theme_constant_override("separation", 6)
	root_v.add_child(p_kiosk)
	_tab_pages[&"kiosk_paint"] = p_kiosk

	var kiosk_hint := Label.new()
	kiosk_hint.text = "اختر لون دهان الكشك — أو افتح (مخزون الفرش) لوضع ترابيزات وكراسي على رصيف الكورنيش:"
	p_kiosk.add_child(kiosk_hint)

	var kiosk_row := HBoxContainer.new()
	kiosk_row.add_theme_constant_override("separation", 8)
	p_kiosk.add_child(kiosk_row)
	for pid in KioskVisual.KIOSK_PAINT_PALETTES.keys():
		var pal: Dictionary = KioskVisual.KIOSK_PAINT_PALETTES[pid]
		var paint_id: StringName = pid
		var card := _build_thumbnail_card(_get_kiosk_swatch(paint_id, pal.swatch), str(pal.label), "دهان فوري", func():
			selected_kiosk_paint = paint_id
			_highlight_cards(_kiosk_paint_cards, paint_id)
			kiosk_paint_selected.emit(paint_id)
			_status_lbl.text = "تم تغيير لون الكشك إلى: %s" % [str(pal.label)]
			state_changed.emit()
		)
		kiosk_row.add_child(card.btn)
		_kiosk_paint_cards[paint_id] = card

	# Page 5: Market / Decor Shop
	var p_shop := VBoxContainer.new()
	p_shop.add_theme_constant_override("separation", 6)
	root_v.add_child(p_shop)
	_tab_pages[&"shop"] = p_shop

	var shop_top := HBoxContainer.new()
	shop_top.add_theme_constant_override("separation", 6)
	p_shop.add_child(shop_top)

	for f_spec in [
		{"id": &"furniture", "label": "شراء أثاث (+1)"},
		{"id": &"walls",     "label": "شراء دهان وورق حائط"},
		{"id": &"floors",    "label": "شراء سيراميك وباركيه"},
	]:
		var fb := Button.new()
		fb.text = f_spec.label
		fb.focus_mode = Control.FOCUS_NONE
		fb.custom_minimum_size = Vector2(138, 30)
		var fid_s: StringName = f_spec.id
		fb.pressed.connect(func():
			shop_filter = fid_s
			_rebuild_shop_cards()
		)
		shop_top.add_child(fb)

	_shop_balance_lbl = Label.new()
	_shop_balance_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_balance_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_shop_balance_lbl.add_theme_color_override("font_color", Color("#f2d078"))
	_shop_balance_lbl.text = "رصيدك: 240.00 ج.م"
	shop_top.add_child(_shop_balance_lbl)

	var shop_scroll := ScrollContainer.new()
	shop_scroll.custom_minimum_size.y = 88
	shop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_shop.add_child(shop_scroll)
	_shop_row = HBoxContainer.new()
	_shop_row.add_theme_constant_override("separation", 6)
	shop_scroll.add_child(_shop_row)

	_sync_mode_tabs()
	_refresh_all_badges()
	_switch_tab(&"furniture")

func _switch_tab(tab: StringName) -> void:
	active_tab = tab
	for k in _tab_pages.keys():
		(_tab_pages[k] as Control).visible = (k == tab)
	if tab == &"walls" or tab == &"floors":
		_refresh_targets()
	_refresh_all_badges()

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
	if not _surface_cat.is_wall_unlocked(selected_wall_style):
		_status_lbl.text = "الدهان/ورق الحائط مقفول — اشتريه من (السوق والشراء) الأول!"
		return
	var tid := StringName(str(_target_opt.get_item_metadata(_target_opt.selected)))
	if tid.is_empty():
		return
	if wall_scope == &"wall":
		if _surface_cat.apply_wall_paint(tid, selected_wall_style, true):
			_status_lbl.text = "تم تطبيق التصميم على الحائط: %s" % [_surface_cat.wall_label(tid)]
			state_changed.emit()
	else:
		if _surface_cat.apply_room_paint(tid, selected_wall_style, true):
			_status_lbl.text = "تم تطبيق التصميم على الغرفة: %s" % [_surface_cat.room_label(tid)]
			state_changed.emit()

# --- Crisp 48x48 Procedural Pixel-Art Furniture & Swatch Thumbnails ---
static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(img.get_width(), x0 + w)):
			img.set_pixel(x, y, col)

static func _get_kiosk_swatch(pid: StringName, swatch: Color) -> Texture2D:
	if _kiosk_swatch_cache.has(pid):
		return _kiosk_swatch_cache[pid]
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color("#efe5d0"))
	_fill_rect(img, 0, 22, 48, 26, swatch)
	_fill_rect(img, 0, 20, 48, 3, Color("#563b26"))
	_fill_rect(img, 0, 0, 48, 5, Color("#563b26"))
	for x in range(6, 44, 10):
		_fill_rect(img, x, 25, 2, 20, swatch.darkened(0.22))
	var tex := ImageTexture.create_from_image(img)
	_kiosk_swatch_cache[pid] = tex
	return tex

static func _get_furniture_thumbnail(cid: StringName) -> Texture2D:
	if _furn_thumb_cache.has(cid):
		return _furn_thumb_cache[cid]
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color("#2b2620"))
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
		&"kilim_rug":
			_fill_rect(img, 6, 12, 36, 24, crimson)
			_fill_rect(img, 9, 15, 30, 18, gold)
			_fill_rect(img, 12, 18, 24, 12, teal)
			_fill_rect(img, 18, 21, 12, 6, cream)
			_fill_rect(img, 4, 14, 2, 20, cream)
			_fill_rect(img, 42, 14, 2, 20, cream)
		&"gas_stove":
			_fill_rect(img, 11, 12, 26, 28, Color("#e4e6e2"))
			_fill_rect(img, 13, 14, 22, 4, slate)
			_fill_rect(img, 14, 22, 20, 13, Color("#32383e"))
			_fill_rect(img, 16, 24, 16, 9, Color("#4b545c"))
			_fill_rect(img, 14, 19, 4, 2, crimson)
			_fill_rect(img, 22, 19, 4, 2, gold)
		&"floor_lamp":
			_fill_rect(img, 16, 8, 16, 12, Color("#f2d99c"))
			_fill_rect(img, 18, 10, 12, 8, Color("#fff0be"))
			_fill_rect(img, 23, 20, 2, 16, gold)
			_fill_rect(img, 17, 36, 14, 4, wood)
		&"wall_frame":
			_fill_rect(img, 10, 10, 28, 24, gold)
			_fill_rect(img, 13, 13, 22, 18, Color("#5c8fb0"))
			_fill_rect(img, 13, 23, 22, 8, Color("#2c5e78"))
			_fill_rect(img, 21, 16, 6, 7, cream)
		&"balcony_table":
			_fill_rect(img, 12, 17, 24, 5, cream)
			_fill_rect(img, 22, 22, 4, 14, Color("#2d5a4c"))
			_fill_rect(img, 16, 36, 16, 3, Color("#2d5a4c"))
			_fill_rect(img, 6, 23, 6, 15, Color("#2d5a4c"))
			_fill_rect(img, 36, 23, 6, 15, Color("#2d5a4c"))

	var tex := ImageTexture.create_from_image(img)
	_furn_thumb_cache[cid] = tex
	return tex
