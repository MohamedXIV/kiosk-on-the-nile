class_name UnifiedBuildDock3D
extends PanelContainer
## Unified Sims 4-style Build & Decorate Dock combining:
## - Authoritative gameplay furniture/equipment arrangement (via BuildController)
## - 16-item Cairo decor kit with live Buy & Place (charged only on confirm)
## - Wall paints/wallpapers (full room or single wall) & floor tiling
## - Kiosk paint customization
## - Market Alley instant decor shop mode
## - Direct 3D Auto-Mount snapping onto counter/table surfaces (zero Host dropdown)
## - 20-step Undo stack across gameplay, decor, walls, floors, and kiosk paint.

const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")
const KioskVisual = preload("res://game/world/three_d/kiosk_visual_3d.gd")
const WorldTween = preload("res://game/world/three_d/world_tween_3d.gd")
const BuildPreview = preload("res://game/world/three_d/build_preview_3d.gd")
const SimsDecor = preload("res://game/world/three_d/sims_decor_dock_3d.gd")

const APT2_LEASE_MINOR := 24000
const MAX_UNDO := 20

const KIOSK_MIN_X := -4.5
const KIOSK_MAX_X := 6.0
const KIOSK_MIN_Z := -1.8
const KIOSK_MAX_Z := 2.5

const ROOF_MIN_X := -8.5
const ROOF_MAX_X := 8.5
const ROOF_MIN_Z := -5.5
const ROOF_MAX_Z := 5.5

const DOCK_HEIGHT_DESKTOP := 212.0
const DOCK_HEIGHT_SHORT := 156.0

const CATALOG_CATEGORY := {
	&"chair": &"seating",
	&"armchair": &"seating",
	&"kanaba": &"seating",
	&"salon_sofa": &"seating",
	&"bed": &"seating",
	&"desk": &"tables",
	&"balcony_table": &"tables",
	&"dining_table": &"tables",
	&"plant": &"decor",
	&"wall_frame": &"decor",
	&"kilim_rug": &"decor",
	&"floor_lamp": &"decor",
	&"wardrobe": &"decor",
	&"tv_crt": &"appliances",
	&"gas_stove": &"appliances",
	&"fridge": &"appliances",
}

enum ActiveMode { NONE, GAMEPLAY, DECOR_NEW, DECOR_MOVE }

signal closed
signal apartment_ownership_toggled(apt_id: StringName, owned: bool)
signal kiosk_paint_selected(paint_id: StringName)
signal state_changed
signal gameplay_preview_changed

static var _undo_icon_cache: Texture2D
static var _preview_static_cache: Dictionary = {}

var active_tab: StringName = &"my_items"    # &"my_items", &"catalog", &"walls", &"floors", &"kiosk_paint"
var catalog_filter: StringName = &"all"     # &"all", &"seating", &"tables", &"decor", &"appliances"
var wall_scope: StringName = &"room"        # &"room" or &"wall"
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
var _floating_bar: BuildFloatingBar
var _placed_items: Array[Dictionary] = []
var _next_uid: int = 1
var _scene_cache: Dictionary = {}
var _current_floor_y: float = 0.0

# Active manipulation state
var _active_mode: ActiveMode = ActiveMode.NONE
var _active_catalog_id: StringName = &""
var _active_buy_and_place: bool = false
var _active_placed_uid: int = -1
var _active_xz: Vector2 = Vector2.ZERO
var _active_floor_y: float = 0.0
var _active_rot_steps: int = 0
var _active_valid: bool = false
var _active_badge_text: String = ""
var _active_badge_tone: StringName = &"ok"
var _orig_pos: Vector2 = Vector2.ZERO
var _orig_floor_y: float = 0.0
var _orig_rot_steps: int = 0
var _orig_loc: StringName = &"rooftop"
var _orig_gameplay_placement: Dictionary = {}
var _orig_gameplay_id: StringName = &""
var _active_host_label: String = ""
var _last_snap_cell: Vector2i = Vector2i(99999, 99999)
var _last_decor_snap: Vector2 = Vector2(99999.0, 99999.0)

# Live preview nodes (created/mutated via BuildPreview3D APIs)
var _ghost_node: Node3D
var _surface_highlight: Node3D
var _surface_grid_node: Node3D
var _selection_ring: MeshInstance3D

# 20-step Undo stack
var _undo_stack: Array[Dictionary] = []

# UI controls
var _tab_btns: Dictionary = {}
var _tab_pages: Dictionary = {}
var _my_items_row: HBoxContainer
var _catalog_row: HBoxContainer
var _catalog_filter_btns: Dictionary = {}
var _wall_cards: Dictionary = {}
var _floor_cards: Dictionary = {}
var _kiosk_paint_cards: Dictionary = {}
var _wall_scope_room_btn: Button
var _wall_scope_wall_btn: Button
var _rule_badge_panel: PanelContainer
var _rule_badge_lbl: Label
var _wallet_lbl: Label
var _undo_btn: Button
var _apt2_lease_btn: Button
var _done_btn: Button
var _toast_lbl: Label
var _configured: bool = false
var _surface_hint_connected: bool = false


func configure(
	surface_cat: CairoSurfaceCatalog3D,
	rooftop_placed_root: Node3D,
	session: GameSession = null,
	kiosk_placed_root: Node3D = null,
	floating_bar: BuildFloatingBar = null
) -> void:
	_surface_cat = surface_cat
	_rooftop_placed_root = rooftop_placed_root
	_kiosk_placed_root = kiosk_placed_root
	_placed_root = rooftop_placed_root
	_session = session
	_floating_bar = floating_bar

	if not _configured:
		_configured = true
		_build_selection_ring()
		_build_ui()
		if get_viewport() != null and not get_viewport().size_changed.is_connected(_fit_dock):
			get_viewport().size_changed.connect(_fit_dock)
		if LocaleService.current != null and not LocaleService.current.changed.is_connected(_refresh_locale):
			LocaleService.current.changed.connect(_refresh_locale)

	if is_instance_valid(_floating_bar):
		_connect_floating_bar(_floating_bar)
	if _session != null and _session.spaces != null and not _surface_hint_connected:
		_surface_hint_connected = true
		_session.spaces.changed.connect(func(_loc, _rev):
			if visible:
				_rebuild_my_items_row()
				_refresh_wallet()
		)
	_fit_dock()
	hide()


func set_session(session: GameSession) -> void:
	_session = session
	_surface_hint_connected = false
	if _session != null and _session.spaces != null:
		_surface_hint_connected = true
		_session.spaces.changed.connect(func(_loc, _rev):
			if visible:
				_rebuild_my_items_row()
				_refresh_wallet()
		)
	_refresh_all()


func open_for_floor(floor_y: float) -> void:
	location_mode = &"rooftop"
	_placed_root = _rooftop_placed_root
	_current_floor_y = floor_y
	_reparent_selection_ring()
	_ensure_gameplay_build_session()
	_clear_active_internal(true)
	_sync_mode_tabs()
	_sync_apt2_button()
	_refresh_all()
	if active_tab == &"kiosk_paint":
		_switch_tab(&"my_items")
	else:
		_switch_tab(active_tab)
	_fit_dock()
	show()


func open_for_kiosk(current_paint_id: StringName = &"classic_green") -> void:
	location_mode = &"kiosk"
	selected_kiosk_paint = current_paint_id
	_placed_root = _kiosk_placed_root if is_instance_valid(_kiosk_placed_root) else _rooftop_placed_root
	_current_floor_y = 0.0
	_reparent_selection_ring()
	_ensure_gameplay_build_session()
	_clear_active_internal(true)
	_sync_mode_tabs()
	_sync_apt2_button()
	_refresh_all()
	_switch_tab(&"kiosk_paint")
	_fit_dock()
	show()


func open_shop_only() -> void:
	location_mode = &"market"
	_clear_active_internal(true)
	_sync_mode_tabs()
	_sync_apt2_button()
	_refresh_all()
	_switch_tab(&"catalog")
	_fit_dock()
	show()


func close_dock() -> void:
	_clear_active_internal(true)
	_free_surface_helpers()
	selected_catalog_id = &""
	if _session != null and _session.build != null and _session.build.active:
		_session.build.cancel()
		gameplay_preview_changed.emit()
	if is_instance_valid(_floating_bar):
		_floating_bar.clear_piece()
	hide()
	closed.emit()


func set_floor_y(floor_y: float) -> void:
	_current_floor_y = floor_y
	if _active_mode == ActiveMode.GAMEPLAY and not _is_gameplay_build_floor(floor_y):
		_clear_active_internal(true)
	elif _active_mode == ActiveMode.DECOR_NEW or _active_mode == ActiveMode.DECOR_MOVE:
		_active_floor_y = floor_y
		_update_decor_validation_and_ghost()
	_free_surface_helpers()
	_update_selection_ring()
	_sync_apt2_button()
	if visible and active_tab == &"my_items":
		_rebuild_my_items_row()


func sync_ownership_ui() -> void:
	_sync_apt2_button()
	_refresh_all()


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
		var rot_steps := int(rec.get("rot_steps", rec.get("rot", 0))) % 4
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
	for i in range(_placed_items.size() - 1, -1, -1):
		if StringName(_placed_items[i].get("loc", &"rooftop")) == loc_tag:
			if is_instance_valid(_placed_items[i].node):
				(_placed_items[i].node as Node3D).queue_free()
			_placed_items.remove_at(i)
	_active_placed_uid = -1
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
		var pos := Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)))
		var fy := float(entry.get("floor_y", 0.0))
		var rot := int(entry.get("rot_steps", 0)) % 4
		var inst: Node3D = scene.instantiate()
		inst.position = Vector3(pos.x, fy + 0.02, pos.y)
		inst.rotation.y = float(rot) * PI * 0.5
		if cid in [&"kilim_rug", &"wall_frame"]:
			_disable_shadows_recursive(inst)
		target_root.add_child(inst)
		var uid := _next_uid
		_next_uid += 1
		_placed_items.append({
			"uid": uid,
			"catalog_id": cid,
			"label": str(spec.label),
			"node": inst,
			"floor_y": fy,
			"pos": pos,
			"rot_steps": rot,
			"radius": float(spec.radius),
			"loc": loc_tag,
		})
	_update_selection_ring()
	_refresh_all()


# --- Official EGP Lease & Direct Shop Purchase APIs ---
func lease_apartment(apt_id: StringName) -> bool:
	if _surface_cat == null:
		return false
	if _surface_cat.is_apartment_owned(apt_id):
		_set_toast(_tr("ui3d.apt2_already", "شقة ٢ مؤجرة بالفعل", "Apt 2 is already leased"))
		return true
	if not _try_spend_egp(APT2_LEASE_MINOR, _tr("ui3d.apt2_lease_name", "استئجار شقة ٢", "Apt 2 lease")):
		return false
	apartment_ownership_toggled.emit(apt_id, true)
	_sync_apt2_button()
	_refresh_all()
	_set_toast(_tr("ui3d.apt2_leased_ok", "تم استئجار شقة ٢ (%d ج.م)", "Apt 2 leased (%d EGP)") % [APT2_LEASE_MINOR / 100])
	state_changed.emit()
	return true


