extends RefCounted
## Experimental presentation only (Corniche R2 refinement for #76).
## Reads the existing location's visual anchors; never registers obstacles,
## interaction slots, objects or game state.
const ROAD_DEPTH_M := 11.0
const WATER_DEPTH_M := 40.0
const WATER_LEVEL_M := -0.42
const PAVEMENT_SLAB_M := 1.5
const RAIL_BALUSTER_SPACING_M := 0.25
const PIER_SPACING_M := 4.5
const WATER_SEED := 7602
const PAVEMENT_SEED := 7603
const LAMP_SCENE: PackedScene = preload("res://assets/three_d/kiosk/corniche_lamp.glb")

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

	# Subdued warm Cairo limestone promenade base + batched low-contrast slab tone variation
	# (eliminates thin dark-line moire/aliasing at 640x315 nearest-filtered resolution).
	_box(parent, "PavementBase", Vector3(center, -0.11, mid), Vector3(width, 0.20, depth), Color("#7d7361"))
	_build_pavement_slabs(parent, left, river_edge, right, street_edge)

	# River retaining wall, damp waterline plinth, and warm beveled sandstone coping.
	_box(parent, "RiverRetainingFace", Vector3(center, -0.24, river_edge - 0.09), Vector3(width, 0.44, 0.18), Color("#636761"))
	_box(parent, "RiverWaterlineBand", Vector3(center, WATER_LEVEL_M + 0.04, river_edge - 0.185), Vector3(width, 0.12, 0.04), Color("#414a44"), false)
	_box(parent, "StoneCoping", Vector3(center, 0.015, river_edge + 0.03), Vector3(width, 0.11, 0.24), Color("#9c9079"))
	_box(parent, "StoneCopingLip", Vector3(center, 0.072, river_edge + 0.03), Vector3(width, 0.025, 0.28), Color("#a89c85"))

	# Weathered Cairo asphalt road, stone curb, and muted dashed lane markings.
	_box(parent, "Road", Vector3(center, -0.16, street_edge + ROAD_DEPTH_M * 0.5), Vector3(width, 0.20, ROAD_DEPTH_M), Color("#3a3f42"))
	_box(parent, "RoadGutter", Vector3(center, -0.058, street_edge + 0.18), Vector3(width, 0.008, 0.28), Color("#474a49"), false)
	_box(parent, "RoadCurb", Vector3(center, -0.015, street_edge), Vector3(width, 0.13, 0.18), Color("#787266"))

	var marks: Array = []
	for i in range(ceili(width / 4.2)):
		var x := left + 2.0 + float(i) * 4.2
		if x + 1.0 > right:
			break
		marks.append([Vector3(x, -0.056, street_edge + ROAD_DEPTH_M * 0.42), Vector3(2.0, 0.006, 0.11)])
	_batch(parent, "RoadMarkings", marks, Color("#878070"), false)

	# Layered Nile water: nearshore band, main river, deep mid-stream, and soft golden glints.
	_box(parent, "NileDeep", Vector3(center, WATER_LEVEL_M - 0.08, river_edge - WATER_DEPTH_M * 0.5), Vector3(width + 24.0, 0.12, WATER_DEPTH_M), Color("#234b58"), false)
	_box(parent, "NileMid", Vector3(center, WATER_LEVEL_M - 0.04, river_edge - 7.5), Vector3(width + 24.0, 0.08, 15.0), Color("#2b5763"), false)
	_box(parent, "NileNearshore", Vector3(center, WATER_LEVEL_M - 0.01, river_edge - 1.5), Vector3(width + 24.0, 0.04, 3.0), Color("#35646b"), false)

	var rng := RandomNumberGenerator.new()
	rng.seed = WATER_SEED
	var ripples_cool: Array = []
	var ripples_warm: Array = []
	for i in range(72):
		var x := rng.randf_range(left - 6.0, right + 6.0)
		var z := river_edge - rng.randf_range(0.55, 22.0)
		var w := rng.randf_range(0.8, 3.4)
		var d := rng.randf_range(0.08, 0.18)
		if i % 3 == 0:
			ripples_warm.append([Vector3(x, WATER_LEVEL_M + 0.012, z), Vector3(w * 0.72, 0.006, d * 0.75)])
		else:
			ripples_cool.append([Vector3(x, WATER_LEVEL_M + 0.011, z), Vector3(w, 0.006, d)])
	_batch(parent, "WaterRipplesCool", ripples_cool, Color("#3e6e78"), false)
	_batch(parent, "WaterRipplesWarm", ripples_warm, Color("#6b8c87"), false)

	# Authored rail & street lamp anchors.
	for prop in location.props:
		var kind := str(prop.get("kind", ""))
		if kind == "railing":
			_railing(parent, prop)
		elif kind == "lamp":
			var lg: Array = prop.ground
			_place_lamp(parent, "CornicheLampLeft", Vector3(float(lg[0]), 0.0, float(lg[1])))
			# Symmetric companion lamp along the promenade edge for balanced composition.
			_place_lamp(parent, "CornicheLampRight", Vector3(-float(lg[0]), 0.0, float(lg[1])))


static func _build_pavement_slabs(parent: Node3D, left: float, river_edge: float, right: float, street_edge: float) -> void:
	var rows := ceili((street_edge - river_edge) / PAVEMENT_SLAB_M)
	var cols := ceili((right - left) / PAVEMENT_SLAB_M)
	var tones: Array[Color] = [
		Color("#8b806c"),
		Color("#857a67"),
		Color("#7f7562"),
		Color("#8f8470"),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = PAVEMENT_SEED
	var entries: Array = []
	for r in range(rows):
		var z0 := river_edge + float(r) * PAVEMENT_SLAB_M
		var z1 := minf(z0 + PAVEMENT_SLAB_M, street_edge)
		var sz := maxf(z1 - z0, 0.05)
		var cz := (z0 + z1) * 0.5
		var stagger := 0.5 * PAVEMENT_SLAB_M if (r % 2 == 1) else 0.0
		for c in range(-1, cols + 1):
			var x0 := maxf(left, left + float(c) * PAVEMENT_SLAB_M + stagger)
			var x1 := minf(right, left + float(c + 1) * PAVEMENT_SLAB_M + stagger)
			if x1 - x0 < 0.15:
				continue
			var sx := maxf(x1 - x0, 0.05)
			var cx := (x0 + x1) * 0.5
			var tone := tones[rng.randi_range(0, tones.size() - 1)]
			entries.append([Vector3(cx, -0.004, cz), Vector3(sx, 0.012, sz), tone])
	if entries.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mesh.material = mat
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = entries.size()
	for i in range(entries.size()):
		var pos: Vector3 = entries[i][0]
		var dim: Vector3 = entries[i][1]
		var col: Color = entries[i][2]
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(dim), pos))
		multi.set_instance_color(i, col)
	var node := MultiMeshInstance3D.new()
	node.name = "PavementSlabs"
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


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
			# Classic Cairo corniche limestone balustrade pier every 4.5 m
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
