extends RefCounted
## Presentation-only 3D kiosk architecture, Aseprite pixel textures & Blender GLB props (#76).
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

const TEX_FLOOR: Texture2D = preload("res://assets/three_d/textures/kiosk_floor_tiles.png")
const TEX_WALL_TEAL: Texture2D = preload("res://assets/three_d/textures/kiosk_wall_teal.png")
const TEX_WALL_PLASTER: Texture2D = preload("res://assets/three_d/textures/kiosk_wall_plaster.png")
const TEX_SIGN_AR: Texture2D = preload("res://assets/three_d/textures/kiosk_sign_ar.png")

const WALL_FULL_H := 2.50
const WALL_WAINSCOT_H := 1.05
const SILL_H := 0.85
const CUTAWAY_H := 0.72
const DOOR_H := 2.12

const COL_TEAL_DARK := Color("#214b49")
const COL_WOOD_DARK := Color("#563b26")
const COL_WOOD_CAP := Color("#9c7852")
const COL_FLOOR_BORDER := Color("#78654e")

const KIOSK_PAINT_PALETTES := {
	&"classic_green":   {"label": "أخضر نيلي",    "wainscot": Color(1.0, 1.0, 1.0), "plaster": Color(1.0, 1.0, 1.0), "swatch": Color("#2a6f67")},
	&"nile_blue":       {"label": "أزرق بحري",    "wainscot": Color("#7fb4e8"),       "plaster": Color("#edf4fa"),       "swatch": Color("#386c9e")},
	&"cairo_ochre":     {"label": "أوكر قاهري",   "wainscot": Color("#e8b874"),       "plaster": Color("#faf0d8"),       "swatch": Color("#c88e42")},
	&"warm_walnut":     {"label": "خشب جوز",      "wainscot": Color("#c9966e"),       "plaster": Color("#f5eadb"),       "swatch": Color("#7c4e2e")},
	&"vintage_crimson": {"label": "نبيتي عتيق",   "wainscot": Color("#e0887e"),       "plaster": Color("#faece6"),       "swatch": Color("#993832")},
}


static func apply_kiosk_paint(kiosk_props: Node3D, paint_id: StringName) -> void:
	if not is_instance_valid(kiosk_props):
		return
	var pal: Dictionary = KIOSK_PAINT_PALETTES.get(paint_id, KIOSK_PAINT_PALETTES[&"classic_green"])
	var teal_node := kiosk_props.get_node_or_null("KioskWallsTeal")
	if teal_node is MultiMeshInstance3D and teal_node.multimesh != null and teal_node.multimesh.mesh != null:
		var m: Material = teal_node.multimesh.mesh.surface_get_material(0)
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color = pal.wainscot
	var plaster_node := kiosk_props.get_node_or_null("KioskWallsPlaster")
	if plaster_node is MultiMeshInstance3D and plaster_node.multimesh != null and plaster_node.multimesh.mesh != null:
		var m2: Material = plaster_node.multimesh.mesh.surface_get_material(0)
		if m2 is StandardMaterial3D:
			(m2 as StandardMaterial3D).albedo_color = pal.plaster


static func build_static_floor(parent: Node3D) -> void:
	# Interior Egyptian terrazzo/balat checkerboard floor (Aseprite pixel texture).
	# Keep clear vertical separation above Corniche pavement (y=0.0) and pull inside wall centerlines.
	_batch_colored(parent, "KioskFloorBorder", [
		[Vector3(0.0, 0.008, -0.5), Vector3(4.96, 0.016, 2.96), COL_FLOOR_BORDER],
	], false)
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(4.78, 0.016, 2.78)
	floor_mesh.material = _textured_material(TEX_FLOOR, 0.5)
	var floor_node := MeshInstance3D.new()
	floor_node.name = "KioskFloorTiles"
	floor_node.mesh = floor_mesh
	floor_node.position = Vector3(0.0, 0.020, -0.5)
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(floor_node)


