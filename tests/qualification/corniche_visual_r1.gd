extends RefCounted
## Experimental presentation only (Corniche R2 + Aseprite pixel textures for #76).
## Reads the existing location's visual anchors; never registers obstacles,
## interaction slots, objects or game state.
const ROAD_DEPTH_M := 11.0
const WATER_DEPTH_M := 40.0
const WATER_LEVEL_M := -0.42
const RAIL_BALUSTER_SPACING_M := 0.25
const WATER_SEED := 7602

const LAMP_SCENE: PackedScene = preload("res://assets/three_d/kiosk/corniche_lamp.glb")
const FICUS_SCENE: PackedScene = preload("res://assets/three_d/kiosk/corniche_ficus_tree.glb")
const TRASH_BIN_SCENE: PackedScene = preload("res://assets/three_d/kiosk/corniche_trash_bin.glb")
const SODA_CRATE_SCENE: PackedScene = preload("res://assets/three_d/kiosk/soda_crate.glb")
const BENCH_SCENE: PackedScene = preload("res://assets/three_d/kiosk/corniche_bench.glb")
const TEX_PAVEMENT: Texture2D = preload("res://assets/three_d/textures/pavement_limestone.png")
const TEX_ASPHALT: Texture2D = preload("res://assets/three_d/textures/asphalt_road.png")
const NILE_SHADER: Shader = preload("res://assets/shaders/nile_water.gdshader")


static func build(parent: Node3D, location: Dictionary) -> void:
	var pavement: Array = location.floor.pavement
	var left := float(pavement[0])
	var river_edge := float(pavement[1])
	var right := float(pavement[2])
	var street_edge := float(pavement[3])
	var width := right - left
	var depth := street_edge - river_edge
	var center := (left + right) * 0.5
	var mid := (river_edge + street_edge) * 0.5

	# Aseprite-textured warm Cairo limestone promenade (single draw call, world triplanar nearest).
	_textured_box(parent, "Pavement", Vector3(center, -0.10, mid), Vector3(width, 0.20, depth), TEX_PAVEMENT, 0.25, Color.WHITE, false)

	# River retaining wall, damp waterline plinth, and warm beveled sandstone coping.
	_box(parent, "RiverRetainingFace", Vector3(center, -0.24, river_edge - 0.09), Vector3(width, 0.44, 0.18), Color("#636761"))
	_box(parent, "RiverWaterlineBand", Vector3(center, WATER_LEVEL_M + 0.04, river_edge - 0.185), Vector3(width, 0.12, 0.04), Color("#414a44"), false)
	_box(parent, "StoneCoping", Vector3(center, 0.015, river_edge + 0.03), Vector3(width, 0.11, 0.24), Color("#9c9079"))
	_box(parent, "StoneCopingLip", Vector3(center, 0.072, river_edge + 0.03), Vector3(width, 0.025, 0.28), Color("#a89c85"))

	# Aseprite-textured Cairo asphalt road, stone curb, and muted dashed lane markings.
	_textured_box(parent, "Road", Vector3(center, -0.16, street_edge + ROAD_DEPTH_M * 0.5), Vector3(width, 0.20, ROAD_DEPTH_M), TEX_ASPHALT, 0.25, Color.WHITE, false)
	_box(parent, "RoadGutter", Vector3(center, -0.058, street_edge + 0.18), Vector3(width, 0.008, 0.28), Color("#474a49"), false)
	_box(parent, "RoadCurb", Vector3(center, -0.015, street_edge), Vector3(width, 0.13, 0.18), Color("#787266"))

	var marks: Array = []
	for i in range(ceili(width / 4.2)):
		var x := left + 2.0 + float(i) * 4.2
		if x + 1.0 > right:
			break
		marks.append([Vector3(x, -0.056, street_edge + ROAD_DEPTH_M * 0.42), Vector3(2.0, 0.006, 0.11)])
	_batch(parent, "RoadMarkings", marks, Color("#878070"), false)

	# Stylized live Nile river surface (single draw call GL Compatibility spatial shader).
	var lamp_x := 7.5
	for prop in location.props:
		if str(prop.get("kind", "")) == "lamp":
			lamp_x = absf(float(prop.ground[0]))
			break
	_nile_water(parent, center, river_edge, width + 24.0, lamp_x)

	# Authored rail & street lamp anchors.
	for prop in location.props:
		var kind := str(prop.get("kind", ""))
		if kind == "railing":
			_railing(parent, prop)
		elif kind == "lamp":
			var lg: Array = prop.ground
			_place_lamp(parent, "CornicheLampLeft", Vector3(float(lg[0]), 0.0, float(lg[1])))
			_place_lamp(parent, "CornicheLampRight", Vector3(-float(lg[0]), 0.0, float(lg[1])))

	# Presentation-only early-2000s Cairo corniche life micro-props (zero collision, clear of all walkways).
	_place_scene(parent, FICUS_SCENE, "CornicheFicusLeft", Vector3(-9.8, 0.0, river_edge + 0.90), deg_to_rad(14.0))
	_place_scene(parent, FICUS_SCENE, "CornicheFicusRight", Vector3(9.6, 0.0, river_edge + 0.90), deg_to_rad(-22.0))
	_place_scene(parent, BENCH_SCENE, "CornicheBenchLeft", Vector3(-5.85, 0.0, river_edge + 0.72), PI)
	_place_scene(parent, TRASH_BIN_SCENE, "CornicheTrashBinRight", Vector3(6.65, 0.0, river_edge + 0.52), 0.0)
	_place_scene(parent, SODA_CRATE_SCENE, "KioskSodaCrateBottom", Vector3(2.84, 0.0, -1.45), deg_to_rad(4.0))
	_place_scene(parent, SODA_CRATE_SCENE, "KioskSodaCrateTop", Vector3(2.85, 0.28, -1.44), deg_to_rad(-11.0))


