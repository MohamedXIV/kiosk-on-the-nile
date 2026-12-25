class_name ApartmentFloorVisual3D
extends RefCounted
## Embedded Lower Apartment Floor (الدور اللي تحته) mounted physically at y = -2.88m
## INSIDE the exact same Cairo apartment building beneath the rooftop terrace.
## Features:
## - Real open stairwell shaft (x in [-1, 1], z in [3.55, 5.75]) with BOTH a descending flight
##   (left half, x = -0.50) AND an ascending flight (right half, x = +0.50) matching the rooftop opening 1:1.
## - Watertight, corner-to-corner connected interior & perimeter walls with full lintels above all doorways.
## - SHADOWS_ONLY rooftop ceiling slab + South/East upper exterior walls with real balcony/window cutouts.
## - Sims 3/4 Unowned Apartment Shroud System: hides all interior furniture, rugs & lights of unowned
##   apartments (saving draw calls!) and places a dark matte shroud cap across their top walls.
## - Dynamic per-wall Ray-AABB occlusion cutaway (WallOcclusionCutaway3D).
## - Live Mini-Sims-4 Surface Customization: per-wall & per-room paints, authentic early-2000s Egyptian
##   wallpapers (via flush WallpaperOverlay quads), and 8 procedural floor patterns!

const PLASTER_INT_TEX = preload("res://assets/three_d/textures/cairo_plaster_interior.png")
const BALADI_TILE_TEX = preload("res://assets/three_d/textures/baladi_tile_white.png")
const CONCRETE_TEX = preload("res://assets/three_d/textures/rooftop_concrete_cement.png")
const InteriorGIProbes = preload("res://game/world/three_d/interior_gi_probes_3d.gd")
const WallOcclusionCutaway = preload("res://game/world/three_d/wall_occlusion_cutaway_3d.gd")
const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")

const MOD_STAIR_FLIGHT_GLB = preload("res://assets/three_d/modular/mod_stair_flight_cairo.glb")
const MOD_APT_DOOR_GLB = preload("res://assets/three_d/modular/mod_apt_door_cairo.glb")
const MOD_WARDROBE_GLB = preload("res://assets/three_d/modular/mod_wardrobe_cairo.glb")
const MOD_SALON_SOFA_GLB = preload("res://assets/three_d/modular/mod_salon_sofa_cairo.glb")
const MOD_KITCHEN_COUNTER_GLB = preload("res://assets/three_d/modular/mod_kitchen_counter_cairo.glb")
const MOD_ARMCHAIR_GLB = preload("res://assets/three_d/modular/mod_armchair_cairo.glb")
const MOD_DINING_TABLE_GLB = preload("res://assets/three_d/modular/mod_dining_table_cairo.glb")
const MOD_TV_STAND_CRT_GLB = preload("res://assets/three_d/modular/mod_tv_stand_crt_cairo.glb")
const PROP_TOILET_GLB = preload("res://assets/three_d/modular/prop_toilet_cairo.glb")
const PROP_SINK_GLB = preload("res://assets/three_d/modular/prop_sink_cairo.glb")
const BED_GLB = preload("res://assets/three_d/modular/prop_bed_cairo.glb")
const CHAIR_GLB = preload("res://assets/three_d/kiosk/home_chair.glb")
const DESK_GLB = preload("res://assets/three_d/kiosk/rooftop_desk.glb")
const FRIDGE_GLB = preload("res://assets/three_d/kiosk/fridge.glb")
const POT_GLB = preload("res://assets/three_d/kiosk/rooftop_plant_pot.glb")

static func _extract_first_mesh(scene: PackedScene) -> Mesh:
	var inst := scene.instantiate()
	var stack: Array = [inst]
	var found: Mesh = null
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.mesh != null:
			found = n.mesh
			break
		for c in n.get_children():
			stack.append(c)
	inst.free()
	return found

static func _add_batched_boxes(parent: Node3D, items: Array, mat: Material, cast_shadows: bool = true, surface_cat: CairoSurfaceCatalog3D = null) -> MultiMeshInstance3D:
	if items.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = mat
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in range(items.size()):
		var item: Dictionary = items[i]
		var b := Basis.from_scale(item.size)
		if item.has("rot_y"):
			b = Basis(Vector3.UP, float(item.rot_y)) * b
		mm.set_instance_transform(i, Transform3D(b, item.pos))
		mm.set_instance_color(i, item.color)
		if surface_cat != null and item.has("wall_id") and item.has("room_id"):
			surface_cat.register_wall_binding(item.wall_id, item.room_id, mm, i)
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	if not cast_shadows:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst

static func _add_wallpaper_quad(parent: Node3D, surface_cat: CairoSurfaceCatalog3D, wall_id: StringName, room_id: StringName, pos: Vector3, size_wh: Vector2, rot_y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "WP_" + str(wall_id)
	var q := QuadMesh.new()
	q.size = size_wh
	mi.mesh = q
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	if surface_cat != null:
		surface_cat.register_wallpaper_overlay(wall_id, room_id, mi)
	return mi

static func _add_room_floor(parent: Node3D, surface_cat: CairoSurfaceCatalog3D, room_id: StringName, label_ar: String, pos: Vector3, size_xz: Vector2, floor_y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Floor_" + str(room_id)
	var box := BoxMesh.new()
	box.size = Vector3(size_xz.x, 0.04, size_xz.y)
	mi.mesh = box
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fid := surface_cat.resolve_floor_id(room_id) if surface_cat != null else &"baladi_white"
	mi.material_override = SurfaceCatalog.make_floor_material(fid)
	parent.add_child(mi)
	if surface_cat != null:
		var rect := Rect2(pos.x - size_xz.x * 0.5, pos.z - size_xz.y * 0.5, size_xz.x, size_xz.y)
		surface_cat.register_floor_mesh(room_id, mi, floor_y, rect, label_ar)
	return mi

static func _instance_glb_batched(parent: Node3D, scene: PackedScene, transforms: Array, cast_shadows: bool = true) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mesh := _extract_first_mesh(scene)
	if mesh == null:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	if not cast_shadows:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst

static func _instance_glb(parent: Node3D, scene: PackedScene, pos: Vector3, rot_y: float = 0.0, scale_v: Vector3 = Vector3.ONE) -> Node3D:
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = scale_v
	parent.add_child(inst)
	return inst

static func _wall_x(arr: Array, x0: float, x1: float, z: float, y0: float, y1: float, thick: float, col: Color, wall_id: StringName = &"", room_id: StringName = &"") -> void:
	var sx := absf(x1 - x0)
	var sy := absf(y1 - y0)
	if sx < 0.01 or sy < 0.01:
		return
	var rec := {
		"pos": Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z),
		"size": Vector3(sx, sy, thick),
		"color": col,
	}
	if not wall_id.is_empty(): rec["wall_id"] = wall_id
	if not room_id.is_empty(): rec["room_id"] = room_id
	arr.append(rec)

static func _wall_z(arr: Array, z0: float, z1: float, x: float, y0: float, y1: float, thick: float, col: Color, wall_id: StringName = &"", room_id: StringName = &"") -> void:
	var sz := absf(z1 - z0)
	var sy := absf(y1 - y0)
	if sz < 0.01 or sy < 0.01:
		return
	var rec := {
		"pos": Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
		"size": Vector3(thick, sy, sz),
		"color": col,
	}
	if not wall_id.is_empty(): rec["wall_id"] = wall_id
	if not room_id.is_empty(): rec["room_id"] = room_id
	arr.append(rec)

static func _add_doorframe_x(low_trim: Array, upper_trim: Array, dx: float, z: float, width: float, h_low: float, h_door: float, depth: float) -> void:
	var half_w := width * 0.5 - 0.02
	var col := Color("#563822")
	low_trim.append({"pos": Vector3(dx - half_w, h_low * 0.5, z), "size": Vector3(0.06, h_low, depth), "color": col})
	low_trim.append({"pos": Vector3(dx + half_w, h_low * 0.5, z), "size": Vector3(0.06, h_low, depth), "color": col})
	var uh := h_door - h_low
	upper_trim.append({"pos": Vector3(dx - half_w, h_low + uh * 0.5, z), "size": Vector3(0.06, uh, depth), "color": col})
	upper_trim.append({"pos": Vector3(dx + half_w, h_low + uh * 0.5, z), "size": Vector3(0.06, uh, depth), "color": col})
	upper_trim.append({"pos": Vector3(dx, h_door - 0.02, z), "size": Vector3(width + 0.02, 0.06, depth), "color": col})

static func _build_occluder_group(parent: Node3D, occlusion: WallOcclusionCutaway3D, id: StringName, wall_boxes: Array, trim_boxes: Array, wall_mat: Material, trim_mat: Material, aabb: AABB, surface_cat: CairoSurfaceCatalog3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Occluder_" + str(id)
	parent.add_child(holder)
	_add_batched_boxes(holder, wall_boxes, wall_mat, true, surface_cat)
	_add_batched_boxes(holder, trim_boxes, trim_mat, true)
	occlusion.register_wall(id, holder, aabb, parent)
	return holder

static func _build_shroud_cap(parent: Node3D, node_name: String, center_x: float, width_x: float, _h_full: float) -> Node3D:
	# Sims 3/4 unowned apartment shroud: sits cleanly INSIDE the apartment perimeter at cutaway plinth
	# height (y = 0.44m) so exterior cream walls/balconies & the central stairwell shaft stay 100% unobstructed!
	var shroud := Node3D.new()
	shroud.name = node_name
	parent.add_child(shroud)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#181b20")
	var cap := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width_x - 0.28, 0.44, 11.76)
	box.material = mat
	cap.mesh = box
	cap.position = Vector3(center_x, 0.24, 0.0)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shroud.add_child(cap)

	return shroud

static func apply_apartment_ownership(ownership_nodes: Dictionary, surface_cat: CairoSurfaceCatalog3D, apt_id: StringName, owned: bool) -> void:
	if surface_cat != null:
		surface_cat.set_apartment_owned(apt_id, owned)
	var rec: Dictionary = ownership_nodes.get(apt_id, {})
	if not rec.is_empty():
		var interior: Node3D = rec.get("interior")
		var shroud: Node3D = rec.get("shroud")
		if is_instance_valid(interior):
			interior.visible = owned
		if is_instance_valid(shroud):
			shroud.visible = not owned
	if surface_cat != null:
		surface_cat.apply_all_walls()

static func build_embedded_story(parent: Node3D, surface_cat: CairoSurfaceCatalog3D = null) -> Dictionary:
	# Mounted physically at y = -2.88m (floor slab top = 0.0 local; rooftop slab underside = 2.70 local).
	var floor_y := -2.88
	var h_full := 2.70
	var h_low := 0.44
	var h_door := 2.18
	var t_ext := 0.22
	var t_int := 0.18
	var occlusion := WallOcclusionCutaway.new()
	if surface_cat == null:
		surface_cat = SurfaceCatalog.new()

	# Separate interior containers per apartment for Sims 3/4 shroud & draw-call culling!
	var apt1_interior := Node3D.new()
	apt1_interior.name = "Apt1Interior"
	parent.add_child(apt1_interior)

	var apt2_interior := Node3D.new()
	apt2_interior.name = "Apt2Interior"
	parent.add_child(apt2_interior)

	# 1. Per-Room Customizable Floor Surfaces (6 crisp room slabs)
	_add_room_floor(apt1_interior, surface_cat, &"apt1_reception", "شقة ١ - الصالة", Vector3(-5.10, 0.0, 3.05), Vector2(7.70, 5.80), floor_y)
	_add_room_floor(apt1_interior, surface_cat, &"apt1_bedroom",   "شقة ١ - أوضة النوم", Vector3(-6.775, 0.0, -2.90), Vector2(4.35, 6.10), floor_y)
	_add_room_floor(apt1_interior, surface_cat, &"apt1_wet",       "شقة ١ - المطبخ والحمام", Vector3(-2.925, 0.006, -2.90), Vector2(3.35, 6.10), floor_y)
	_add_room_floor(apt2_interior, surface_cat, &"apt2_reception", "شقة ٢ - الصالة", Vector3(5.10, 0.0, 3.05), Vector2(7.70, 5.80), floor_y)
	_add_room_floor(apt2_interior, surface_cat, &"apt2_bedroom",   "شقة ٢ - أوضة النوم", Vector3(6.775, 0.0, -2.90), Vector2(4.35, 6.10), floor_y)
	_add_room_floor(apt2_interior, surface_cat, &"apt2_wet",       "شقة ٢ - المطبخ والحمام", Vector3(2.925, 0.006, -2.90), Vector2(3.35, 6.10), floor_y)

	# Central Stairwell Terrazzo Landing (z = 0.15..3.55) + GENUINELY OPEN stairwell shaft at x in [-1, 1], z in [3.55, 5.75]!
	var landing_mat := StandardMaterial3D.new()
	landing_mat.vertex_color_use_as_albedo = true
	landing_mat.albedo_texture = CONCRETE_TEX
	landing_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	landing_mat.uv1_triplanar = true
	landing_mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	landing_mat.roughness = 0.92
	_add_batched_boxes(parent, [
		{"pos": Vector3(0.0, 0.0, 1.85), "size": Vector3(2.50, 0.05, 3.40), "color": Color("#c8c0b2")},
		{"pos": Vector3(-1.125, 0.0, 4.65), "size": Vector3(0.25, 0.05, 2.20), "color": Color("#c8c0b2")},
		{"pos": Vector3(1.125, 0.0, 4.65), "size": Vector3(0.25, 0.05, 2.20), "color": Color("#c8c0b2")},
		{"pos": Vector3(0.0, 0.0, 5.85), "size": Vector3(2.50, 0.05, 0.22), "color": Color("#c8c0b2")},
		{"pos": Vector3(0.0, -0.04, -2.90), "size": Vector3(2.50, 0.06, 6.10), "color": Color("#7c776f")},
		# Open stairwell shaft inner lining walls descending into the hollow lower building core!
		{"pos": Vector3(-1.02, -1.25, 4.65), "size": Vector3(0.08, 2.50, 2.20), "color": Color("#a89d8a")},
		{"pos": Vector3( 1.02, -1.25, 4.65), "size": Vector3(0.08, 2.50, 2.20), "color": Color("#a89d8a")},
		{"pos": Vector3( 0.00, -1.25, 5.74), "size": Vector3(2.08, 2.50, 0.08), "color": Color("#9c917e")},
		{"pos": Vector3( 0.00, -1.25, 3.55), "size": Vector3(2.08, 2.50, 0.08), "color": Color("#948977")},
		# Lower half-landing slab at bottom of descending flight (y = -1.52)
		{"pos": Vector3(0.0, -1.56, 5.56), "size": Vector3(2.02, 0.12, 0.42), "color": Color("#bfb7a8")},
		# Upper half-landing slab at top of ascending flight (y = +1.52) leading up to rooftop!
		{"pos": Vector3(0.50, 1.48, 5.56), "size": Vector3(1.00, 0.12, 0.42), "color": Color("#d4cdc0")},
	], landing_mat, false)

	# Register paintable & wallpaperable wall segments for 3D click-to-paint (Single Wall OR Whole Room!)
	surface_cat.register_wall_segment(&"apt1_north_bed", &"apt1_bedroom",   floor_y, Vector2(-9.0, -6.0), Vector2(-4.6, -6.0), "شقة ١ - حائط النوم الشمالي")
	surface_cat.register_wall_segment(&"apt1_west_bed",  &"apt1_bedroom",   floor_y, Vector2(-9.0, -6.0), Vector2(-9.0,  0.15),"شقة ١ - حائط النوم الغربي")
	surface_cat.register_wall_segment(&"apt1_bed_div",   &"apt1_bedroom",   floor_y, Vector2(-4.6, -6.0), Vector2(-4.6,  0.15),"شقة ١ - فاصل النوم")
	surface_cat.register_wall_segment(&"apt1_west_rec",  &"apt1_reception", floor_y, Vector2(-9.0,  0.15),Vector2(-9.0,  6.0), "شقة ١ - حائط الصالة الغربي")
	surface_cat.register_wall_segment(&"apt1_mid_rec",   &"apt1_reception", floor_y, Vector2(-9.0,  0.15),Vector2(-1.25, 0.15),"شقة ١ - حائط الصالة الأوسط")
	surface_cat.register_wall_segment(&"apt1_south_rec", &"apt1_reception", floor_y, Vector2(-9.0,  6.0), Vector2(-1.25, 6.0), "شقة ١ - حائط الصالة الجنوبي")
	surface_cat.register_wall_segment(&"apt1_wet_north", &"apt1_wet",       floor_y, Vector2(-4.6, -6.0), Vector2(-1.25,-6.0), "شقة ١ - حائط الحمام الشمالي")
	surface_cat.register_wall_segment(&"apt1_wet_mid",   &"apt1_wet",       floor_y, Vector2(-4.6, -3.0), Vector2(-1.25,-3.0), "شقة ١ - فاصل المطبخ والحمام")
	surface_cat.register_wall_segment(&"apt2_north_bed", &"apt2_bedroom",   floor_y, Vector2( 4.6, -6.0), Vector2( 9.0, -6.0), "شقة ٢ - حائط النوم الشمالي")
	surface_cat.register_wall_segment(&"apt2_bed_div",   &"apt2_bedroom",   floor_y, Vector2( 4.6, -6.0), Vector2( 4.6,  0.15),"شقة ٢ - فاصل النوم")
	surface_cat.register_wall_segment(&"apt2_mid_rec",   &"apt2_reception", floor_y, Vector2( 1.25, 0.15),Vector2( 9.0,  0.15),"شقة ٢ - حائط الصالة الأوسط")
	surface_cat.register_wall_segment(&"apt2_south_rec", &"apt2_reception", floor_y, Vector2( 1.25, 6.0), Vector2( 9.0,  6.0), "شقة ٢ - حائط الصالة الجنوبي")
	surface_cat.register_wall_segment(&"apt2_east_rec",  &"apt2_reception", floor_y, Vector2( 9.0,  0.15),Vector2( 9.0,  6.0), "شقة ٢ - حائط الصالة الشرقي")
	surface_cat.register_wall_segment(&"apt2_wet_north", &"apt2_wet",       floor_y, Vector2( 1.25,-6.0), Vector2( 4.6, -6.0), "شقة ٢ - حائط الحمام الشمالي")
	surface_cat.register_wall_segment(&"apt2_wet_mid",   &"apt2_wet",       floor_y, Vector2( 1.25,-3.0), Vector2( 4.6, -3.0), "شقة ٢ - فاصل المطبخ والحمام")

	# 2. Shared Materials for Walls & Trim
	var wall_mat := StandardMaterial3D.new()
	wall_mat.vertex_color_use_as_albedo = true
	wall_mat.albedo_texture = PLASTER_INT_TEX
	wall_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wall_mat.uv1_triplanar = true
	wall_mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	wall_mat.roughness = 0.93

	var trim_mat := StandardMaterial3D.new()
	trim_mat.vertex_color_use_as_albedo = true
	trim_mat.roughness = 0.86

	var col_apt1_bed := surface_cat.resolve_wall_color(&"apt1_north_bed", &"apt1_bedroom")
	var col_apt1_rec := surface_cat.resolve_wall_color(&"apt1_mid_rec", &"apt1_reception")
	var col_wet1 := surface_cat.resolve_wall_color(&"apt1_wet_north", &"apt1_wet")
	var col_wet2 := surface_cat.resolve_wall_color(&"apt2_wet_north", &"apt2_wet")
	var col_stair := Color("#dfd5c3")
	var col_apt2_bed := surface_cat.resolve_wall_color(&"apt2_north_bed", &"apt2_bedroom")
	var col_apt2_rec := surface_cat.resolve_wall_color(&"apt2_mid_rec", &"apt2_reception")

	# 2a. Permanent Static Walls + Common Landing Trim
	var static_walls: Array = []
	var static_trim: Array = [
		{"pos": Vector3(0.82, 0.032, 1.85), "size": Vector3(0.54, 0.016, 0.82), "color": Color("#8c5e35")},
		{"pos": Vector3(0.0, 0.02, 3.55), "size": Vector3(2.04, 0.04, 0.14), "color": Color("#cfc3ae")},
		# Central wrought-iron handrail dividing left descending & right ascending stair flights!
		{"pos": Vector3(0.0, 0.45, 4.58), "size": Vector3(0.04, 0.90, 2.04), "color": Color("#2a3236")},
	]
	# Apt 2 rugs live inside apt2_interior so they hide when Apt 2 is unowned/shrouded!
	var apt2_rugs: Array = [
		{"pos": Vector3(5.25, 0.024, 3.10), "size": Vector3(3.2, 0.012, 2.3), "color": Color("#7c352b")},
		{"pos": Vector3(5.25, 0.028, 3.10), "size": Vector3(2.75, 0.010, 1.85), "color": Color("#a8653b")},
		{"pos": Vector3(5.25, 0.032, 3.10), "size": Vector3(2.35, 0.010, 1.45), "color": Color("#85392f")},
		{"pos": Vector3(6.65, 0.024, -2.55), "size": Vector3(2.1, 0.012, 1.5), "color": Color("#2e5d54")},
		{"pos": Vector3(6.65, 0.028, -2.55), "size": Vector3(1.7, 0.010, 1.1), "color": Color("#c89b52")},
	]
	_add_batched_boxes(apt2_interior, apt2_rugs, trim_mat, false)

	# North exterior wall (always full height)
	_wall_x(static_walls, -9.11, -4.60, -6.00, 0.0, h_full, t_ext, col_apt1_bed, &"apt1_north_bed", &"apt1_bedroom")
	_wall_x(static_walls, -4.60, -1.25, -6.00, 0.0, h_full, t_ext, col_wet1,     &"apt1_wet_north", &"apt1_wet")
	_wall_x(static_walls, -1.25,  1.25, -6.00, 0.0, h_full, t_ext, col_stair)
	_wall_x(static_walls,  1.25,  4.60, -6.00, 0.0, h_full, t_ext, col_wet2,     &"apt2_wet_north", &"apt2_wet")
	_wall_x(static_walls,  4.60,  9.11, -6.00, 0.0, h_full, t_ext, col_apt2_bed, &"apt2_north_bed", &"apt2_bedroom")
	# West exterior wall (always full height)
	_wall_z(static_walls, -6.11,  0.15, -9.00, 0.0, h_full, t_ext, col_apt1_bed, &"apt1_west_bed",  &"apt1_bedroom")
	_wall_z(static_walls,  0.15,  6.11, -9.00, 0.0, h_full, t_ext, col_apt1_rec, &"apt1_west_rec",  &"apt1_reception")

	# Flush WallpaperOverlay quads on static visible interior faces (hidden until wallpaper applied -> 0 extra draw calls by default!)
	_add_wallpaper_quad(apt1_interior, surface_cat, &"apt1_north_bed", &"apt1_bedroom",   Vector3(-6.80, h_full * 0.5, -5.875), Vector2(4.22, h_full), 0.0)
	_add_wallpaper_quad(apt1_interior, surface_cat, &"apt1_west_bed",  &"apt1_bedroom",   Vector3(-8.875, h_full * 0.5, -2.92), Vector2(5.92, h_full), PI * 0.5)
	_add_wallpaper_quad(apt1_interior, surface_cat, &"apt1_west_rec",  &"apt1_reception", Vector3(-8.875, h_full * 0.5,  3.08), Vector2(5.72, h_full), PI * 0.5)
	_add_wallpaper_quad(apt1_interior, surface_cat, &"apt1_wet_north", &"apt1_wet",       Vector3(-2.92, h_full * 0.5, -5.875), Vector2(3.16, h_full), 0.0)
	_add_wallpaper_quad(apt2_interior, surface_cat, &"apt2_north_bed", &"apt2_bedroom",   Vector3( 6.80, h_full * 0.5, -5.875), Vector2(4.22, h_full), 0.0)
	_add_wallpaper_quad(apt2_interior, surface_cat, &"apt2_wet_north", &"apt2_wet",       Vector3( 2.92, h_full * 0.5, -5.875), Vector2(3.16, h_full), 0.0)
	_add_wallpaper_quad(apt2_interior, surface_cat, &"apt2_mid_rec",   &"apt2_reception", Vector3( 1.368, h_full * 0.5, 0.75), Vector2(1.18, h_full), PI * 0.5)
	_add_wallpaper_quad(apt2_interior, surface_cat, &"apt2_mid_rec",   &"apt2_reception", Vector3( 1.368, 2.44,         1.85), Vector2(1.04, 0.52),   PI * 0.5)

	# Central manwar & stairwell fixed walls
	_wall_x(static_walls, -1.25,  1.25,  0.15, 0.0, h_full, t_int, col_stair)
	_wall_z(static_walls, -6.00,  0.15, -1.25, 0.0, h_full, 0.22, col_stair)
	_wall_z(static_walls, -6.00,  0.15,  1.25, 0.0, h_full, 0.22, col_stair)
	_wall_z(static_walls,  0.15,  1.35,  1.25, 0.0, h_full, 0.22, col_stair)
	_wall_z(static_walls,  1.35,  2.35,  1.25, h_door, h_full, 0.22, col_stair)
	_wall_z(static_walls,  2.35,  6.00,  1.25, 0.0, h_low,  0.22, col_stair)

	# South & East exterior low cutaway plinth
	_wall_x(static_walls, -9.11, -6.00, 6.00, 0.0, h_low, t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(static_walls, -4.80, -1.25, 6.00, 0.0, h_low, t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(static_walls, -1.25,  1.25, 6.00, 0.0, h_low, t_ext, col_stair)
	_wall_x(static_walls,  1.25,  4.80, 6.00, 0.0, h_low, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_x(static_walls,  6.00,  9.11, 6.00, 0.0, h_low, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_z(static_walls, -6.11, -3.40, 9.00, 0.0, h_low, t_ext, col_apt2_bed, &"apt2_north_bed", &"apt2_bedroom")
	_wall_z(static_walls, -2.20,  0.15, 9.00, 0.0, h_low, t_ext, col_apt2_bed, &"apt2_north_bed", &"apt2_bedroom")
	_wall_z(static_walls,  0.15,  2.20, 9.00, 0.0, h_low, t_ext, col_apt2_rec, &"apt2_east_rec",  &"apt2_reception")
	_wall_z(static_walls,  3.40,  6.11, 9.00, 0.0, h_low, t_ext, col_apt2_rec, &"apt2_east_rec",  &"apt2_reception")

	# Low 0.44m plinths for all 7 dynamic interior occluder walls
	_wall_z(static_walls, 0.15, 1.35, -1.25, 0.0, h_low, 0.22, col_stair)
	_wall_z(static_walls, 2.35, 6.00, -1.25, 0.0, h_low, 0.22, col_stair)
	_wall_x(static_walls, -9.00, -6.70, 0.15, 0.0, h_low, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_x(static_walls, -5.70, -3.40, 0.15, 0.0, h_low, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_x(static_walls, -2.40, -1.25, 0.15, 0.0, h_low, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_z(static_walls, -6.00, 0.15, -4.60, 0.0, h_low, t_int, col_apt1_bed, &"apt1_bed_div", &"apt1_bedroom")
	_wall_x(static_walls, -4.60, -2.35, -3.00, 0.0, h_low, 0.16, col_wet1, &"apt1_wet_mid", &"apt1_wet")
	_wall_x(static_walls, -1.45, -1.25, -3.00, 0.0, h_low, 0.16, col_wet1, &"apt1_wet_mid", &"apt1_wet")
	_wall_x(static_walls, 1.25, 2.40, 0.15, 0.0, h_low, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_x(static_walls, 3.40, 5.70, 0.15, 0.0, h_low, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_x(static_walls, 6.70, 9.00, 0.15, 0.0, h_low, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_z(static_walls, -6.00, 0.15, 4.60, 0.0, h_low, t_int, col_apt2_bed, &"apt2_bed_div", &"apt2_bedroom")
	_wall_x(static_walls, 1.25, 1.45, -3.00, 0.0, h_low, 0.16, col_wet2, &"apt2_wet_mid", &"apt2_wet")
	_wall_x(static_walls, 2.35, 4.60, -3.00, 0.0, h_low, 0.16, col_wet2, &"apt2_wet_mid", &"apt2_wet")

	# 2b. 7 Dynamic Interior Occluder Upper Wall Groups (+ WallpaperOverlays that hide with cutaway!)
	var g1_w: Array = []
	_wall_z(g1_w, 0.15, 1.35, -1.25, h_low, h_full, 0.22, col_stair)
	_wall_z(g1_w, 1.35, 2.35, -1.25, h_door, h_full, 0.22, col_stair)
	_wall_z(g1_w, 2.35, 6.00, -1.25, h_low, h_full, 0.22, col_stair)
	_build_occluder_group(parent, occlusion, &"stair_west_x", g1_w, [], wall_mat, trim_mat, AABB(Vector3(-1.36, 0.0, 0.15), Vector3(0.22, h_full, 5.85)), surface_cat)

	var g2_w: Array = []
	var g2_t: Array = []
	_wall_x(g2_w, -9.00, -6.70, 0.15, h_low, h_full, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_x(g2_w, -6.70, -5.70, 0.15, h_door, h_full, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_x(g2_w, -5.70, -3.40, 0.15, h_low, h_full, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_x(g2_w, -3.40, -2.40, 0.15, h_door, h_full, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_wall_x(g2_w, -2.40, -1.25, 0.15, h_low, h_full, t_int, col_apt1_rec, &"apt1_mid_rec", &"apt1_reception")
	_add_doorframe_x(static_trim, g2_t, -6.20, 0.15, 1.00, h_low, h_door, 0.22)
	_add_doorframe_x(static_trim, g2_t, -2.90, 0.15, 1.00, h_low, h_door, 0.22)
	var g2_holder := _build_occluder_group(parent, occlusion, &"apt1_mid_z", g2_w, g2_t, wall_mat, trim_mat, AABB(Vector3(-9.00, 0.0, 0.05), Vector3(7.75, h_full, 0.20)), surface_cat)
	_add_wallpaper_quad(g2_holder, surface_cat, &"apt1_mid_rec", &"apt1_reception", Vector3(-7.82, h_full * 0.5, 0.255), Vector2(2.14, h_full), 0.0)
	_add_wallpaper_quad(g2_holder, surface_cat, &"apt1_mid_rec", &"apt1_reception", Vector3(-4.55, h_full * 0.5, 0.255), Vector2(2.18, h_full), 0.0)
	_add_wallpaper_quad(g2_holder, surface_cat, &"apt1_mid_rec", &"apt1_reception", Vector3(-1.84, h_full * 0.5, 0.255), Vector2(1.02, h_full), 0.0)
	_add_wallpaper_quad(g2_holder, surface_cat, &"apt1_mid_rec", &"apt1_reception", Vector3(-6.20, 2.44, 0.255), Vector2(1.04, 0.52), 0.0)
	_add_wallpaper_quad(g2_holder, surface_cat, &"apt1_mid_rec", &"apt1_reception", Vector3(-2.90, 2.44, 0.255), Vector2(1.04, 0.52), 0.0)

	var g3_w: Array = []
	_wall_z(g3_w, -6.00, 0.15, -4.60, h_low, h_full, t_int, col_apt1_bed, &"apt1_bed_div", &"apt1_bedroom")
	var g3_holder := _build_occluder_group(parent, occlusion, &"apt1_bed_x", g3_w, [], wall_mat, trim_mat, AABB(Vector3(-4.70, 0.0, -6.00), Vector3(0.20, h_full, 6.15)), surface_cat)
	_add_wallpaper_quad(g3_holder, surface_cat, &"apt1_bed_div", &"apt1_bedroom", Vector3(-4.495, h_full * 0.5, -2.92), Vector2(5.90, h_full), PI * 0.5)

	var g4_w: Array = []
	var g4_t: Array = []
	_wall_x(g4_w, -4.60, -2.35, -3.00, h_low, h_full, 0.16, col_wet1, &"apt1_wet_mid", &"apt1_wet")
	_wall_x(g4_w, -2.35, -1.45, -3.00, h_door, h_full, 0.16, col_wet1, &"apt1_wet_mid", &"apt1_wet")
	_wall_x(g4_w, -1.45, -1.25, -3.00, h_low, h_full, 0.16, col_wet1, &"apt1_wet_mid", &"apt1_wet")
	_add_doorframe_x(static_trim, g4_t, -1.90, -3.00, 0.90, h_low, h_door, 0.20)
	var g4_holder := _build_occluder_group(parent, occlusion, &"apt1_bath_z", g4_w, g4_t, wall_mat, trim_mat, AABB(Vector3(-4.60, 0.0, -3.10), Vector3(3.35, h_full, 0.20)), surface_cat)
	_add_wallpaper_quad(g4_holder, surface_cat, &"apt1_wet_mid", &"apt1_wet", Vector3(-3.48, h_full * 0.5, -2.905), Vector2(2.14, h_full), 0.0)
	_add_wallpaper_quad(g4_holder, surface_cat, &"apt1_wet_mid", &"apt1_wet", Vector3(-1.90, 2.44, -2.905), Vector2(0.94, 0.52), 0.0)

	var g5_w: Array = []
	var g5_t: Array = []
	_wall_x(g5_w, 1.25, 2.40, 0.15, h_low, h_full, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_x(g5_w, 2.40, 3.40, 0.15, h_door, h_full, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_x(g5_w, 3.40, 5.70, 0.15, h_low, h_full, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_x(g5_w, 5.70, 6.70, 0.15, h_door, h_full, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_wall_x(g5_w, 6.70, 9.00, 0.15, h_low, h_full, t_int, col_apt2_rec, &"apt2_mid_rec", &"apt2_reception")
	_add_doorframe_x(static_trim, g5_t, 2.90, 0.15, 1.00, h_low, h_door, 0.22)
	_add_doorframe_x(static_trim, g5_t, 6.20, 0.15, 1.00, h_low, h_door, 0.22)
	var g5_holder := _build_occluder_group(apt2_interior, occlusion, &"apt2_mid_z", g5_w, g5_t, wall_mat, trim_mat, AABB(Vector3(1.25, 0.0, 0.05), Vector3(7.75, h_full, 0.20)), surface_cat)
	_add_wallpaper_quad(g5_holder, surface_cat, &"apt2_mid_rec", &"apt2_reception", Vector3(1.84, h_full * 0.5, 0.255), Vector2(1.02, h_full), 0.0)
	_add_wallpaper_quad(g5_holder, surface_cat, &"apt2_mid_rec", &"apt2_reception", Vector3(4.55, h_full * 0.5, 0.255), Vector2(2.18, h_full), 0.0)
	_add_wallpaper_quad(g5_holder, surface_cat, &"apt2_mid_rec", &"apt2_reception", Vector3(7.82, h_full * 0.5, 0.255), Vector2(2.14, h_full), 0.0)
	_add_wallpaper_quad(g5_holder, surface_cat, &"apt2_mid_rec", &"apt2_reception", Vector3(2.90, 2.44, 0.255), Vector2(1.04, 0.52), 0.0)
	_add_wallpaper_quad(g5_holder, surface_cat, &"apt2_mid_rec", &"apt2_reception", Vector3(6.20, 2.44, 0.255), Vector2(1.04, 0.52), 0.0)

	var g6_w: Array = []
	_wall_z(g6_w, -6.00, 0.15, 4.60, h_low, h_full, t_int, col_apt2_bed, &"apt2_bed_div", &"apt2_bedroom")
	var g6_holder := _build_occluder_group(apt2_interior, occlusion, &"apt2_bed_x", g6_w, [], wall_mat, trim_mat, AABB(Vector3(4.50, 0.0, -6.00), Vector3(0.20, h_full, 6.15)), surface_cat)
	_add_wallpaper_quad(g6_holder, surface_cat, &"apt2_bed_div", &"apt2_bedroom", Vector3(4.705, h_full * 0.5, -2.92), Vector2(5.90, h_full), PI * 0.5)

	var g7_w: Array = []
	var g7_t: Array = []
	_wall_x(g7_w, 1.25, 1.45, -3.00, h_low, h_full, 0.16, col_wet2, &"apt2_wet_mid", &"apt2_wet")
	_wall_x(g7_w, 1.45, 2.35, -3.00, h_door, h_full, 0.16, col_wet2, &"apt2_wet_mid", &"apt2_wet")
	_wall_x(g7_w, 2.35, 4.60, -3.00, h_low, h_full, 0.16, col_wet2, &"apt2_wet_mid", &"apt2_wet")
	_add_doorframe_x(static_trim, g7_t, 1.90, -3.00, 0.90, h_low, h_door, 0.20)
	var g7_holder := _build_occluder_group(apt2_interior, occlusion, &"apt2_bath_z", g7_w, g7_t, wall_mat, trim_mat, AABB(Vector3(1.25, 0.0, -3.10), Vector3(3.35, h_full, 0.20)), surface_cat)
	_add_wallpaper_quad(g7_holder, surface_cat, &"apt2_wet_mid", &"apt2_wet", Vector3(3.48, h_full * 0.5, -2.905), Vector2(2.14, h_full), 0.0)
	_add_wallpaper_quad(g7_holder, surface_cat, &"apt2_wet_mid", &"apt2_wet", Vector3(1.90, 2.44, -2.905), Vector2(0.94, 0.52), 0.0)

	_add_batched_boxes(parent, static_walls, wall_mat, true, surface_cat)
	_add_batched_boxes(parent, static_trim, trim_mat, true)

	# 3. SHADOWS_ONLY Cutaway Shell (Ceiling Slab with exact Stairwell Opening + South/East Upper Exterior Walls)
	var cutaway_upper := Node3D.new()
	cutaway_upper.name = "AptCutawayUpper"
	parent.add_child(cutaway_upper)

	var shadow_boxes: Array = []
	var col_shadow := Color("#dcd6ca")
	shadow_boxes.append({"pos": Vector3(0.0, 2.82, -1.275), "size": Vector3(18.4, 0.24, 9.65), "color": col_shadow})
	shadow_boxes.append({"pos": Vector3(0.0, 2.82,  5.975), "size": Vector3(18.4, 0.24, 0.45), "color": col_shadow})
	shadow_boxes.append({"pos": Vector3(-5.10, 2.82, 4.65), "size": Vector3(8.20, 0.24, 2.20), "color": col_shadow})
	shadow_boxes.append({"pos": Vector3( 5.10, 2.82, 4.65), "size": Vector3(8.20, 0.24, 2.20), "color": col_shadow})
	_wall_z(shadow_boxes, 2.35, 6.00, 1.25, h_low, h_full, 0.22, col_stair)
	_wall_x(shadow_boxes, -9.11, -6.00, 6.00, h_low, h_full, t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(shadow_boxes, -6.00, -4.80, 6.00, 2.15,  h_full, t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(shadow_boxes, -4.80, -3.35, 6.00, h_low, h_full, t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(shadow_boxes, -3.35, -2.35, 6.00, h_low, 0.95,   t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(shadow_boxes, -3.35, -2.35, 6.00, 2.10,  h_full, t_ext, col_apt1_rec, &"apt1_south_rec", &"apt1_reception")
	_wall_x(shadow_boxes, -2.35, -0.50, 6.00, h_low, h_full, t_ext, col_stair)
	_wall_x(shadow_boxes, -0.50,  0.50, 6.00, h_low, 0.65,   t_ext, col_stair)
	_wall_x(shadow_boxes, -0.50,  0.50, 6.00, 2.15,  h_full, t_ext, col_stair)
	_wall_x(shadow_boxes,  0.50,  2.35, 6.00, h_low, h_full, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_x(shadow_boxes,  2.35,  3.35, 6.00, h_low, 0.95,   t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_x(shadow_boxes,  2.35,  3.35, 6.00, 2.10,  h_full, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_x(shadow_boxes,  3.35,  4.80, 6.00, h_low, h_full, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_x(shadow_boxes,  4.80,  6.00, 6.00, 2.15,  h_full, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_x(shadow_boxes,  6.00,  9.11, 6.00, h_low, h_full, t_ext, col_apt2_rec, &"apt2_south_rec", &"apt2_reception")
	_wall_z(shadow_boxes, -6.11, -3.40, 9.00, h_low, h_full, t_ext, col_apt2_bed, &"apt2_north_bed", &"apt2_bedroom")
	_wall_z(shadow_boxes, -3.40, -2.20, 9.00, 2.15,  h_full, t_ext, col_apt2_bed, &"apt2_north_bed", &"apt2_bedroom")
	_wall_z(shadow_boxes, -2.20,  2.20, 9.00, h_low, h_full, t_ext, col_apt2_rec, &"apt2_east_rec",  &"apt2_reception")
	_wall_z(shadow_boxes,  2.20,  3.40, 9.00, 2.15,  h_full, t_ext, col_apt2_rec, &"apt2_east_rec",  &"apt2_reception")
	_wall_z(shadow_boxes,  3.40,  6.11, 9.00, h_low, h_full, t_ext, col_apt2_rec, &"apt2_east_rec",  &"apt2_reception")

	_add_batched_boxes(cutaway_upper, shadow_boxes, wall_mat, true, surface_cat)
	InteriorGIProbes.set_cutaway_shadow_only(cutaway_upper, true)

	# 4. Real Two-Flight U-Shaped Staircase (سلم قلبتين) inside the open shaft x in [-1, 1], z in [3.55, 5.75]:
	#    - Left half (x = -0.50): Descending flight going DOWN into the open lower building shaft (y = 0 -> -1.52)
	#    - Right half (x = +0.50): Ascending flight climbing UP from apartment landing (y = 0 -> +1.52) toward rooftop opening!
	_instance_glb(parent, MOD_STAIR_FLIGHT_GLB, Vector3(-0.50, 0.0, 3.56), 0.0, Vector3(0.48, 0.80, 1.0))
	_instance_glb(parent, MOD_STAIR_FLIGHT_GLB, Vector3( 0.50, 1.52, 5.61), PI, Vector3(0.48, 0.80, 1.0))

	# 5. Facing Heavy Mahogany Apartment Entry Doors
	_instance_glb(parent, MOD_APT_DOOR_GLB, Vector3(-1.25, 0.0, 1.85), PI * 0.5)
	_instance_glb(parent, MOD_APT_DOOR_GLB, Vector3( 1.25, 0.0, 1.85), -PI * 0.5)

	# 6. Apartment 1 (West) Built-in Plumbing Fixtures & Plant (inside Apt1Interior)
	_instance_glb(apt1_interior, PROP_TOILET_GLB, Vector3(-3.85, 0.02, -5.38), 0.0)
	_instance_glb(apt1_interior, PROP_SINK_GLB, Vector3(-2.65, 0.02, -5.58), 0.0)
	_instance_glb(apt1_interior, MOD_KITCHEN_COUNTER_GLB, Vector3(-3.35, 0.02, -2.56), 0.0)
	_instance_glb(apt1_interior, POT_GLB, Vector3(-8.15, 0.02, 4.95), 0.0)

	# 7. Apartment 2 (East) Plumbing + Modular Furniture (inside Apt2Interior -> hidden when unowned!)
	_instance_glb(apt2_interior, PROP_TOILET_GLB, Vector3(3.85, 0.02, -5.38), 0.0)
	_instance_glb(apt2_interior, PROP_SINK_GLB, Vector3(2.65, 0.02, -5.58), 0.0)
	_instance_glb(apt2_interior, MOD_KITCHEN_COUNTER_GLB, Vector3(3.35, 0.02, -2.56), 0.0)
	_instance_glb(apt2_interior, FRIDGE_GLB, Vector3(1.88, 0.02, -2.48), 0.0)
	_instance_glb(apt2_interior, BED_GLB, Vector3(6.65, 0.02, -4.75), 0.0)
	_instance_glb(apt2_interior, MOD_WARDROBE_GLB, Vector3(5.32, 0.02, -5.45), 0.0)
	_instance_glb(apt2_interior, DESK_GLB, Vector3(7.90, 0.02, -1.15), -PI * 0.5)
	_instance_glb(apt2_interior, CHAIR_GLB, Vector3(7.15, 0.02, -1.15), PI * 0.5)
	_instance_glb(apt2_interior, MOD_SALON_SOFA_GLB, Vector3(5.25, 0.02, 1.10), 0.0)
	_instance_glb(apt2_interior, MOD_ARMCHAIR_GLB, Vector3(3.15, 0.02, 2.35), PI * 0.5)
	_instance_glb(apt2_interior, MOD_DINING_TABLE_GLB, Vector3(5.25, 0.02, 3.10), 0.0)
	_instance_glb(apt2_interior, CHAIR_GLB, Vector3(4.25, 0.02, 3.10), PI * 0.5)
	_instance_glb(apt2_interior, CHAIR_GLB, Vector3(6.25, 0.02, 3.10), -PI * 0.5)
	_instance_glb(apt2_interior, MOD_TV_STAND_CRT_GLB, Vector3(7.65, 0.02, 1.15), -0.35)
	_instance_glb_batched(apt2_interior, POT_GLB, [
		Transform3D(Basis.IDENTITY, Vector3(2.05, 0.02, 4.95)),
		Transform3D(Basis.IDENTITY, Vector3(8.15, 0.02, 4.95)),
	], true)

	# 8. Real Interior Ceiling Bulbs + Warm Plaster Bounce GI Lights (parented per apartment so unowned lights cull!)
	var ceiling_lights: Array = []
	var bounce_lights: Array = []
	for lspec in [
		{"name": "StairLandingBulb", "host": parent,        "pos": Vector3(0.0, 2.38, 1.85),  "col": Color("#ffcf84"), "e": 0.95, "r": 5.8, "bounce": false},
		{"name": "Apt1ReceptionBulb","host": apt1_interior, "pos": Vector3(-5.1, 2.38, 2.9),  "col": Color("#fff0d4"), "e": 0.95, "r": 7.5, "bounce": false},
		{"name": "Apt1BedroomBulb",  "host": apt1_interior, "pos": Vector3(-6.6, 2.38, -2.9), "col": Color("#ffebd0"), "e": 0.78, "r": 6.4, "bounce": false},
		{"name": "Apt2ReceptionBulb","host": apt2_interior, "pos": Vector3(5.1, 2.38, 2.9),   "col": Color("#ffd290"), "e": 1.10, "r": 7.6, "bounce": false},
		{"name": "Apt2BedroomBulb",  "host": apt2_interior, "pos": Vector3(6.6, 2.38, -2.9),  "col": Color("#ffcf88"), "e": 0.88, "r": 6.6, "bounce": false},
		{"name": "Apt1BounceGI",     "host": apt1_interior, "pos": Vector3(-5.1, 0.78, 2.6),  "col": Color("#ffca90"), "e": 0.45, "r": 6.5, "bounce": true},
		{"name": "Apt2BounceGI",     "host": apt2_interior, "pos": Vector3(5.1, 0.78, 2.6),   "col": Color("#ffbe82"), "e": 0.48, "r": 6.8, "bounce": true},
	]:
		var l := OmniLight3D.new()
		l.name = lspec.name
		l.position = lspec.pos
		l.light_color = lspec.col
		l.light_energy = lspec.e
		l.omni_range = lspec.r
		l.omni_attenuation = 1.45
		l.shadow_enabled = false
		(lspec.host as Node3D).add_child(l)
		if bool(lspec.bounce):
			bounce_lights.append(l)
		else:
			ceiling_lights.append(l)

	# 9. Sims 3/4 Unowned Apartment Shroud Caps (default: Apt 1 owned, Apt 2 unowned & shrouded!)
	var apt1_shroud := _build_shroud_cap(parent, "Apt1Shroud", -5.18, 7.86, h_full)
	var apt2_shroud := _build_shroud_cap(parent, "Apt2Shroud",  5.18, 7.86, h_full)
	var ownership_nodes := {
		&"apt1": {"interior": apt1_interior, "shroud": apt1_shroud},
		&"apt2": {"interior": apt2_interior, "shroud": apt2_shroud},
	}
	apply_apartment_ownership(ownership_nodes, surface_cat, &"apt1", surface_cat.is_apartment_owned(&"apt1"))
	apply_apartment_ownership(ownership_nodes, surface_cat, &"apt2", surface_cat.is_apartment_owned(&"apt2"))

	# 10. Real LightmapGI + LightmapProbe network
	var gi_rig := InteriorGIProbes.build_rig(parent, "ApartmentFloorGI", [
		{"tag": "stair_landing", "pos": Vector3(0.0, 1.1, 1.85), "radius": 3.2, "indoor": 0.92},
		{"tag": "apt1_rec", "pos": Vector3(-5.1, 1.1, 2.9), "radius": 4.2, "indoor": 0.90},
		{"tag": "apt1_bed", "pos": Vector3(-6.6, 1.1, -2.9), "radius": 3.8, "indoor": 0.95},
		{"tag": "apt2_rec", "pos": Vector3(5.1, 1.1, 2.9), "radius": 4.2, "indoor": 0.90},
		{"tag": "apt2_bed", "pos": Vector3(6.6, 1.1, -2.9), "radius": 3.8, "indoor": 0.95},
	])

	return {
		"lights": ceiling_lights,
		"bounce_lights": bounce_lights,
		"cutaway_upper": cutaway_upper,
		"occlusion": occlusion,
		"surface_catalog": surface_cat,
		"ownership_nodes": ownership_nodes,
		"gi_rig": gi_rig,
	}