static func build_cutaway_roof(parent: Node3D) -> Node3D:
	var roof_root := Node3D.new()
	roof_root.name = "KioskRoofCutaway"
	roof_root.position = Vector3(0.0, 0.0, -0.5)
	if ROOF_SCENE != null:
		var shell: Node3D = ROOF_SCENE.instantiate()
		shell.name = "KioskRoofShell"
		roof_root.add_child(shell)
	# Crisp Aseprite pixel-art Arabic signboard ("كشك النيل") mounted flush on front fascia.
	var sign_mesh := QuadMesh.new()
	sign_mesh.size = Vector2(3.16, 0.40)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_texture = TEX_SIGN_AR
	sign_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign_mat.roughness = 0.85
	sign_mesh.material = sign_mat
	var sign_node := MeshInstance3D.new()
	sign_node.name = "KioskSignArabic"
	sign_node.mesh = sign_mesh
	sign_node.position = Vector3(0.0, 2.81, 1.715)
	sign_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign_node.set_meta(&"no_shadow_only", true)
	roof_root.add_child(sign_node)
	parent.add_child(roof_root)
	return roof_root


static func _trim_size(sx: float, sz: float, thick_pad: float, len_inset: float) -> Vector2:
	# Expand trim only perpendicular to the wall so adjacent segments never overlap at joints.
	if sx >= sz:
		return Vector2(maxf(0.01, sx - len_inset), sz + thick_pad)
	return Vector2(sx + thick_pad, maxf(0.01, sz - len_inset))


