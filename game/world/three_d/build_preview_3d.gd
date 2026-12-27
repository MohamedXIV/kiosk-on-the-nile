extends RefCounted
## Presentation-only 3D Build Mode ghost mesh preview, footprint frame,
## facing arrow, Smart Object surface-host highlight, and 0.5m placement grid (#76).
## Strictly reads authoritative BuildController, SpaceService, ItemRegistry, and GridPlacementRules.

const COUNTER_SCENE: PackedScene = preload("res://assets/three_d/kiosk/counter.glb")
const FRIDGE_SCENE: PackedScene = preload("res://assets/three_d/kiosk/fridge.glb")
const TEA_SCENE: PackedScene = preload("res://assets/three_d/kiosk/tea_station.glb")
const KEBDA_SCENE: PackedScene = preload("res://assets/three_d/kiosk/kebda_grill.glb")
const TABLE_SCENE: PackedScene = preload("res://assets/three_d/kiosk/cafe_table.glb")
const STOOL_SCENE: PackedScene = preload("res://assets/three_d/kiosk/cafe_stool.glb")
const BED_SCENE: PackedScene = preload("res://assets/three_d/kiosk/rooftop_bed.glb")
const DESK_SCENE: PackedScene = preload("res://assets/three_d/kiosk/rooftop_desk.glb")
const FAN_SCENE: PackedScene = preload("res://assets/three_d/kiosk/rooftop_fan.glb")
const HOME_CHAIR_SCENE: PackedScene = preload("res://assets/three_d/kiosk/home_chair.glb")
const CAIRO_BED_SCENE: PackedScene = preload("res://assets/three_d/modular/prop_bed_cairo.glb")
const KANABA_SCENE: PackedScene = preload("res://assets/three_d/modular/prop_kanaba.glb")
const WARDROBE_SCENE: PackedScene = preload("res://assets/three_d/modular/mod_wardrobe_cairo.glb")
const SALON_SOFA_SCENE: PackedScene = preload("res://assets/three_d/modular/mod_salon_sofa_cairo.glb")
const ARMCHAIR_SCENE: PackedScene = preload("res://assets/three_d/modular/mod_armchair_cairo.glb")
const DINING_TABLE_SCENE: PackedScene = preload("res://assets/three_d/modular/mod_dining_table_cairo.glb")
const TV_STAND_SCENE: PackedScene = preload("res://assets/three_d/modular/mod_tv_stand_crt_cairo.glb")
const KITCHEN_COUNTER_SCENE: PackedScene = preload("res://assets/three_d/modular/mod_kitchen_counter_cairo.glb")

const VALID_COLOR := Color("#42b883")
const INVALID_COLOR := Color("#e0564b")
const HOST_HIGHLIGHT_COLOR := Color("#f5c259")
const GRID_LINE_COLOR := Color(0.98, 0.95, 0.82, 0.36)

const GHOST_ALPHA := 0.54
const GHOST_EMISSION_ENERGY := 0.48
const PAD_ALPHA := 0.26
const RING_ALPHA := 0.92
const HOST_PAD_ALPHA := 0.14
const HOST_FRAME_ALPHA := 0.90
const SURFACE_PAD_ALPHA := 0.24
const SURFACE_FRAME_ALPHA := 0.90