func buy_furniture(catalog_id: StringName) -> bool:
	var spec := _find_catalog(catalog_id)
	if spec.is_empty() or _surface_cat == null:
		return false
	var price := int(spec.get("price_minor", 0))
	if not _try_spend_egp(price, str(spec.label)):
		return false
	var cnt := _surface_cat.add_furniture_to_inventory(catalog_id, 1)
	_refresh_all()
	_set_toast(_tr("ui3d.bought_furn", "تم شراء %s — المتاح ×%d", "Bought %s — owned ×%d") % [str(spec.label), cnt])
	state_changed.emit()
	return true


func buy_wall_style(style_id: StringName) -> bool:
	if _surface_cat == null or not SurfaceCatalog.WALL_STYLES.has(style_id):
		return false
	if _surface_cat.is_wall_unlocked(style_id):
		selected_wall_style = style_id
		_refresh_all()
		return true
	var spec: Dictionary = SurfaceCatalog.WALL_STYLES[style_id]
	var price := int(spec.get("price_minor", 0))
	if not _try_spend_egp(price, str(spec.label_ar)):
		return false
	_surface_cat.unlock_wall_style(style_id)
	selected_wall_style = style_id
	_refresh_all()
	_set_toast(_tr("ui3d.bought_wall", "تم فتح %s (%d ج.م)", "Unlocked %s (%d EGP)") % [str(spec.label_ar), price / 100])
	state_changed.emit()
	return true


func buy_floor_style(floor_id: StringName) -> bool:
	if _surface_cat == null or not SurfaceCatalog.FLOOR_STYLES.has(floor_id):
		return false
	if _surface_cat.is_floor_unlocked(floor_id):
		selected_floor_style = floor_id
		_refresh_all()
		return true
	var spec: Dictionary = SurfaceCatalog.FLOOR_STYLES[floor_id]
	var price := int(spec.get("price_minor", 0))
	if not _try_spend_egp(price, str(spec.label_ar)):
		return false
	_surface_cat.unlock_floor_style(floor_id)
	selected_floor_style = floor_id
	_refresh_all()
	_set_toast(_tr("ui3d.bought_floor", "تم فتح %s (%d ج.م)", "Unlocked %s (%d EGP)") % [str(spec.label_ar), price / 100])
	state_changed.emit()
	return true


func place_catalog_item(catalog_id: StringName, xz: Vector2, floor_y: float, rot_steps: int = 0) -> int:
	if not _is_decor_point_valid(xz, floor_y):
		_set_toast(_invalid_decor_reason(xz, floor_y))
		return -1
	var spec := _find_catalog(catalog_id)
	var target_root := _current_placed_root()
	if spec.is_empty() or not is_instance_valid(target_root):
		return -1
	if _surface_cat != null and not _surface_cat.consume_furniture_from_inventory(catalog_id):
		_set_toast(_tr("ui3d.not_owned", "القطعة غير متاحة بالمخزون", "Not in inventory"))
		return -1
	var snapped := _snap_decor_xz(xz)
	var uid := _instantiate_placed_decor(catalog_id, spec, snapped, floor_y, rot_steps, _current_loc_tag(), target_root)
	if uid < 0:
		if _surface_cat != null:
			_surface_cat.add_furniture_to_inventory(catalog_id, 1)
		return -1
	Soundscape.play_ui(&"build_place_thud")
	Haptics.medium()
	_push_undo({
		"kind": &"decor_place",
		"placed_uid": uid,
		"catalog_id": catalog_id,
		"price_paid_minor": 0,
		"from_buy_and_place": false,
	})
	_refresh_all()
	state_changed.emit()
	return _find_placed_idx_by_uid(uid)


# --- Direct 3D World Interaction ---
func handle_world_hover(world_xz: Vector2, floor_y: float) -> void:
	if not visible or location_mode == &"market":
		return
	_current_floor_y = floor_y

	if _active_mode == ActiveMode.GAMEPLAY:
		_preview_gameplay_at(world_xz)
		_sync_floating_bar()
		return

	if _active_mode == ActiveMode.DECOR_NEW or _active_mode == ActiveMode.DECOR_MOVE:
		var snapped_xz := _snap_decor_xz(world_xz)
		if snapped_xz != _last_decor_snap:
			_last_decor_snap = snapped_xz
			Soundscape.play_ui(&"build_grid_tick")
			Haptics.light()
		_active_xz = snapped_xz
		_active_floor_y = floor_y
		_update_decor_validation_and_ghost()
		_sync_floating_bar()
		return

	if (active_tab == &"walls" or active_tab == &"floors") and location_mode == &"rooftop":
		_update_surface_hover_highlight(world_xz, floor_y)
	else:
		_free_surface_highlight()


func handle_world_drag(world_xz: Vector2, floor_y: float) -> bool:
	if not visible or location_mode == &"market":
		return false
	if _active_mode == ActiveMode.NONE:
		return false
	handle_world_hover(world_xz, floor_y)
	return true


func handle_world_click(world_xz: Vector2, floor_y: float) -> bool:
	if not visible or location_mode == &"market":
		return false
	_current_floor_y = floor_y

	# 1. Surface tabs (Walls / Floors)
	if active_tab == &"walls" and location_mode == &"rooftop":
		return _handle_wall_click(world_xz, floor_y)
	if active_tab == &"floors" and location_mode == &"rooftop":
		return _handle_floor_click(world_xz, floor_y)

	# 2. If already placing/moving an active item, clicking moves its ghost (or confirms if clicked right on it)
	if _active_mode == ActiveMode.DECOR_NEW or _active_mode == ActiveMode.DECOR_MOVE:
		var snapped_xz := _snap_decor_xz(world_xz)
		if snapped_xz != _last_decor_snap:
			_last_decor_snap = snapped_xz
			Soundscape.play_ui(&"build_grid_tick")
			Haptics.light()
		_active_xz = snapped_xz
		_active_floor_y = floor_y
		_update_decor_validation_and_ghost()
		_sync_floating_bar()
		return true

	if _active_mode == ActiveMode.GAMEPLAY:
		# Allow switching directly to another gameplay item only if user clicks a different piece and it's not a surface we should mount onto
		var can_mount_active := _active_gameplay_is_mountable()
		if not can_mount_active:
			var other_id := _gameplay_instance_at(world_xz)
			if not other_id.is_empty() and _session != null and _session.build != null and _session.build.request != null and other_id != _session.build.request.instance_id:
				_begin_gameplay_selection(other_id)
				return true
		_preview_gameplay_at(world_xz)
		_sync_floating_bar()
		return true

	# 3. Nothing active: try picking up a placed 3D decor item first
	var hit_idx := _pick_placed_at(world_xz, floor_y)
	if hit_idx >= 0:
		_begin_decor_move(hit_idx)
		return true

	# 4. Then try picking up a placed gameplay item (via BuildController.instance_at)
	if _is_gameplay_build_floor(floor_y):
		var gp_id := _gameplay_instance_at(world_xz)
		if not gp_id.is_empty():
			_begin_gameplay_selection(gp_id)
			return true

	return false


func rotate_selected() -> bool:
	if _active_mode == ActiveMode.GAMEPLAY and _session != null and _session.build != null and _session.build.request != null:
		var req := _session.build.request
		var next_rot := (req.rotation + 1) % 4
		var res := _session.build.preview(req.cell, next_rot, req.host_id, req.slot_id)
		_active_valid = res.ok
		_sync_gameplay_badge(res)
		Soundscape.play_ui(&"build_rotate")
		Haptics.light()
		gameplay_preview_changed.emit()
		_sync_floating_bar()
		return true

	if _active_mode == ActiveMode.DECOR_NEW or _active_mode == ActiveMode.DECOR_MOVE:
		_active_rot_steps = (_active_rot_steps + 1) % 4
		Soundscape.play_ui(&"build_rotate")
		Haptics.light()
		_update_decor_validation_and_ghost()
		_sync_floating_bar()
		return true

	return false


func confirm_active() -> bool:
	if _active_mode == ActiveMode.GAMEPLAY:
		return _confirm_gameplay()
	if _active_mode == ActiveMode.DECOR_NEW:
		return _confirm_decor_new()
	if _active_mode == ActiveMode.DECOR_MOVE:
		return _confirm_decor_move()
	return false


func store_active() -> bool:
	if _active_mode == ActiveMode.GAMEPLAY:
		return _store_gameplay()
	if _active_mode == ActiveMode.DECOR_MOVE:
		return _store_decor_move()
	return false


func cancel_active() -> bool:
	if _active_mode == ActiveMode.NONE:
		return false
	_clear_active_internal(true)
	selected_catalog_id = &""
	_refresh_all()
	return true


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_clear_active_internal(true)
	var entry: Dictionary = _undo_stack.pop_back()
	var kind: StringName = entry.get("kind", &"")
	var ok := false

	match kind:
		&"gameplay_place":
			if _session != null and _session.spaces != null:
				var iid: StringName = entry.get("instance_id", &"")
				var prev: Dictionary = entry.get("prev_placement", {})
				if prev.is_empty():
					ok = _session.spaces.store(iid).ok
				else:
					ok = _session.spaces.place(PlacementRequest.from_dict(prev)).ok
				if ok:
					gameplay_preview_changed.emit()

		&"gameplay_store":
			if _session != null and _session.spaces != null:
				var prev_s: Dictionary = entry.get("prev_placement", {})
				if not prev_s.is_empty():
					ok = _session.spaces.place(PlacementRequest.from_dict(prev_s)).ok
					if ok:
						gameplay_preview_changed.emit()

		&"decor_place":
			var uid := int(entry.get("placed_uid", -1))
			var cid: StringName = entry.get("catalog_id", &"")
			var idx := _find_placed_idx_by_uid(uid)
			if idx >= 0:
				var rec: Dictionary = _placed_items[idx]
				if is_instance_valid(rec.node):
					(rec.node as Node3D).queue_free()
				_placed_items.remove_at(idx)
				if bool(entry.get("from_buy_and_place", false)):
					var refund := int(entry.get("price_paid_minor", 0))
					if refund > 0 and _session != null and _session.wallet != null:
						_session.wallet.credit(refund)
				elif _surface_cat != null:
					_surface_cat.add_furniture_to_inventory(cid, 1)
				ok = true

		&"decor_move":
			var m_uid := int(entry.get("placed_uid", -1))
			var m_idx := _find_placed_idx_by_uid(m_uid)
			if m_idx >= 0:
				var m_rec: Dictionary = _placed_items[m_idx]
				var m_pos: Vector2 = entry.get("pos", Vector2.ZERO)
				var m_fy := float(entry.get("floor_y", 0.0))
				var m_rot := int(entry.get("rot_steps", 0)) % 4
				m_rec.pos = m_pos
				m_rec.floor_y = m_fy
				m_rec.rot_steps = m_rot
				if is_instance_valid(m_rec.node):
					var node3: Node3D = m_rec.node
					node3.position = Vector3(m_pos.x, m_fy + 0.02, m_pos.y)
					node3.rotation.y = float(m_rot) * PI * 0.5
					node3.visible = true
				ok = true

		&"decor_store":
			var s_cid: StringName = entry.get("catalog_id", &"")
			var s_spec := _find_catalog(s_cid)
			var s_loc: StringName = entry.get("loc", &"rooftop")
			var s_root := _kiosk_placed_root if (s_loc == &"kiosk" and is_instance_valid(_kiosk_placed_root)) else _rooftop_placed_root
			if not s_spec.is_empty() and is_instance_valid(s_root):
				if _surface_cat == null or _surface_cat.consume_furniture_from_inventory(s_cid):
					var restored_uid := _instantiate_placed_decor(
						s_cid, s_spec,
						entry.get("pos", Vector2.ZERO) as Vector2,
						float(entry.get("floor_y", 0.0)),
						int(entry.get("rot_steps", 0)),
						s_loc, s_root,
						int(entry.get("placed_uid", -1))
					)
					ok = restored_uid >= 0

		&"wall_paint":
			if _surface_cat != null:
				var scope: StringName = entry.get("scope", &"room")
				var tid: StringName = entry.get("target_id", &"")
				var prev_rw: Dictionary = entry.get("prev_room_walls", {})
				var prev_wo: Dictionary = entry.get("prev_wall_overrides", {})
				_surface_cat.room_walls = prev_rw.duplicate()
				_surface_cat.wall_overrides = prev_wo.duplicate()
				if bool(entry.get("unlocked_new", false)):
					var ws_id: StringName = entry.get("style_id", &"")
					var ws_price := int(entry.get("price_paid_minor", 0))
					_surface_cat.unlocked_walls.erase(ws_id)
					if ws_price > 0 and _session != null and _session.wallet != null:
						_session.wallet.credit(ws_price)
				_surface_cat.apply_all_walls()
				selected_wall_style = entry.get("prev_selected_style", selected_wall_style)
				ok = not tid.is_empty() or not scope.is_empty()

		&"floor_change":
			if _surface_cat != null:
				var rid: StringName = entry.get("room_id", &"")
				var prev_fid: StringName = entry.get("prev_floor_id", &"baladi_white")
				if bool(entry.get("unlocked_new", false)):
					var fl_id: StringName = entry.get("floor_id", &"")
					var fl_price := int(entry.get("price_paid_minor", 0))
					_surface_cat.unlocked_floors.erase(fl_id)
					if fl_price > 0 and _session != null and _session.wallet != null:
						_session.wallet.credit(fl_price)
				_surface_cat.apply_room_floor(rid, prev_fid, false)
				selected_floor_style = prev_fid
				ok = true

		&"kiosk_paint":
			var prev_kp: StringName = entry.get("prev_paint_id", &"classic_green")
			selected_kiosk_paint = prev_kp
			kiosk_paint_selected.emit(prev_kp)
			ok = true

	_refresh_undo_btn()
	_refresh_all()
	if ok:
		_set_toast(_tr("ui3d.undone", "تم التراجع", "Undone"))
		state_changed.emit()
	return ok