static func build_dynamic_kiosk(parent: Node3D, session: GameSession, geometry: LocationGeometry3D) -> void:
	var space: Dictionary = session.spaces.definitions().locations.kiosk
	var door_states: Dictionary = session.spaces.snapshot().door_states

	# 1. Batch walls by Aseprite texture material (teal paneling, warm plaster, timber trim).
	# Corner posts sit at (±2.50, -2.00/+1.00) with size 0.22 (inner faces at ±2.39, -1.89, +0.89).
	# Clamp every wall segment strictly between post faces / neighbor faces to eliminate coplanar Z-fighting.
	var teal_boxes: Array = []
	var plaster_boxes: Array = []
	var trim_boxes: Array = []
	var plaster_top := WALL_FULL_H - 0.10
	var plaster_h := plaster_top - WALL_WAINSCOT_H

	for solid in GridPlacementRules.structure_solids(space, door_states):
		var b: Array = solid.rect
		var sid := str(solid.id)
		var x0 := float(b[0])
		var z0 := float(b[1])
		var x1 := float(b[2])
		var z1 := float(b[3])

		match sid:
			"kiosk_back":
				x0 = maxf(x0, -2.39)
				x1 = minf(x1, 2.39)
			"kiosk_left_back":
				z0 = maxf(z0, -1.89)
				z1 = minf(z1, -1.01)
			"kiosk_left_front":
				z0 = maxf(z0, 0.01)
				z1 = minf(z1, 0.89)
			"kiosk_right":
				z0 = maxf(z0, -1.89)
				z1 = minf(z1, 0.89)
			"kiosk_front_left":
				x0 = maxf(x0, -2.39)
				x1 = minf(x1, -2.05)
			"kiosk_service_sill":
				x0 = maxf(x0, -2.03)
				x1 = minf(x1, 1.95)
			"kiosk_front_right":
				x0 = maxf(x0, 1.97)
				x1 = minf(x1, 2.39)
			"kiosk_door":
				continue

		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var sx := x1 - x0
		var sz := z1 - z0
		if sx <= 0.01 or sz <= 0.01:
			continue

		if sid == "kiosk_back" or sid == "kiosk_left_back" or sid == "kiosk_left_front":
			teal_boxes.append([Vector3(cx, WALL_WAINSCOT_H * 0.5, cz), Vector3(sx, WALL_WAINSCOT_H, sz)])
			plaster_boxes.append([Vector3(cx, WALL_WAINSCOT_H + plaster_h * 0.5, cz), Vector3(sx, plaster_h, sz)])
			var rail_xz := _trim_size(sx, sz, 0.05, 0.004)
			trim_boxes.append([Vector3(cx, WALL_WAINSCOT_H, cz), Vector3(rail_xz.x, 0.055, rail_xz.y), COL_WOOD_DARK])
			var fascia_xz := _trim_size(sx, sz, 0.05, 0.0)
			trim_boxes.append([Vector3(cx, WALL_FULL_H - 0.05, cz), Vector3(fascia_xz.x, 0.10, fascia_xz.y), COL_WOOD_DARK])
		elif sid == "kiosk_service_sill":
			teal_boxes.append([Vector3(cx, SILL_H * 0.5, cz), Vector3(sx, SILL_H, sz)])
			trim_boxes.append([Vector3(cx, 0.09, cz), Vector3(maxf(0.01, sx - 0.004), 0.16, sz + 0.055), COL_TEAL_DARK])
			trim_boxes.append([Vector3(cx, SILL_H + 0.025, cz), Vector3(sx, 0.05, sz + 0.10), COL_WOOD_CAP])
		else:
			teal_boxes.append([Vector3(cx, CUTAWAY_H * 0.5, cz), Vector3(sx, CUTAWAY_H, sz)])
			var cap_xz := _trim_size(sx, sz, 0.04, 0.004)
			trim_boxes.append([Vector3(cx, CUTAWAY_H + 0.02, cz), Vector3(cap_xz.x, 0.04, cap_xz.y), COL_WOOD_DARK])
			# Invisible upper wall shadow caster so outdoor sun never cheats through the cutaway wall!
			var upper_h := WALL_FULL_H - CUTAWAY_H
			var sh_mesh := BoxMesh.new()
			sh_mesh.size = Vector3(sx, upper_h, sz)
			var sh_node := MeshInstance3D.new()
			sh_node.name = "CutawayWallShadow_" + sid
			sh_node.mesh = sh_mesh
			sh_node.position = Vector3(cx, CUTAWAY_H + upper_h * 0.5, cz)
			sh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			parent.add_child(sh_node)

	# 4 proud corner posts (strictly thicker & taller than walls/trim so zero coplanar joints).
	var full_post_h := WALL_FULL_H + 0.03
	for post_pos in [
		Vector3(-2.50, full_post_h * 0.5, -2.00),
		Vector3(2.50, full_post_h * 0.5, -2.00),
		Vector3(-2.50, full_post_h * 0.5, 1.00),
	]:
		trim_boxes.append([post_pos, Vector3(0.22, full_post_h, 0.22), COL_WOOD_DARK])
	var cutaway_post_h := CUTAWAY_H + 0.06
	trim_boxes.append([Vector3(2.50, cutaway_post_h * 0.5, 1.00), Vector3(0.22, cutaway_post_h, 0.22), COL_WOOD_DARK])

	# Door header & matching top fascia beam cleanly between left_back (z=-1.01) and left_front (z=0.01).
	var header_h := plaster_top - DOOR_H
	trim_boxes.append([Vector3(-2.50, DOOR_H + header_h * 0.5, -0.50), Vector3(0.11, header_h, 0.98), COL_WOOD_DARK])
	trim_boxes.append([Vector3(-2.50, WALL_FULL_H - 0.05, -0.50), Vector3(0.13, 0.10, 1.00), COL_WOOD_DARK])

	_batch_textured(parent, "KioskWallsTeal", teal_boxes, TEX_WALL_TEAL, 0.25, true)
	_batch_textured(parent, "KioskWallsPlaster", plaster_boxes, TEX_WALL_PLASTER, 0.25, true)
	_batch_colored(parent, "KioskWallsTrim", trim_boxes, true)

	if BACK_DETAILS_SCENE != null:
		var back_details: Node3D = BACK_DETAILS_SCENE.instantiate()
		back_details.name = "KioskBackDetails"
		back_details.position = Vector3(-0.65, 0.0, -1.90)
		parent.add_child(back_details)

	if DOOR_SCENE != null:
		var door: Node3D = DOOR_SCENE.instantiate()
		door.name = "KioskDoorLeaf"
		door.position = Vector3(-2.50, 0.03, -1.00)
		var is_open := bool(door_states.get("kiosk_door", true))
		door.rotation.y = deg_to_rad(-82.0) if is_open else 0.0
		parent.add_child(door)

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
		if scene == TABLE_SCENE or scene == STOOL_SCENE:
			_set_double_sided_shadows(node)
		parent.add_child(node)
	else:
		_batch_colored(parent, "Prop_" + id, [[Vector3(float(g[0]), h + float(s[2]) * 0.5, float(g[1])), Vector3(float(s[0]), float(s[2]), float(s[1])), Color("#6e7370")]], true)

	for child in record.get("children", []):
		_place_prop(parent, session, child)


static func _set_double_sided_shadows(root_node: Node) -> void:
	if root_node is MeshInstance3D:
		(root_node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for c in root_node.get_children():
		_set_double_sided_shadows(c)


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


static func _textured_material(tex: Texture2D, scale: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.90
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	return mat


static func _batch_textured(parent: Node3D, label: String, entries: Array, tex: Texture2D, scale: float, shadows: bool) -> void:
	if entries.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = _textured_material(tex, scale)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = entries.size()
	for i in range(entries.size()):
		var pos: Vector3 = entries[i][0]
		var dim: Vector3 = entries[i][1]
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(dim), pos))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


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
