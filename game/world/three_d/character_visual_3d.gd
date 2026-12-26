class_name CharacterVisual3D
extends Node3D
## Reusable 3D Humanoid Character Controller & VRoid/GLB Adapter (#75).
## Supports:
##   1. Drop-in optimized VRoid Studio / Blender humanoid .glb files from:
##        res://assets/three_d/characters/<profile_id>.glb (e.g. player.glb, visitor_a.glb)
##   2. Stylized articulated 16-bone Cairo humanoid fallback rig (with real Skeleton3D)
##      when no external .glb is dropped in yet.
##   3. Universal procedural humanoid animation clips (idle, walk, sit, drink, carry)
##      that drive ANY Skeleton3D with standard Godot Humanoid or VRoid bone names.
##   4. RightHand BoneAttachment3D for held tea glass / snack props.
##   5. InteriorGIProbes3D lighting tinting compatible with GL Compatibility mobile budget.

const CHARACTER_DIR := "res://assets/three_d/characters/"

const PROFILES := {
	&"player": {
		"height": 1.72,
		"skin": Color("#c6926c"),
		"hair": Color("#231c18"),
		"shirt": Color("#dfd7be"),
		"pants": Color("#344352"),
		"shoes": Color("#3b281c"),
		"glb": "player.glb",
	},
	&"visitor_a": {
		"height": 1.70,
		"skin": Color("#bc8762"),
		"hair": Color("#1d1815"),
		"shirt": Color("#3b6e75"),
		"pants": Color("#3c3d42"),
		"shoes": Color("#2e221b"),
		"glb": "visitor_a.glb",
	},
	&"visitor_b": {
		"height": 1.65,
		"skin": Color("#cf9e79"),
		"hair": Color("#332419"),
		"shirt": Color("#a95542"),
		"pants": Color("#2f3e4e"),
		"shoes": Color("#3a271c"),
		"glb": "visitor_b.glb",
	},
	&"visitor_c": {
		"height": 1.74,
		"skin": Color("#b27d58"),
		"hair": Color("#27211d"),
		"shirt": Color("#6d7c58"),
		"pants": Color("#4a3e33"),
		"shoes": Color("#2a2019"),
		"glb": "visitor_c.glb",
	},
}

const BONE_ALIASES := {
	&"Hips": ["Hips", "J_Bip_C_Hips", "hips", "mixamorig:Hips"],
	&"Spine": ["Spine", "J_Bip_C_Spine", "spine", "mixamorig:Spine"],
	&"Chest": ["Chest", "UpperChest", "J_Bip_C_Chest", "chest", "mixamorig:Spine1"],
	&"Head": ["Head", "J_Bip_C_Head", "head", "mixamorig:Head"],
	&"LeftUpperArm": ["LeftUpperArm", "J_Bip_L_UpperArm", "leftUpperArm", "mixamorig:LeftArm"],
	&"LeftLowerArm": ["LeftLowerArm", "J_Bip_L_LowerArm", "leftLowerArm", "mixamorig:LeftForeArm"],
	&"RightUpperArm": ["RightUpperArm", "J_Bip_R_UpperArm", "rightUpperArm", "mixamorig:RightArm"],
	&"RightLowerArm": ["RightLowerArm", "J_Bip_R_LowerArm", "rightLowerArm", "mixamorig:RightForeArm"],
	&"RightHand": ["RightHand", "J_Bip_R_Hand", "rightHand", "mixamorig:RightHand", "hand_r"],
	&"LeftUpperLeg": ["LeftUpperLeg", "J_Bip_L_UpperLeg", "leftUpperLeg", "mixamorig:LeftUpLeg"],
	&"LeftLowerLeg": ["LeftLowerLeg", "J_Bip_L_LowerLeg", "leftLowerLeg", "mixamorig:LeftLeg"],
	&"RightUpperLeg": ["RightUpperLeg", "J_Bip_R_UpperLeg", "rightUpperLeg", "mixamorig:RightUpLeg"],
	&"RightLowerLeg": ["RightLowerLeg", "J_Bip_R_LowerLeg", "rightLowerLeg", "mixamorig:RightLeg"],
}