func is_placing_or_selected() -> bool:
	return _active_mode != ActiveMode.NONE


func has_active_selection() -> bool:
	return _active_mode != ActiveMode.NONE


func active_anchor_world_pos() -> Variant:
	if _active_mode == ActiveMode.GAMEPLAY and _session != null and _session.build != null and _session.build.request != null:
		var req := _session.build.request
		var locs: Dictionary = _session.spaces.definitions().locations
		var loc_key := str(req.location_id)
		if not locs.has(loc_key):
			return null
		var space: Dictionary = locs[loc_key]
		var item := _session.items.get_item(req.instance_id)
		if item.is_empty():
			return null
		var def: Dictionary = _session.items.definition(StringName(item.definition_id))
		var rect: Rect2 = GridPlacementRules.footprint(req.snapshot(), def, space)
		var base_h := 0.0
		if req.host_id != &"":
			var host_item := _session.items.get_item(req.host_id)
			if not host_item.is_empty():
				var host_def: Dictionary = _session.items.definition(StringName(host_item.definition_id))
				base_h = float(host_def.get("height", 0.96))
		var item_h := float(def.get("height", 0.72))
		var c := rect.get_center()
		return Vector3(c.x, base_h + item_h + 0.15, c.y)

	if _active_mode == ActiveMode.DECOR_NEW or _active_mode == ActiveMode.DECOR_MOVE:
		return Vector3(_active_xz.x, _active_floor_y + 1.05, _active_xz.y)

	return null


# --- Internal Gameplay Build Helpers ---
func _ensure_gameplay_build_session() -> void:
	if _session == null or _session.build == null:
		return
	var target_loc := _current_loc_tag()
	if _session.location_id == target_loc:
		if not _session.build.active or _session.build.location_id != target_loc:
			_session.build.begin(target_loc)


func _begin_gameplay_selection(instance_id: StringName) -> void:
	_clear_active_internal(true)
	if _session == null or _session.build == null:
		return
	if not _session.build.active:
		_session.build.begin(_current_loc_tag())
	_orig_gameplay_id = instance_id
	_orig_gameplay_placement = _session.spaces.placement(instance_id)
	var res := _session.build.select(instance_id)
	if _session.build.request == null:
		_set_toast(_tr("ui3d.cannot_select", "تعذّر اختيار القطعة", "Cannot select piece"))
		return
	_active_mode = ActiveMode.GAMEPLAY
	_active_valid = res.ok
	_sync_gameplay_badge(res)
	gameplay_preview_changed.emit()
	_sync_floating_bar()
	_refresh_all()


func _preview_gameplay_at(world_xz: Vector2) -> void:
	if _session == null or _session.build == null or _session.build.request == null:
		return
	var req := _session.build.request
	var loc_key := str(req.location_id)
	var locs: Dictionary = _session.spaces.definitions().locations
	if not locs.has(loc_key):
		return
	var space: Dictionary = locs[loc_key]
	var scale := float(space.cell_size)
	var origin := Vector2(float(space.origin[0]), float(space.origin[1]))

	var host_id := &""
	var slot_id := &""
	var cell := Vector2i.ZERO
	_active_host_label = ""

	# Auto-Mount: snap mountable items centered onto placed surface items under cursor.
	if _active_gameplay_is_mountable():
		var best_host := _find_surface_host_at(world_xz, space, req.location_id)
		if not best_host.is_empty():
			host_id = StringName(best_host.id)
			slot_id = &"top"
			var host_box: Rect2 = GridPlacementRules.physical_footprint(best_host.rec, best_host.def, space)
			var item_rec := _session.items.get_item(req.instance_id)
			var item_def: Dictionary = _session.items.definition(StringName(item_rec.definition_id)) if not item_rec.is_empty() else {}
			if not item_def.is_empty() and item_def.has("footprint"):
				var fp: Array = item_def.footprint
				var fp_cells := Vector2i(int(fp[0]), int(fp[1]))
				if int(req.rotation) % 2 == 1:
					fp_cells = Vector2i(fp_cells.y, fp_cells.x)
				var item_size_m := Vector2(fp_cells.x, fp_cells.y) * scale
				var centered_pos := host_box.get_center() - item_size_m * 0.5
				cell = Vector2i(roundi((centered_pos.x - origin.x) / scale), roundi((centered_pos.y - origin.y) / scale))
			else:
				cell = Vector2i(int(best_host.cell[0]), int(best_host.cell[1]))
			_active_host_label = _tr("ui3d.on_counter", "فوق الكاونتر", "On Counter")

	if host_id.is_empty():
		var raw_cell := Vector2i(roundi((world_xz.x - origin.x) / scale), roundi((world_xz.y - origin.y) / scale))
		cell = GridPlacementRules.snap_cell(raw_cell, space)

	if cell != _last_snap_cell:
		_last_snap_cell = cell
		Soundscape.play_ui(&"build_grid_tick")
		Haptics.light()

	var res := _session.build.preview(cell, req.rotation, host_id, slot_id)
	_active_valid = res.ok
	_sync_gameplay_badge(res)
	gameplay_preview_changed.emit()


func _active_gameplay_is_mountable() -> bool:
	if _session == null or _session.build == null or _session.build.request == null:
		return false
	var item := _session.items.get_item(_session.build.request.instance_id)
	if item.is_empty():
		return false
	var def := _session.items.definition(StringName(item.definition_id))
	return bool(def.get("mountable", false))


func _find_surface_host_at(world_xz: Vector2, space: Dictionary, loc_id: StringName) -> Dictionary:
	var best := {}
	var best_d := 999.0
	var placements: Dictionary = _session.spaces.snapshot().placements
	for pid in placements.keys():
		var rec: Dictionary = placements[pid]
		if StringName(rec.get("location_id", "")) != loc_id:
			continue
		var host_item := _session.items.get_item(StringName(pid))
		if host_item.is_empty():
			continue
		var host_def: Dictionary = _session.items.definition(StringName(host_item.definition_id))
		if not bool(host_def.get("surface", false)):
			continue
		var box := GridPlacementRules.footprint(rec, host_def, space)
		if box.grow(0.18).has_point(world_xz):
			var d := world_xz.distance_to(box.get_center())
			if d < best_d:
				best_d = d
				best = {"id": pid, "cell": rec.cell, "rec": rec, "def": host_def}
	return best


func _sync_gameplay_badge(res: ActionResult) -> void:
	if not res.ok:
		_active_badge_text = _humanize_error(res.message_key)
		_active_badge_tone = &"warn"
	elif not _active_host_label.is_empty():
		_active_badge_text = _active_host_label
		_active_badge_tone = &"gold"
	else:
		_active_badge_text = _tr("ui3d.ready", "جاهز", "Ready")
		_active_badge_tone = &"ok"


func _confirm_gameplay() -> bool:
	if _session == null or _session.build == null or _session.build.request == null:
		return false
	var iid := _session.build.request.instance_id
	var prev := _orig_gameplay_placement.duplicate(true)
	var res := _session.build.confirm()
	if not res.ok:
		_sync_gameplay_badge(res)
		_set_toast(_humanize_error(res.message_key))
		_pulse_invalid_feedback()
		_sync_floating_bar()
		return false
	Soundscape.play_ui(&"build_place_thud")
	Haptics.medium()
	_push_undo({
		"kind": &"gameplay_place",
		"instance_id": iid,
		"prev_placement": prev,
	})
	_clear_active_internal(false)
	gameplay_preview_changed.emit()
	_refresh_all()
	state_changed.emit()
	return true


func _store_gameplay() -> bool:
	if _session == null or _session.build == null or _session.build.request == null:
		return false
	var iid := _session.build.request.instance_id
	var prev := _session.spaces.placement(iid)
	var res := _session.build.store_selected()
	if not res.ok:
		_sync_gameplay_badge(res)
		_set_toast(_humanize_error(res.message_key))
		_pulse_invalid_feedback()
		_sync_floating_bar()
		return false
	Soundscape.play_ui(&"build_store")
	Haptics.light()
	if not prev.is_empty():
		_push_undo({
			"kind": &"gameplay_store",
			"instance_id": iid,
			"prev_placement": prev,
		})
	_clear_active_internal(false)
	gameplay_preview_changed.emit()
	_refresh_all()
	state_changed.emit()
	return true


func _is_gameplay_build_floor(floor_y: float) -> bool:
	return _session != null and _session.build != null and (location_mode == &"kiosk" or (location_mode == &"rooftop" and floor_y > -1.0))


func _gameplay_instance_at(world_xz: Vector2) -> StringName:
	if _session == null or _session.build == null:
		return &""
	if not _session.build.active or _session.build.location_id != _current_loc_tag():
		return &""
	return _session.build.instance_at(world_xz)