static func build_preview(parent: Node3D, session: GameSession, location_id: StringName, floor_y: float = 0.0) -> Node3D:
	if session == null or not session.build.active or session.build.request == null:
		return null
	var request := session.build.request
	var locations: Dictionary = session.spaces.definitions().locations
	if not locations.has(str(location_id)):
		return null
	var space: Dictionary = locations[str(location_id)]
	var item := session.items.get_item(request.instance_id)
	if item == null:
		return null
	var definition: Dictionary = session.items.definition(StringName(item.definition_id))
	var rect: Rect2 = GridPlacementRules.footprint(request.snapshot(), definition, space)
	var valid: bool = session.build.last_result.ok
	var tint := VALID_COLOR if valid else INVALID_COLOR

	var base_h := floor_y
	var host_rect := Rect2()
	var has_host := false
	if request.host_id != &"":
		var host_item := session.items.get_item(request.host_id)
		if host_item != null:
			var host_def: Dictionary = session.items.definition(StringName(host_item.definition_id))
			base_h = floor_y + float(host_def.get("height", 0.96))
			var host_placement := session.spaces.placement(request.host_id)
			if not host_placement.is_empty():
				host_rect = GridPlacementRules.footprint(host_placement, host_def, space)
				has_host = true

	var root := Node3D.new()
	root.name = "BuildPreview3D"
	parent.add_child(root)

	# 1. Subtle 0.5m placement grid on the floor for spatial alignment
	create_placement_grid(root, location_id, floor_y)

	# 2. Smart Object host surface highlight (warm gold wash + crisp rim on target counter/table/desk)
	if has_host:
		var host_center := GroundSpace3D.world(host_rect.get_center(), base_h + 0.010)
		var host_sx := host_rect.size.x + 0.05
		var host_sz := host_rect.size.y + 0.05
		_add_footprint_pad(root, host_center, host_sx, host_sz, HOST_HIGHLIGHT_COLOR, HOST_PAD_ALPHA)
		_add_footprint_frame(root, host_center + Vector3(0.0, 0.006, 0.0), host_sx, host_sz, 0.038, HOST_HIGHLIGHT_COLOR, HOST_FRAME_ALPHA)

	# 3. Crisp footprint pad + border + directional facing arrow
	var center_3d := GroundSpace3D.world(rect.get_center(), base_h)
	var rot_rad := -float(request.rotation) * PI * 0.5
	_add_footprint_pad(root, center_3d + Vector3(0.0, 0.016, 0.0), rect.size.x, rect.size.y, tint, PAD_ALPHA)
	_add_footprint_frame(root, center_3d + Vector3(0.0, 0.024, 0.0), rect.size.x, rect.size.y, 0.04, tint, RING_ALPHA)
	_add_facing_chevron(root, center_3d + Vector3(0.0, 0.032, 0.0), rot_rad, minf(rect.size.x, rect.size.y), tint)

	# 4. Real 3D translucent ghost mesh of the sculpted item
	var ghost_mat := _ghost_material(tint)
	var scene := _scene_for_item(str(request.instance_id), str(item.definition_id), str(definition.get("kind", "")), location_id)
	if scene != null:
		var ghost: Node3D = scene.instantiate()
		ghost.name = "GhostMesh"
		ghost.position = center_3d + Vector3(0.0, 0.01, 0.0)
		ghost.rotation.y = rot_rad
		_apply_ghost_override(ghost, ghost_mat)
		root.add_child(ghost)
	else:
		var item_h := maxf(float(definition.get("height", 0.72)), 0.25)
		var fallback := MeshInstance3D.new()
		fallback.name = "GhostFallbackBox"
		var box := BoxMesh.new()
		box.size = Vector3(maxf(rect.size.x - 0.04, 0.16), item_h, maxf(rect.size.y - 0.04, 0.16))
		box.material = ghost_mat
		fallback.mesh = box
		fallback.position = center_3d + Vector3(0.0, item_h * 0.5 + 0.01, 0.0)
		fallback.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fallback)

	return root


