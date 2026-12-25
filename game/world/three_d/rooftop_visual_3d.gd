extends RefCounted
## Cozy early-2000s Cairo rooftop home (أوضة السطح — البيت) 3D presentation.
## Grounded atop a 4-story beautified plastered Cairo apartment building with a
## central stairwell shaft (بير السلم) dividing two facing apartments (left & right),
## modular aged off-white baladi tiles, seamless plaster + decals, varied shish windows,
## real wooden room door, full 4-wall + roof cutaway toggle, and reusable Egyptian props.
## Strictly presentation-only: reads authoritative spaces, walls, doors, and prop records.

const BED_GLB = preload("res://assets/three_d/modular/prop_bed_cairo.glb")
const KANABA_GLB = preload("res://assets/three_d/modular/prop_kanaba.glb")
const BUCKET_GALV_GLB = preload("res://assets/three_d/modular/prop_bucket_galvanized.glb")
const BUCKET_PLASTIC_GLB = preload("res://assets/three_d/modular/prop_bucket_plastic.glb")
const MOD_WALL_PLASTER_GLB = preload("res://assets/three_d/modular/mod_wall_plaster.glb")
const MOD_WALL_WINDOW_SHISH_GLB = preload("res://assets/three_d/modular/mod_wall_window_shish.glb")
const MOD_PARAPET_PLASTER_GLB = preload("res://assets/three_d/modular/mod_parapet_plaster.glb")
const MOD_BALCONY_CAIRO_GLB = preload("res://assets/three_d/modular/mod_balcony_cairo.glb")
const MOD_FACADE_WINDOW_SHISH_GLB = preload("res://assets/three_d/modular/mod_facade_window_shish.glb")
const MOD_DOOR_CAIRO_GLB = preload("res://assets/three_d/modular/mod_door_cairo.glb")
const MOD_STAIR_FLIGHT_GLB = preload("res://assets/three_d/modular/mod_stair_flight_cairo.glb")
const PROP_TOILET_GLB = preload("res://assets/three_d/modular/prop_toilet_cairo.glb")
const PROP_SINK_GLB = preload("res://assets/three_d/modular/prop_sink_cairo.glb")

const DESK_GLB = preload("res://assets/three_d/kiosk/rooftop_desk.glb")
const FAN_GLB = preload("res://assets/three_d/kiosk/rooftop_fan.glb")
const CHAIR_GLB = preload("res://assets/three_d/kiosk/home_chair.glb")
const TANK_GLB = preload("res://assets/three_d/kiosk/rooftop_water_tank.glb")
const POT_GLB = preload("res://assets/three_d/kiosk/rooftop_plant_pot.glb")
const TABLE_GLB = preload("res://assets/three_d/kiosk/cafe_table.glb")
const STOOL_GLB = preload("res://assets/three_d/kiosk/cafe_stool.glb")
const FRIDGE_GLB = preload("res://assets/three_d/kiosk/fridge.glb")

const BALADI_TILE_TEX = preload("res://assets/three_d/textures/baladi_tile_white.png")
const PLASTER_INT_TEX = preload("res://assets/three_d/textures/cairo_plaster_interior.png")
const PLASTER_EXT_TEX = preload("res://assets/three_d/textures/cairo_plaster_exterior.png")
const ASPHALT_TEX = preload("res://assets/three_d/textures/asphalt_road.png")
const IMPERFECTION_DECAL_TEX = preload("res://assets/three_d/textures/cairo_imperfections_decal.png")
const ROOFTOP_CEMENT_TEX = preload("res://assets/three_d/textures/rooftop_concrete_cement.png")
const CairoClothesline = preload("res://game/world/three_d/cairo_clothesline_3d.gd")
const ApartmentFloorVisual = preload("res://game/world/three_d/apartment_floor_visual_3d.gd")
const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")

const SHUTTER_PALETTE := [
	Color("#2e5d54"), # Heritage Cairo green
	Color("#6a462c"), # Warm weathered walnut brown
	Color("#3c5e72"), # Dusty Mediterranean slate-blue
	Color("#4b6143"), # Muted olive green
	Color("#346669"), # Faded Nile teal
]