# --- Internal Decor Ghost & Placement Helpers ---
func _begin_decor_placement(catalog_id: StringName, buy_and_place: bool) -> void:
	if location_mode == &"market":
		buy_furniture(catalog_id)
		return
	var spec := _find_catalog(catalog_id)
	if spec.is_empty():
		return
	_clear_active_internal(true)
	selected_catalog_id = catalog_id
	_active_mode = ActiveMode.DECOR_NEW
	_active_catalog_id = catalog_id
	_active_buy_and_place = buy_and_place
	_active_floor_y = _current_floor_y
	_active_rot_steps = 0
	_active_xz = _default_spawn_xz()
	_create_decor_ghost(spec)
	_update_decor_validation_and_ghost()
	_sync_floating_bar()
	_refresh_all()


func _begin_decor_move(idx: int) -> void:
	if idx < 0 or idx >= _placed_items.size():
		return
	_clear_active_internal(true)
	var rec: Dictionary = _placed_items[idx]
	var spec := _find_catalog(rec.catalog_id)
	if spec.is_empty():
		return
	_active_mode = ActiveMode.DECOR_MOVE
	_active_placed_uid = int(rec.uid)
	_active_catalog_id = rec.catalog_id
	_active_buy_and_place = false
	_orig_pos = rec.pos
	_orig_floor_y = float(rec.floor_y)
	_orig_rot_steps = int(rec.rot_steps)
	_orig_loc = StringName(rec.get("loc", &"rooftop"))
	_active_xz = _orig_pos
	_active_floor_y = _orig_floor_y
	_active_rot_steps = _orig_rot_steps
	if is_instance_valid(rec.node):
		(rec.node as Node3D).visible = false
	_create_decor_ghost(spec)
	_update_decor_validation_and_ghost()
	_sync_floating_bar()
	_refresh_all()


func _confirm_decor_new() -> bool:
	var spec := _find_catalog(_active_catalog_id)
	var target_root := _current_placed_root()
	if spec.is_empty() or not is_instance_valid(target_root):
		return false
	if not _is_decor_point_valid(_active_xz, _active_floor_y):
		_set_toast(_invalid_decor_reason(_active_xz, _active_floor_y))
		_pulse_invalid_feedback()
		return false

	var paid_minor := 0
	if _active_buy_and_place:
		var price := int(spec.get("price_minor", 0))
		if not _try_spend_egp(price, str(spec.label)):
			_pulse_invalid_feedback()
			return false
		paid_minor = price
	elif _surface_cat != null and not _surface_cat.consume_furniture_from_inventory(_active_catalog_id):
		_set_toast(_tr("ui3d.not_owned", "القطعة غير متاحة بالمخزون", "Not in inventory"))
		_pulse_invalid_feedback()
		return false

	var uid := _instantiate_placed_decor(_active_catalog_id, spec, _active_xz, _active_floor_y, _active_rot_steps, _current_loc_tag(), target_root)
	if uid < 0:
		if _active_buy_and_place and paid_minor > 0 and _session != null and _session.wallet != null:
			_session.wallet.credit(paid_minor)
		elif not _active_buy_and_place and _surface_cat != null:
			_surface_cat.add_furniture_to_inventory(_active_catalog_id, 1)
		return false

	Soundscape.play_ui(&"build_place_thud")
	Haptics.medium()
	_push_undo({
		"kind": &"decor_place",
		"placed_uid": uid,
		"catalog_id": _active_catalog_id,
		"price_paid_minor": paid_minor,
		"from_buy_and_place": _active_buy_and_place,
	})
	_clear_active_internal(false)
	selected_catalog_id = &""
	_refresh_all()
	state_changed.emit()
	return true


func _confirm_decor_move() -> bool:
	var idx := _find_placed_idx_by_uid(_active_placed_uid)
	if idx < 0:
		_clear_active_internal(false)
		return false
	if not _is_decor_point_valid(_active_xz, _active_floor_y):
		_set_toast(_invalid_decor_reason(_active_xz, _active_floor_y))
		_pulse_invalid_feedback()
		return false
	var rec: Dictionary = _placed_items[idx]
	_push_undo({
		"kind": &"decor_move",
		"placed_uid": _active_placed_uid,
		"pos": _orig_pos,
		"floor_y": _orig_floor_y,
		"rot_steps": _orig_rot_steps,
		"loc": _orig_loc,
	})
	rec.pos = _active_xz
	rec.floor_y = _active_floor_y
	rec.rot_steps = _active_rot_steps
	if is_instance_valid(rec.node):
		var node3: Node3D = rec.node
		node3.position = Vector3(_active_xz.x, _active_floor_y + 0.02, _active_xz.y)
		node3.rotation.y = float(_active_rot_steps) * PI * 0.5
		node3.visible = true
		WorldTween.bump(node3)
	Soundscape.play_ui(&"build_place_thud")
	Haptics.medium()
	_clear_active_internal(false)
	_refresh_all()
	state_changed.emit()
	return true


func _store_decor_move() -> bool:
	var idx := _find_placed_idx_by_uid(_active_placed_uid)
	if idx < 0:
		return false
	var rec: Dictionary = _placed_items[idx]
	var cid: StringName = rec.catalog_id
	_push_undo({
		"kind": &"decor_store",
		"placed_uid": int(rec.uid),
		"catalog_id": cid,
		"pos": _orig_pos,
		"floor_y": _orig_floor_y,
		"rot_steps": _orig_rot_steps,
		"loc": _orig_loc,
	})
	if is_instance_valid(rec.node):
		(rec.node as Node3D).queue_free()
	_placed_items.remove_at(idx)
	if _surface_cat != null:
		_surface_cat.add_furniture_to_inventory(cid, 1)
	Soundscape.play_ui(&"build_store")
	Haptics.light()
	_clear_active_internal(false)
	_refresh_all()
	_set_toast(_tr("ui3d.stored_ok", "تم التخزين في قطعي", "Stored in My Items"))
	state_changed.emit()
	return true


func _update_decor_validation_and_ghost() -> void:
	var geom_ok := _is_decor_point_valid(_active_xz, _active_floor_y)
	var affordable := true
	var price_egp := 0
	if _active_buy_and_place:
		var spec := _find_catalog(_active_catalog_id)
		var price_minor := int(spec.get("price_minor", 0))
		price_egp = price_minor / 100
		if _session != null and _session.wallet != null and _session.wallet.balance < price_minor:
			affordable = false
	_active_valid = geom_ok and affordable

	if not geom_ok:
		_active_badge_text = _invalid_decor_reason(_active_xz, _active_floor_y)
		_active_badge_tone = &"warn"
	elif _active_buy_and_place:
		if affordable:
			_active_badge_text = "%d ج.م" % price_egp if _is_rtl() else "%d EGP" % price_egp
			_active_badge_tone = &"price"
		else:
			_active_badge_text = _tr("ui3d.no_funds", "رصيد غير كافٍ", "Low funds")
			_active_badge_tone = &"warn"
	else:
		_active_badge_text = _tr("ui3d.ready", "جاهز", "Ready")
		_active_badge_tone = &"ok"

	if is_instance_valid(_ghost_node) and _preview_has_static(&"update_decor_ghost"):
		var bp: Script = BuildPreview
		bp.call(&"update_decor_ghost", _ghost_node, Vector3(_active_xz.x, _active_floor_y + 0.02, _active_xz.y), _active_rot_steps, _active_valid)


func _create_decor_ghost(spec: Dictionary) -> void:
	_free_ghost()
	var target_root := _current_placed_root()
	if not is_instance_valid(target_root):
		return
	var scene: PackedScene = _load_scene(str(spec.path))
	if scene == null:
		return
	if _preview_has_static(&"create_decor_ghost"):
		var loc_key := &"apartments" if (location_mode == &"rooftop" and _current_floor_y < -1.0) else _current_loc_tag()
		var bp: Script = BuildPreview
		var ghost: Variant = bp.call(&"create_decor_ghost", target_root, scene, float(spec.radius), loc_key, _active_floor_y, true)
		if ghost is Node3D:
			_ghost_node = ghost


func _free_ghost() -> void:
	if is_instance_valid(_ghost_node):
		_ghost_node.queue_free()
	_ghost_node = null


func _free_surface_highlight() -> void:
	if is_instance_valid(_surface_highlight):
		_surface_highlight.queue_free()
	_surface_highlight = null


func _free_surface_helpers() -> void:
	_free_surface_highlight()
	if is_instance_valid(_surface_grid_node):
		_surface_grid_node.queue_free()
	_surface_grid_node = null


func _ensure_surface_grid() -> void:
	if is_instance_valid(_surface_grid_node):
		return
	var root := _current_placed_root()
	if not is_instance_valid(root):
		return
	if _preview_has_static(&"create_placement_grid"):
		var loc_key := &"apartments" if (location_mode == &"rooftop" and _current_floor_y < -1.0) else _current_loc_tag()
		var bp: Script = BuildPreview
		var grid: Variant = bp.call(&"create_placement_grid", root, loc_key, _current_floor_y)
		if grid is Node3D:
			_surface_grid_node = grid


func _update_surface_hover_highlight(world_xz: Vector2, floor_y: float) -> void:
	if _surface_cat == null or not _preview_has_static(&"create_surface_highlight"):
		return
	_free_surface_highlight()
	var root := _current_placed_root()
	if not is_instance_valid(root):
		return
	var editable := _surface_cat.is_point_editable(world_xz, floor_y)
	if active_tab == &"walls" and wall_scope == &"wall":
		var wid := _surface_cat.wall_at_point(world_xz, floor_y, 1.15)
		if wid.is_empty():
			return
		var seg: Dictionary = _surface_cat._wall_segments.get(wid, {})
		if seg.is_empty():
			return
		var a: Vector2 = seg.a
		var b: Vector2 = seg.b
		var mid := (a + b) * 0.5
		var span := Vector2(maxf(0.35, absf(b.x - a.x)), maxf(0.35, absf(b.y - a.y)))
		var bp: Script = BuildPreview
		var hi: Variant = bp.call(&"create_surface_highlight", root, Vector3(mid.x, floor_y + 0.04, mid.y), span, editable)
		if hi is Node3D:
			_surface_highlight = hi
	else:
		var rid := _surface_cat.room_at_point(world_xz, floor_y)
		if rid.is_empty():
			return
		var rec: Dictionary = _surface_cat._room_rects.get(rid, {})
		if rec.is_empty():
			return
		var rect: Rect2 = rec.rect
		var c := rect.get_center()
		var bp_r: Script = BuildPreview
		var hi_r: Variant = bp_r.call(&"create_surface_highlight", root, Vector3(c.x, floor_y + 0.035, c.y), rect.size, editable)
		if hi_r is Node3D:
			_surface_highlight = hi_r