const SALMA_WARDROBE_TINTS: Array[Color] = [
	Color("#e2b0b8"), # Dusty Rose
	Color("#a6bda3"), # Sage Olive
	Color("#f3e6cf"), # Warm Cream
	Color("#a4c6db"), # Sky Pastel
	Color("#d89b82"), # Warm Terracotta
	Color("#bfb1d4"), # Soft Lavender
]

const MONA_WARDROBE_TINTS: Array[Color] = [
	Color("#ffffff"), # Original Light Blue
	Color("#ede2ce"), # Warm Sand
	Color("#d2e4d8"), # Soft Mint
	Color("#e6cbd0"), # Muted Rose
	Color("#cfd8e3"), # Cool Slate
	Color("#efd6c5"), # Sunset Peach
]

const DINA_WARDROBE_TINTS: Array[Color] = [
	Color("#f4efe4"), # Crisp Ivory
	Color("#9aa882"), # Warm Olive
	Color("#a85860"), # Burgundy
	Color("#7d98b3"), # Slate Blue
	Color("#cfa363"), # Ochre
	Color("#70747d"), # Soft Charcoal
]

const NOUR_WARDROBE_TINTS: Array[Color] = [
	Color("#83b5ad"), # Sage Teal
	Color("#dbb15e"), # Warm Mustard
	Color("#cf8872"), # Dusty Terracotta
	Color("#bfb0d6"), # Soft Lavender
	Color("#f2e8d5"), # Cream
	Color("#7998bd"), # Denim Blue
]

const PASSER_CLOTH_TINTS: Array[Color] = [
	Color("#4f6d63"), # Cairo Teal
	Color("#3b4f6b"), # Corniche Navy
	Color("#7c443c"), # Brick Burgundy
	Color("#8b7352"), # Desert Ochre
	Color("#5c6352"), # Olive Khaki
	Color("#545863"), # Charcoal Slate
	Color("#9c7a62"), # Warm Terracotta
	Color("#c8bda8"), # Linen Sand
]

const PASSER_SKIN_TINTS: Array[Color] = [
	Color("#f6e4d6"), # Fair Warm
	Color("#e6c7ae"), # Light Wheat
	Color("#d6ae8e"), # Medium Wheat
	Color("#c49674"), # Warm Olive
	Color("#b0805e"), # Sun-Tanned
]

const PASSER_HAIR_TINTS: Array[Color] = [
	Color("#24201d"), # Rich Black
	Color("#362b24"), # Dark Espresso
	Color("#4a382c"), # Deep Brown
	Color("#2c2927"), # Charcoal Black
]

var profile_id: StringName = &"player"
var uses_external_glb: bool = false
var current_clip: StringName = &"idle"
var holding_cup: bool = false
var _last_probe_tint: Color = Color.WHITE

var _skeleton: Skeleton3D
var _bone_map: Dictionary = {} # canonical StringName -> int bone_idx
var _rest_rot: Dictionary = {} # bone_idx -> Quaternion
var _rest_pos: Dictionary = {} # bone_idx -> Vector3
var _is_tpose_arms: bool = false
var _hand_attach: BoneAttachment3D
var _cup_prop: Node3D
var _tint_materials: Array[Dictionary] = [] # [{mat: StandardMaterial3D, base: Color}]
var _anim_t: float = 0.0
var _last_world_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false


