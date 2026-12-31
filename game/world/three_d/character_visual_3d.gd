class_name CharacterVisual3D
extends Node3D
## Reusable 3D Humanoid Character Controller & VRoid/GLB Adapter (#75).
## Supports:
##   1. Drop-in optimized VRoid Studio / Blender humanoid .glb files from:
##        res://assets/three_d/characters/<profile_id>.glb (e.g. player.glb, salma.glb)
##   2. Shared retargeted Mixamo Humanoid AnimationLibrary (idle, walk, sit, talk, phone, sleep)
##      with velocity-synced playback_speed (zero foot sliding) and smooth crossfade blending.
##   3. Godot 4.7 SkeletonModifier3D procedural/IK overlay (Head Look-At, Right-arm Carry/Hold,
##      Seated Drink/Sip, and Pick/Interact reach pulse) layered cleanly on top of Mixamo clips.
##   4. Distance-synced articulated procedural fallback if external library or GLB is absent.
##   5. RightHand BoneAttachment3D for held tea glass / snack props & InteriorGIProbes3D tinting.

const CHARACTER_DIR := "res://assets/three_d/characters/"
const MIXAMO_LIB_PATH := "res://assets/three_d/animations/humanoid_mixamo.glb"
const MIXAMO_METRICS_PATH := "res://assets/three_d/animations/clip_metrics.json"
const ProceduralModifier = preload("res://game/world/three_d/character_procedural_modifier_3d.gd")

const FEMALE_PROFILES := [&"nadia", &"salma", &"mona", &"dina", &"nour", &"visitor_b"]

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
	&"Neck": ["Neck", "J_Bip_C_Neck", "neck", "mixamorig:Neck"],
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
	Color("#f0ebe1"), # Crisp Ivory
	Color("#9cb096"), # Warm Olive
	Color("#c98a92"), # Cairo Burgundy
	Color("#9eb2c7"), # Slate Blue
	Color("#d9ba8c"), # Desert Ochre
	Color("#a3a6ad"), # Soft Charcoal
]