func _clear_active_internal(revert: bool) -> void:
	if _active_mode == ActiveMode.DECOR_MOVE and _active_placed_uid >= 0:
		var idx := _find_placed_idx_by_uid(_active_placed_uid)
		if idx >= 0 and is_instance_valid(_placed_items[idx].node):
			var node3: Node3D = _placed_items[idx].node
			if revert:
				node3.position = Vector3(_orig_pos.x, _orig_floor_y + 0.02, _orig_pos.y)
				node3.rotation.y = float(_orig_rot_steps) * PI * 0.5
			node3.visible = true
	if _active_mode == ActiveMode.GAMEPLAY and _session != null and _session.build != null:
		if _session.build.request != null:
			_session.build.request = null
			_session.build.changed.emit()
			gameplay_preview_changed.emit()
	_free_ghost()
	_active_mode = ActiveMode.NONE
	_active_catalog_id = &""
	_active_buy_and_place = false
	_active_placed_uid = -1
	_active_host_label = ""
	_orig_gameplay_id = &""
	_orig_gameplay_placement = {}
	_last_snap_cell = Vector2i(99999, 99999)
	_last_decor_snap = Vector2(99999.0, 99999.0)
	_update_selection_ring()
	if is_instance_valid(_floating_bar):
		_floating_bar.clear_piece()


# --- Walls / Floors Click & Auto-Unlock ---
func _handle_wall_click(world_xz: Vector2, floor_y: float) -> bool:
	if _surface_cat == null:
		return false
	if not _surface_cat.is_point_editable(world_xz, floor_y):
		_set_toast(_tr("ui3d.apt_locked", "الشقة مقفولة — استأجرها الأول", "Lease this apartment first"))
		_pulse_invalid_feedback()
		return true
	var style_id := selected_wall_style
	var unlocked_new := false
	var price_paid := 0
	if not _surface_cat.is_wall_unlocked(style_id):
		var spec: Dictionary = SurfaceCatalog.WALL_STYLES.get(style_id, {})
		var price := int(spec.get("price_minor", 0))
		if not _try_spend_egp(price, str(spec.get("label_ar", style_id))):
			_pulse_invalid_feedback()
			return true
		_surface_cat.unlock_wall_style(style_id)
		unlocked_new = true
		price_paid = price

	var prev_rw := _surface_cat.room_walls.duplicate()
	var prev_wo := _surface_cat.wall_overrides.duplicate()

	if wall_scope == &"wall":
		var wid := _surface_cat.wall_at_point(world_xz, floor_y, 1.15)
		if wid.is_empty():
			if unlocked_new:
				_surface_cat.unlocked_walls.erase(style_id)
				if price_paid > 0 and _session != null and _session.wallet != null:
					_session.wallet.credit(price_paid)
			return false
		if _surface_cat.apply_wall_paint(wid, style_id, true):
			Soundscape.play_ui(&"paint_brush")
			Haptics.light()
			_push_undo({
				"kind": &"wall_paint",
				"scope": &"wall",
				"target_id": wid,
				"style_id": style_id,
				"prev_selected_style": selected_wall_style,
				"prev_room_walls": prev_rw,
				"prev_wall_overrides": prev_wo,
				"unlocked_new": unlocked_new,
				"price_paid_minor": price_paid,
			})
			_set_toast(_tr("ui3d.wall_done", "تم دهان الحائط", "Wall painted"))
			_refresh_all()
			state_changed.emit()
			return true
	else:
		var rid := _surface_cat.room_at_point(world_xz, floor_y)
		if rid.is_empty():
			if unlocked_new:
				_surface_cat.unlocked_walls.erase(style_id)
				if price_paid > 0 and _session != null and _session.wallet != null:
					_session.wallet.credit(price_paid)
			return false
		if _surface_cat.apply_room_paint(rid, style_id, true):
			Soundscape.play_ui(&"paint_brush")
			Haptics.light()
			_push_undo({
				"kind": &"wall_paint",
				"scope": &"room",
				"target_id": rid,
				"style_id": style_id,
				"prev_selected_style": selected_wall_style,
				"prev_room_walls": prev_rw,
				"prev_wall_overrides": prev_wo,
				"unlocked_new": unlocked_new,
				"price_paid_minor": price_paid,
			})
			_set_toast(_tr("ui3d.room_done", "تم دهان الغرفة", "Room painted"))
			_refresh_all()
			state_changed.emit()
			return true
	return false


func _handle_floor_click(world_xz: Vector2, floor_y: float) -> bool:
	if _surface_cat == null:
		return false
	if not _surface_cat.is_point_editable(world_xz, floor_y):
		_set_toast(_tr("ui3d.apt_locked", "الشقة مقفولة — استأجرها الأول", "Lease this apartment first"))
		_pulse_invalid_feedback()
		return true
	var rid := _surface_cat.room_at_point(world_xz, floor_y)
	if rid.is_empty():
		return false
	var fl_id := selected_floor_style
	var prev_fid := _surface_cat.resolve_floor_id(rid)
	var unlocked_new := false
	var price_paid := 0
	if not _surface_cat.is_floor_unlocked(fl_id):
		var spec: Dictionary = SurfaceCatalog.FLOOR_STYLES.get(fl_id, {})
		var price := int(spec.get("price_minor", 0))
		if not _try_spend_egp(price, str(spec.get("label_ar", fl_id))):
			_pulse_invalid_feedback()
			return true
		_surface_cat.unlock_floor_style(fl_id)
		unlocked_new = true
		price_paid = price
	if _surface_cat.apply_room_floor(rid, fl_id, true):
		Soundscape.play_ui(&"paint_brush")
		Haptics.light()
		_push_undo({
			"kind": &"floor_change",
			"room_id": rid,
			"floor_id": fl_id,
			"prev_floor_id": prev_fid,
			"unlocked_new": unlocked_new,
			"price_paid_minor": price_paid,
		})
		_set_toast(_tr("ui3d.floor_done", "تم تغيير الأرضية", "Floor updated"))
		_refresh_all()
		state_changed.emit()
		return true
	return false


# --- Validation & Utility ---
func _is_decor_point_valid(xz: Vector2, floor_y: float) -> bool:
	if location_mode == &"kiosk":
		if xz.x < KIOSK_MIN_X or xz.x > KIOSK_MAX_X or xz.y < KIOSK_MIN_Z or xz.y > KIOSK_MAX_Z:
			return false
	else:
		if xz.x < ROOF_MIN_X or xz.x > ROOF_MAX_X or xz.y < ROOF_MIN_Z or xz.y > ROOF_MAX_Z:
			return false
		if _surface_cat != null and not _surface_cat.is_point_editable(xz, floor_y):
			return false
	return true


func _invalid_decor_reason(xz: Vector2, floor_y: float) -> String:
	if location_mode == &"rooftop" and _surface_cat != null and not _surface_cat.is_point_editable(xz, floor_y):
		return _tr("ui3d.apt_locked_short", "الشقة مقفولة", "Apt locked")
	return _tr("ui3d.out_of_bounds", "خارج المساحة", "Out of bounds")


func _snap_decor_xz(xz: Vector2) -> Vector2:
	return Vector2(roundf(xz.x * 2.0) * 0.5, roundf(xz.y * 2.0) * 0.5)


func _default_spawn_xz() -> Vector2:
	return Vector2(0.0, 1.0) if location_mode == &"kiosk" else Vector2(0.0, 0.5)


func _current_loc_tag() -> StringName:
	return &"kiosk" if location_mode == &"kiosk" else &"rooftop"


func _current_placed_root() -> Node3D:
	return _kiosk_placed_root if (location_mode == &"kiosk" and is_instance_valid(_kiosk_placed_root)) else _rooftop_placed_root


func _find_catalog(cid: StringName) -> Dictionary:
	for item in SimsDecor.CATALOG_ITEMS:
		if item.id == cid:
			return item
	return {}


func _find_placed_idx_by_uid(uid: int) -> int:
	for i in range(_placed_items.size()):
		if int(_placed_items[i].get("uid", -1)) == uid:
			return i
	return -1


func _pick_placed_at(xz: Vector2, floor_y: float) -> int:
	var best := -1
	var best_d := 999.0
	var loc_tag := _current_loc_tag()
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


func _instantiate_placed_decor(cid: StringName, spec: Dictionary, xz: Vector2, floor_y: float, rot_steps: int, loc_tag: StringName, target_root: Node3D, forced_uid: int = -1) -> int:
	var scene: PackedScene = _load_scene(str(spec.path))
	if scene == null:
		return -1
	var inst: Node3D = scene.instantiate()
	inst.position = Vector3(xz.x, floor_y + 0.02, xz.y)
	inst.rotation.y = float(rot_steps % 4) * PI * 0.5
	if cid in [&"kilim_rug", &"wall_frame"]:
		_disable_shadows_recursive(inst)
	target_root.add_child(inst)
	WorldTween.pop_in(inst)
	var uid := forced_uid if forced_uid >= 0 else _next_uid
	if forced_uid < 0:
		_next_uid += 1
	elif forced_uid >= _next_uid:
		_next_uid = forced_uid + 1
	_placed_items.append({
		"uid": uid,
		"catalog_id": cid,
		"label": str(spec.label),
		"node": inst,
		"floor_y": floor_y,
		"pos": xz,
		"rot_steps": rot_steps % 4,
		"radius": float(spec.radius),
		"loc": loc_tag,
	})
	return uid


func _try_spend_egp(price_minor: int, item_label: String) -> bool:
	if price_minor <= 0:
		return true
	if _session == null or _session.wallet == null:
		return true
	var res: ActionResult = _session.wallet.try_spend(price_minor)
	if not res.ok:
		_set_toast(_tr("ui3d.no_funds_item", "رصيدك لا يكفي لـ %s (%d ج.م)", "Not enough EGP for %s (%d EGP)") % [item_label, price_minor / 100])
		return false
	return true


func _push_undo(entry: Dictionary) -> void:
	_undo_stack.append(entry)
	while _undo_stack.size() > MAX_UNDO:
		_undo_stack.pop_front()
	_refresh_undo_btn()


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


static func _preview_has_static(fn_name: StringName) -> bool:
	if _preview_static_cache.has(fn_name):
		return bool(_preview_static_cache[fn_name])
	var found := false
	var bp: Script = BuildPreview
	for m in bp.get_script_method_list():
		if StringName(str(m.get("name", ""))) == fn_name:
			found = true
			break
	_preview_static_cache[fn_name] = found
	return found


func _sync_floating_bar() -> void:
	if not is_instance_valid(_floating_bar):
		return
	if _active_mode == ActiveMode.GAMEPLAY and _session != null and _session.build != null and _session.build.request != null:
		var item := _session.items.get_item(_session.build.request.instance_id)
		var def := _session.items.definition(StringName(item.get("definition_id", ""))) if not item.is_empty() else {}
		var title := ItemText.source("item." + str(item.get("definition_id", "")), str(def.get("label", "")))
		_floating_bar.present_piece(title, _active_badge_text, _active_badge_tone, _active_valid, true, true)
	elif _active_mode == ActiveMode.DECOR_NEW:
		var spec := _find_catalog(_active_catalog_id)
		_floating_bar.present_piece(str(spec.get("label", "")), _active_badge_text, _active_badge_tone, _active_valid, false, true)
	elif _active_mode == ActiveMode.DECOR_MOVE:
		var spec_m := _find_catalog(_active_catalog_id)
		_floating_bar.present_piece(str(spec_m.get("label", "")), _active_badge_text, _active_badge_tone, _active_valid, true, true)
	else:
		_floating_bar.clear_piece()


