extends RefCounted
## Presentation-only 3D kiosk architecture & Blender GLB prop builder (#76).
## Strictly follows authoritative footprints, door states, and transforms from
## SpaceService and LocationGeometry3D; creates zero colliders or gameplay state.

const COUNTER_SCENE: PackedScene = preload("res://assets/three_d/kiosk/counter.glb")
const FRIDGE_SCENE: PackedScene = preload("res://assets/three_d/kiosk/fridge.glb")
const TEA_SCENE: PackedScene = preload("res://assets/three_d/kiosk/tea_station.glb")
const KEBDA_SCENE: PackedScene = preload("res://assets/three_d/kiosk/kebda_grill.glb")
const TABLE_SCENE: PackedScene = preload("res://assets/three_d/kiosk/cafe_table.glb")
const STOOL_SCENE: PackedScene = preload("res://assets/three_d/kiosk/cafe_stool.glb")
const DOOR_SCENE: PackedScene = preload("res://assets/three_d/kiosk/kiosk_door.glb")
const ROOF_SCENE: PackedScene = preload("res://assets/three_d/kiosk/kiosk_roof_shell.glb")
const BACK_DETAILS_SCENE: PackedScene = preload("res://assets/three_d/kiosk/kiosk_back_details.glb")

const WALL_FULL_H := 2.50
const WALL_WAINSCOT_H := 1.05
const SILL_H := 0.85
const CUTAWAY_H := 0.72
const DOOR_H := 2.12

const COL_TEAL := Color("#2e6662")
const COL_TEAL_DARK := Color("#214b49")
const COL_CREAM := Color("#cfc3a8")
const COL_WOOD_DARK := Color("#563b26")
const COL_WOOD_CAP := Color("#9c7852")
const COL_FLOOR := Color("#a18c70")
const COL_FLOOR_BORDER := Color("#78654e")


static func build_static_floor(parent: Node3D) -> void:
	# Interior terrazzo/tiled floor matching the 5 x 3 m compact kiosk footprint at (0, -0.5).
	_batch_colored(parent, "KioskFloor", [
		[Vector3(0.0, 0.004, -0.5), Vector3(5.06, 0.02, 3.06), COL_FLOOR_BORDER],
		[Vector3(0.0, 0.009, -0.5), Vector3(4.84, 0.02, 2.84), COL_FLOOR],
	], false)


static func build_cutaway_roof(parent: Node3D) -> Node3D:
	var roof_root := Node3D.new()
	roof_root.name = "KioskRoofCutaway"
	roof_root.position = Vector3(0.0, 0.0, -0.5)
	if ROOF_SCENE != null:
		var shell: Node3D = ROOF_SCENE.instantiate()
		shell.name = "KioskRoofShell"
		roof_root.add_child(shell)
	parent.add_child(roof_root)
	return roof_root