static func _box(parent: Node3D, p: Vector3, s: Vector3, color: Color, roughness: float = 0.92, tex: Texture2D = null, uv_scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.uv1_triplanar = true
		mat.uv1_scale = uv_scale
	mesh.material = mat
	node.mesh = mesh
	node.position = p
	parent.add_child(node)
	return node

static func _add_batched_boxes(parent: Node3D, boxes: Array, mat: StandardMaterial3D, cast_shadows: bool = false) -> MultiMeshInstance3D:
	if boxes.is_empty(): return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = mat
	mm.mesh = mesh
	mm.instance_count = boxes.size()
	for i in range(boxes.size()):
		var item: Dictionary = boxes[i]
		var basis := Basis.from_scale(item.size)
		mm.set_instance_transform(i, Transform3D(basis, item.pos))
		mm.set_instance_color(i, item.color)
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	if not cast_shadows:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst

static func _add_decal_quads(parent: Node3D, decals: Array) -> void:
	if decals.is_empty(): return
	var by_quad: Dictionary = {}
	for d in decals:
		var q := int(d.get("quad", 0))
		if not by_quad.has(q):
			by_quad[q] = []
		by_quad[q].append(d)
	for q in by_quad.keys():
		var items: Array = by_quad[q]
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = IMPERFECTION_DECAL_TEX
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.roughness = 0.96
		mat.uv1_scale = Vector3(0.5, 0.5, 1.0)
		mat.uv1_offset = Vector3(0.5 * float(q % 2), 0.5 * float(q / 2), 0.0)
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
		qm.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = qm
		mm.instance_count = items.size()
		for i in range(items.size()):
			var item: Dictionary = items[i]
			var rot: Vector3 = item.get("rot", Vector3(-PI * 0.5, 0.0, 0.0))
			var sz: Vector2 = item.get("size", Vector2(1.4, 1.4))
			var b := Basis.from_euler(rot) * Basis.from_scale(Vector3(sz.x, sz.y, 1.0))
			mm.set_instance_transform(i, Transform3D(b, item.pos))
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(inst)

static func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh != null:
		return node.mesh
	for child in node.get_children():
		var m := _find_first_mesh(child)
		if m != null:
			return m
	return null

static func _instance_glb_batched(parent: Node3D, scene: PackedScene, transforms: Array, cast_shadows: bool = true, colors: Array = []) -> MultiMeshInstance3D:
	if transforms.is_empty(): return null
	var tmp: Node = scene.instantiate()
	var mesh := _find_first_mesh(tmp)
	tmp.free()
	if mesh == null: return null
	var use_col := not colors.is_empty() and colors.size() == transforms.size()
	var final_mesh: Mesh = mesh
	if use_col:
		# Duplicate mesh & enable vertex_color_use_as_albedo on surface 0 (the white-base louvered shish leaves)
		final_mesh = mesh.duplicate()
		if final_mesh.get_surface_count() > 0:
			var sm0 := final_mesh.surface_get_material(0)
			if sm0 is StandardMaterial3D:
				var m0: StandardMaterial3D = sm0.duplicate()
				m0.vertex_color_use_as_albedo = true
				final_mesh.surface_set_material(0, m0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_col
	mm.mesh = final_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		if use_col:
			mm.set_instance_color(i, colors[i])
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

static func build_static_terrace(parent: Node3D, _loc_data: Dictionary) -> Dictionary:
	# 1. Grounded Cairo Street & Surrounding Plastered Neighborhood Blocks
	_box(parent, Vector3(0.0, -12.4, 0.0), Vector3(72.0, 0.5, 72.0), Color("#3b3e42"), 0.98, ASPHALT_TEX, Vector3(0.18, 0.18, 0.18))

	# Vertical multi-story container nodes inside the SAME physical 3D building:
	# - parent: Street, neighboring Cairo buildings, lower 3 stories, and shared exterior balconies.
	# - rooftop_upper: Rooftop level + top apartment story's solid exterior skin (peels away when viewing apartments!).
	# - apt_interior: Real physical apartments embedded at y = -2.88m right beneath the rooftop slab!
	var rooftop_upper := Node3D.new()
	rooftop_upper.name = "RooftopUpperLevel"
	parent.add_child(rooftop_upper)

	var apt_interior := Node3D.new()
	apt_interior.name = "ApartmentInteriorLevel"
	apt_interior.position = Vector3(0.0, -2.88, 0.0)
	apt_interior.visible = false
	parent.add_child(apt_interior)
	var surface_cat := SurfaceCatalog.new()
	var apt_handles := ApartmentFloorVisual.build_embedded_story(apt_interior, surface_cat)

	var bldg_ext_mat := StandardMaterial3D.new()
	bldg_ext_mat.vertex_color_use_as_albedo = true
	bldg_ext_mat.albedo_texture = PLASTER_EXT_TEX
	bldg_ext_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bldg_ext_mat.uv1_triplanar = true
	bldg_ext_mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	bldg_ext_mat.roughness = 0.95

	# Shared lower 3 stories (y = -12.2 to -3.05), hollowed at y = -5.4..-3.05 around the descending stairwell shaft!
	var lower_bldg_boxes: Array = [
		{"pos": Vector3(0.0, -8.80, 0.0), "size": Vector3(18.2, 6.80, 12.2), "color": Color("#f0e6d6")},
		{"pos": Vector3(0.0, -4.225, -1.275), "size": Vector3(18.2, 2.35, 9.65), "color": Color("#f0e6d6")},
		{"pos": Vector3(0.0, -4.225, 5.925),  "size": Vector3(18.2, 2.35, 0.35), "color": Color("#f0e6d6")},
		{"pos": Vector3(-5.05, -4.225, 4.65), "size": Vector3(8.10, 2.35, 2.20), "color": Color("#f0e6d6")},
		{"pos": Vector3(5.05, -4.225, 4.65),  "size": Vector3(8.10, 2.35, 2.20), "color": Color("#f0e6d6")},
		{"pos": Vector3(0.0, -7.60, 6.11), "size": Vector3(2.14, 9.0, 0.08), "color": Color("#d8c8ae")},
	]
	_add_batched_boxes(parent, lower_bldg_boxes, bldg_ext_mat, false)

	# Upper story solid exterior skin + rooftop rims (peels away cleanly when slicing into the apartments at y = -2.88m!)
	var upper_bldg_boxes: Array = [
		{"pos": Vector3(0.0, -1.615, -1.275), "size": Vector3(18.2, 2.87, 9.65), "color": Color("#f0e6d6")},
		{"pos": Vector3(0.0, -1.615, 5.925), "size": Vector3(18.2, 2.87, 0.35), "color": Color("#f0e6d6")},
		{"pos": Vector3(-5.05, -1.615, 4.65), "size": Vector3(8.10, 2.87, 2.20), "color": Color("#f0e6d6")},
		{"pos": Vector3(5.05, -1.615, 4.65), "size": Vector3(8.10, 2.87, 2.20), "color": Color("#f0e6d6")},
		{"pos": Vector3(0.0, -1.60, 6.11), "size": Vector3(2.14, 2.95, 0.08), "color": Color("#d8c8ae")},
		# Low cutaway front & right rooftop plastered rims
		{"pos": Vector3(0.0, 0.17, 6.1), "size": Vector3(18.4, 0.34, 0.22), "color": Color("#d2c2a8")},
		{"pos": Vector3(9.1, 0.17, 0.0), "size": Vector3(0.22, 0.34, 12.4), "color": Color("#d2c2a8")},
	]
	_add_batched_boxes(rooftop_upper, upper_bldg_boxes, bldg_ext_mat, false)

	var lit_boxes: Array = []
	var upper_lit_boxes: Array = []
	var stairwell_iron_boxes: Array = []
	var upper_iron_boxes: Array = []
	# Lower floor-slab cornices stay visible on BOTH floors; hollow out stairwell shaft x in [-1, 1], z in [3.55, 5.75] at y = -0.25, -3.0, -6.0!
	for floor_y in [-3.0, -6.0]:
		stairwell_iron_boxes.append({"pos": Vector3(0.0, floor_y, -1.38), "size": Vector3(18.62, 0.24, 9.86), "color": Color("#d8ccb6")})
		stairwell_iron_boxes.append({"pos": Vector3(0.0, floor_y,  6.03), "size": Vector3(18.62, 0.24, 0.56), "color": Color("#d8ccb6")})
		stairwell_iron_boxes.append({"pos": Vector3(-5.155, floor_y, 4.65), "size": Vector3(8.31, 0.24, 2.20), "color": Color("#d8ccb6")})
		stairwell_iron_boxes.append({"pos": Vector3( 5.155, floor_y, 4.65), "size": Vector3(8.31, 0.24, 2.20), "color": Color("#d8ccb6")})
	stairwell_iron_boxes.append({"pos": Vector3(0.0, -9.0, 0.0), "size": Vector3(18.62, 0.24, 12.62), "color": Color("#d8ccb6")})
	upper_iron_boxes.append({"pos": Vector3(0.0, -0.25, -1.38), "size": Vector3(18.62, 0.24, 9.86), "color": Color("#d8ccb6")})
	upper_iron_boxes.append({"pos": Vector3(0.0, -0.25,  6.03), "size": Vector3(18.62, 0.24, 0.56), "color": Color("#d8ccb6")})
	upper_iron_boxes.append({"pos": Vector3(-5.155, -0.25, 4.65), "size": Vector3(8.31, 0.24, 2.20), "color": Color("#d8ccb6")})
	upper_iron_boxes.append({"pos": Vector3( 5.155, -0.25, 4.65), "size": Vector3(8.31, 0.24, 2.20), "color": Color("#d8ccb6")})
	# Stairwell pilasters split at y = -3.0
	stairwell_iron_boxes.append({"pos": Vector3(-1.18, -7.6, 6.15), "size": Vector3(0.24, 9.0, 0.18), "color": Color("#dfd3be")})
	stairwell_iron_boxes.append({"pos": Vector3(1.18, -7.6, 6.15), "size": Vector3(0.24, 9.0, 0.18), "color": Color("#dfd3be")})
	upper_iron_boxes.append({"pos": Vector3(-1.18, -1.6, 6.15), "size": Vector3(0.24, 2.95, 0.18), "color": Color("#dfd3be")})
	upper_iron_boxes.append({"pos": Vector3(1.18, -1.6, 6.15), "size": Vector3(0.24, 2.95, 0.18), "color": Color("#dfd3be")})
	# Rooftop room Crimson Egyptian kilim rug (inside rooftop_upper!)
	upper_iron_boxes.append({"pos": Vector3(0.0, 0.024, 0.25), "size": Vector3(2.4, 0.012, 1.9), "color": Color("#7c352b")})
	upper_iron_boxes.append({"pos": Vector3(0.0, 0.028, 0.25), "size": Vector3(2.05, 0.010, 1.55), "color": Color("#a8653b")})
	upper_iron_boxes.append({"pos": Vector3(0.0, 0.032, 0.25), "size": Vector3(1.75, 0.010, 1.25), "color": Color("#85392f")})
	# Half-landing vertical stairwell windows (sl_i==0 belongs to upper story skin; sl_i==1,2 stay on lower stories)
	for sl_i in range(3):
		var sy := -1.45 - sl_i * 3.0
		var tgt_iron := upper_iron_boxes if sl_i == 0 else stairwell_iron_boxes
		var tgt_lit := upper_lit_boxes if sl_i == 0 else lit_boxes
		tgt_iron.append({"pos": Vector3(0.0, sy - 0.88, 6.20), "size": Vector3(1.14, 0.08, 0.16), "color": Color("#d8ccb6")})
		tgt_iron.append({"pos": Vector3(0.0, sy + 0.88, 6.18), "size": Vector3(1.10, 0.07, 0.12), "color": Color("#dfd3be")})
		tgt_iron.append({"pos": Vector3(0.0, sy, 6.16), "size": Vector3(1.02, 1.72, 0.08), "color": Color("#4a3626")})
		tgt_lit.append({"pos": Vector3(0.0, sy, 6.19), "size": Vector3(0.84, 1.54, 0.04), "color": Color("#ffda8e")})
		for bx_i in [-0.24, 0.0, 0.24]:
			tgt_iron.append({"pos": Vector3(bx_i, sy, 6.22), "size": Vector3(0.025, 1.56, 0.025), "color": Color("#283136")})
		for by_i in [-0.45, 0.0, 0.45]:
			tgt_iron.append({"pos": Vector3(0.0, sy + by_i, 6.22), "size": Vector3(0.86, 0.025, 0.025), "color": Color("#283136")})

	# TWO FACING APARTMENTS (Left x = -5.4 & Right x = +5.4) with Cairo balconies + flanking sculpted shish windows!
	var balcony_xforms: Array = []
	var facade_win_xforms: Array = []
	var facade_win_colors: Array = []
	var upper_win_xforms: Array = []
	var upper_win_colors: Array = []
	for fy_idx in range(3):
		var floor_base_y := -2.85 - fy_idx * 3.0
		var wy := -1.60 - fy_idx * 3.0
		# Front facade: Left Apartment balcony (-5.4) & Right Apartment balcony (+5.4) — shared on BOTH floors!
		for bx in [-5.4, 5.4]:
			balcony_xforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, floor_base_y, 6.10)))
		var tgt_wx := upper_win_xforms if fy_idx == 0 else facade_win_xforms
		var tgt_wc := upper_win_colors if fy_idx == 0 else facade_win_colors
		tgt_wx.append(Transform3D(Basis.IDENTITY, Vector3(-2.85, wy, 6.12)))
		tgt_wc.append(SHUTTER_PALETTE[(fy_idx) % SHUTTER_PALETTE.size()])
		tgt_wx.append(Transform3D(Basis.IDENTITY, Vector3(2.85, wy, 6.12)))
		tgt_wc.append(SHUTTER_PALETTE[(fy_idx + 1) % SHUTTER_PALETTE.size()])
		# Right facade (+X = 9.10) — 2 Cairo balconies per floor
		for bz in [-2.8, 2.8]:
			balcony_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(9.10, floor_base_y, bz)))
	_instance_glb_batched(parent, MOD_BALCONY_CAIRO_GLB, balcony_xforms, false)

	# Surrounding Cairo neighborhood plastered apartment blocks (varied warm Cairo paint colors + plaster texture!)
	var city_blocks := [
		{"pos": Vector3(-13.5, -5.0, -14.5), "size": Vector3(11.0, 14.4, 9.0), "color": Color("#d4bc98"), "parapet": true, "shutter": 0}, # Warm ochre-cream
		{"pos": Vector3(0.5, -5.8, -15.5),   "size": Vector3(13.0, 12.8, 9.5), "color": Color("#cda993"), "parapet": true, "shutter": 1}, # Soft muted terracotta-peach
		{"pos": Vector3(14.5, -4.6, -13.5),  "size": Vector3(11.0, 15.2, 10.0), "color": Color("#c2c2ac"), "parapet": true, "shutter": 2}, # Aged pale pistachio-stone
		{"pos": Vector3(-17.8, -6.6, -1.5),  "size": Vector3(10.5, 11.2, 13.0), "color": Color("#d2c4b0"), "parapet": true, "shutter": 3}, # Warm dove-sand
		{"pos": Vector3(-17.2, -7.2, 12.0),  "size": Vector3(11.0, 10.0, 9.5),  "color": Color("#c9b09a"), "parapet": true, "shutter": 4}, # Dusty rose-sandstone
		{"pos": Vector3(18.2, -7.4, 1.5),    "size": Vector3(10.5, 9.6, 12.5),  "color": Color("#d6c2a2"), "parapet": true, "shutter": 1}, # Sunlit biscuit-ochre
		{"pos": Vector3(15.5, -7.8, 15.0),   "size": Vector3(12.0, 8.8, 9.5),   "color": Color("#c4b7a4"), "parapet": true, "shutter": 2}, # Warm stone-gray
		{"pos": Vector3(-1.5, -7.9, 15.8),   "size": Vector3(14.5, 8.6, 9.2),   "color": Color("#d0b898"), "parapet": true, "shutter": 0}, # Heritage Cairo sand
	]
	var city_wall_boxes: Array = []
	var neighbor_decals: Array = []
	for b_idx in range(city_blocks.size()):
		var blk: Dictionary = city_blocks[b_idx]
		var bp: Vector3 = blk.pos
		var bs: Vector3 = blk.size
		var bc: Color = blk.color
		city_wall_boxes.append({"pos": bp, "size": bs, "color": bc})
		var top_y := bp.y + bs.y * 0.5
		if blk.parapet:
			city_wall_boxes.append({"pos": Vector3(bp.x, top_y + 0.35, bp.z - bs.z * 0.48), "size": Vector3(bs.x, 0.7, 0.25), "color": bc.lightened(0.08)})
			city_wall_boxes.append({"pos": Vector3(bp.x, top_y + 0.35, bp.z + bs.z * 0.48), "size": Vector3(bs.x, 0.7, 0.25), "color": bc.lightened(0.08)})
			city_wall_boxes.append({"pos": Vector3(bp.x - bs.x * 0.48, top_y + 0.35, bp.z), "size": Vector3(0.25, 0.7, bs.z), "color": bc.lightened(0.08)})
			city_wall_boxes.append({"pos": Vector3(bp.x + bs.x * 0.48, top_y + 0.35, bp.z), "size": Vector3(0.25, 0.7, bs.z), "color": bc.lightened(0.08)})
			if b_idx % 2 == 0:
				stairwell_iron_boxes.append({"pos": Vector3(bp.x - bs.x * 0.22, top_y + 0.75, bp.z - bs.z * 0.15), "size": Vector3(0.95, 1.2, 0.95), "color": Color("#346485")})
		# Add subtle weathered plaster decals on visible front (+Z) and right (+X) facades of neighboring buildings
		neighbor_decals.append({"pos": Vector3(bp.x - bs.x * 0.15, top_y - 1.4, bp.z + bs.z * 0.5 + 0.03), "size": Vector2(3.6, 2.8), "rot": Vector3(0.0, 0.0, 0.0), "quad": (b_idx % 2) + 2})
		neighbor_decals.append({"pos": Vector3(bp.x + bs.x * 0.22, top_y - 3.2, bp.z + bs.z * 0.5 + 0.03), "size": Vector2(3.2, 2.6), "rot": Vector3(0.0, 0.0, 0.0), "quad": 0})
		neighbor_decals.append({"pos": Vector3(bp.x + bs.x * 0.5 + 0.03, top_y - 1.8, bp.z), "size": Vector2(3.4, 2.8), "rot": Vector3(0.0, PI * 0.5, 0.0), "quad": 2})

		# Sculpted 3D shish facade windows with varied shutter colors (replacing all primitive flat green boxes!)
		var floors := maxi(2, int(bs.y / 3.0) - 1)
		var base_sh_idx := int(blk.shutter)
		for fl in range(floors):
			var wy := top_y - 1.65 - fl * 2.9
			for col_i in range(-1, 2):
				var wx := bp.x + col_i * (bs.x * 0.28)
				facade_win_xforms.append(Transform3D(Basis.IDENTITY, Vector3(wx, wy, bp.z + bs.z * 0.5 + 0.02)))
				facade_win_colors.append(SHUTTER_PALETTE[(base_sh_idx + (col_i + 1) % 2) % SHUTTER_PALETTE.size()])
				if (b_idx + fl + col_i) % 3 == 0:
					lit_boxes.append({"pos": Vector3(wx, wy, bp.z + bs.z * 0.5 + 0.045), "size": Vector3(0.76, 1.02, 0.03), "color": Color("#ffcb70")})
			for row_i in range(-1, 2):
				var wz := bp.z + row_i * (bs.z * 0.28)
				facade_win_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(bp.x + bs.x * 0.5 + 0.02, wy, wz)))
				facade_win_colors.append(SHUTTER_PALETTE[(base_sh_idx + 2 + (row_i + 1) % 2) % SHUTTER_PALETTE.size()])
				if (b_idx + fl + row_i) % 3 == 1:
					lit_boxes.append({"pos": Vector3(bp.x + bs.x * 0.5 + 0.045, wy, wz), "size": Vector3(0.03, 1.02, 0.76), "color": Color("#ffd580")})

	# Neighboring Cairo buildings now use our seamless Cairo exterior plaster texture + per-building varied paint tint!
	var city_mat := StandardMaterial3D.new()
	city_mat.vertex_color_use_as_albedo = true
	city_mat.albedo_texture = PLASTER_EXT_TEX
	city_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	city_mat.uv1_triplanar = true
	city_mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	city_mat.roughness = 0.96
	_add_batched_boxes(parent, city_wall_boxes, city_mat, false)

	_instance_glb_batched(parent, MOD_FACADE_WINDOW_SHISH_GLB, facade_win_xforms, false, facade_win_colors)
	_instance_glb_batched(rooftop_upper, MOD_FACADE_WINDOW_SHISH_GLB, upper_win_xforms, false, upper_win_colors)

	var iron_mat := StandardMaterial3D.new()
	iron_mat.vertex_color_use_as_albedo = true
	iron_mat.roughness = 0.88
	_add_batched_boxes(parent, stairwell_iron_boxes, iron_mat, false)
	_add_batched_boxes(rooftop_upper, upper_iron_boxes, iron_mat, false)

	var city_lit_mat := StandardMaterial3D.new()
	city_lit_mat.vertex_color_use_as_albedo = false
	city_lit_mat.albedo_color = Color("#2a3a42")
	city_lit_mat.roughness = 0.6
	city_lit_mat.emission_enabled = true
	city_lit_mat.emission = Color("#ffbe5c")
	city_lit_mat.emission_energy_multiplier = 0.0
	_add_batched_boxes(parent, lit_boxes, city_lit_mat, false)
	_add_batched_boxes(rooftop_upper, upper_lit_boxes, city_lit_mat, false)

	# 2. Outer Cairo rooftop terrace: raw weathered reinforced concrete / cement screed (batched around real stairwell shaft!)
	var cement_mat := StandardMaterial3D.new()
	cement_mat.vertex_color_use_as_albedo = true
	cement_mat.albedo_texture = ROOFTOP_CEMENT_TEX
	cement_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cement_mat.uv1_triplanar = true
	cement_mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	cement_mat.roughness = 0.96
	_add_batched_boxes(rooftop_upper, [
		{"pos": Vector3(0.0, -0.18, -1.325), "size": Vector3(18.4, 0.36, 9.75), "color": Color("#dcd6ca")},
		{"pos": Vector3(0.0, -0.18, 5.975),  "size": Vector3(18.4, 0.36, 0.45), "color": Color("#dcd6ca")},
		{"pos": Vector3(-5.10, -0.18, 4.65), "size": Vector3(8.20, 0.36, 2.20), "color": Color("#dcd6ca")},
		{"pos": Vector3(5.10, -0.18, 4.65),  "size": Vector3(8.20, 0.36, 2.20), "color": Color("#dcd6ca")},
	], cement_mat, false)

	# Modular plastered Cairo parapet walls batched into 1 MultiMesh
	var parapet_xforms: Array = []
	for px_i in range(9):
		parapet_xforms.append(Transform3D(Basis.IDENTITY, Vector3(-8.0 + px_i * 2.0, 0.0, -6.1)))
	for pz_i in range(6):
		parapet_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-9.1, 0.0, -5.0 + pz_i * 2.0)))
	_instance_glb_batched(rooftop_upper, MOD_PARAPET_PLASTER_GLB, parapet_xforms, true)

	# 3. Rooftop room floor ONLY: exact 12 x 9 integer aged off-white baladi tiles (6.0m x 4.5m -> zero cut tiles!)
	var room_floor_node := MeshInstance3D.new()
	var room_floor_mesh := QuadMesh.new()
	room_floor_mesh.size = Vector2(6.0, 4.5)
	var room_floor_mat := StandardMaterial3D.new()
	room_floor_mat.albedo_texture = BALADI_TILE_TEX
	room_floor_mat.albedo_color = Color("#e6e1d6")
	room_floor_mat.roughness = 0.88
	room_floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	room_floor_mat.uv1_scale = Vector3(0.75, 0.5625, 1.0) # 6.0m / 8.0m = 12 exact tiles, 4.5m / 8.0m = 9 exact tiles
	room_floor_mesh.material = room_floor_mat
	room_floor_node.mesh = room_floor_mesh
	room_floor_node.position = Vector3(0.0, 0.018, 0.0)
	room_floor_node.rotation.x = -PI * 0.5
	rooftop_upper.add_child(room_floor_node)
	surface_cat.register_floor_mesh(&"home_room", room_floor_node, 0.0, Rect2(-3.0, -2.25, 6.0, 4.5), "أوضة السطح")

	# 3b. Small separate shared rooftop bathroom floor (Northwest corner: 2.0m x 2.0m = exact 4x4 baladi tiles!)
	var bath_floor_node := MeshInstance3D.new()
	var bath_floor_mesh := QuadMesh.new()
	bath_floor_mesh.size = Vector2(2.0, 2.0)
	var bath_floor_mat: StandardMaterial3D = room_floor_mat.duplicate()
	bath_floor_mat.uv1_scale = Vector3(0.25, 0.25, 1.0)
	bath_floor_mesh.material = bath_floor_mat
	bath_floor_node.mesh = bath_floor_mesh
	bath_floor_node.position = Vector3(-7.25, 0.018, -4.25)
	bath_floor_node.rotation.x = -PI * 0.5
	rooftop_upper.add_child(bath_floor_node)
	surface_cat.register_floor_mesh(&"rooftop_bath", bath_floor_node, 0.0, Rect2(-8.25, -5.25, 2.0, 2.0), "حمام السطح")
	# 4. REAL RECESSED DESCENDING STAIRWELL (بير السلم) + lower landing between the TWO FACING APARTMENTS!
	# Plastered stairwell parapet walls around 3 sides (-X, +X, +Z), leaving -Z (z=3.55) open to descend (batched!)
	_add_batched_boxes(rooftop_upper, [
		{"pos": Vector3(-1.07, 0.42, 4.65), "size": Vector3(0.16, 0.84, 2.34), "color": Color("#d6c7ae")},
		{"pos": Vector3(1.07, 0.42, 4.65),  "size": Vector3(0.16, 0.84, 2.34), "color": Color("#d6c7ae")},
		{"pos": Vector3(0.0, 0.42, 5.75),   "size": Vector3(2.30, 0.84, 0.16), "color": Color("#d6c7ae")},
	], bldg_ext_mat, true)
	# Limestone coping caps on stairwell parapet + threshold lip
	var stair_boxes: Array = [
		{"pos": Vector3(-1.07, 0.86, 4.65), "size": Vector3(0.22, 0.06, 2.40), "color": Color("#dfd3be")},
		{"pos": Vector3(1.07, 0.86, 4.65),  "size": Vector3(0.22, 0.06, 2.40), "color": Color("#dfd3be")},
		{"pos": Vector3(0.0, 0.86, 5.75),   "size": Vector3(2.36, 0.06, 0.22), "color": Color("#dfd3be")},
		{"pos": Vector3(0.0, 0.015, 3.55),  "size": Vector3(2.04, 0.04, 0.14), "color": Color("#cfc3ae")},
		# Inner stairwell shaft plaster lining walls down to the apartment floor (y = -3.05)
		{"pos": Vector3(-1.00, -1.52, 4.65), "size": Vector3(0.08, 3.05, 2.22), "color": Color("#c8bba4")},
		{"pos": Vector3(1.00, -1.52, 4.65),  "size": Vector3(0.08, 3.05, 2.22), "color": Color("#c8bba4")},
		{"pos": Vector3(0.0, -1.52, 5.72),   "size": Vector3(2.04, 3.05, 0.08), "color": Color("#bfb19a")},
		{"pos": Vector3(0.0, -2.28, 3.56),   "size": Vector3(2.04, 1.54, 0.08), "color": Color("#b5a790")},
		# Mid-landing slab (بسطة نص الدور) at y = -1.52 matching the apartment-floor U-shaped staircase!
		{"pos": Vector3(0.0, -1.56, 5.56),   "size": Vector3(2.02, 0.12, 0.42), "color": Color("#d4cdc0")},
		# Central wrought-iron divider rail between upper & lower stair flights
		{"pos": Vector3(0.0, -0.75, 4.58),   "size": Vector3(0.04, 1.50, 2.04), "color": Color("#2a3236")},
	]
	var stair_mat := StandardMaterial3D.new()
	stair_mat.vertex_color_use_as_albedo = true
	stair_mat.roughness = 0.92
	_add_batched_boxes(rooftop_upper, stair_boxes, stair_mat, true)
	# Matching U-shaped two-flight Cairo terrazzo staircase (سلم قلبتين) descending into the open stairwell shaft!
	_instance_glb(rooftop_upper, MOD_STAIR_FLIGHT_GLB, Vector3( 0.50,  0.00, 3.56), 0.0, Vector3(0.48, 0.80, 1.0))
	_instance_glb(rooftop_upper, MOD_STAIR_FLIGHT_GLB, Vector3(-0.50, -1.52, 5.61), PI,  Vector3(0.48, 0.72, 1.0))

	# 4b. Surface imperfection decals (terrace baladi + interior walls + neighboring Cairo facades)
	var all_decals: Array = [
		{"pos": Vector3(-6.7, 0.008, -4.1), "size": Vector2(2.6, 2.2), "rot": Vector3(-PI * 0.5, 0.2, 0.0), "quad": 1},
		{"pos": Vector3(-5.8, 0.008, 1.2),  "size": Vector2(2.8, 2.1), "rot": Vector3(-PI * 0.5, 0.7, 0.0), "quad": 0},
		{"pos": Vector3(-3.6, 0.008, 3.8),  "size": Vector2(2.4, 1.9), "rot": Vector3(-PI * 0.5, -0.4, 0.0), "quad": 0},
		{"pos": Vector3(2.2, 0.008, 4.4),   "size": Vector2(2.5, 2.0), "rot": Vector3(-PI * 0.5, 0.5, 0.0), "quad": 1},
		{"pos": Vector3(5.6, 0.008, 2.4),   "size": Vector2(3.0, 2.3), "rot": Vector3(-PI * 0.5, -0.8, 0.0), "quad": 0},
		{"pos": Vector3(6.2, 0.008, -2.2),  "size": Vector2(2.6, 2.0), "rot": Vector3(-PI * 0.5, 1.1, 0.0), "quad": 0},
		{"pos": Vector3(4.1, 0.008, -1.6),  "size": Vector2(1.5, 1.5), "rot": Vector3(-PI * 0.5, 0.0, 0.0), "quad": 1},
		{"pos": Vector3(-7.6, 0.008, -1.5), "size": Vector2(2.4, 2.6), "rot": Vector3(-PI * 0.5, 0.3, 0.0), "quad": 3},
		{"pos": Vector3(0.4, 0.008, -5.1),  "size": Vector2(3.2, 1.6), "rot": Vector3(-PI * 0.5, 0.0, 0.0), "quad": 3},
		{"pos": Vector3(-1.6, 0.026, 1.2),  "size": Vector2(1.6, 1.4), "rot": Vector3(-PI * 0.5, 0.4, 0.0), "quad": 0},
		{"pos": Vector3(1.8, 0.026, -0.9),  "size": Vector2(1.5, 1.3), "rot": Vector3(-PI * 0.5, -0.6, 0.0), "quad": 0},
		{"pos": Vector3(-1.45, 1.45, -2.14), "size": Vector2(1.35, 1.15), "rot": Vector3(0.0, 0.0, 0.0), "quad": 2},
		{"pos": Vector3(1.85, 1.10, -2.14),  "size": Vector2(1.25, 1.05), "rot": Vector3(0.0, 0.0, 0.0), "quad": 2},
		{"pos": Vector3(-0.95, 0.42, -2.14), "size": Vector2(2.1, 0.72),  "rot": Vector3(0.0, 0.0, 0.0), "quad": 3},
		{"pos": Vector3(-2.89, 1.35, -1.45), "size": Vector2(1.15, 1.05), "rot": Vector3(0.0, PI * 0.5, 0.0), "quad": 2},
		{"pos": Vector3(-2.89, 0.44, 1.35),  "size": Vector2(1.45, 0.72), "rot": Vector3(0.0, PI * 0.5, 0.0), "quad": 3},
	]
	_add_decal_quads(rooftop_upper, all_decals)
	_add_decal_quads(parent, neighbor_decals)

	# 5. Reusable modular Cairo rooftop props (balanced layout: bathroom NW, water tank opposite NE, kanaba sunny East!)
	_instance_glb(rooftop_upper, TANK_GLB, Vector3(7.15, 0.0, -4.35), -0.35)
	_instance_glb(rooftop_upper, KANABA_GLB, Vector3(6.15, 0.0, 0.85), 0.0)
	# Compact rooftop bathroom fixtures (toilet + wall-mounted sink/mirror) inside NW bathroom (-8.25..-6.25, -5.25..-3.25)
	_instance_glb(rooftop_upper, PROP_TOILET_GLB, Vector3(-7.68, 0.02, -4.76), 0.0)
	_instance_glb(rooftop_upper, PROP_SINK_GLB, Vector3(-6.82, 0.02, -4.96), 0.0)
	_instance_glb_batched(rooftop_upper, BUCKET_GALV_GLB, [
		Transform3D(Basis(Vector3.UP, 0.4), Vector3(6.15, 0.0, -4.10)),
		Transform3D(Basis(Vector3.UP, -0.5), Vector3(-7.76, 0.02, -3.72)),
		Transform3D(Basis(Vector3.UP, 0.8), Vector3(-1.55, 0.0, 4.15)),
	], true)
	_instance_glb_batched(rooftop_upper, BUCKET_PLASTIC_GLB, [
		Transform3D(Basis(Vector3.UP, -0.6), Vector3(6.48, 0.0, -4.70)),
		Transform3D(Basis(Vector3.UP, 0.9), Vector3(3.65, 0.0, -1.95)),
	], true)
	_instance_glb_batched(rooftop_upper, POT_GLB, [
		Transform3D(Basis(Vector3.UP, 0.2), Vector3(4.2, 0.0, -1.6)),
		Transform3D(Basis(Vector3.UP, 1.4), Vector3(4.2, 0.0, 2.3)),
		Transform3D(Basis(Vector3.UP, 2.5), Vector3(-4.2, 0.0, 2.1)),
		Transform3D(Basis(Vector3.UP, 0.8), Vector3(1.85, 0.0, 4.1)),
	], true)

	# 6. Automatic cutaway plastered concrete roof slabs for home_room AND small NW rooftop bathroom!
	var roof_node := Node3D.new()
	roof_node.name = "RooftopRoomRoof"
	rooftop_upper.add_child(roof_node)
	var roof_slab_mat := StandardMaterial3D.new()
	roof_slab_mat.vertex_color_use_as_albedo = true
	roof_slab_mat.albedo_texture = PLASTER_EXT_TEX
	roof_slab_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	roof_slab_mat.uv1_triplanar = true
	roof_slab_mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	roof_slab_mat.roughness = 0.94
	_add_batched_boxes(roof_node, [
		{"pos": Vector3(0.0, 2.68, 0.0), "size": Vector3(6.38, 0.18, 4.88), "color": Color("#d6c7ae")},
		{"pos": Vector3(-7.25, 2.52, -4.25), "size": Vector3(2.34, 0.16, 2.34), "color": Color("#d4c5ac")},
	], roof_slab_mat, true)
	var roof_rim_mat := StandardMaterial3D.new()
	roof_rim_mat.vertex_color_use_as_albedo = true
	roof_rim_mat.roughness = 0.92
	_add_batched_boxes(roof_node, [
		{"pos": Vector3(0.0, 2.84, -2.35), "size": Vector3(6.42, 0.16, 0.18), "color": Color("#dfd3be")},
		{"pos": Vector3(0.0, 2.84, 2.35),  "size": Vector3(6.42, 0.16, 0.18), "color": Color("#dfd3be")},
		{"pos": Vector3(-3.12, 2.84, 0.0), "size": Vector3(0.18, 0.16, 4.88), "color": Color("#dfd3be")},
		{"pos": Vector3(3.12, 2.84, 0.0),  "size": Vector3(0.18, 0.16, 4.88), "color": Color("#dfd3be")},
		# Small bathroom roof parapet rim
		{"pos": Vector3(-7.25, 2.66, -5.33), "size": Vector3(2.38, 0.14, 0.16), "color": Color("#dfd3be")},
		{"pos": Vector3(-7.25, 2.66, -3.17), "size": Vector3(2.38, 0.14, 0.16), "color": Color("#dfd3be")},
		{"pos": Vector3(-8.34, 2.66, -4.25), "size": Vector3(0.16, 0.14, 2.34), "color": Color("#dfd3be")},
		{"pos": Vector3(-6.16, 2.66, -4.25), "size": Vector3(0.16, 0.14, 2.34), "color": Color("#dfd3be")},
	], roof_rim_mat, true)

	# 7. Warm indoor ceiling bulb + warm bounce fill + outdoor stairwell sconce
	var room_light := OmniLight3D.new()
	room_light.name = "RooftopRoomBulb"
	room_light.position = Vector3(0.0, 2.32, -0.15)
	room_light.light_color = Color("#ffcf84")
	room_light.light_energy = 1.05
	room_light.omni_range = 6.2
	room_light.omni_attenuation = 1.35
	room_light.shadow_enabled = false
	rooftop_upper.add_child(room_light)

	var room_bounce := OmniLight3D.new()
	room_bounce.name = "RooftopRoomBounceGI"
	room_bounce.position = Vector3(0.0, 0.72, 0.15)
	room_bounce.light_color = Color("#ffba78")
	room_bounce.light_energy = 0.48
	room_bounce.omni_range = 4.6
	room_bounce.omni_attenuation = 1.65
	room_bounce.shadow_enabled = false
	rooftop_upper.add_child(room_bounce)

	var stair_light := OmniLight3D.new()
	stair_light.name = "RooftopStairSconce"
	stair_light.position = Vector3(1.4, 1.8, 3.8)
	stair_light.light_color = Color("#ffbf70")
	stair_light.light_energy = 0.0
	stair_light.omni_range = 7.0
	stair_light.omni_attenuation = 1.5
	stair_light.shadow_enabled = false
	rooftop_upper.add_child(stair_light)

	# 8. Dynamic day-reactive organic Cairo rooftop clothesline with real-time wind motion
	var clothesline := CairoClothesline.new()
	clothesline.build_structure()
	clothesline.sync_day(1)
	rooftop_upper.add_child(clothesline)

	return {
		"roof": roof_node,
		"lights": [room_light, stair_light],
		"indoor_lights": [room_light, room_bounce],
		"outdoor_lights": [stair_light],
		"city_lit_mat": city_lit_mat,
		"clothesline": clothesline,
		"rooftop_upper": rooftop_upper,
		"apt_interior": apt_interior,
		"apt_lights": apt_handles.get("lights", []),
		"apt_bounce_lights": apt_handles.get("bounce_lights", []),
		"apt_cutaway_upper": apt_handles.get("cutaway_upper"),
		"apt_occlusion": apt_handles.get("occlusion"),
		"surface_catalog": surface_cat,
		"apt_ownership_nodes": apt_handles.get("ownership_nodes", {}),
	}