func _connect_floating_bar(bar: BuildFloatingBar) -> void:
	if not bar.rotate_pressed.is_connected(rotate_selected):
		bar.rotate_pressed.connect(rotate_selected)
	if not bar.confirm_pressed.is_connected(confirm_active):
		bar.confirm_pressed.connect(confirm_active)
	if not bar.store_pressed.is_connected(store_active):
		bar.store_pressed.connect(store_active)
	if not bar.cancel_pressed.is_connected(cancel_active):
		bar.cancel_pressed.connect(cancel_active)


# --- Selection Ring Fallback ---
func _build_selection_ring() -> void:
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "UnifiedBuildSelectionRing"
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
	if _active_mode == ActiveMode.DECOR_MOVE and not is_instance_valid(_ghost_node):
		_selection_ring.position = Vector3(_active_xz.x, _active_floor_y + 0.035, _active_xz.y)
		_selection_ring.visible = true
	else:
		_selection_ring.visible = false


# --- UI Construction (Stitch Deep Corniche Dusk Tactile Bottom Dock) ---
func _build_ui() -> void:
	theme = CozyTheme.make_compact()
	theme_type_variation = "DuskPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(SheetControls.brass_rivets())

	var root_v := VBoxContainer.new()
	root_v.name = "DockRootVBox"
	root_v.add_theme_constant_override("separation", 4)
	add_child(root_v)

	# Header Row: Tabs on start | Placement Rule Mint Badge | Toast | Wallet, Undo, Apt 2 Lease, Done
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)

	var tabs_scroll := ScrollContainer.new()
	tabs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs_scroll.custom_minimum_size.y = 46
	header.add_child(tabs_scroll)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 4)
	tabs_scroll.add_child(tabs_row)

	for tab_spec in [
		{"id": &"my_items",    "icon": "bag",    "key": "ui3d.tab_my_items",    "ar": "قطعي",      "en": "My Items"},
		{"id": &"catalog",     "icon": "decor",  "key": "ui3d.tab_catalog",     "ar": "الأثاث",    "en": "Catalog"},
		{"id": &"walls",       "icon": "walls",  "key": "ui3d.tab_walls",       "ar": "الحوائط",   "en": "Walls"},
		{"id": &"floors",      "icon": "floor",  "key": "ui3d.tab_floors",      "ar": "الأرضيات",  "en": "Floors"},
		{"id": &"kiosk_paint", "icon": "decor",  "key": "ui3d.tab_kiosk_paint", "ar": "دهان الكشك","en": "Kiosk Paint"},
	]:
		var btn := _make_tab_btn(tab_spec.icon, tab_spec.key, tab_spec.ar, tab_spec.en)
		var tid: StringName = tab_spec.id
		btn.pressed.connect(func(): _switch_tab(tid))
		tabs_row.add_child(btn)
		_tab_btns[tid] = btn

	# Mint placement-rule badge (e.g. "مسموح داخل الكشك فقط")
	_rule_badge_panel = PanelContainer.new()
	_rule_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rule_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule_badge_panel.add_theme_stylebox_override("panel", CozyTheme.flat_box(CozyTheme.MINT, 3, CozyTheme.RADIUS_PILL, 10, 3, CozyTheme.ESPRESSO_INK, 2))
	_rule_badge_lbl = Label.new()
	_rule_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_rule_badge_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	_rule_badge_lbl.add_theme_font_override("font", CozyTheme.display_font())
	_rule_badge_lbl.add_theme_font_size_override("font_size", 11)
	_rule_badge_lbl.add_theme_color_override("font_color", CozyTheme.ON_MINT)
	_rule_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule_badge_panel.add_child(_rule_badge_lbl)
	header.add_child(_rule_badge_panel)

	_toast_lbl = Label.new()
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast_lbl.clip_text = true
	_toast_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toast_lbl.add_theme_font_override("font", CozyTheme.display_font())
	_toast_lbl.add_theme_font_size_override("font_size", 11)
	_toast_lbl.add_theme_color_override("font_color", CozyTheme.AMBER)
	_toast_lbl.visible = false
	header.add_child(_toast_lbl)

	# Right Controls: Wallet | Undo | Lease Apt 2 | Done
	var wallet_pill := PanelContainer.new()
	wallet_pill.theme_type_variation = "WalletPill"
	wallet_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var w_row := HBoxContainer.new()
	w_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	w_row.set_meta("pin_ltr", true)
	w_row.add_theme_constant_override("separation", 4)
	w_row.add_child(CozyTheme.pixel_icon("money", 18.0))
	_wallet_lbl = Label.new()
	_wallet_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wallet_lbl.add_theme_font_override("font", CozyTheme.mono_font())
	_wallet_lbl.add_theme_font_size_override("font_size", 12)
	_wallet_lbl.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_wallet_lbl.text = "0 ج.م"
	w_row.add_child(_wallet_lbl)
	wallet_pill.add_child(w_row)
	header.add_child(wallet_pill)

	_undo_btn = _make_header_btn(_undo_icon_texture(), "ui3d.undo", "تراجع", "Undo", "QuietButton", &"default", undo)
	header.add_child(_undo_btn)

	_apt2_lease_btn = _make_header_btn(CozyTheme.icon_texture("money"), "ui3d.lease_apt2_short", "استئجار ٢", "Lease 2", "NileButton", &"primary", func(): lease_apartment(&"apt2"))
	header.add_child(_apt2_lease_btn)

	_done_btn = _make_header_btn(CozyTheme.icon_texture("check"), "ui3d.done", "تم", "Done", "PrimaryButton", &"primary", close_dock)
	header.add_child(_done_btn)

	# Page: My Items (gameplay movable pieces + owned decor)
	var p_my := VBoxContainer.new()
	p_my.add_theme_constant_override("separation", 4)
	root_v.add_child(p_my)
	_tab_pages[&"my_items"] = p_my

	var my_scroll := ScrollContainer.new()
	my_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	my_scroll.custom_minimum_size.y = 86
	my_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_my.add_child(my_scroll)
	_my_items_row = HBoxContainer.new()
	_my_items_row.add_theme_constant_override("separation", 6)
	my_scroll.add_child(_my_items_row)

	# Page: Catalog (16 items + filter pills)
	var p_cat := VBoxContainer.new()
	p_cat.add_theme_constant_override("separation", 4)
	root_v.add_child(p_cat)
	_tab_pages[&"catalog"] = p_cat

	var filter_scroll := ScrollContainer.new()
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	filter_scroll.custom_minimum_size.y = 44
	p_cat.add_child(filter_scroll)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	filter_scroll.add_child(filter_row)
	for fspec in [
		{"id": &"all",        "key": "ui3d.f_all",   "ar": "الكل",     "en": "All"},
		{"id": &"seating",    "key": "ui3d.f_seat",  "ar": "جلوس",     "en": "Seating"},
		{"id": &"tables",     "key": "ui3d.f_table", "ar": "ترابيزات", "en": "Tables"},
		{"id": &"decor",      "key": "ui3d.f_decor", "ar": "ديكور",    "en": "Decor"},
		{"id": &"appliances", "key": "ui3d.f_appl",  "ar": "أجهزة",    "en": "Appliances"},
	]:
		var fb := _make_pill_btn(fspec.key, fspec.ar, fspec.en)
		var fid: StringName = fspec.id
		fb.pressed.connect(func():
			catalog_filter = fid
			_sync_catalog_filter_buttons()
			_rebuild_catalog_row()
		)
		filter_row.add_child(fb)
		_catalog_filter_btns[fid] = fb

	var cat_scroll := ScrollContainer.new()
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_scroll.custom_minimum_size.y = 78
	cat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_cat.add_child(cat_scroll)
	_catalog_row = HBoxContainer.new()
	_catalog_row.add_theme_constant_override("separation", 6)
	cat_scroll.add_child(_catalog_row)

	# Page: Walls (scope toggle [Full Room | Single Wall] + swatches)
	var p_walls := VBoxContainer.new()
	p_walls.add_theme_constant_override("separation", 4)
	root_v.add_child(p_walls)
	_tab_pages[&"walls"] = p_walls

	var scope_row := HBoxContainer.new()
	scope_row.add_theme_constant_override("separation", 6)
	p_walls.add_child(scope_row)

	_wall_scope_room_btn = _make_pill_btn("ui3d.scope_room", "غرفة كاملة", "Full Room")
	_wall_scope_room_btn.pressed.connect(func():
		wall_scope = &"room"
		_sync_wall_scope_buttons()
		_free_surface_highlight()
	)
	scope_row.add_child(_wall_scope_room_btn)

	_wall_scope_wall_btn = _make_pill_btn("ui3d.scope_wall", "حائط واحد", "Single Wall")
	_wall_scope_wall_btn.pressed.connect(func():
		wall_scope = &"wall"
		_sync_wall_scope_buttons()
		_free_surface_highlight()
	)
	scope_row.add_child(_wall_scope_wall_btn)

	var wall_scroll := ScrollContainer.new()
	wall_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wall_scroll.custom_minimum_size.y = 78
	wall_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_walls.add_child(wall_scroll)
	var wall_row := HBoxContainer.new()
	wall_row.add_theme_constant_override("separation", 6)
	wall_scroll.add_child(wall_row)
	for sid in SurfaceCatalog.WALL_STYLES.keys():
		var wspec: Dictionary = SurfaceCatalog.WALL_STYLES[sid]
		var style_id: StringName = sid
		var card := _build_thumb_card(SurfaceCatalog.get_wall_texture(style_id), str(wspec.label_ar), "متاح", func():
			if location_mode == &"market":
				buy_wall_style(style_id)
				return
			if _surface_cat != null and not _surface_cat.is_wall_unlocked(style_id):
				if not buy_wall_style(style_id):
					return
			selected_wall_style = style_id
			_highlight_cards(_wall_cards, style_id)
			_set_toast(_tr("ui3d.tap_wall_hint", "اضغط على الحائط أو الغرفة للتطبيق", "Tap a wall or room to apply"))
		)
		wall_row.add_child(card.btn)
		_wall_cards[style_id] = card

	# Page: Floors
	var p_floors := VBoxContainer.new()
	p_floors.add_theme_constant_override("separation", 4)
	root_v.add_child(p_floors)
	_tab_pages[&"floors"] = p_floors

	var floor_scroll := ScrollContainer.new()
	floor_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	floor_scroll.custom_minimum_size.y = 86
	floor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_floors.add_child(floor_scroll)
	var floor_row := HBoxContainer.new()
	floor_row.add_theme_constant_override("separation", 6)
	floor_scroll.add_child(floor_row)
	for fid in SurfaceCatalog.FLOOR_STYLES.keys():
		var fspec2: Dictionary = SurfaceCatalog.FLOOR_STYLES[fid]
		var fl_id: StringName = fid
		var card := _build_thumb_card(SurfaceCatalog.get_floor_texture(fl_id), str(fspec2.label_ar), "متاح", func():
			if location_mode == &"market":
				buy_floor_style(fl_id)
				return
			if _surface_cat != null and not _surface_cat.is_floor_unlocked(fl_id):
				if not buy_floor_style(fl_id):
					return
			selected_floor_style = fl_id
			_highlight_cards(_floor_cards, fl_id)
			_set_toast(_tr("ui3d.tap_floor_hint", "اضغط داخل أي غرفة لتغيير الأرضية", "Tap a room to apply floor"))
		)
		floor_row.add_child(card.btn)
		_floor_cards[fl_id] = card

	# Page: Kiosk Paint
	var p_kiosk := VBoxContainer.new()
	p_kiosk.add_theme_constant_override("separation", 4)
	root_v.add_child(p_kiosk)
	_tab_pages[&"kiosk_paint"] = p_kiosk

	var kiosk_scroll := ScrollContainer.new()
	kiosk_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	kiosk_scroll.custom_minimum_size.y = 86
	kiosk_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_kiosk.add_child(kiosk_scroll)
	var kiosk_row := HBoxContainer.new()
	kiosk_row.add_theme_constant_override("separation", 8)
	kiosk_scroll.add_child(kiosk_row)
	for pid in KioskVisual.KIOSK_PAINT_PALETTES.keys():
		var pal: Dictionary = KioskVisual.KIOSK_PAINT_PALETTES[pid]
		var paint_id: StringName = pid
		var card := _build_thumb_card(SimsDecor._get_kiosk_swatch(paint_id, pal.swatch), str(pal.label), "دهان", func():
			if paint_id != selected_kiosk_paint:
				_push_undo({"kind": &"kiosk_paint", "prev_paint_id": selected_kiosk_paint})
			selected_kiosk_paint = paint_id
			_highlight_cards(_kiosk_paint_cards, paint_id)
			Soundscape.play_ui(&"paint_brush")
			Haptics.light()
			kiosk_paint_selected.emit(paint_id)
			_set_toast(_tr("ui3d.kiosk_painted", "تم تغيير دهان الكشك", "Kiosk paint updated"))
			state_changed.emit()
		)
		kiosk_row.add_child(card.btn)
		_kiosk_paint_cards[paint_id] = card

	_sync_catalog_filter_buttons()
	_sync_wall_scope_buttons()
	_refresh_locale()
	_sync_mode_tabs()
	_refresh_all()
	_switch_tab(&"my_items")


