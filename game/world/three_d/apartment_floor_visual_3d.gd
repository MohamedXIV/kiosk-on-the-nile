class_name ApartmentFloorVisual3D
extends RefCounted
## Embedded Lower Apartment Floor (الدور اللي تحته) mounted physically at y = -2.88m
## INSIDE the exact same Cairo apartment building beneath the rooftop terrace.
## Features:
## - True vertical stairwell shaft alignment (x in [-1, 1], z in [3.55, 5.75]) matching rooftop opening 1:1.
## - Watertight, corner-to-corner connected interior & perimeter walls with full lintels above all doorways.
## - SHADOWS_ONLY rooftop ceiling slab (with stairwell opening) + SHADOWS_ONLY South/East upper exterior walls
##   with real balcony/window cutouts so sunlight enters only through real openings, plus warm bounce & GI probes.
## - Dynamic per-wall Ray-AABB occlusion cutaway (WallOcclusionCutaway3D): any interior wall blocking the player
##   drops its upper band (y = 0.44..2.70m) to SHADOWS_ONLY while keeping its 0.44m plinth and 100% real shadows!

const PLASTER_INT_TEX = preload("res://assets/three_d/textures/cairo_plaster_interior.png")
const BALADI_TILE_TEX = preload("res://assets/three_d/textures/baladi_tile_white.png")
const CONCRETE_TEX = preload("res://assets/three_d/textures/rooftop_concrete_cement.png")
const InteriorGIProbes = preload("res://game/world/three_d/interior_gi_probes_3d.gd")
const WallOcclusionCutaway = preload("res://game/world/three_d/wall_occlusion_cutaway_3d.gd")
const PaintPalettes = preload("res://game/world/three_d/cairo_paint_palettes_3d.gd")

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
const TABLE_GLB = preload("res://assets/three_d/kiosk/cafe_table.glb")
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

static func _add_batched_boxes(parent: Node3D, items: Array, mat: Material, cast_shadows: bool = true) -> MultiMeshInstance3D:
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
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	if not cast_shadows:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst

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

static func _wall_x(arr: Array, x0: float, x1: float, z: float, y0: float, y1: float, thick: float, col: Color) -> void:
	var sx := absf(x1 - x0)
	var sy := absf(y1 - y0)
	if sx < 0.01 or sy < 0.01:
		return
	arr.append({
		"pos": Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z),
		"size": Vector3(sx, sy, thick),
		"color": col,
	})

static func _wall_z(arr: Array, z0: float, z1: float, x: float, y0: float, y1: float, thick: float, col: Color) -> void:
	var sz := absf(z1 - z0)
	var sy := absf(y1 - y0)
	if sz < 0.01 or sy < 0.01:
		return
	arr.append({
		"pos": Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
		"size": Vector3(thick, sy, sz),
		"color": col,
	})

static func _add_doorframe_x(low_trim: Array, upper_trim: Array, dx: float, z: float, width: float, h_low: float, h_door: float, depth: float) -> void:
	var half_w := width * 0.5 - 0.02
	var col := Color("#563822")
	# Low jamb base (always visible with plinth)
	low_trim.append({"pos": Vector3(dx - half_w, h_low * 0.5, z), "size": Vector3(0.06, h_low, depth), "color": col})
	low_trim.append({"pos": Vector3(dx + half_w, h_low * 0.5, z), "size": Vector3(0.06, h_low, depth), "color": col})
	# Upper jambs + top header (cut away cleanly with parent wall!)
	var uh := h_door - h_low
	upper_trim.append({"pos": Vector3(dx - half_w, h_low + uh * 0.5, z), "size": Vector3(0.06, uh, depth), "color": col})
	upper_trim.append({"pos": Vector3(dx + half_w, h_low + uh * 0.5, z), "size": Vector3(0.06, uh, depth), "color": col})
	upper_trim.append({"pos": Vector3(dx, h_door - 0.02, z), "size": Vector3(width + 0.02, 0.06, depth), "color": col})