static func build_dynamic_rooftop(parent: Node3D, session: GameSession, geometry: LocationGeometry3D) -> void:
	var door_states: Dictionary = session.spaces.snapshot().get("door_states", {})
	var solids := GridPlacementRules.structure_solids(session.spaces.definitions().locations.rooftop, door_states)

	# Upper cutaway walls container — switches seamlessly between SHADOWS_ONLY (inside) and full solid 4 walls (outside / Roof: Full)!
	var upper_cutaway := Node3D.new()
	upper_cutaway.name = "CutawayUpperWalls"
	parent.add_child(upper_cutaway)

	var upper_plaster_boxes: Array = []
	var low_cutaway_boxes: Array = []
	var door_frame_boxes: Array = []

	# Always render real Cairo wooden doors from authoritative space door definitions (visible both open AND closed!)
	var rt_def: Dictionary = session.spaces.definitions().locations.rooftop
	var cell_sz := float(rt_def.get("cell_size", 0.25))
	var bath_static_plaster: Array = []
	var bath_vent_boxes: Array = []
	for d_rec in rt_def.get("doors", []):
		var did := str(d_rec.get("id", ""))
		if did != "home_door" and did != "bath_door":
			continue
		var c: Array = d_rec.get("cell", [12, 2])
		var dlen := float(d_rec.get("length", 4)) * cell_sz
		var dx := float(c[0]) * cell_sz
		var dz0 := float(c[1]) * cell_sz
		var dz1 := dz0 + dlen
		var dcenter := Vector2(dx, (dz0 + dz1) * 0.5)
		var open_state := bool(door_states.get(did, true))
		var wall_top := 2.44 if did == "bath_door" else 2.60
		var door_h := 2.04 if did == "bath_door" else 2.18
		var door_scale_y := door_h / 2.18
		# Snug walnut wooden doorway frame fitted tightly to the exact doorway opening (zero gap!)
		door_frame_boxes.append({"pos": GroundSpace3D.world(Vector2(dx, dz0 + 0.025), door_h * 0.5 + 0.01), "size": Vector3(0.22, door_h + 0.02, 0.05), "color": Color("#563822")})
		door_frame_boxes.append({"pos": GroundSpace3D.world(Vector2(dx, dz1 - 0.025), door_h * 0.5 + 0.01), "size": Vector3(0.22, door_h + 0.02, 0.05), "color": Color("#563822")})
		door_frame_boxes.append({"pos": GroundSpace3D.world(dcenter, door_h + 0.02), "size": Vector3(0.22, 0.06, dlen + 0.02), "color": Color("#563822")})
		var transom_h := wall_top - (door_h + 0.04)
		upper_plaster_boxes.append({"pos": GroundSpace3D.world(dcenter, door_h + 0.04 + transom_h * 0.5), "size": Vector3(0.18, transom_h, dlen + 0.02), "color": Color("#e5dccb")})
		var pivot := Node3D.new()
		pivot.name = "HomeDoorPivot" if did == "home_door" else "BathDoorPivot"
		pivot.position = GroundSpace3D.world(Vector2(dx, dz0 + 0.045), 0.0)
		pivot.rotation.y = deg_to_rad(86.0) if open_state else 0.0
		parent.add_child(pivot)
		_instance_glb(pivot, MOD_DOOR_CAIRO_GLB, Vector3.ZERO, -PI * 0.5, Vector3(dlen - 0.09, door_scale_y, 1.0))

	for solid in solids:
		var id := str(solid.get("id", ""))
		if id == "home_door" or id == "bath_door":
			continue
		var b: Array = solid.rect
		var center := Vector2((float(b[0]) + float(b[2])) * 0.5, (float(b[1]) + float(b[3])) * 0.5)
		if id == "home_back":
			var z_pos := center.y
			_instance_glb_batched(parent, MOD_WALL_PLASTER_GLB, [
				Transform3D(Basis.from_scale(Vector3(2.68, 1.0, 1.0)), Vector3(-1.84, 0.0, z_pos)),
				Transform3D(Basis.from_scale(Vector3(2.18, 1.0, 1.0)), Vector3(2.09, 0.0, z_pos)),
			], true)
			_instance_glb(parent, MOD_WALL_WINDOW_SHISH_GLB, Vector3(0.25, 0.0, z_pos), 0.0)
		elif id == "home_left":
			var x_pos := center.x
			var rot_l := Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(1.56, 1.0, 1.0))
			_instance_glb_batched(parent, MOD_WALL_PLASTER_GLB, [
				Transform3D(rot_l, Vector3(x_pos, 0.0, -1.52)),
				Transform3D(rot_l, Vector3(x_pos, 0.0, 1.52)),
			], true)
			_instance_glb(parent, MOD_WALL_WINDOW_SHISH_GLB, Vector3(x_pos, 0.0, 0.0), PI * 0.5)
		elif id == "home_front":
			# South wall: low cutaway base + full upper wall with a heritage green Cairo shish window when closed!
			var h := 0.42
			var z_pos := center.y
			low_cutaway_boxes.append({"pos": Vector3(0.0, h * 0.5, z_pos), "size": Vector3(6.18, h, 0.18), "color": Color("#e5dccb")})
			upper_plaster_boxes.append({"pos": Vector3(-2.09, 1.51, z_pos), "size": Vector3(2.00, 2.18, 0.18), "color": Color("#e5dccb")})
			upper_plaster_boxes.append({"pos": Vector3(1.74, 1.51, z_pos),  "size": Vector3(2.70, 2.18, 0.18), "color": Color("#e5dccb")})
			upper_plaster_boxes.append({"pos": Vector3(-0.35, 0.66, z_pos), "size": Vector3(1.48, 0.48, 0.18), "color": Color("#e5dccb")})
			upper_plaster_boxes.append({"pos": Vector3(-0.35, 2.36, z_pos), "size": Vector3(1.48, 0.48, 0.18), "color": Color("#e5dccb")})
			# Sculpted heritage-green shish window sitting cleanly in the south-wall opening (y = 0.90..2.12)
			_instance_glb_batched(upper_cutaway, MOD_FACADE_WINDOW_SHISH_GLB, [Transform3D(Basis.IDENTITY, Vector3(-0.35, 1.51, z_pos + 0.06))], true, [Color("#2e5d54")])
		elif id == "bath_back":
			# Northwest rooftop bathroom north wall (full height 2.44m with high shara'a vent window!)
			var z_pos := center.y
			bath_static_plaster.append({"pos": Vector3(center.x, 1.22, z_pos), "size": Vector3(2.18, 2.44, 0.18), "color": Color("#e3dac9")})
			# Small high frosted bathroom vent window frame (شراعة) — stays visible in cutaway & full-walls!
			bath_vent_boxes.append({"pos": Vector3(center.x, 1.96, z_pos + 0.07), "size": Vector3(0.68, 0.36, 0.08), "color": Color("#2e5d54")})
			bath_vent_boxes.append({"pos": Vector3(center.x, 1.96, z_pos + 0.09), "size": Vector3(0.56, 0.24, 0.04), "color": Color("#c9d9dc")})
		elif id == "bath_left":
			# Northwest rooftop bathroom west wall (full height 2.44m)
			bath_static_plaster.append({"pos": Vector3(center.x, 1.22, center.y), "size": Vector3(0.18, 2.44, 2.18), "color": Color("#e3dac9")})
		elif id == "bath_front":
			var h := 0.42
			low_cutaway_boxes.append({"pos": Vector3(center.x, h * 0.5, center.y), "size": Vector3(2.18, h, 0.18), "color": Color("#e5dccb")})
			upper_plaster_boxes.append({"pos": Vector3(center.x, h + (2.44 - h) * 0.5, center.y), "size": Vector3(2.18, 2.44 - h, 0.18), "color": Color("#e5dccb")})
		else:
			# Right walls (home_right_back/front & bath_right_back/front): end EXACTLY at doorway jambs!
			var h := 0.42
			var z0 := float(b[1])
			var z1 := float(b[3])
			var wall_top := 2.44 if id.begins_with("bath_") else 2.60
			if id == "home_right_back" or id == "bath_right_back":
				z0 -= 0.09 # Seal cleanly into back corner
			elif id == "home_right_front" or id == "bath_right_front":
				z1 += 0.09 # Seal cleanly into front corner
			var wz := z1 - z0
			var z_mid := (z0 + z1) * 0.5
			low_cutaway_boxes.append({"pos": Vector3(center.x, h * 0.5, z_mid), "size": Vector3(0.18, h, wz), "color": Color("#e5dccb")})
			var upper_h := wall_top - h
			upper_plaster_boxes.append({"pos": Vector3(center.x, h + upper_h * 0.5, z_mid), "size": Vector3(0.18, upper_h, wz), "color": Color("#e5dccb")})

	var door_frame_mat := StandardMaterial3D.new()
	door_frame_mat.vertex_color_use_as_albedo = true
	door_frame_mat.roughness = 0.86
	_add_batched_boxes(upper_cutaway, door_frame_boxes, door_frame_mat, true)
	if not bath_vent_boxes.is_empty():
		_add_batched_boxes(parent, bath_vent_boxes, door_frame_mat, true)

	var low_plaster_mat := StandardMaterial3D.new()
	low_plaster_mat.vertex_color_use_as_albedo = true
	low_plaster_mat.albedo_texture = PLASTER_INT_TEX
	low_plaster_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	low_plaster_mat.uv1_triplanar = true
	low_plaster_mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	low_plaster_mat.roughness = 0.93
	low_cutaway_boxes.append_array(bath_static_plaster)
	_add_batched_boxes(parent, low_cutaway_boxes, low_plaster_mat, true)

	var upper_plaster_mat := StandardMaterial3D.new()
	upper_plaster_mat.vertex_color_use_as_albedo = true
	upper_plaster_mat.albedo_texture = PLASTER_EXT_TEX
	upper_plaster_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	upper_plaster_mat.uv1_triplanar = true
	upper_plaster_mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	upper_plaster_mat.roughness = 0.93
	_add_batched_boxes(upper_cutaway, upper_plaster_boxes, upper_plaster_mat, true)

	for rec in geometry.definition.data.props:
		_build_prop(parent, session, rec)