func _fit_dock() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var short_land := CozyTheme.short_landscape_for(vp)
	theme = CozyTheme.for_viewport(vp)
	var root_v := get_node_or_null("DockRootVBox") as VBoxContainer
	if is_instance_valid(root_v):
		root_v.add_theme_constant_override("separation", 2 if short_land else 4)
	for p_key in _tab_pages.keys():
		var page := _tab_pages[p_key] as VBoxContainer
		if is_instance_valid(page):
			page.add_theme_constant_override("separation", 2 if short_land else 4)
			for ch in page.get_children():
				if ch is ScrollContainer and (ch as ScrollContainer).size_flags_vertical == Control.SIZE_EXPAND_FILL:
					(ch as ScrollContainer).custom_minimum_size.y = 60.0 if short_land else 82.0
	if short_land:
		var compact_sb := CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.96), 4, CozyTheme.RADIUS_DEFAULT, 8, 4, CozyTheme.ESPRESSO_INK, 2)
		add_theme_stylebox_override("panel", compact_sb)
	else:
		var desktop_sb := CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.96), 4, CozyTheme.RADIUS_LG, 12, 8, CozyTheme.ESPRESSO_INK, 2)
		add_theme_stylebox_override("panel", desktop_sb)
	if is_instance_valid(_rule_badge_panel):
		_rule_badge_panel.visible = not short_land and location_mode != &"market"
	var card_h := 58.0 if short_land else 72.0
	for card_btn in find_children("*", "Button", true, false):
		var b := card_btn as Button
		if b != null and b.has_meta(&"badge_lbl"):
			b.custom_minimum_size.y = card_h
	var h := DOCK_HEIGHT_SHORT if short_land else DOCK_HEIGHT_DESKTOP
	var side_pad := 8.0 if CozyTheme.compact_for(vp) else 14.0
	var bottom_pad := 4.0 if short_land else 8.0
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = side_pad
	offset_right = -side_pad
	offset_top = -(h + bottom_pad)
	offset_bottom = -bottom_pad


func _switch_tab(tab: StringName) -> void:
	var prev := active_tab
	active_tab = tab
	for k in _tab_pages.keys():
		(_tab_pages[k] as Control).visible = (k == tab)
	for tid in _tab_btns.keys():
		var b: Button = _tab_btns[tid]
		b.theme_type_variation = "StationTabActive" if tid == tab else "StationTabIdle"
	if prev != tab and _tab_pages.has(tab):
		UiJuice.animate_tab_content(_tab_pages[tab] as Control, 1)
	if (tab == &"walls" or tab == &"floors") and location_mode == &"rooftop":
		_clear_active_internal(true)
		_ensure_surface_grid()
	else:
		_free_surface_helpers()
	_refresh_all()


func _sync_mode_tabs() -> void:
	var is_roof := location_mode == &"rooftop"
	var is_kiosk := location_mode == &"kiosk"
	var is_market := location_mode == &"market"
	if _tab_btns.has(&"my_items"): (_tab_btns[&"my_items"] as Button).visible = not is_market
	if _tab_btns.has(&"catalog"): (_tab_btns[&"catalog"] as Button).visible = true
	if _tab_btns.has(&"walls"): (_tab_btns[&"walls"] as Button).visible = is_roof or is_market
	if _tab_btns.has(&"floors"): (_tab_btns[&"floors"] as Button).visible = is_roof or is_market
	if _tab_btns.has(&"kiosk_paint"): (_tab_btns[&"kiosk_paint"] as Button).visible = is_kiosk


func _sync_apt2_button() -> void:
	if not is_instance_valid(_apt2_lease_btn) or _surface_cat == null:
		return
	var is_lower := location_mode == &"rooftop" and _current_floor_y < -1.0
	_apt2_lease_btn.visible = is_lower
	var owned := _surface_cat.is_apartment_owned(&"apt2")
	_apt2_lease_btn.disabled = owned
	_apt2_lease_btn.text = _tr("ui3d.apt2_owned", "شقة ٢ ✓", "Apt 2 ✓") if owned else (_tr("ui3d.lease_apt2_fmt", "استئجار ٢ (%dج)", "Lease 2 (%d)") % [APT2_LEASE_MINOR / 100])


func _refresh_all() -> void:
	_refresh_wallet()
	_refresh_undo_btn()
	_refresh_rule_badge()
	_rebuild_my_items_row()
	_rebuild_catalog_row()
	_refresh_surface_badges()
	_highlight_cards(_kiosk_paint_cards, selected_kiosk_paint)


func _refresh_rule_badge() -> void:
	if not is_instance_valid(_rule_badge_panel) or not is_instance_valid(_rule_badge_lbl):
		return
	var short_land := is_inside_tree() and CozyTheme.short_landscape_for(get_viewport_rect().size)
	if short_land or location_mode == &"market":
		_rule_badge_panel.visible = false
		return
	var text := _tr("ui3d.rule_kiosk_only", "مسموح داخل الكشك فقط", "Inside kiosk only") if location_mode == &"kiosk" else _tr("ui3d.rule_rooftop", "داخل نطاق السطح والشقة", "Rooftop & apartment bounds")
	if _active_mode == ActiveMode.GAMEPLAY and _session != null and _session.build != null and _session.build.request != null:
		var item := _session.items.get_item(_session.build.request.instance_id)
		if not item.is_empty():
			var def := _session.items.definition(StringName(item.definition_id))
			var env := str(def.get("placement", {}).get("environment", ""))
			if env == "interior":
				text = _tr("ui3d.rule_kiosk_only", "مسموح داخل الكشك فقط", "Inside kiosk only")
			elif env == "exterior":
				text = _tr("ui3d.rule_exterior", "خارج الكشك فقط", "Outside kiosk only")
			elif env == "either":
				text = _tr("ui3d.rule_either", "داخل أو خارج الكشك", "Inside or outside")
	_rule_badge_lbl.text = text
	_rule_badge_panel.visible = true


func _pulse_invalid_feedback() -> void:
	if is_instance_valid(_toast_lbl) and _toast_lbl.visible:
		UiJuice.pulse_denied(_toast_lbl)
	elif is_instance_valid(_floating_bar) and _floating_bar.visible:
		UiJuice.pulse_denied(_floating_bar)
	else:
		UiJuice.pulse_denied(self)


func _refresh_wallet() -> void:
	if not is_instance_valid(_wallet_lbl):
		return
	var bal := float(_session.wallet.balance) / 100.0 if (_session != null and _session.wallet != null) else 0.0
	_wallet_lbl.text = "%.0f ج.م" % bal if _is_rtl() else "%.0f EGP" % bal


func _refresh_undo_btn() -> void:
	if is_instance_valid(_undo_btn):
		_undo_btn.disabled = _undo_stack.is_empty()


func _rebuild_my_items_row() -> void:
	if not is_instance_valid(_my_items_row):
		return
	for c in _my_items_row.get_children():
		c.queue_free()

	var count := 0
	# 1. Authoritative movable gameplay pieces (using ItemGlyph)
	if _is_gameplay_build_floor(_current_floor_y) and location_mode != &"market":
		if _session.build.location_id != _current_loc_tag():
			_ensure_gameplay_build_session()
		for item in _session.build.choices():
			count += 1
			var iid := StringName(str(item.id))
			var def_id := StringName(str(item.definition_id))
			var def: Dictionary = _session.build.definition(def_id)
			var label := ItemText.source("item." + str(def_id), str(item.get("label", def_id)))
			var placed := bool(item.get("placed", false))
			var badge := _tr("ui3d.placed", "موضوع", "Placed") if placed else _tr("ui3d.stored", "مخزون", "Stored")
			var glyph := ItemGlyph.new()
			glyph.custom_minimum_size = Vector2(36, 36)
			glyph.configure(def, str(def_id))
			var card := _build_control_card(glyph, label, badge, CozyTheme.MINT if placed else CozyTheme.AMBER, func():
				_begin_gameplay_selection(iid)
			)
			if _active_mode == ActiveMode.GAMEPLAY and _session.build.request != null and _session.build.request.instance_id == iid:
				card.add_theme_stylebox_override("normal", _make_card_style(true, false))
			_my_items_row.add_child(card)

	# 2. Owned 3D decor inventory (×N)
	if _surface_cat != null:
		for spec in SimsDecor.CATALOG_ITEMS:
			var cid: StringName = spec.id
			var cnt := _surface_cat.get_furniture_count(cid)
			if cnt <= 0:
				continue
			count += 1
			var badge_d := "×%d" % cnt
			var card_d := _build_thumb_card(SimsDecor._get_furniture_thumbnail(cid), str(spec.label), badge_d, func():
				_begin_decor_placement(cid, false)
			)
			(card_d.badge as Label).add_theme_color_override("font_color", CozyTheme.MINT)
			if _active_mode == ActiveMode.DECOR_NEW and not _active_buy_and_place and _active_catalog_id == cid:
				(card_d.btn as Button).add_theme_stylebox_override("normal", _make_card_style(true, false))
			_my_items_row.add_child(card_d.btn)

	if count == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = _tr("ui3d.my_empty", "لا توجد قطع جاهزة — افتح الأثاث للطلب والتركيب", "No owned items yet — open Catalog to buy & place")
		empty_lbl.add_theme_color_override("font_color", CozyTheme.DUSK_MUTED)
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_my_items_row.add_child(empty_lbl)