static func create_decor_ghost(parent: Node3D, scene: PackedScene, radius: float, location_id: StringName, floor_y: float = 0.0, show_grid: bool = true) -> Node3D:
	var safe_r := maxf(radius, 0.12)
	var root := Node3D.new()
	root.name = "DecorGhost3D"
	if parent != null:
		parent.add_child(root)

	var grid_node: Node3D = null
	if show_grid:
		grid_node = create_placement_grid(root, location_id, floor_y)

	var mover := Node3D.new()
	mover.name = "GhostMover"
	mover.position = Vector3(0.0, floor_y, 0.0)
	root.add_child(mover)

	var ghost_mat := _ghost_material(VALID_COLOR)
	var pad_mat := _unshaded_alpha_material(VALID_COLOR, PAD_ALPHA)
	var ring_mat := _unshaded_alpha_material(VALID_COLOR, RING_ALPHA)
	var chevron_mat := _unshaded_alpha_material(VALID_COLOR.lightened(0.28), 1.0)

	# Circular footprint pad (mobile-friendly segment count)
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = safe_r
	pad_mesh.bottom_radius = safe_r
	pad_mesh.height = 0.010
	pad_mesh.radial_segments = 24
	pad_mesh.rings = 1
	pad_mesh.material = pad_mat
	var pad_node := MeshInstance3D.new()
	pad_node.name = "FootprintPad"
	pad_node.mesh = pad_mesh
	pad_node.position = Vector3(0.0, 0.014, 0.0)
	pad_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mover.add_child(pad_node)

	# Crisp circular border ring flattened onto the floor plane
	var ring_border := clampf(safe_r * 0.08, 0.032, 0.055)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = maxf(safe_r - ring_border, 0.04)
	ring_mesh.outer_radius = safe_r
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 6
	ring_mesh.material = ring_mat
	var ring_node := MeshInstance3D.new()
	ring_node.name = "FootprintRing"
	ring_node.mesh = ring_mesh
	ring_node.position = Vector3(0.0, 0.020, 0.0)
	ring_node.scale = Vector3(1.0, 0.25, 1.0)
	ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mover.add_child(ring_node)

	# Directional facing chevron aligned with +Z forward
	_add_facing_chevron_with_mat(mover, Vector3(0.0, 0.028, 0.0), 0.0, safe_r * 2.0, chevron_mat)

	# Translucent GLB preview mesh (or lightweight fallback cylinder)
	if scene != null:
		var ghost: Node3D = scene.instantiate()
		ghost.name = "GhostMesh"
		ghost.position = Vector3(0.0, 0.010, 0.0)
		_apply_ghost_override(ghost, ghost_mat)
		mover.add_child(ghost)
	else:
		var fallback := MeshInstance3D.new()
		fallback.name = "GhostFallback"
		var cyl := CylinderMesh.new()
		cyl.top_radius = maxf(safe_r * 0.82, 0.10)
		cyl.bottom_radius = maxf(safe_r * 0.82, 0.10)
		cyl.height = 0.65
		cyl.radial_segments = 16
		cyl.rings = 1
		cyl.material = ghost_mat
		fallback.mesh = cyl
		fallback.position = Vector3(0.0, 0.335, 0.0)
		fallback.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mover.add_child(fallback)

	root.set_meta("ghost_mover", mover)
	if grid_node != null:
		root.set_meta("ghost_grid", grid_node)
	root.set_meta("ghost_mat", ghost_mat)
	root.set_meta("pad_mat", pad_mat)
	root.set_meta("ring_mat", ring_mat)
	root.set_meta("chevron_mat", chevron_mat)
	root.set_meta("valid_state", true)
	root.set_meta("floor_y", floor_y)
	root.set_meta("radius", safe_r)

	return root


static func update_decor_ghost(ghost_root: Node3D, world_pos: Vector3, rot_steps: int, valid: bool) -> void:
	if ghost_root == null or not is_instance_valid(ghost_root):
		return
	var mover: Node3D = ghost_root.get_meta("ghost_mover", null)
	if mover != null and is_instance_valid(mover):
		mover.position = world_pos
		mover.rotation.y = float(rot_steps) * PI * 0.5

	if ghost_root.has_meta("valid_state") and bool(ghost_root.get_meta("valid_state")) == valid:
		return
	ghost_root.set_meta("valid_state", valid)

	var tint := VALID_COLOR if valid else INVALID_COLOR
	var ghost_mat: StandardMaterial3D = ghost_root.get_meta("ghost_mat", null)
	if ghost_mat != null:
		ghost_mat.albedo_color = Color(tint.r, tint.g, tint.b, GHOST_ALPHA)
		ghost_mat.emission = tint
	var pad_mat: StandardMaterial3D = ghost_root.get_meta("pad_mat", null)
	if pad_mat != null:
		pad_mat.albedo_color = Color(tint.r, tint.g, tint.b, PAD_ALPHA)
	var ring_mat: StandardMaterial3D = ghost_root.get_meta("ring_mat", null)
	if ring_mat != null:
		ring_mat.albedo_color = Color(tint.r, tint.g, tint.b, RING_ALPHA)
	var chevron_mat: StandardMaterial3D = ghost_root.get_meta("chevron_mat", null)
	if chevron_mat != null:
		var chev := tint.lightened(0.28)
		chevron_mat.albedo_color = Color(chev.r, chev.g, chev.b, 1.0)