static func _build_prop(parent: Node3D, session: GameSession, record: Dictionary) -> void:
	var id := str(record.get("instance_id", record.get("id", "")))
	var g: Array = record.get("ground", [0.0, 0.0])
	var h := float(record.get("height_offset", 0.0))
	var rot_deg := float(record.get("rotation", 0.0))
	var pos := GroundSpace3D.world(Vector2(float(g[0]), float(g[1])), h)
	var def_id := ""
	if not id.is_empty() and session.items.get_item(StringName(id)) != null:
		def_id = str(session.items.get_item(StringName(id)).definition_id)
	var kind := str(record.get("kind", ""))

	if id == "bed" or def_id == "bed":
		_instance_glb(parent, BED_GLB, pos, deg_to_rad(-rot_deg))
	elif def_id == "sofa" or def_id == "kanaba" or id.begins_with("kanaba") or id.begins_with("sofa"):
		_instance_glb(parent, KANABA_GLB, pos, deg_to_rad(-rot_deg))
	elif def_id == "bucket" or id.begins_with("bucket"):
		_instance_glb(parent, BUCKET_GALV_GLB, pos, deg_to_rad(-rot_deg))
	elif id == "desk" or def_id == "desk":
		_instance_glb(parent, DESK_GLB, pos, deg_to_rad(-rot_deg))
	elif kind == "fan" or def_id == "fan" or id.begins_with("fan"):
		var fan_root := _instance_glb(parent, FAN_GLB, pos, deg_to_rad(-rot_deg))
		var blades := Node3D.new()
		blades.name = "FanBlades"
		blades.position = Vector3(0.0, 0.95, 0.085)
		fan_root.add_child(blades)
		_box(blades, Vector3.ZERO, Vector3(0.28, 0.055, 0.015), Color("#2c635f"), 0.7)
		_box(blades, Vector3.ZERO, Vector3(0.055, 0.28, 0.015), Color("#2c635f"), 0.7)
	elif def_id == "chair" or id.begins_with("home_chair") or id.begins_with("chair"):
		_instance_glb(parent, CHAIR_GLB, pos, deg_to_rad(-rot_deg))
	elif def_id == "table" or id.begins_with("table"):
		_instance_glb(parent, TABLE_GLB, pos, deg_to_rad(-rot_deg))
	elif def_id == "fridge" or id.begins_with("fridge"):
		_instance_glb(parent, FRIDGE_GLB, pos, deg_to_rad(-rot_deg))
	elif not id.is_empty():
		var s: Array = record.get("size", [0.5, 0.5, 0.6])
		_box(parent, pos + Vector3(0.0, float(s[2]) * 0.5, 0.0), Vector3(float(s[0]), float(s[2]), float(s[1])), Color("#8c6239"))

	for child in record.get("children", []):
		_build_prop(parent, session, child)