const NOUR_WARDROBE_TINTS: Array[Color] = [
	Color("#9ebbb6"), # Sage Teal
	Color("#dfc28b"), # Warm Mustard
	Color("#d49b87"), # Dusty Terracotta
	Color("#beb2cf"), # Soft Lavender
	Color("#efe6d5"), # Warm Cream
	Color("#9db2cc"), # Denim Blue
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

## Deterministic 1-to-1 link between generic Corniche passer 3D wardrobe recoloring
## and the 4 dedicated 2D portraits (passer, passer_02, passer_03, passer_04).
const PASSER_VARIANTS: Array[Dictionary] = [
	{
		"portrait_id": "passer",
		"cloth": Color("#5f838a"), # Slate-teal tee & off-white open shirt
		"skin": Color("#e6c7ae"),  # Light warm wheat
		"hair": Color("#3a2b22"),  # Warm dark brown
	},
	{
		"portrait_id": "passer_02",
		"cloth": Color("#a34a3a"), # Terracotta rust-red polo
		"skin": Color("#c89874"),  # Warm olive wheat
		"hair": Color("#24201d"),  # Rich black
	},
	{
		"portrait_id": "passer_03",
		"cloth": Color("#364d6b"), # Dusty navy/denim button shirt
		"skin": Color("#ebd0ba"),  # Fair warm wheat
		"hair": Color("#3d2c20"),  # Medium-dark brown
	},
	{
		"portrait_id": "passer_04",
		"cloth": Color("#b88940"), # Warm mustard-ochre crewneck tee
		"skin": Color("#bc8c66"),  # Sun-tanned olive
		"hair": Color("#36312d"),  # Charcoal brown w/ silver temples
	},
]

static var _cached_mixamo_lib: AnimationLibrary = null
static var _cached_mixamo_metrics: Dictionary = {}
static var _cached_mixamo_ref_hips_y: float = 0.0
static var _mixamo_load_attempted: bool = false

var profile_id: StringName = &"player"
var portrait_variant_id: String = ""
var loaded_glb_path: String = ""
var uses_external_glb: bool = false
var uses_mixamo_animations: bool = false
var current_clip: StringName = &"idle"
var holding_cup: bool = false
var last_ground_speed: float = 0.0
var last_playback_speed: float = 1.0

var _variant_seed: int = 0
var _phase_desync: float = 0.0
var _is_female_visual: bool = false
var _registered_visit_id: String = ""

var _last_probe_tint: Color = Color.WHITE
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _proc_modifier: CharacterProceduralModifier3D
var _external_root: Node3D
var _mesh_instances: Array[MeshInstance3D] = []
var _bone_map: Dictionary = {} # canonical StringName -> int bone_idx
var _rest_rot: Dictionary = {} # bone_idx -> Quaternion
var _rest_pos: Dictionary = {} # bone_idx -> Vector3
var _is_tpose_arms: bool = false
var _hand_attach: BoneAttachment3D
var _cup_prop: Node3D
var _tint_materials: Array[Dictionary] = [] # [{mat, base, slot, tint}]
var _anim_t: float = 0.0
var _walk_distance_phase: float = 0.0
var _smoothed_speed: float = 0.0
var _walk_blend: float = 0.0
var _last_world_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false
var _active_mixamo_anim: StringName = &""
var _last_speech_key: String = ""
var _talk_gesture_active: bool = false
var _talk_variant_counter: int = 0


func setup(p_id: StringName = &"player", variant_seed: int = 0) -> void:
	profile_id = p_id
	portrait_variant_id = str(p_id)
	_variant_seed = variant_seed
	var seed_hash := absi((str(p_id) + ":" + str(variant_seed)).hash())
	_phase_desync = 0.0 if p_id == &"player" else (float(seed_hash % 1000) / 1000.0)
	var spec := _profile_for(p_id)
	var direct_glb := CHARACTER_DIR + str(p_id) + ".glb"
	var profile_glb := CHARACTER_DIR + str(spec.glb)
	var fallback_pilot := CHARACTER_DIR + "pilot.glb"
	var fallback_passer := CHARACTER_DIR + "passer.glb"
	var load_path := ""
	_is_female_visual = p_id in FEMALE_PROFILES
	var is_generic_passer := (p_id == &"passer" or (p_id != &"player" and not ResourceLoader.exists(direct_glb) and not ResourceLoader.exists(profile_glb)))
	if load_path.is_empty():
		if ResourceLoader.exists(direct_glb):
			load_path = direct_glb
		elif ResourceLoader.exists(profile_glb):
			load_path = profile_glb
		elif p_id == &"player" and ResourceLoader.exists(fallback_pilot):
			load_path = fallback_pilot
		elif p_id != &"player" and ResourceLoader.exists(fallback_passer):
			load_path = fallback_passer

	loaded_glb_path = load_path
	if not load_path.is_empty():
		var res := load(load_path)
		if res is PackedScene:
			var inst: Node3D = (res as PackedScene).instantiate()
			inst.name = "VRoidModel"
			if is_generic_passer:
				var h_var := 0.95 + (float((seed_hash / 19) % 11) / 100.0) # 0.95..1.05 natural height variation
				inst.scale = Vector3.ONE * h_var
			add_child(inst)
			_external_root = inst
			uses_external_glb = true
			_prepare_external_model(inst)
			_skeleton = _find_skeleton(inst)

	if _skeleton == null:
		uses_external_glb = false
		_build_articulated_fallback(spec)

	_index_bones()
	_mount_right_hand_cup()
	_mount_mixamo_and_modifier()
	apply_appearance_variation(variant_seed)
	if name.begins_with("CharVisual_") and not portrait_variant_id.is_empty():
		_registered_visit_id = name.substr("CharVisual_".length())
		NotebookView.register_actor_portrait_variant(_registered_visit_id, portrait_variant_id)


func _exit_tree() -> void:
	if not _registered_visit_id.is_empty():
		NotebookView.unregister_actor_portrait_variant(_registered_visit_id)
		_registered_visit_id = ""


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


func _find_anim_player(root_node: Node) -> AnimationPlayer:
	if root_node is AnimationPlayer:
		return root_node as AnimationPlayer
	for c in root_node.get_children():
		var found := _find_anim_player(c)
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
	_mesh_instances.clear()
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			_mesh_instances.append(mi)
			var lname := mi.name.to_lower()
			if lname.contains("face") or lname.contains("hair"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat is StandardMaterial3D:
						var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						# Enforce real lit shading (never VRoid KHR_materials_unlit / unshaded)
						dup.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
						dup.emission_enabled = false
						dup.disable_ambient_light = false
						dup.disable_receive_shadows = false
						dup.metallic = 0.0
						dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						dup.roughness = maxf(dup.roughness, 0.88)
						mi.set_surface_override_material(s, dup)
						var slot := _classify_material_slot(mat.resource_name)
						_tint_materials.append({"mat": dup, "base": dup.albedo_color, "slot": slot, "tint": Color.WHITE})
		for c in n.get_children():
			stack.append(c)


func apply_graphics_lod_bias(tier: String) -> void:
	var bias := 1.0
	if tier == "mobile_low":
		bias = 0.65
	elif tier == "desktop_high":
		bias = 1.35
	for mi in _mesh_instances:
		if is_instance_valid(mi):
			mi.lod_bias = bias


func get_local_bounds_y() -> Dictionary:
	var min_y := 1e9
	var max_y := -1e9
	var root_inv := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for mi in _mesh_instances:
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var aabb := mi.get_aabb()
		var xf := (root_inv * mi.global_transform) if is_inside_tree() else mi.transform
		for ix in [0, 1]:
			for iy in [0, 1]:
				for iz in [0, 1]:
					var p := xf * Vector3(
						aabb.position.x + ix * aabb.size.x,
						aabb.position.y + iy * aabb.size.y,
						aabb.position.z + iz * aabb.size.z
					)
					min_y = minf(min_y, p.y)
					max_y = maxf(max_y, p.y)
	if min_y > max_y:
		return {"min_y": 0.0, "max_y": 1.72, "height": 1.72}
	return {"min_y": min_y, "max_y": max_y, "height": max_y - min_y}


static func _ensure_shared_mixamo_library() -> void:
	if _mixamo_load_attempted:
		return
	_mixamo_load_attempted = true
	if FileAccess.file_exists(MIXAMO_METRICS_PATH):
		var f := FileAccess.open(MIXAMO_METRICS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_cached_mixamo_metrics = parsed
	if not ResourceLoader.exists(MIXAMO_LIB_PATH):
		return
	var res := load(MIXAMO_LIB_PATH)
	if not (res is PackedScene):
		return
	var inst: Node = (res as PackedScene).instantiate()
	var src_ap: AnimationPlayer = null
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			src_ap = n as AnimationPlayer
			break
		for c in n.get_children():
			stack.append(c)
	if src_ap != null:
		var lib := AnimationLibrary.new()
		var clips_meta: Dictionary = _cached_mixamo_metrics.get("clips", {})
		for anim_name in src_ap.get_animation_list():
			var src_anim := src_ap.get_animation(anim_name)
			if src_anim == null:
				continue
			var clean := src_anim.duplicate(true) as Animation
			var meta: Dictionary = clips_meta.get(str(anim_name), {})
			var is_oneshot_talk := str(anim_name) in ["talk", "talk_alt", "talk_b", "sit_talk", "sit_talk_alt"]
			if is_oneshot_talk:
				clean.loop_mode = Animation.LOOP_NONE
			elif bool(meta.get("loop", true)):
				clean.loop_mode = Animation.LOOP_LINEAR
			# Retarget every humanoid bone track path (whether "Skeleton3D:Bone" or "Armature/Root/.../Bone") to ".:<BoneName>"
			# and strip non-humanoid secondary hair/cloth tracks so AnimationMixer has zero unresolved-track warnings.
			var keep_bones := {
				"Hips": true, "Spine": true, "Chest": true, "UpperChest": true, "Neck": true, "Head": true,
				"LeftShoulder": true, "LeftUpperArm": true, "LeftLowerArm": true, "LeftHand": true,
				"RightShoulder": true, "RightUpperArm": true, "RightLowerArm": true, "RightHand": true,
				"LeftUpperLeg": true, "LeftLowerLeg": true, "LeftFoot": true, "LeftToes": true,
				"RightUpperLeg": true, "RightLowerLeg": true, "RightFoot": true, "RightToes": true,
			}
			for t in range(clean.get_track_count() - 1, -1, -1):
				var p := str(clean.track_get_path(t))
				var bname := ""
				var colon := p.rfind(":")
				if colon >= 0:
					bname = p.substr(colon + 1)
				else:
					var slash := p.rfind("/")
					bname = p.substr(slash + 1) if slash >= 0 else p
				if not keep_bones.has(bname):
					clean.remove_track(t)
					continue
				# Keep position track ONLY on Hips (root vertical bob/sit height); rotations on all humanoid bones
				if clean.track_get_type(t) == Animation.TYPE_POSITION_3D and bname != "Hips":
					clean.remove_track(t)
					continue
				if clean.track_get_type(t) == Animation.TYPE_SCALE_3D:
					clean.remove_track(t)
					continue
				if clean.track_get_type(t) == Animation.TYPE_POSITION_3D and bname == "Hips" and str(anim_name) == "idle_male" and clean.track_get_key_count(t) > 0:
					var k0: Variant = clean.track_get_key_value(t, 0)
					if k0 is Vector3 and (k0 as Vector3).y > 0.35:
						_cached_mixamo_ref_hips_y = (k0 as Vector3).y
				clean.track_set_path(t, NodePath(".:" + bname))
			lib.add_animation(StringName(anim_name), clean)
		if not lib.get_animation_list().is_empty():
			_cached_mixamo_lib = lib
	inst.free()


func _mount_mixamo_and_modifier() -> void:
	if _skeleton == null:
		return
	# Mount SkeletonModifier3D procedural/IK overlay on the Skeleton3D
	_proc_modifier = ProceduralModifier.new()
	_proc_modifier.name = "ProceduralIKModifier"
	_proc_modifier.bone_map = _bone_map
	_proc_modifier.rest_rot = _rest_rot
	_proc_modifier.rest_pos = _rest_pos
	_proc_modifier.is_tpose_arms = _is_tpose_arms
	_skeleton.add_child(_proc_modifier)

	# Mount shared Mixamo AnimationPlayer with native Godot 4.7 Root Motion on external VRoid skeletons
	uses_mixamo_animations = false
	if uses_external_glb:
		_ensure_shared_mixamo_library()
		if _cached_mixamo_lib != null:
			_anim_player = AnimationPlayer.new()
			_anim_player.name = "MixamoAnimPlayer"
			_skeleton.add_child(_anim_player)
			_anim_player.root_node = NodePath("..")
			_anim_player.add_animation_library(&"", _cached_mixamo_lib)
			uses_mixamo_animations = true
			_proc_modifier.uses_mixamo = true
			_proc_modifier.mixamo_ref_hips_y = _cached_mixamo_ref_hips_y
			_play_mixamo_clip(_resolve_mixamo_clip_name(&"idle"), 0.0, 1.0)


func _is_female_profile() -> bool:
	return _is_female_visual or (profile_id in FEMALE_PROFILES)


func _archetype_cadence() -> float:
	if profile_id in [&"amgad", &"hassan", &"nadia"]:
		return 0.92
	if profile_id in [&"dina", &"youssef", &"salma"]:
		return 1.04
	return 1.0


func _resolve_mixamo_clip_name(clip: StringName) -> StringName:
	var fem := _is_female_profile()
	var h := absi((str(profile_id) + ":" + str(_variant_seed)).hash())
	match clip:
		&"jog":
			return &"jog_female" if fem else &"jog_male"
		&"walk", &"carry":
			if fem:
				if profile_id in [&"salma", &"dina"] or (profile_id == &"passer" and (h % 3) == 0):
					return &"walk_stylish"
				return &"walk_female"
			return &"walk_male"
		&"sit":
			var sits: Array[StringName] = [&"sit_idle", &"sit_alt", &"sit_casual"]
			return sits[h % sits.size()]
		&"drink":
			return &"sit_idle"
		&"sit_talk":
			var st: Array[StringName] = [&"sit_talk", &"sit_talk_alt"]
			return st[(h + _talk_variant_counter) % st.size()]
		&"talk":
			var talks: Array[StringName] = [&"talk", &"talk_alt", &"talk_b"]
			return talks[(h + _talk_variant_counter) % talks.size()]
		&"phone":
			return &"phone"
		&"texting":
			return &"texting"
		&"sleep":
			return &"sleep"
		_:
			# Ambient personality idle variety for NPCs (never override player idle)
			if profile_id != &"player":
				if profile_id in [&"dina", &"youssef", &"samir"] and (h % 3) == 0:
					return &"texting"
				if profile_id in [&"farid", &"mona"] and (h % 3) == 0:
					return &"phone"
				if profile_id == &"passer":
					if (h % 7) == 0:
						return &"texting"
					if (h % 7) == 1:
						return &"phone"
			return &"idle_female" if fem else &"idle_male"


func _ref_speed_for_clip(anim_name: StringName) -> float:
	var clips_meta: Dictionary = _cached_mixamo_metrics.get("clips", {})
	var rec: Variant = clips_meta.get(str(anim_name), {})
	if rec is Dictionary:
		var spd := float(rec.get("ref_speed_mps", 0.0))
		if spd > 0.2:
			return spd
	if anim_name == &"jog_male" or anim_name == &"jog_female":
		return 3.05
	return 1.67


func _play_mixamo_clip(anim_name: StringName, blend_sec: float, speed_scale_val: float, force_restart: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	last_playback_speed = speed_scale_val
	_anim_player.speed_scale = speed_scale_val
	if force_restart or _active_mixamo_anim != anim_name or not _anim_player.is_playing():
		_active_mixamo_anim = anim_name
		_anim_player.play(anim_name, blend_sec)
		# Desync NPC looping animation phase so characters never march or idle in lockstep
		var anim := _anim_player.get_animation(anim_name)
		if profile_id != &"player" and _phase_desync > 0.001 and anim != null and anim.loop_mode != Animation.LOOP_NONE and anim.length > 0.2:
			_anim_player.seek(fmod(_phase_desync * anim.length, anim.length), true)


func get_available_mixamo_clips() -> PackedStringArray:
	if _anim_player == null:
		return PackedStringArray()
	return _anim_player.get_animation_list()


func set_look_target(world_pos: Vector3, weight: float = 0.85) -> void:
	if is_instance_valid(_proc_modifier):
		_proc_modifier.look_target_world = world_pos
		_proc_modifier.has_look_target = true
		_proc_modifier.look_target_weight = clampf(weight, 0.0, 1.0)


func clear_look_target() -> void:
	if is_instance_valid(_proc_modifier):
		_proc_modifier.has_look_target = false
		_proc_modifier.look_target_weight = 0.0


func trigger_pick_pulse(duration: float = 0.45) -> void:
	if is_instance_valid(_proc_modifier):
		_proc_modifier.trigger_pick_pulse(duration)


func set_turn_rate(rad_per_sec: float) -> void:
	if is_instance_valid(_proc_modifier):
		_proc_modifier.turn_rate_rad = rad_per_sec


func get_root_motion_stride_factor(delta: float) -> float:
	if not uses_mixamo_animations or not is_instance_valid(_anim_player) or delta <= 0.0005:
		return 1.0
	if _active_mixamo_anim != &"walk_male" and _active_mixamo_anim != &"walk_female":
		return 1.0
	var rm_pos := _anim_player.get_root_motion_position()
	var horiz := Vector2(rm_pos.x, rm_pos.z).length()
	var ref_speed := _ref_speed_for_clip(_active_mixamo_anim)
	var expected := ref_speed * maxf(0.35, last_playback_speed) * delta
	if expected <= 0.0001 or horiz <= 0.00005:
		return 1.0
	return clampf(horiz / expected, 0.78, 1.24)


func _build_articulated_fallback(spec: Dictionary) -> void:
	var scale_h := float(spec.height) / 1.72
	_skeleton = Skeleton3D.new()
	_skeleton.name = "HumanoidSkeleton"
	_skeleton.scale = Vector3(scale_h, scale_h, scale_h)
	add_child(_skeleton)

	var b_hips := _add_bone("Hips", -1, Vector3(0.0, 0.88, 0.0))
	var b_spine := _add_bone("Spine", b_hips, Vector3(0.0, 0.14, 0.0))
	var b_chest := _add_bone("Chest", b_spine, Vector3(0.0, 0.24, 0.0))
	var _b_head := _add_bone("Head", b_chest, Vector3(0.0, 0.22, 0.0))

	var b_lua := _add_bone("LeftUpperArm", b_chest, Vector3(-0.23, 0.14, 0.0))
	var _b_lla := _add_bone("LeftLowerArm", b_lua, Vector3(0.0, -0.26, 0.0))
	var b_rua := _add_bone("RightUpperArm", b_chest, Vector3(0.23, 0.14, 0.0))
	var b_rla := _add_bone("RightLowerArm", b_rua, Vector3(0.0, -0.26, 0.0))
	var _b_rh := _add_bone("RightHand", b_rla, Vector3(0.0, -0.22, 0.0))

	var b_lul := _add_bone("LeftUpperLeg", b_hips, Vector3(-0.10, -0.04, 0.0))
	var _b_lll := _add_bone("LeftLowerLeg", b_lul, Vector3(0.0, -0.42, 0.0))
	var b_rul := _add_bone("RightUpperLeg", b_hips, Vector3(0.10, -0.04, 0.0))
	var _b_rll := _add_bone("RightLowerLeg", b_rul, Vector3(0.0, -0.42, 0.0))

	var skin_mat := _make_mat(spec.skin)
	var hair_mat := _make_mat(spec.hair)
	var shirt_mat := _make_mat(spec.shirt)
	var pants_mat := _make_mat(spec.pants)
	var shoes_mat := _make_mat(spec.shoes)

	_attach_part("Hips", Vector3(0, 0.0, 0), Vector3(0.32, 0.16, 0.20), pants_mat)
	_attach_part("Spine", Vector3(0, 0.10, 0), Vector3(0.34, 0.24, 0.21), shirt_mat)
	_attach_part("Chest", Vector3(0, 0.08, 0), Vector3(0.38, 0.24, 0.22), shirt_mat)

	var head_att := _make_bone_attach("Head")
	_add_mesh_box(head_att, Vector3(0, 0.12, 0), Vector3(0.21, 0.24, 0.21), skin_mat)
	_add_mesh_box(head_att, Vector3(0, 0.22, -0.015), Vector3(0.23, 0.10, 0.23), hair_mat)
	_add_mesh_box(head_att, Vector3(0, 0.14, -0.095), Vector3(0.22, 0.18, 0.06), hair_mat)

	_attach_part("LeftUpperArm", Vector3(0, -0.13, 0), Vector3(0.11, 0.26, 0.11), shirt_mat)
	_attach_part("LeftLowerArm", Vector3(0, -0.12, 0), Vector3(0.09, 0.24, 0.09), skin_mat)
	_attach_part("RightUpperArm", Vector3(0, -0.13, 0), Vector3(0.11, 0.26, 0.11), shirt_mat)
	_attach_part("RightLowerArm", Vector3(0, -0.12, 0), Vector3(0.09, 0.24, 0.09), skin_mat)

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
	# Offset from wrist bone origin into the right palm center (T-pose VRoid hand extends along -X)
	mi.position = Vector3(-0.072, -0.022, 0.042) if _is_tpose_arms else Vector3(0.0, -0.02, 0.06)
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


func update_animation(delta: float, is_moving: bool, is_seated: bool, is_drinking: bool = false, is_carrying: bool = false, ground_speed: float = -1.0, is_talking: bool = false, speech_key: String = "") -> void:
	_anim_t += delta
	var spd := ground_speed if ground_speed >= 0.0 else (1.65 if is_moving else 0.0)
	_smoothed_speed = lerpf(_smoothed_speed, spd, clampf(delta * 12.0, 0.0, 1.0))
	last_ground_speed = _smoothed_speed
	_walk_blend = lerpf(_walk_blend, 1.0 if (is_moving and not is_seated) else 0.0, clampf(delta * 10.0, 0.0, 1.0))

	# One-shot talk gesture state machine: trigger ONCE per newly spoken line, then smoothly blend back to idle/sit_idle
	var eff_key := speech_key if not speech_key.is_empty() else ("talk_active" if is_talking else "")
	var trigger_new_gesture := false
	if is_moving or eff_key.is_empty():
		_talk_gesture_active = false
		if eff_key.is_empty():
			_last_speech_key = ""
	elif eff_key != _last_speech_key:
		_last_speech_key = eff_key
		_talk_variant_counter += 1
		_talk_gesture_active = true
		trigger_new_gesture = true
	elif _talk_gesture_active and uses_mixamo_animations and _anim_player != null:
		var cur_anim := _anim_player.get_animation(_active_mixamo_anim) if _anim_player.has_animation(_active_mixamo_anim) else null
		if cur_anim == null or not _anim_player.is_playing() or _anim_player.current_animation_position >= maxf(0.1, cur_anim.length - 0.30):
			_talk_gesture_active = false

	var next_clip: StringName = &"idle"
	if is_seated:
		if is_drinking:
			next_clip = &"drink"
		elif _talk_gesture_active:
			next_clip = &"sit_talk"
		else:
			next_clip = &"sit"
	elif is_moving:
		if is_carrying:
			next_clip = &"carry"
		elif _smoothed_speed >= 2.20:
			next_clip = &"jog"
		else:
			next_clip = &"walk"
	elif is_carrying:
		next_clip = &"carry"
	elif _talk_gesture_active:
		next_clip = &"talk"

	current_clip = next_clip
	set_holding_cup(is_drinking or is_carrying)

	if is_instance_valid(_proc_modifier):
		_proc_modifier.carry_target_weight = 1.0 if (is_carrying and not is_seated) else 0.0
		_proc_modifier.drink_target_weight = 1.0 if (is_seated and is_drinking) else 0.0
		_proc_modifier.step_weights(delta)

	if uses_mixamo_animations and _anim_player != null:
		var target_anim := _resolve_mixamo_clip_name(current_clip)
		if current_clip == &"carry" and not is_moving:
			target_anim = _resolve_mixamo_clip_name(&"idle")
		var playback := _archetype_cadence()
		if is_moving and not is_seated:
			var ref_spd := _ref_speed_for_clip(target_anim)
			playback = clampf((maxf(0.15, _smoothed_speed) / ref_spd) * _archetype_cadence(), 0.40, 1.55)
		var blend_t := 0.32 if (not _talk_gesture_active and not is_moving) else (0.28 if trigger_new_gesture else 0.20)
		_play_mixamo_clip(target_anim, blend_t, playback, trigger_new_gesture)
	else:
		# Distance-synced procedural fallback (zero foot sliding!)
		if is_moving and not is_seated:
			var stride_len := 1.15
			_walk_distance_phase += (_smoothed_speed / stride_len) * TAU * delta
		apply_clip_pose(current_clip, _anim_t)


func update_from_world_motion(delta: float, world_pos: Vector3, is_seated: bool, is_drinking: bool = false, is_carrying: bool = false, is_talking: bool = false, speech_key: String = "") -> void:
	var speed := 0.0
	if _has_last_pos and delta > 0.0001:
		speed = Vector2(world_pos.x - _last_world_pos.x, world_pos.z - _last_world_pos.z).length() / delta
		# Guard against teleports across rooms/locations
		if speed > 8.0:
			speed = 0.0
	_last_world_pos = world_pos
	_has_last_pos = true
	update_animation(delta, speed > 0.10, is_seated, is_drinking, is_carrying, speed, is_talking, speech_key)


func apply_clip_pose(clip: StringName, t: float) -> void:
	if _skeleton == null:
		return
	if uses_mixamo_animations and _anim_player != null:
		var target_anim := _resolve_mixamo_clip_name(clip)
		_play_mixamo_clip(target_anim, 0.0, 1.0)
		_anim_player.seek(fmod(maxf(0.0, t), maxf(0.1, _anim_player.current_animation_length)), true)
		if is_instance_valid(_proc_modifier):
			_proc_modifier.carry_target_weight = 1.0 if clip == &"carry" else 0.0
			_proc_modifier.drink_target_weight = 1.0 if clip == &"drink" else 0.0
			_proc_modifier.step_weights(0.5)
		return

	var sway := sin(t * 2.1)
	var phase := _walk_distance_phase if _walk_distance_phase > 0.001 else (t * 6.5)
	var stride := sin(phase)
	var stride_opp := sin(phase + PI)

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
		var bob := absf(stride) * 0.03
		_pose_bone(&"Hips", Vector3(0.0, stride * 0.05, 0.0), Vector3(0.0, bob, 0.0))
		_pose_bone(&"Spine", Vector3(0.04, -stride * 0.05, 0.0))
		_pose_bone(&"LeftUpperLeg", Vector3(stride * 0.44, 0.0, 0.0))
		_pose_bone(&"LeftLowerLeg", Vector3(maxf(0.0, -stride) * 0.48, 0.0, 0.0))
		_pose_bone(&"RightUpperLeg", Vector3(stride_opp * 0.44, 0.0, 0.0))
		_pose_bone(&"RightLowerLeg", Vector3(maxf(0.0, -stride_opp) * 0.48, 0.0, 0.0))
		_pose_bone(&"LeftUpperArm", Vector3(stride_opp * 0.30, 0.0, 0.06))
		_pose_bone(&"LeftLowerArm", Vector3(-0.18, 0.0, 0.0))
		if clip == &"carry":
			_pose_bone(&"RightUpperArm", Vector3(-0.45, -0.14, -0.05))
			_pose_bone(&"RightLowerArm", Vector3(-0.95, 0.0, 0.0))
		else:
			_pose_bone(&"RightUpperArm", Vector3(stride * 0.30, 0.0, -0.06))
			_pose_bone(&"RightLowerArm", Vector3(-0.18, 0.0, 0.0))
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
		delta_q = Quaternion(Vector3.RIGHT, euler_rad.x) * Quaternion(Vector3.UP, euler_rad.y) * Quaternion(Vector3.BACK, -1.32 + euler_rad.z)
	elif _is_tpose_arms and canonical == &"RightUpperArm":
		delta_q = Quaternion(Vector3.RIGHT, euler_rad.x) * Quaternion(Vector3.UP, euler_rad.y) * Quaternion(Vector3.BACK, 1.32 + euler_rad.z)
	elif _is_tpose_arms and canonical == &"LeftLowerArm":
		delta_q = Quaternion(Vector3.UP, euler_rad.x) * Quaternion(Vector3.RIGHT, euler_rad.y)
	elif _is_tpose_arms and canonical == &"RightLowerArm":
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
	var h := absi((str(profile_id) + ":" + str(seed_val)).hash())
	var is_generic_passer := profile_id == &"passer" or (profile_id != &"player" and not ResourceLoader.exists(CHARACTER_DIR + str(profile_id) + ".glb"))
	if is_generic_passer:
		var variant: Dictionary = PASSER_VARIANTS[h % PASSER_VARIANTS.size()]
		portrait_variant_id = str(variant.get("portrait_id", "passer"))
		if uses_external_glb:
			set_wardrobe_tint(variant["cloth"], variant["skin"], variant["hair"])
		return
	portrait_variant_id = str(profile_id)
	if not uses_external_glb:
		return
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


func apply_probe_tint(probe_tint: Color) -> void:
	_last_probe_tint = probe_tint
	for rec in _tint_materials:
		var mat: StandardMaterial3D = rec.mat
		if is_instance_valid(mat):
			var w_tint: Color = rec.get("tint", Color.WHITE)
			mat.albedo_color = (rec.base as Color) * w_tint * probe_tint