static func create_placement_grid(parent: Node3D, location_id: StringName, floor_y: float = 0.0) -> Node3D:
	var min_x := -5.0
	var max_x := 7.5
	var min_z := -2.5
	var max_z := 3.0
	if location_id == &"apartments" or (location_id == &"rooftop" and floor_y < -0.5):
		min_x = -9.0
		max_x = 9.0
		min_z = -6.0
		max_z = 6.0
	elif location_id == &"rooftop":
		min_x = -3.5
		max_x = 3.5
		min_z = -2.5
		max_z = 4.5

	var step := 0.5
	var line_w := 0.024
	var y := floor_y + 0.026

	var lines: Array = []
	var x := min_x
	while x <= max_x + 0.001:
		lines.append([Vector3(x, y, (min_z + max_z) * 0.5), Vector3(line_w, 0.004, max_z - min_z)])
		x += step
	var z := min_z
	while z <= max_z + 0.001:
		lines.append([Vector3((min_x + max_x) * 0.5, y, z), Vector3(max_x - min_x, 0.004, line_w)])
		z += step

	var mat := _unshaded_alpha_material(Color(GRID_LINE_COLOR.r, GRID_LINE_COLOR.g, GRID_LINE_COLOR.b), GRID_LINE_COLOR.a)
	var node := _batch_boxes(parent, "BuildGrid05m", lines, mat)
	return node


static func create_surface_highlight(parent: Node3D, center: Vector3, size_xz: Vector2, valid: bool = true) -> Node3D:
	var sx := maxf(size_xz.x, 0.05)
	var sz := maxf(size_xz.y, 0.05)
	var tint := VALID_COLOR if valid else INVALID_COLOR
	var border := clampf(minf(sx, sz) * 0.05, 0.032, 0.075)

	var root := Node3D.new()
	root.name = "SurfaceHighlight"
	root.position = center
	if parent != null:
		parent.add_child(root)

	var pad_mat := _unshaded_alpha_material(tint, SURFACE_PAD_ALPHA)
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(sx, 0.010, sz)
	pad_mesh.material = pad_mat
	var pad_node := MeshInstance3D.new()
	pad_node.name = "HighlightPad"
	pad_node.mesh = pad_mesh
	pad_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pad_node)

	var frame_mat := _unshaded_alpha_material(tint, SURFACE_FRAME_ALPHA)
	_add_footprint_frame_with_mat(root, Vector3(0.0, 0.008, 0.0), sx, sz, border, frame_mat)

	root.set_meta("pad_mat", pad_mat)
	root.set_meta("frame_mat", frame_mat)
	root.set_meta("valid_state", valid)
	return root


static func _scene_for_item(instance_id: String, def_id: String, kind: String, location_id: StringName) -> PackedScene:
	if def_id.begins_with("counter") or instance_id.begins_with("counter_"):
		return COUNTER_SCENE
	if def_id == "fridge" or instance_id.contains("fridge"):
		return FRIDGE_SCENE
	if def_id == "tea" or def_id == "kettle" or instance_id == "tea" or kind == "kettle":
		return TEA_SCENE
	if def_id == "kebda" or def_id == "burner" or def_id == "grill" or instance_id == "kebda" or kind == "burner":
		return KEBDA_SCENE
	if def_id == "bed" or instance_id == "bed":
		return CAIRO_BED_SCENE
	if def_id == "kanaba" or instance_id.contains("kanaba"):
		return KANABA_SCENE
	if def_id == "wardrobe" or instance_id.contains("wardrobe"):
		return WARDROBE_SCENE
	if def_id == "salon_sofa" or instance_id.contains("sofa"):
		return SALON_SOFA_SCENE
	if def_id == "armchair" or instance_id.contains("armchair"):
		return ARMCHAIR_SCENE
	if def_id == "dining_table" or instance_id.contains("dining"):
		return DINING_TABLE_SCENE
	if def_id == "tv_stand" or instance_id.contains("tv"):
		return TV_STAND_SCENE
	if def_id == "kitchen_counter" or instance_id.contains("kitchen"):
		return KITCHEN_COUNTER_SCENE
	if def_id == "desk" or instance_id == "desk":
		return DESK_SCENE
	if def_id == "fan" or kind == "fan" or instance_id.begins_with("fan"):
		return FAN_SCENE
	if def_id == "table" or instance_id.begins_with("table_"):
		return TABLE_SCENE
	if def_id == "chair" or def_id == "stool" or instance_id.begins_with("chair_") or instance_id.begins_with("home_chair"):
		return HOME_CHAIR_SCENE if location_id == &"rooftop" else STOOL_SCENE
	return null