static func _railing(parent: Node3D, prop: Dictionary) -> void:
	var center := float(prop.ground[0])
	var z := float(prop.ground[1])
	var length := float(prop.length)
	var height := float(prop.height)
	var spacing := float(prop.spacing)
	var start := center - length * 0.5
	var end := center + length * 0.5
	var iron := Color("#26383a")
	var stone := Color("#968a73")

	_box(parent, "RailTop", Vector3(center, height, z), Vector3(length, 0.065, 0.085), iron)
	_box(parent, "RailMid", Vector3(center, height - 0.14, z), Vector3(length, 0.028, 0.040), iron)
	_box(parent, "RailLower", Vector3(center, 0.20, z), Vector3(length, 0.035, 0.045), iron)

	var posts: Array = []
	var piers: Array = []
	for i in range(ceili(length / spacing) + 1):
		var x := minf(start + float(i) * spacing, end)
		if i % 3 == 0:
			piers.append([Vector3(x, (height + 0.08) * 0.5, z), Vector3(0.24, height + 0.08, 0.24)])
			piers.append([Vector3(x, height + 0.10, z), Vector3(0.30, 0.06, 0.30)])
		else:
			posts.append([Vector3(x, height * 0.5, z), Vector3(0.070, height, 0.070)])
			posts.append([Vector3(x, height + 0.025, z), Vector3(0.100, 0.048, 0.100)])
	_batch(parent, "RailPosts", posts, iron, true)
	_batch(parent, "RailStonePiers", piers, stone, true)

	var bars: Array = []
	for i in range(1, ceili(length / RAIL_BALUSTER_SPACING_M)):
		var x := start + float(i) * RAIL_BALUSTER_SPACING_M
		if absf(x - start - roundf((x - start) / spacing) * spacing) < 0.14:
			continue
		bars.append([Vector3(x, (height + 0.16) * 0.5, z), Vector3(0.024, height - 0.22, 0.024)])
	_batch(parent, "RailBalusters", bars, iron, true)


static func _place_scene(parent: Node3D, scene: PackedScene, label: String, pos: Vector3, yaw_rad: float = 0.0) -> void:
	if scene == null:
		return
	var node: Node3D = scene.instantiate()
	node.name = label
	node.position = pos
	node.rotation.y = yaw_rad
	parent.add_child(node)


static func _place_lamp(parent: Node3D, label: String, pos: Vector3) -> void:
	if LAMP_SCENE == null:
		return
	var lamp: Node3D = LAMP_SCENE.instantiate()
	lamp.name = label
	lamp.position = pos
	parent.add_child(lamp)


static func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.94
	return mat


static func _textured_material(tex: Texture2D, scale: float, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.roughness = 0.94
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	return mat


static func _textured_box(parent: Node3D, label: String, position: Vector3, dimensions: Vector3, tex: Texture2D, scale: float, tint: Color, shadows: bool = true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = _textured_material(tex, scale, tint)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = position
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _box(parent: Node3D, label: String, position: Vector3, dimensions: Vector3, color: Color, shadows: bool = true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = _material(color)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = position
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _batch(parent: Node3D, label: String, entries: Array, color: Color, shadows: bool) -> void:
	if entries.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = _material(color)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = entries.size()
	for i in range(entries.size()):
		var position: Vector3 = entries[i][0]
		var dimensions: Vector3 = entries[i][1]
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(dimensions), position))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func _nile_water(parent: Node3D, center_x: float, river_edge: float, span_x: float, lamp_x: float) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(span_x, WATER_DEPTH_M)
	mesh.subdivide_width = 1
	mesh.subdivide_depth = 1
	var mat := ShaderMaterial.new()
	mat.shader = NILE_SHADER
	mat.set_shader_parameter("river_edge_z", river_edge)
	mat.set_shader_parameter("lamp_x_left", -lamp_x)
	mat.set_shader_parameter("lamp_x_right", lamp_x)
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = "NileWaterSurface"
	node.mesh = mesh
	node.position = Vector3(center_x, WATER_LEVEL_M, river_edge - WATER_DEPTH_M * 0.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
