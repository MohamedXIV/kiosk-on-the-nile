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


static func build_preview(parent: Node3D, session: GameSession, location_id: StringName) -> Node3D:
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

	var base_h := 0.0
	var host_rect := Rect2()
	var has_host := false
	if request.host_id != &"":
		var host_item := session.items.get_item(request.host_id)
		if host_item != null:
			var host_def: Dictionary = session.items.definition(StringName(host_item.definition_id))
			base_h = float(host_def.get("height", 0.96))
			var host_placement := session.spaces.placement(request.host_id)
			if not host_placement.is_empty():
				host_rect = GridPlacementRules.footprint(host_placement, host_def, space)
				has_host = true

	var root := Node3D.new()
	root.name = "BuildPreview3D"
	parent.add_child(root)

	# 1. Subtle 0.5m placement grid on the floor for spatial alignment
	_build_placement_grid(root, location_id)

	# 2. Smart Object host surface highlight (warm gold rim on target counter/table/desk)
	if has_host:
		var host_center := GroundSpace3D.world(host_rect.get_center(), base_h + 0.012)
		_add_footprint_frame(root, host_center, host_rect.size.x + 0.04, host_rect.size.y + 0.04, 0.035, HOST_HIGHLIGHT_COLOR, 0.85)

	# 3. Crisp footprint pad + border + directional facing arrow
	var center_3d := GroundSpace3D.world(rect.get_center(), base_h)
	var rot_rad := -float(request.rotation) * PI * 0.5
	_add_footprint_pad(root, center_3d + Vector3(0.0, 0.016, 0.0), rect.size.x, rect.size.y, tint)
	_add_footprint_frame(root, center_3d + Vector3(0.0, 0.024, 0.0), rect.size.x, rect.size.y, 0.04, tint, 0.92)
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
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.56)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 0.42
	mat.roughness = 0.55
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	return mat


static func _apply_ghost_override(node: Node, mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_apply_ghost_override(child, mat)


static func _add_footprint_pad(parent: Node3D, pos: Vector3, sx: float, sz: float, tint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(sx, 0.012, sz)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.28)
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = "FootprintPad"
	node.mesh = mesh
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _add_footprint_frame(parent: Node3D, center: Vector3, sx: float, sz: float, border: float, tint: Color, alpha: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(tint.r, tint.g, tint.b, alpha)

	var edges := [
		[Vector3(center.x, center.y, center.z - sz * 0.5 + border * 0.5), Vector3(sx, 0.018, border)],
		[Vector3(center.x, center.y, center.z + sz * 0.5 - border * 0.5), Vector3(sx, 0.018, border)],
		[Vector3(center.x - sx * 0.5 + border * 0.5, center.y, center.z), Vector3(border, 0.018, sz)],
		[Vector3(center.x + sx * 0.5 - border * 0.5, center.y, center.z), Vector3(border, 0.018, sz)],
	]
	_batch_boxes(parent, "FootprintFrame", edges, mat)


static func _add_facing_chevron(parent: Node3D, center: Vector3, rot_rad: float, min_span: float, tint: Color) -> void:
	var arrow_root := Node3D.new()
	arrow_root.name = "FacingChevron"
	arrow_root.position = center
	arrow_root.rotation.y = rot_rad
	parent.add_child(arrow_root)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint.lightened(0.28)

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


static func _build_placement_grid(parent: Node3D, location_id: StringName) -> void:
	var min_x := -3.5 if location_id == &"rooftop" else -5.0
	var max_x := 3.5 if location_id == &"rooftop" else 7.5
	var min_z := -2.5 if location_id == &"rooftop" else -2.5
	var max_z := 4.5 if location_id == &"rooftop" else 3.0
	var step := 0.5
	var line_w := 0.024
	var y := 0.026

	var lines: Array = []
	var x := min_x
	while x <= max_x + 0.001:
		lines.append([Vector3(x, y, (min_z + max_z) * 0.5), Vector3(line_w, 0.004, max_z - min_z)])
		x += step
	var z := min_z
	while z <= max_z + 0.001:
		lines.append([Vector3((min_x + max_x) * 0.5, y, z), Vector3(max_x - min_x, 0.004, line_w)])
		z += step

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = GRID_LINE_COLOR
	_batch_boxes(parent, "BuildGrid05m", lines, mat)


static func _batch_boxes(parent: Node3D, label: String, entries: Array, mat: StandardMaterial3D) -> void:
	if entries.is_empty():
		return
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
	parent.add_child(node)