static func build_dynamic_kiosk(parent: Node3D, session: GameSession, geometry: LocationGeometry3D) -> void:
	var space: Dictionary = session.spaces.definitions().locations.kiosk
	var door_states: Dictionary = session.spaces.snapshot().door_states

	# 1. Batch all structural wall panels into ONE MultiMeshInstance3D (mobile draw-call budget).
	var wall_boxes: Array = []
	for solid in GridPlacementRules.structure_solids(space, door_states):
		var b: Array = solid.rect
		var sid := str(solid.id)
		var cx := (float(b[0]) + float(b[2])) * 0.5
		var cz := (float(b[1]) + float(b[3])) * 0.5
		var sx := float(b[2]) - float(b[0])
		var sz := float(b[3]) - float(b[1])

		if sid == "kiosk_back" or sid == "kiosk_left_back" or sid == "kiosk_left_front":
			wall_boxes.append([Vector3(cx, WALL_WAINSCOT_H * 0.5, cz), Vector3(sx, WALL_WAINSCOT_H, sz), COL_TEAL])
			wall_boxes.append([Vector3(cx, WALL_WAINSCOT_H + (WALL_FULL_H - WALL_WAINSCOT_H) * 0.5, cz), Vector3(sx, WALL_FULL_H - WALL_WAINSCOT_H, sz), COL_CREAM])
			wall_boxes.append([Vector3(cx, WALL_FULL_H - 0.05, cz), Vector3(sx + 0.03, 0.10, sz + 0.03), COL_WOOD_DARK])
		elif sid == "kiosk_service_sill":
			wall_boxes.append([Vector3(cx, SILL_H * 0.5, cz), Vector3(sx, SILL_H, sz), COL_TEAL])
			wall_boxes.append([Vector3(cx, 0.10, cz), Vector3(sx + 0.02, 0.16, sz + 0.03), COL_TEAL_DARK])
			wall_boxes.append([Vector3(cx, SILL_H + 0.025, cz), Vector3(sx + 0.04, 0.05, sz + 0.10), COL_WOOD_CAP])
		elif sid == "kiosk_door":
			continue
		else:
			wall_boxes.append([Vector3(cx, CUTAWAY_H * 0.5, cz), Vector3(sx, CUTAWAY_H, sz), COL_TEAL])
			wall_boxes.append([Vector3(cx, CUTAWAY_H + 0.02, cz), Vector3(sx + 0.02, 0.04, sz + 0.02), COL_WOOD_DARK])

	for post_pos in [Vector3(-2.5, WALL_FULL_H * 0.5, -2.0), Vector3(2.5, WALL_FULL_H * 0.5, -2.0), Vector3(-2.5, WALL_FULL_H * 0.5, 1.0)]:
		wall_boxes.append([post_pos, Vector3(0.18, WALL_FULL_H, 0.18), COL_WOOD_DARK])
	wall_boxes.append([Vector3(-2.5, DOOR_H + (WALL_FULL_H - DOOR_H) * 0.5, -0.5), Vector3(0.16, WALL_FULL_H - DOOR_H, 1.02), COL_WOOD_DARK])
	_batch_colored(parent, "KioskWallsBatch", wall_boxes, true)

	# Decorative interior back-wall shelves & snack/tea jars (high mounted, zero floor collision)
	if BACK_DETAILS_SCENE != null:
		var back_details: Node3D = BACK_DETAILS_SCENE.instantiate()
		back_details.name = "KioskBackDetails"
		back_details.position = Vector3(-0.65, 0.0, -1.90)
		parent.add_child(back_details)

	# Pivoted Blender door synced to authoritative door_states["kiosk_door"]
	if DOOR_SCENE != null:
		var door: Node3D = DOOR_SCENE.instantiate()
		door.name = "KioskDoorLeaf"
		door.position = Vector3(-2.5, 0.0, -1.0)
		var is_open := bool(door_states.get("kiosk_door", true))
		door.rotation.y = deg_to_rad(-82.0) if is_open else 0.0
		parent.add_child(door)

	# 2. Authoritative furniture & equipment props mapped to Blender GLB assets
	for prop in geometry.definition.data.props:
		_place_prop(parent, session, prop)


static func _place_prop(parent: Node3D, session: GameSession, record: Dictionary) -> void:
	var id := str(record.get("instance_id", ""))
	if id.is_empty():
		return
	var g: Array = record.ground
	var s: Array = record.get("size", [0.5, 0.5, 0.8])
	var h := float(record.get("height_offset", 0.0))
	var rot_steps := 0
	var placement := session.spaces.placement(StringName(id))
	if not placement.is_empty():
		rot_steps = int(placement.get("rotation", 0))

	var scene := _scene_for_prop(id, str(record.get("kind", "")))
	if scene != null:
		var node: Node3D = scene.instantiate()
		node.name = "Prop_" + id
		node.position = Vector3(float(g[0]), h, float(g[1]))
		node.rotation.y = -float(rot_steps) * PI * 0.5
		parent.add_child(node)
	else:
		_batch_colored(parent, "Prop_" + id, [[Vector3(float(g[0]), h + float(s[2]) * 0.5, float(g[1])), Vector3(float(s[0]), float(s[2]), float(s[1])), Color("#6e7370")]], true)

	for child in record.get("children", []):
		_place_prop(parent, session, child)


static func _scene_for_prop(id: String, kind: String) -> PackedScene:
	if id.begins_with("counter_"):
		return COUNTER_SCENE
	if id == "kiosk_fridge":
		return FRIDGE_SCENE
	if id == "tea" or kind == "kettle":
		return TEA_SCENE
	if id == "kebda" or kind == "burner":
		return KEBDA_SCENE
	if id.begins_with("table_"):
		return TABLE_SCENE
	if id.begins_with("chair_"):
		return STOOL_SCENE
	return null


static func _batch_colored(parent: Node3D, label: String, entries: Array, shadows: bool) -> void:
	if entries.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.90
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
	node.name = label
	node.multimesh = multi
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