static func _build_occluder_group(parent: Node3D, occlusion: WallOcclusionCutaway3D, id: StringName, wall_boxes: Array, trim_boxes: Array, wall_mat: Material, trim_mat: Material, aabb: AABB) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Occluder_" + str(id)
	parent.add_child(holder)
	_add_batched_boxes(holder, wall_boxes, wall_mat, true)
	_add_batched_boxes(holder, trim_boxes, trim_mat, true)
	occlusion.register_wall(id, holder, aabb, parent)
	return holder

static func build_embedded_story(parent: Node3D) -> Dictionary:
	# Mounted physically at y = -2.88m (floor slab top = 0.0 local; rooftop slab underside = 2.70 local).
	var h_full := 2.70
	var h_low := 0.44
	var h_door := 2.18
	var t_ext := 0.22
	var t_int := 0.18
	var occlusion := WallOcclusionCutaway.new()

	# 1. Apartment Floor Surfaces (0.5m baladi ceramic tiles matching rooftop home_room)
	var baladi_mat := StandardMaterial3D.new()
	baladi_mat.vertex_color_use_as_albedo = true
	baladi_mat.albedo_texture = BALADI_TILE_TEX
	baladi_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	baladi_mat.uv1_triplanar = true
	baladi_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	baladi_mat.roughness = 0.88

	var floor_boxes: Array = [
		{"pos": Vector3(-5.10, 0.0, 0.0), "size": Vector3(7.70, 0.04, 11.90), "color": Color("#ede8de")},
		{"pos": Vector3(5.10, 0.0, 0.0), "size": Vector3(7.70, 0.04, 11.90), "color": Color("#f0e7d8")},
		{"pos": Vector3(-2.925, 0.012, -2.90), "size": Vector3(3.35, 0.024, 6.10), "color": Color("#d6e0df")},
		{"pos": Vector3(2.925, 0.012, -2.90), "size": Vector3(3.35, 0.024, 6.10), "color": Color("#d6e0df")},
	]
	_add_batched_boxes(parent, floor_boxes, baladi_mat, false)

	# Central Stairwell Terrazzo Landing (z = 0.15..3.55) + exact stairwell opening at x in [-1, 1], z in [3.55, 5.75]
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
	], landing_mat, false)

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

	var pal1 := PaintPalettes.get_palette(&"pistachio_mint")
	var pal2 := PaintPalettes.get_palette(&"cream_limestone")
	var pal2_bed := PaintPalettes.get_palette(&"nile_blue")
	var col_apt1_bed: Color = pal1.bedroom
	var col_apt1_rec: Color = pal1.reception
	var col_wet: Color = pal2.wet_room
	var col_stair := Color("#dfd5c3")
	var col_apt2_bed: Color = pal2_bed.reception
	var col_apt2_rec: Color = pal2.reception

	# 2a. Permanent Static Walls (Back North & West exterior walls + Low 0.44m Plinths for ALL cutaway/occluder walls)
	var static_walls: Array = []
	var static_trim: Array = [
		{"pos": Vector3(5.25, 0.024, 3.10), "size": Vector3(3.2, 0.012, 2.3), "color": Color("#7c352b")},
		{"pos": Vector3(5.25, 0.028, 3.10), "size": Vector3(2.75, 0.010, 1.85), "color": Color("#a8653b")},
		{"pos": Vector3(5.25, 0.032, 3.10), "size": Vector3(2.35, 0.010, 1.45), "color": Color("#85392f")},
		{"pos": Vector3(6.65, 0.024, -2.55), "size": Vector3(2.1, 0.012, 1.5), "color": Color("#2e5d54")},
		{"pos": Vector3(6.65, 0.028, -2.55), "size": Vector3(1.7, 0.010, 1.1), "color": Color("#c89b52")},
		{"pos": Vector3(0.82, 0.032, 1.85), "size": Vector3(0.54, 0.016, 0.82), "color": Color("#8c5e35")},
		{"pos": Vector3(0.0, 0.02, 3.55), "size": Vector3(2.04, 0.04, 0.14), "color": Color("#cfc3ae")},
	]

	# North exterior wall (always full height)
	_wall_x(static_walls, -9.11, -4.60, -6.00, 0.0, h_full, t_ext, col_apt1_bed)
	_wall_x(static_walls, -4.60, -1.25, -6.00, 0.0, h_full, t_ext, col_wet)
	_wall_x(static_walls, -1.25,  1.25, -6.00, 0.0, h_full, t_ext, col_stair)
	_wall_x(static_walls,  1.25,  4.60, -6.00, 0.0, h_full, t_ext, col_wet)
	_wall_x(static_walls,  4.60,  9.11, -6.00, 0.0, h_full, t_ext, col_apt2_bed)
	# West exterior wall (always full height)
	_wall_z(static_walls, -6.11,  0.15, -9.00, 0.0, h_full, t_ext, col_apt1_bed)
	_wall_z(static_walls,  0.15,  6.11, -9.00, 0.0, h_full, t_ext, col_apt1_rec)
	# Central manwar North closing wall (z = 0.15, x = -1.25..+1.25 — never blocks any room!)
	_wall_x(static_walls, -1.25,  1.25,  0.15, 0.0, h_full, t_int, col_stair)
	# Central manwar side walls (z = -6.00..+0.15, x = ±1.25 — back of wet rooms)
	_wall_z(static_walls, -6.00,  0.15, -1.25, 0.0, h_full, 0.22, col_stair)
	_wall_z(static_walls, -6.00,  0.15,  1.25, 0.0, h_full, 0.22, col_stair)
	# East stairwell doorway wall (z = 0.15..2.35, full height around Apt 2 front door)
	_wall_z(static_walls,  0.15,  1.35,  1.25, 0.0, h_full, 0.22, col_stair)
	_wall_z(static_walls,  1.35,  2.35,  1.25, h_door, h_full, 0.22, col_stair)
	_wall_z(static_walls,  2.35,  6.00,  1.25, 0.0, h_low,  0.22, col_stair)

	# South & East exterior low cutaway plinth (y = 0..0.44, clean openings at balconies)
	_wall_x(static_walls, -9.11, -6.00, 6.00, 0.0, h_low, t_ext, col_apt1_rec)
	_wall_x(static_walls, -4.80, -1.25, 6.00, 0.0, h_low, t_ext, col_apt1_rec)
	_wall_x(static_walls, -1.25,  1.25, 6.00, 0.0, h_low, t_ext, col_stair)
	_wall_x(static_walls,  1.25,  4.80, 6.00, 0.0, h_low, t_ext, col_apt2_rec)
	_wall_x(static_walls,  6.00,  9.11, 6.00, 0.0, h_low, t_ext, col_apt2_rec)
	_wall_z(static_walls, -6.11, -3.40, 9.00, 0.0, h_low, t_ext, col_apt2_bed)
	_wall_z(static_walls, -2.20,  0.15, 9.00, 0.0, h_low, t_ext, col_apt2_bed)
	_wall_z(static_walls,  0.15,  2.20, 9.00, 0.0, h_low, t_ext, col_apt2_rec)
	_wall_z(static_walls,  3.40,  6.11, 9.00, 0.0, h_low, t_ext, col_apt2_rec)

	# Low 0.44m plinths for all 7 dynamic interior occluder walls (so floorplan stays crisp even when wall hides!)
	# 1. stair_west_x (z = 0.15..6.00, doorway at 1.35..2.35)
	_wall_z(static_walls, 0.15, 1.35, -1.25, 0.0, h_low, 0.22, col_stair)
	_wall_z(static_walls, 2.35, 6.00, -1.25, 0.0, h_low, 0.22, col_stair)
	# 2. apt1_mid_z (z = 0.15, x = -9.00..-1.25)
	_wall_x(static_walls, -9.00, -6.70, 0.15, 0.0, h_low, t_int, col_apt1_rec)
	_wall_x(static_walls, -5.70, -3.40, 0.15, 0.0, h_low, t_int, col_apt1_rec)
	_wall_x(static_walls, -2.40, -1.25, 0.15, 0.0, h_low, t_int, col_apt1_rec)
	# 3. apt1_bed_x (x = -4.60, z = -6.00..0.15)
	_wall_z(static_walls, -6.00, 0.15, -4.60, 0.0, h_low, t_int, col_apt1_bed)
	# 4. apt1_bath_z (z = -3.00, x = -4.60..-1.25)
	_wall_x(static_walls, -4.60, -2.35, -3.00, 0.0, h_low, 0.16, col_wet)
	_wall_x(static_walls, -1.45, -1.25, -3.00, 0.0, h_low, 0.16, col_wet)
	# 5. apt2_mid_z (z = 0.15, x = 1.25..9.00)
	_wall_x(static_walls, 1.25, 2.40, 0.15, 0.0, h_low, t_int, col_apt2_rec)
	_wall_x(static_walls, 3.40, 5.70, 0.15, 0.0, h_low, t_int, col_apt2_rec)
	_wall_x(static_walls, 6.70, 9.00, 0.15, 0.0, h_low, t_int, col_apt2_rec)
	# 6. apt2_bed_x (x = 4.60, z = -6.00..0.15)
	_wall_z(static_walls, -6.00, 0.15, 4.60, 0.0, h_low, t_int, col_apt2_bed)
	# 7. apt2_bath_z (z = -3.00, x = 1.25..4.60)
	_wall_x(static_walls, 1.25, 1.45, -3.00, 0.0, h_low, 0.16, col_wet)
	_wall_x(static_walls, 2.35, 4.60, -3.00, 0.0, h_low, 0.16, col_wet)

	# 2b. 7 Dynamic Interior Occluder Upper Wall Groups (y = 0.44..2.70m -> SHADOWS_ONLY when blocking player!)
	# Group 1: Stairwell West Wall (x = -1.25, z = 0.15..6.00)
	var g1_w: Array = []
	_wall_z(g1_w, 0.15, 1.35, -1.25, h_low, h_full, 0.22, col_stair)
	_wall_z(g1_w, 1.35, 2.35, -1.25, h_door, h_full, 0.22, col_stair)
	_wall_z(g1_w, 2.35, 6.00, -1.25, h_low, h_full, 0.22, col_stair)
	_build_occluder_group(parent, occlusion, &"stair_west_x", g1_w, [], wall_mat, trim_mat, AABB(Vector3(-1.36, 0.0, 0.15), Vector3(0.22, h_full, 5.85)))

	# Group 2: Apt 1 Mid Divider (z = 0.15, x = -9.00..-1.25)
	var g2_w: Array = []
	var g2_t: Array = []
	_wall_x(g2_w, -9.00, -6.70, 0.15, h_low, h_full, t_int, col_apt1_rec)
	_wall_x(g2_w, -6.70, -5.70, 0.15, h_door, h_full, t_int, col_apt1_rec)
	_wall_x(g2_w, -5.70, -3.40, 0.15, h_low, h_full, t_int, col_apt1_rec)
	_wall_x(g2_w, -3.40, -2.40, 0.15, h_door, h_full, t_int, col_apt1_rec)
	_wall_x(g2_w, -2.40, -1.25, 0.15, h_low, h_full, t_int, col_apt1_rec)
	_add_doorframe_x(static_trim, g2_t, -6.20, 0.15, 1.00, h_low, h_door, 0.22)
	_add_doorframe_x(static_trim, g2_t, -2.90, 0.15, 1.00, h_low, h_door, 0.22)
	_build_occluder_group(parent, occlusion, &"apt1_mid_z", g2_w, g2_t, wall_mat, trim_mat, AABB(Vector3(-9.00, 0.0, 0.05), Vector3(7.75, h_full, 0.20)))

	# Group 3: Apt 1 Bedroom/Wet Divider (x = -4.60, z = -6.00..0.15)
	var g3_w: Array = []
	_wall_z(g3_w, -6.00, 0.15, -4.60, h_low, h_full, t_int, col_apt1_bed)
	_build_occluder_group(parent, occlusion, &"apt1_bed_x", g3_w, [], wall_mat, trim_mat, AABB(Vector3(-4.70, 0.0, -6.00), Vector3(0.20, h_full, 6.15)))

	# Group 4: Apt 1 Kitchen/Bath Divider (z = -3.00, x = -4.60..-1.25)
	var g4_w: Array = []
	var g4_t: Array = []
	_wall_x(g4_w, -4.60, -2.35, -3.00, h_low, h_full, 0.16, col_wet)
	_wall_x(g4_w, -2.35, -1.45, -3.00, h_door, h_full, 0.16, col_wet)
	_wall_x(g4_w, -1.45, -1.25, -3.00, h_low, h_full, 0.16, col_wet)
	_add_doorframe_x(static_trim, g4_t, -1.90, -3.00, 0.90, h_low, h_door, 0.20)
	_build_occluder_group(parent, occlusion, &"apt1_bath_z", g4_w, g4_t, wall_mat, trim_mat, AABB(Vector3(-4.60, 0.0, -3.10), Vector3(3.35, h_full, 0.20)))

	# Group 5: Apt 2 Mid Divider (z = 0.15, x = 1.25..9.00)
	var g5_w: Array = []
	var g5_t: Array = []
	_wall_x(g5_w, 1.25, 2.40, 0.15, h_low, h_full, t_int, col_apt2_rec)
	_wall_x(g5_w, 2.40, 3.40, 0.15, h_door, h_full, t_int, col_apt2_rec)
	_wall_x(g5_w, 3.40, 5.70, 0.15, h_low, h_full, t_int, col_apt2_rec)
	_wall_x(g5_w, 5.70, 6.70, 0.15, h_door, h_full, t_int, col_apt2_rec)
	_wall_x(g5_w, 6.70, 9.00, 0.15, h_low, h_full, t_int, col_apt2_rec)
	_add_doorframe_x(static_trim, g5_t, 2.90, 0.15, 1.00, h_low, h_door, 0.22)
	_add_doorframe_x(static_trim, g5_t, 6.20, 0.15, 1.00, h_low, h_door, 0.22)
	_build_occluder_group(parent, occlusion, &"apt2_mid_z", g5_w, g5_t, wall_mat, trim_mat, AABB(Vector3(1.25, 0.0, 0.05), Vector3(7.75, h_full, 0.20)))

	# Group 6: Apt 2 Bedroom/Wet Divider (x = 4.60, z = -6.00..0.15)
	var g6_w: Array = []
	_wall_z(g6_w, -6.00, 0.15, 4.60, h_low, h_full, t_int, col_apt2_bed)
	_build_occluder_group(parent, occlusion, &"apt2_bed_x", g6_w, [], wall_mat, trim_mat, AABB(Vector3(4.50, 0.0, -6.00), Vector3(0.20, h_full, 6.15)))

	# Group 7: Apt 2 Kitchen/Bath Divider (z = -3.00, x = 1.25..4.60)
	var g7_w: Array = []
	var g7_t: Array = []
	_wall_x(g7_w, 1.25, 1.45, -3.00, h_low, h_full, 0.16, col_wet)
	_wall_x(g7_w, 1.45, 2.35, -3.00, h_door, h_full, 0.16, col_wet)
	_wall_x(g7_w, 2.35, 4.60, -3.00, h_low, h_full, 0.16, col_wet)
	_add_doorframe_x(static_trim, g7_t, 1.90, -3.00, 0.90, h_low, h_door, 0.20)
	_build_occluder_group(parent, occlusion, &"apt2_bath_z", g7_w, g7_t, wall_mat, trim_mat, AABB(Vector3(1.25, 0.0, -3.10), Vector3(3.35, h_full, 0.20)))

	_add_batched_boxes(parent, static_walls, wall_mat, true)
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
	_wall_x(shadow_boxes, -9.11, -6.00, 6.00, h_low, h_full, t_ext, col_apt1_rec)
	_wall_x(shadow_boxes, -6.00, -4.80, 6.00, 2.15,  h_full, t_ext, col_apt1_rec)
	_wall_x(shadow_boxes, -4.80, -3.35, 6.00, h_low, h_full, t_ext, col_apt1_rec)
	_wall_x(shadow_boxes, -3.35, -2.35, 6.00, h_low, 0.95,   t_ext, col_apt1_rec)
	_wall_x(shadow_boxes, -3.35, -2.35, 6.00, 2.10,  h_full, t_ext, col_apt1_rec)
	_wall_x(shadow_boxes, -2.35, -0.50, 6.00, h_low, h_full, t_ext, col_stair)
	_wall_x(shadow_boxes, -0.50,  0.50, 6.00, h_low, 0.65,   t_ext, col_stair)
	_wall_x(shadow_boxes, -0.50,  0.50, 6.00, 2.15,  h_full, t_ext, col_stair)
	_wall_x(shadow_boxes,  0.50,  2.35, 6.00, h_low, h_full, t_ext, col_apt2_rec)
	_wall_x(shadow_boxes,  2.35,  3.35, 6.00, h_low, 0.95,   t_ext, col_apt2_rec)
	_wall_x(shadow_boxes,  2.35,  3.35, 6.00, 2.10,  h_full, t_ext, col_apt2_rec)
	_wall_x(shadow_boxes,  3.35,  4.80, 6.00, h_low, h_full, t_ext, col_apt2_rec)
	_wall_x(shadow_boxes,  4.80,  6.00, 6.00, 2.15,  h_full, t_ext, col_apt2_rec)
	_wall_x(shadow_boxes,  6.00,  9.11, 6.00, h_low, h_full, t_ext, col_apt2_rec)
	_wall_z(shadow_boxes, -6.11, -3.40, 9.00, h_low, h_full, t_ext, col_apt2_bed)
	_wall_z(shadow_boxes, -3.40, -2.20, 9.00, 2.15,  h_full, t_ext, col_apt2_bed)
	_wall_z(shadow_boxes, -2.20,  2.20, 9.00, h_low, h_full, t_ext, col_apt2_rec)
	_wall_z(shadow_boxes,  2.20,  3.40, 9.00, 2.15,  h_full, t_ext, col_apt2_rec)
	_wall_z(shadow_boxes,  3.40,  6.11, 9.00, h_low, h_full, t_ext, col_apt2_rec)

	_add_batched_boxes(cutaway_upper, shadow_boxes, wall_mat, true)
	InteriorGIProbes.set_cutaway_shadow_only(cutaway_upper, true)

	# 4. Real Aligned Descending Stair Flight (EXACT vertical alignment with rooftop shaft!)
	_instance_glb(parent, MOD_STAIR_FLIGHT_GLB, Vector3(0.0, 0.0, 3.56), 0.0)

	# 5. Facing Heavy Mahogany Apartment Entry Doors (شقة ١ & شقة ٢ centered at z = 1.85)
	_instance_glb(parent, MOD_APT_DOOR_GLB, Vector3(-1.25, 0.0, 1.85), PI * 0.5)
	_instance_glb(parent, MOD_APT_DOOR_GLB, Vector3(1.25, 0.0, 1.85), -PI * 0.5)

	# 6. Built-in Plumbing Fixtures in BOTH Apartments
	_instance_glb(parent, PROP_TOILET_GLB, Vector3(-3.85, 0.02, -5.38), 0.0)
	_instance_glb(parent, PROP_SINK_GLB, Vector3(-2.65, 0.02, -5.58), 0.0)
	_instance_glb(parent, MOD_KITCHEN_COUNTER_GLB, Vector3(-3.35, 0.02, -2.56), 0.0)

	_instance_glb(parent, PROP_TOILET_GLB, Vector3(3.85, 0.02, -5.38), 0.0)
	_instance_glb(parent, PROP_SINK_GLB, Vector3(2.65, 0.02, -5.58), 0.0)
	_instance_glb(parent, MOD_KITCHEN_COUNTER_GLB, Vector3(3.35, 0.02, -2.56), 0.0)
	_instance_glb(parent, FRIDGE_GLB, Vector3(1.88, 0.02, -2.48), 0.0)

	# 7. Apartment 2 (East) Reusable Modular Furniture
	_instance_glb(parent, BED_GLB, Vector3(6.65, 0.02, -4.75), 0.0)
	_instance_glb(parent, MOD_WARDROBE_GLB, Vector3(5.32, 0.02, -5.45), 0.0)
	_instance_glb(parent, DESK_GLB, Vector3(7.90, 0.02, -1.15), -PI * 0.5)
	_instance_glb(parent, CHAIR_GLB, Vector3(7.15, 0.02, -1.15), PI * 0.5)
	_instance_glb(parent, MOD_SALON_SOFA_GLB, Vector3(5.25, 0.02, 1.10), 0.0)
	_instance_glb(parent, MOD_ARMCHAIR_GLB, Vector3(3.15, 0.02, 2.35), PI * 0.5)
	_instance_glb(parent, MOD_DINING_TABLE_GLB, Vector3(5.25, 0.02, 3.10), 0.0)
	_instance_glb(parent, CHAIR_GLB, Vector3(4.25, 0.02, 3.10), PI * 0.5)
	_instance_glb(parent, CHAIR_GLB, Vector3(6.25, 0.02, 3.10), -PI * 0.5)
	_instance_glb(parent, MOD_TV_STAND_CRT_GLB, Vector3(7.65, 0.02, 1.15), -0.35)
	_instance_glb_batched(parent, POT_GLB, [
		Transform3D(Basis.IDENTITY, Vector3(2.05, 0.02, 4.95)),
		Transform3D(Basis.IDENTITY, Vector3(8.15, 0.02, 4.95)),
		Transform3D(Basis.IDENTITY, Vector3(-8.15, 0.02, 4.95)),
	], true)

	# 8. Real Interior Ceiling Bulbs + Warm Plaster Bounce GI Lights
	var ceiling_lights: Array = []
	var bounce_lights: Array = []
	for lspec in [
		{"name": "StairLandingBulb", "pos": Vector3(0.0, 2.38, 1.85), "col": Color("#ffcf84"), "e": 0.95, "r": 5.8, "bounce": false},
		{"name": "Apt1ReceptionBulb", "pos": Vector3(-5.1, 2.38, 2.9), "col": Color("#fff0d4"), "e": 0.90, "r": 7.5, "bounce": false},
		{"name": "Apt1BedroomBulb", "pos": Vector3(-6.6, 2.38, -2.9), "col": Color("#ffebd0"), "e": 0.72, "r": 6.4, "bounce": false},
		{"name": "Apt2ReceptionBulb", "pos": Vector3(5.1, 2.38, 2.9), "col": Color("#ffd290"), "e": 1.10, "r": 7.6, "bounce": false},
		{"name": "Apt2BedroomBulb", "pos": Vector3(6.6, 2.38, -2.9), "col": Color("#ffcf88"), "e": 0.88, "r": 6.6, "bounce": false},
		{"name": "Apt1BounceGI", "pos": Vector3(-5.1, 0.78, 2.6), "col": Color("#ffca90"), "e": 0.42, "r": 6.5, "bounce": true},
		{"name": "Apt2BounceGI", "pos": Vector3(5.1, 0.78, 2.6), "col": Color("#ffbe82"), "e": 0.48, "r": 6.8, "bounce": true},
	]:
		var l := OmniLight3D.new()
		l.name = lspec.name
		l.position = lspec.pos
		l.light_color = lspec.col
		l.light_energy = lspec.e
		l.omni_range = lspec.r
		l.omni_attenuation = 1.45
		l.shadow_enabled = false
		parent.add_child(l)
		if bool(lspec.bounce):
			bounce_lights.append(l)
		else:
			ceiling_lights.append(l)

	# 9. Real LightmapGI + LightmapProbe network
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
		"gi_rig": gi_rig,
	}