func setup(p_id: StringName = &"player", variant_seed: int = 0) -> void:
	profile_id = p_id
	var spec := _profile_for(p_id)
	var direct_glb := CHARACTER_DIR + str(p_id) + ".glb"
	var profile_glb := CHARACTER_DIR + str(spec.glb)
	var fallback_pilot := CHARACTER_DIR + "pilot.glb"
	var fallback_passer := CHARACTER_DIR + "passer.glb"
	var load_path := ""
	if ResourceLoader.exists(direct_glb):
		load_path = direct_glb
	elif ResourceLoader.exists(profile_glb):
		load_path = profile_glb
	elif p_id == &"player" and ResourceLoader.exists(fallback_pilot):
		load_path = fallback_pilot
	elif p_id != &"player" and ResourceLoader.exists(fallback_passer):
		load_path = fallback_passer

	if not load_path.is_empty():
		var res := load(load_path)
		if res is PackedScene:
			var inst: Node3D = (res as PackedScene).instantiate()
			inst.name = "VRoidModel"
			add_child(inst)
			uses_external_glb = true
			_prepare_external_model(inst)
			_skeleton = _find_skeleton(inst)

	if _skeleton == null:
		uses_external_glb = false
		_build_articulated_fallback(spec)

	_index_bones()
	_mount_right_hand_cup()
	apply_appearance_variation(variant_seed)


func _profile_for(p_id: StringName) -> Dictionary:
	if PROFILES.has(p_id):
		return PROFILES[p_id]
	var hash_idx := absi(str(p_id).hash()) % 3
	var keys := [&"visitor_a", &"visitor_b", &"visitor_c"]
	return PROFILES[keys[hash_idx]]


func _find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for c in root_node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


func _classify_material_slot(mat_name: String) -> StringName:
	var upper := mat_name.to_upper()
	if upper.contains("_CLOTH") or upper.contains("TOPS") or upper.contains("BOTTOMS") or upper.contains("ONEPIECE") or upper.contains("SHOE"):
		return &"cloth"
	if upper.contains("_SKIN"):
		return &"skin"
	if upper.contains("_HAIR"):
		return &"hair"
	return &"other"