static func _ghost_material(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(tint.r, tint.g, tint.b, GHOST_ALPHA)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = GHOST_EMISSION_ENERGY
	mat.roughness = 0.46
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.render_priority = 1
	return mat


static func _unshaded_alpha_material(tint: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	return mat


static func _apply_ghost_override(node: Node, mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_apply_ghost_override(child, mat)


static func _add_footprint_pad(parent: Node3D, pos: Vector3, sx: float, sz: float, tint: Color, alpha: float = PAD_ALPHA) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(sx, 0.012, sz)
	mesh.material = _unshaded_alpha_material(tint, alpha)
	var node := MeshInstance3D.new()
	node.name = "FootprintPad"
	node.mesh = mesh
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _add_footprint_frame(parent: Node3D, center: Vector3, sx: float, sz: float, border: float, tint: Color, alpha: float) -> void:
	var mat := _unshaded_alpha_material(tint, alpha)
	_add_footprint_frame_with_mat(parent, center, sx, sz, border, mat)


static func _add_footprint_frame_with_mat(parent: Node3D, center: Vector3, sx: float, sz: float, border: float, mat: StandardMaterial3D) -> void:
	var edges := [
		[Vector3(center.x, center.y, center.z - sz * 0.5 + border * 0.5), Vector3(sx, 0.018, border)],
		[Vector3(center.x, center.y, center.z + sz * 0.5 - border * 0.5), Vector3(sx, 0.018, border)],
		[Vector3(center.x - sx * 0.5 + border * 0.5, center.y, center.z), Vector3(border, 0.018, sz)],
		[Vector3(center.x + sx * 0.5 - border * 0.5, center.y, center.z), Vector3(border, 0.018, sz)],
	]
	_batch_boxes(parent, "FootprintFrame", edges, mat)


static func _add_facing_chevron(parent: Node3D, center: Vector3, rot_rad: float, min_span: float, tint: Color) -> void:
	var mat := _unshaded_alpha_material(tint.lightened(0.28), 1.0)
	_add_facing_chevron_with_mat(parent, center, rot_rad, min_span, mat)


static func _add_facing_chevron_with_mat(parent: Node3D, center: Vector3, rot_rad: float, min_span: float, mat: StandardMaterial3D) -> Node3D:
	var arrow_root := Node3D.new()
	arrow_root.name = "FacingChevron"
	arrow_root.position = center
	arrow_root.rotation.y = rot_rad
	parent.add_child(arrow_root)

	var arm_len := clampf(min_span * 0.34, 0.14, 0.28)
	var z_off := clampf(min_span * 0.42, 0.18, 0.42)
	for side in [-1.0, 1.0]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(arm_len, 0.022, 0.045)
		mesh.material = mat
		var bar := MeshInstance3D.new()
		bar.mesh = mesh
		bar.position = Vector3(side * arm_len * 0.32, 0.0, z_off)
		bar.rotation.y = deg_to_rad(side * 38.0)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arrow_root.add_child(bar)
	return arrow_root


static func _batch_boxes(parent: Node3D, label: String, entries: Array, mat: StandardMaterial3D) -> MultiMeshInstance3D:
	if entries.is_empty():
		return null
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = mat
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(node)
	return node