func _rebuild_catalog_row() -> void:
	if not is_instance_valid(_catalog_row):
		return
	for c in _catalog_row.get_children():
		c.queue_free()

	for spec in SimsDecor.CATALOG_ITEMS:
		var cid: StringName = spec.id
		if catalog_filter != &"all" and CATALOG_CATEGORY.get(cid, &"decor") != catalog_filter:
			continue
		var owned := _surface_cat.get_furniture_count(cid) if _surface_cat != null else 0
		var price := int(spec.get("price_minor", 0)) / 100
		var badge := ("×%d متاح" % owned) if owned > 0 else (("%d ج.م" % price) if _is_rtl() else ("%d EGP" % price))
		var badge_col := CozyTheme.MINT if owned > 0 else CozyTheme.AMBER
		var is_selected := (_active_mode == ActiveMode.DECOR_NEW and _active_catalog_id == cid)

		var card := _build_thumb_card(SimsDecor._get_furniture_thumbnail(cid), str(spec.label), badge, func():
			if location_mode == &"market":
				buy_furniture(cid)
			else:
				# Owned items place from inventory; unowned items launch Sims 4 live Buy & Place (charged on confirm)
				_begin_decor_placement(cid, owned <= 0)
		)
		(card.badge as Label).add_theme_color_override("font_color", badge_col)
		if is_selected:
			(card.btn as Button).add_theme_stylebox_override("normal", _make_card_style(true, false))
		_catalog_row.add_child(card.btn)


func _refresh_surface_badges() -> void:
	if _surface_cat == null:
		return
	for sid in SurfaceCatalog.WALL_STYLES.keys():
		if not _wall_cards.has(sid):
			continue
		var unlocked := _surface_cat.is_wall_unlocked(sid)
		var price := int(SurfaceCatalog.WALL_STYLES[sid].get("price_minor", 0)) / 100
		var rec: Dictionary = _wall_cards[sid]
		(rec.btn as Button).set_meta(&"locked", not unlocked)
		(rec.thumb as TextureRect).modulate = Color.WHITE if unlocked else Color(0.68, 0.72, 0.75, 0.85)
		(rec.badge as Label).text = _tr("ui3d.unlocked", "متاح ✓", "Owned ✓") if unlocked else (("%d ج.م" % price) if _is_rtl() else ("%d EGP" % price))
		(rec.badge as Label).add_theme_color_override("font_color", CozyTheme.MINT if unlocked else CozyTheme.AMBER)
	_highlight_cards(_wall_cards, selected_wall_style)

	for fid in SurfaceCatalog.FLOOR_STYLES.keys():
		if not _floor_cards.has(fid):
			continue
		var unlocked_f := _surface_cat.is_floor_unlocked(fid)
		var price_f := int(SurfaceCatalog.FLOOR_STYLES[fid].get("price_minor", 0)) / 100
		var rec_f: Dictionary = _floor_cards[fid]
		(rec_f.btn as Button).set_meta(&"locked", not unlocked_f)
		(rec_f.thumb as TextureRect).modulate = Color.WHITE if unlocked_f else Color(0.68, 0.72, 0.75, 0.85)
		(rec_f.badge as Label).text = _tr("ui3d.unlocked", "متاح ✓", "Owned ✓") if unlocked_f else (("%d ج.م" % price_f) if _is_rtl() else ("%d EGP" % price_f))
		(rec_f.badge as Label).add_theme_color_override("font_color", CozyTheme.MINT if unlocked_f else CozyTheme.AMBER)
	_highlight_cards(_floor_cards, selected_floor_style)


func _sync_catalog_filter_buttons() -> void:
	for fid in _catalog_filter_btns.keys():
		var b: Button = _catalog_filter_btns[fid]
		b.theme_type_variation = "StationTabActive" if fid == catalog_filter else "StationTabIdle"


func _sync_wall_scope_buttons() -> void:
	if is_instance_valid(_wall_scope_room_btn):
		_wall_scope_room_btn.theme_type_variation = "StationTabActive" if wall_scope == &"room" else "StationTabIdle"
	if is_instance_valid(_wall_scope_wall_btn):
		_wall_scope_wall_btn.theme_type_variation = "StationTabActive" if wall_scope == &"wall" else "StationTabIdle"


func _make_card_style(selected: bool, locked: bool = false) -> StyleBoxFlat:
	var bg := CozyTheme.DUSK_LOW if locked else (CozyTheme.DUSK_HIGH if selected else CozyTheme.DUSK_CONTAINER)
	var border := CozyTheme.LINE if locked else (CozyTheme.AMBER if selected else CozyTheme.ESPRESSO_INK)
	var bw := 3 if selected else 2
	return CozyTheme.flat_box(bg, 4, CozyTheme.RADIUS_SM, 4, 3, border, bw)


func _build_thumb_card(tex: Texture2D, label_text: String, badge_text: String, on_click: Callable) -> Dictionary:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(36, 36)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var btn := _build_control_card(tr, label_text, badge_text, CozyTheme.AMBER, on_click)
	var badge := btn.get_meta(&"badge_lbl") as Label
	return {"btn": btn, "badge": badge, "thumb": tr}


func _build_control_card(visual: Control, label_text: String, badge_text: String, badge_color: Color, on_click: Callable) -> Button:
	var short_land := is_inside_tree() and CozyTheme.short_landscape_for(get_viewport_rect().size)
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(88, 58 if short_land else 72)
	if short_land and visual is TextureRect:
		visual.custom_minimum_size = Vector2(28, 28)
	btn.add_theme_stylebox_override("normal", _make_card_style(false))
	btn.add_theme_stylebox_override("hover", _make_card_style(true))
	btn.add_theme_stylebox_override("pressed", _make_card_style(true))
	btn.pressed.connect(on_click)
	UiJuice.attach_button(btn, &"default")

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 3
	vbox.offset_right = -3
	vbox.offset_top = 2
	vbox.offset_bottom = -2
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 1)
	btn.add_child(vbox)

	visual.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(visual)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.add_theme_font_override("font", CozyTheme.display_font())
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(lbl)

	var badge := Label.new()
	badge.text = badge_text
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_override("font", CozyTheme.mono_font())
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", badge_color)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(badge)

	btn.set_meta(&"badge_lbl", badge)
	return btn


func _highlight_cards(cards: Dictionary, active_id: StringName) -> void:
	for k in cards.keys():
		var rec: Dictionary = cards[k]
		var b: Button = rec.btn
		if is_instance_valid(b):
			var locked := bool(b.get_meta(&"locked", false))
			b.add_theme_stylebox_override("normal", _make_card_style(k == active_id and not locked, locked))


func _make_tab_btn(icon_key: String, loc_key: String, ar_fb: String, en_fb: String) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(72, 46)
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.icon = CozyTheme.icon_texture(icon_key)
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 18)
	btn.add_theme_constant_override("h_separation", 4)
	btn.add_theme_font_override("font", CozyTheme.display_font())
	btn.add_theme_font_size_override("font_size", 12)
	btn.set_meta(&"loc_key", loc_key)
	btn.set_meta(&"ar_fb", ar_fb)
	btn.set_meta(&"en_fb", en_fb)
	UiJuice.attach_button(btn, &"default")
	return btn


func _make_header_btn(icon_tex: Texture2D, loc_key: String, ar_fb: String, en_fb: String, variation: String, juice_tone: StringName, callback: Callable) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = variation
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(54, 46)
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.icon = icon_tex
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 18)
	btn.add_theme_constant_override("h_separation", 4)
	btn.add_theme_font_override("font", CozyTheme.display_font())
	btn.add_theme_font_size_override("font_size", 12)
	btn.set_meta(&"loc_key", loc_key)
	btn.set_meta(&"ar_fb", ar_fb)
	btn.set_meta(&"en_fb", en_fb)
	btn.pressed.connect(callback)
	UiJuice.attach_button(btn, juice_tone)
	return btn


func _make_pill_btn(loc_key: String, ar_fb: String, en_fb: String) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(76, 46)
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.add_theme_font_override("font", CozyTheme.display_font())
	btn.add_theme_font_size_override("font_size", 12)
	btn.set_meta(&"loc_key", loc_key)
	btn.set_meta(&"ar_fb", ar_fb)
	btn.set_meta(&"en_fb", en_fb)
	UiJuice.attach_button(btn, &"default")
	return btn


func _refresh_locale() -> void:
	var rtl := _is_rtl()
	layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	for btn in _tab_btns.values():
		_apply_btn_loc(btn, rtl)
	for btn in _catalog_filter_btns.values():
		_apply_btn_loc(btn, rtl)
	for btn in [_undo_btn, _done_btn, _wall_scope_room_btn, _wall_scope_wall_btn]:
		if is_instance_valid(btn):
			_apply_btn_loc(btn, rtl)
	_sync_apt2_button()
	_refresh_all()


func _apply_btn_loc(btn: Button, rtl: bool) -> void:
	var loc_key := str(btn.get_meta(&"loc_key", ""))
	var fb := str(btn.get_meta(&"ar_fb" if rtl else &"en_fb", ""))
	btn.text = UiText.localized(loc_key, {}, fb)


func _set_toast(msg: String) -> void:
	if is_instance_valid(_toast_lbl):
		_toast_lbl.text = msg
		_toast_lbl.visible = not msg.is_empty()


func _humanize_error(key: StringName) -> String:
	var fb := str(key).replace("_", " ")
	match key:
		&"outside_build_area": fb = _tr("ui3d.err_outside", "خارج المساحة", "Outside area")
		&"overlapping_item", &"overlapping_structure": fb = _tr("ui3d.err_overlap", "مكان مشغول", "Blocked")
		&"requires_counter": fb = _tr("ui3d.err_counter", "فوق كاونتر", "Needs counter")
		&"surface_busy": fb = _tr("ui3d.err_busy", "السطح مشغول", "Surface busy")
		&"surface_not_empty": fb = _tr("ui3d.err_not_empty", "أفرغ السطح أولاً", "Clear surface")
		&"equipment_busy": fb = _tr("ui3d.err_eq_busy", "قيد الاستخدام", "In use")
		&"person_in_the_way", &"trapped_person": fb = _tr("ui3d.err_person", "شخص بالطريق", "Path blocked")
		&"blocked_exit": fb = _tr("ui3d.err_exit", "يسد المخرج", "Blocks exit")
		&"blocked_interaction": fb = _tr("ui3d.err_access", "يعيق الوصول", "Blocks access")
	return fb


func _is_rtl() -> bool:
	return LocaleService.current == null or LocaleService.current.rtl()


func _tr(loc_key: String, ar_fb: String, en_fb: String) -> String:
	return UiText.localized(loc_key, {}, ar_fb if _is_rtl() else en_fb)


static func _undo_icon_texture() -> Texture2D:
	if _undo_icon_cache != null:
		return _undo_icon_cache
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 48 48'>" \
		+ "<path d='M13 19h15a10 10 0 0 1 0 20H18' fill='none' stroke='#FDF4DC' stroke-width='4.2' stroke-linecap='round'/>" \
		+ "<path d='M19 11l-9 8 9 8' fill='none' stroke='#FDF4DC' stroke-width='4.2' stroke-linecap='round' stroke-linejoin='round'/>" \
		+ "</svg>"
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) == OK:
		_undo_icon_cache = ImageTexture.create_from_image(img)
	else:
		_undo_icon_cache = CozyTheme.icon_texture("arrow_swap")
	return _undo_icon_cache