func _prepare_external_model(root_node: Node) -> void:
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var lname := mi.name.to_lower()
			if lname.contains("face") or lname.contains("hair"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat is StandardMaterial3D:
						var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						dup.roughness = maxf(dup.roughness, 0.88)
						mi.set_surface_override_material(s, dup)
						var slot := _classify_material_slot(mat.resource_name)
						_tint_materials.append({"mat": dup, "base": dup.albedo_color, "slot": slot, "tint": Color.WHITE})
		for c in n.get_children():
			stack.append(c)


func _build_articulated_fallback(spec: Dictionary) -> void:
	var scale_h := float(spec.height) / 1.72
	_skeleton = Skeleton3D.new()
	_skeleton.name = "HumanoidSkeleton"
	_skeleton.scale = Vector3(scale_h, scale_h, scale_h)
	add_child(_skeleton)

	# Build clean 13-bone humanoid hierarchy (origin y=0 at soles, +Z forward)
	var b_hips := _add_bone("Hips", -1, Vector3(0.0, 0.88, 0.0))
	var b_spine := _add_bone("Spine", b_hips, Vector3(0.0, 0.14, 0.0))
	var b_chest := _add_bone("Chest", b_spine, Vector3(0.0, 0.24, 0.0))
	var b_head := _add_bone("Head", b_chest, Vector3(0.0, 0.22, 0.0))

	var b_lua := _add_bone("LeftUpperArm", b_chest, Vector3(-0.23, 0.14, 0.0))
	var b_lla := _add_bone("LeftLowerArm", b_lua, Vector3(0.0, -0.26, 0.0))
	var b_rua := _add_bone("RightUpperArm", b_chest, Vector3(0.23, 0.14, 0.0))
	var b_rla := _add_bone("RightLowerArm", b_rua, Vector3(0.0, -0.26, 0.0))
	var _b_rh := _add_bone("RightHand", b_rla, Vector3(0.0, -0.22, 0.0))

	var b_lul := _add_bone("LeftUpperLeg", b_hips, Vector3(-0.10, -0.04, 0.0))
	var b_lll := _add_bone("LeftLowerLeg", b_lul, Vector3(0.0, -0.42, 0.0))
	var b_rul := _add_bone("RightUpperLeg", b_hips, Vector3(0.10, -0.04, 0.0))
	var b_rll := _add_bone("RightLowerLeg", b_rul, Vector3(0.0, -0.42, 0.0))

	var skin_mat := _make_mat(spec.skin)
	var hair_mat := _make_mat(spec.hair)
	var shirt_mat := _make_mat(spec.shirt)
	var pants_mat := _make_mat(spec.pants)
	var shoes_mat := _make_mat(spec.shoes)

	# Attach stylized articulated body parts to their respective bones (PSX-friendly low draw count!)
	_attach_part("Hips", Vector3(0, 0.0, 0), Vector3(0.32, 0.16, 0.20), pants_mat)
	_attach_part("Spine", Vector3(0, 0.10, 0), Vector3(0.34, 0.24, 0.21), shirt_mat)
	_attach_part("Chest", Vector3(0, 0.08, 0), Vector3(0.38, 0.24, 0.22), shirt_mat)

	# Head + Hair cap + subtle Cairo nose/chin silhouette
	var head_att := _make_bone_attach("Head")
	_add_mesh_box(head_att, Vector3(0, 0.12, 0), Vector3(0.21, 0.24, 0.21), skin_mat)
	_add_mesh_box(head_att, Vector3(0, 0.22, -0.015), Vector3(0.23, 0.10, 0.23), hair_mat)
	_add_mesh_box(head_att, Vector3(0, 0.14, -0.095), Vector3(0.22, 0.18, 0.06), hair_mat)

	# Arms
	_attach_part("LeftUpperArm", Vector3(0, -0.13, 0), Vector3(0.11, 0.26, 0.11), shirt_mat)
	_attach_part("LeftLowerArm", Vector3(0, -0.12, 0), Vector3(0.09, 0.24, 0.09), skin_mat)
	_attach_part("RightUpperArm", Vector3(0, -0.13, 0), Vector3(0.11, 0.26, 0.11), shirt_mat)
	_attach_part("RightLowerArm", Vector3(0, -0.12, 0), Vector3(0.09, 0.24, 0.09), skin_mat)

	# Legs & Shoes
	_attach_part("LeftUpperLeg", Vector3(0, -0.20, 0), Vector3(0.13, 0.42, 0.14), pants_mat)
	var ll_att := _make_bone_attach("LeftLowerLeg")
	_add_mesh_box(ll_att, Vector3(0, -0.18, 0), Vector3(0.11, 0.36, 0.12), pants_mat)
	_add_mesh_box(ll_att, Vector3(0, -0.39, 0.03), Vector3(0.11, 0.08, 0.20), shoes_mat)

	_attach_part("RightUpperLeg", Vector3(0, -0.20, 0), Vector3(0.13, 0.42, 0.14), pants_mat)
	var rl_att := _make_bone_attach("RightLowerLeg")
	_add_mesh_box(rl_att, Vector3(0, -0.18, 0), Vector3(0.11, 0.36, 0.12), pants_mat)
	_add_mesh_box(rl_att, Vector3(0, -0.39, 0.03), Vector3(0.11, 0.08, 0.20), shoes_mat)


func _add_bone(bname: String, parent_idx: int, rest_origin: Vector3) -> int:
	var idx := _skeleton.add_bone(bname)
	if parent_idx >= 0:
		_skeleton.set_bone_parent(idx, parent_idx)
	_skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, rest_origin))
	_skeleton.set_bone_pose_position(idx, rest_origin)
	return idx


func _make_bone_attach(bname: String) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.name = "Attach_" + bname
	att.bone_name = bname
	_skeleton.add_child(att)
	return att


func _attach_part(bname: String, offset: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var att := _make_bone_attach(bname)
	_add_mesh_box(att, offset, sz, mat)


func _add_mesh_box(parent: Node3D, offset: Vector3, sz: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	box.material = mat
	mi.mesh = box
	mi.position = offset
	parent.add_child(mi)
	return mi


func _make_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.92
	_tint_materials.append({"mat": mat, "base": col, "slot": &"other", "tint": Color.WHITE})
	return mat


func _index_bones() -> void:
	_bone_map.clear()
	_rest_rot.clear()
	_rest_pos.clear()
	if _skeleton == null:
		return
	for canonical in BONE_ALIASES.keys():
		var aliases: Array = BONE_ALIASES[canonical]
		for alias in aliases:
			var idx := _skeleton.find_bone(str(alias))
			if idx >= 0:
				_bone_map[canonical] = idx
				var rest := _skeleton.get_bone_rest(idx)
				_rest_rot[idx] = rest.basis.get_rotation_quaternion()
				_rest_pos[idx] = rest.origin
				break
	_is_tpose_arms = false
	if _bone_map.has(&"LeftLowerArm"):
		var lla_rest: Vector3 = _rest_pos.get(_bone_map[&"LeftLowerArm"], Vector3.ZERO)
		_is_tpose_arms = absf(lla_rest.x) > absf(lla_rest.y) * 1.25


func _mount_right_hand_cup() -> void:
	if _skeleton == null or not _bone_map.has(&"RightHand"):
		return
	var rh_idx: int = _bone_map[&"RightHand"]
	_hand_attach = BoneAttachment3D.new()
	_hand_attach.name = "RightHandPropSlot"
	_hand_attach.bone_name = _skeleton.get_bone_name(rh_idx)
	_skeleton.add_child(_hand_attach)

	# Stylized Egyptian glass tea cup (كوباية شاي خمسينة)
	_cup_prop = Node3D.new()
	_cup_prop.name = "HeldTeaCup"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.036
	cyl.bottom_radius = 0.030
	cyl.height = 0.095
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#b86b28")
	mat.roughness = 0.35
	cyl.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = Vector3(0.0, -0.02, 0.04)
	_cup_prop.add_child(mi)
	_cup_prop.visible = false
	_hand_attach.add_child(_cup_prop)


func set_holding_cup(active: bool) -> void:
	holding_cup = active
	if is_instance_valid(_cup_prop):
		_cup_prop.visible = active


func get_mapped_bone_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _bone_map.keys():
		out.append(k)
	return out


func update_animation(delta: float, is_moving: bool, is_seated: bool, is_drinking: bool = false, is_carrying: bool = false) -> void:
	_anim_t += delta
	var next_clip: StringName = &"idle"
	if is_seated:
		next_clip = &"drink" if is_drinking else &"sit"
	elif is_moving:
		next_clip = &"carry" if is_carrying else &"walk"
	elif is_carrying:
		next_clip = &"carry"
	current_clip = next_clip
	set_holding_cup(is_drinking or is_carrying)
	apply_clip_pose(current_clip, _anim_t)


func update_from_world_motion(delta: float, world_pos: Vector3, is_seated: bool, is_drinking: bool = false, is_carrying: bool = false) -> void:
	var speed := 0.0
	if _has_last_pos and delta > 0.0001:
		speed = Vector2(world_pos.x - _last_world_pos.x, world_pos.z - _last_world_pos.z).length() / delta
	_last_world_pos = world_pos
	_has_last_pos = true
	update_animation(delta, speed > 0.12, is_seated, is_drinking, is_carrying)


func apply_clip_pose(clip: StringName, t: float) -> void:
	if _skeleton == null:
		return
	var sway := sin(t * 2.1)
	var stride := sin(t * 7.5)
	var stride_opp := sin(t * 7.5 + PI)

	# Default neutral rest pose
	_pose_bone(&"Hips", Vector3.ZERO, Vector3.ZERO)
	_pose_bone(&"Spine", Vector3(sway * 0.02, 0.0, 0.0))
	_pose_bone(&"Chest", Vector3(0.0, sway * 0.02, 0.0))
	_pose_bone(&"Head", Vector3(sin(t * 1.3) * 0.03, sin(t * 0.9) * 0.05, 0.0))
	_pose_bone(&"LeftUpperArm", Vector3(0.0, 0.0, 0.06))
	_pose_bone(&"LeftLowerArm", Vector3(-0.08, 0.0, 0.0))
	_pose_bone(&"RightUpperArm", Vector3(0.0, 0.0, -0.06))
	_pose_bone(&"RightLowerArm", Vector3(-0.08, 0.0, 0.0))
	_pose_bone(&"LeftUpperLeg", Vector3.ZERO)
	_pose_bone(&"LeftLowerLeg", Vector3.ZERO)
	_pose_bone(&"RightUpperLeg", Vector3.ZERO)
	_pose_bone(&"RightLowerLeg", Vector3.ZERO)

	if clip == &"walk" or clip == &"carry":
		var bob := absf(stride) * 0.035
		_pose_bone(&"Hips", Vector3(0.0, stride * 0.06, 0.0), Vector3(0.0, bob, 0.0))
		_pose_bone(&"Spine", Vector3(0.05, -stride * 0.06, 0.0))
		_pose_bone(&"LeftUpperLeg", Vector3(stride * 0.52, 0.0, 0.0))
		_pose_bone(&"LeftLowerLeg", Vector3(maxf(0.0, -stride) * 0.55, 0.0, 0.0))
		_pose_bone(&"RightUpperLeg", Vector3(stride_opp * 0.52, 0.0, 0.0))
		_pose_bone(&"RightLowerLeg", Vector3(maxf(0.0, -stride_opp) * 0.55, 0.0, 0.0))
		_pose_bone(&"LeftUpperArm", Vector3(stride_opp * 0.38, 0.0, 0.06))
		_pose_bone(&"LeftLowerArm", Vector3(-0.22, 0.0, 0.0))
		if clip == &"carry":
			_pose_bone(&"RightUpperArm", Vector3(-0.55, -0.15, -0.05))
			_pose_bone(&"RightLowerArm", Vector3(-0.95, 0.0, 0.0))
		else:
			_pose_bone(&"RightUpperArm", Vector3(stride * 0.38, 0.0, -0.06))
			_pose_bone(&"RightLowerArm", Vector3(-0.22, 0.0, 0.0))
	elif clip == &"sit" or clip == &"drink":
		_pose_bone(&"Hips", Vector3.ZERO, Vector3(0.0, -0.34, 0.0))
		_pose_bone(&"LeftUpperLeg", Vector3(-1.42, 0.0, 0.04))
		_pose_bone(&"LeftLowerLeg", Vector3(1.42, 0.0, 0.0))
		_pose_bone(&"RightUpperLeg", Vector3(-1.42, 0.0, -0.04))
		_pose_bone(&"RightLowerLeg", Vector3(1.42, 0.0, 0.0))
		_pose_bone(&"LeftUpperArm", Vector3(-0.35, 0.0, 0.12))
		_pose_bone(&"LeftLowerArm", Vector3(-0.55, 0.0, 0.0))
		if clip == &"drink":
			var sip := clampf((sin(t * 1.8) + 0.3) * 0.8, 0.0, 1.0)
			_pose_bone(&"RightUpperArm", Vector3(lerpf(-0.45, -1.15, sip), lerpf(0.0, -0.28, sip), -0.08))
			_pose_bone(&"RightLowerArm", Vector3(lerpf(-0.65, -1.35, sip), 0.0, 0.0))
			_pose_bone(&"Head", Vector3(lerpf(0.0, -0.16, sip), 0.0, 0.0))
		else:
			_pose_bone(&"RightUpperArm", Vector3(-0.35, 0.0, -0.12))
			_pose_bone(&"RightLowerArm", Vector3(-0.55, 0.0, 0.0))


func _pose_bone(canonical: StringName, euler_rad: Vector3, pos_offset: Vector3 = Vector3.ZERO) -> void:
	if not _bone_map.has(canonical):
		return
	var idx: int = _bone_map[canonical]
	var base_q: Quaternion = _rest_rot.get(idx, Quaternion.IDENTITY)
	var delta_q: Quaternion
	if _is_tpose_arms and canonical == &"LeftUpperArm":
		# Lower T-pose (+X) arm down to natural side hang, then apply forward/back swing around X
		delta_q = Quaternion(Vector3.RIGHT, euler_rad.x) * Quaternion(Vector3.UP, euler_rad.y) * Quaternion(Vector3.BACK, -1.32 + euler_rad.z)
	elif _is_tpose_arms and canonical == &"RightUpperArm":
		# Lower T-pose (-X) arm down to natural side hang, then apply forward/back swing around X
		delta_q = Quaternion(Vector3.RIGHT, euler_rad.x) * Quaternion(Vector3.UP, euler_rad.y) * Quaternion(Vector3.BACK, 1.32 + euler_rad.z)
	elif _is_tpose_arms and canonical == &"LeftLowerArm":
		# Bend elbow forward (+Z) from +X rest axis using Y rotation
		delta_q = Quaternion(Vector3.UP, euler_rad.x) * Quaternion(Vector3.RIGHT, euler_rad.y)
	elif _is_tpose_arms and canonical == &"RightLowerArm":
		# Bend elbow forward (+Z) from -X rest axis using inverted Y rotation
		delta_q = Quaternion(Vector3.UP, -euler_rad.x) * Quaternion(Vector3.RIGHT, euler_rad.y)
	else:
		delta_q = Quaternion.from_euler(euler_rad)
	_skeleton.set_bone_pose_rotation(idx, base_q * delta_q)
	if pos_offset != Vector3.ZERO:
		var base_p: Vector3 = _rest_pos.get(idx, Vector3.ZERO)
		_skeleton.set_bone_pose_position(idx, base_p + pos_offset)


func set_wardrobe_tint(cloth_tint: Color, skin_tint: Color = Color.WHITE, hair_tint: Color = Color.WHITE) -> void:
	for rec in _tint_materials:
		var slot: StringName = rec.get("slot", &"other")
		if slot == &"cloth":
			rec["tint"] = cloth_tint
		elif slot == &"skin":
			rec["tint"] = skin_tint
		elif slot == &"hair":
			rec["tint"] = hair_tint
	apply_probe_tint(_last_probe_tint)


func apply_appearance_variation(seed_val: int = 0) -> void:
	if not uses_external_glb:
		return
	var h := absi((str(profile_id) + ":" + str(seed_val)).hash())
	if profile_id == &"salma":
		var idx := absi(seed_val) % SALMA_WARDROBE_TINTS.size()
		set_wardrobe_tint(SALMA_WARDROBE_TINTS[idx])
	elif profile_id == &"mona":
		var idx := absi(seed_val) % MONA_WARDROBE_TINTS.size()
		set_wardrobe_tint(MONA_WARDROBE_TINTS[idx])
	elif profile_id == &"dina":
		var idx := absi(seed_val) % DINA_WARDROBE_TINTS.size()
		set_wardrobe_tint(DINA_WARDROBE_TINTS[idx])
	elif profile_id == &"nour":
		var idx := absi(seed_val) % NOUR_WARDROBE_TINTS.size()
		set_wardrobe_tint(NOUR_WARDROBE_TINTS[idx])
	elif profile_id == &"passer" or not ResourceLoader.exists(CHARACTER_DIR + str(profile_id) + ".glb"):
		var cloth_col := PASSER_CLOTH_TINTS[h % PASSER_CLOTH_TINTS.size()]
		var skin_col := PASSER_SKIN_TINTS[(h / 7) % PASSER_SKIN_TINTS.size()]
		var hair_col := PASSER_HAIR_TINTS[(h / 31) % PASSER_HAIR_TINTS.size()]
		set_wardrobe_tint(cloth_col, skin_col, hair_col)


func apply_probe_tint(probe_tint: Color) -> void:
	_last_probe_tint = probe_tint
	for rec in _tint_materials:
		var mat: StandardMaterial3D = rec.mat
		if is_instance_valid(mat):
			var w_tint: Color = rec.get("tint", Color.WHITE)
			mat.albedo_color = (rec.base as Color) * w_tint * probe_tint
