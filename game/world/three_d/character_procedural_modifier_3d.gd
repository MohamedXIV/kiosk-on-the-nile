class_name CharacterProceduralModifier3D
extends SkeletonModifier3D
## Upper-body Procedural & IK Overlay running after Mixamo AnimationPlayer.
## Combines smoothly with full-body Mixamo locomotion/sitting clips:
##   1. Head/Neck Look-At toward conversation partners or nearby interactables.
##   2. Right-arm Carry / Hold Tea Cup overlay over live Mixamo walk & idle.
##   3. Seated Drink / Sip overlay over live Mixamo sit_idle & sit_talk.
##   4. Brief Pick / Interact arm-reach pulse when pressing E.

var bone_map: Dictionary = {} # canonical StringName -> int bone_idx
var rest_rot: Dictionary = {} # bone_idx -> Quaternion
var rest_pos: Dictionary = {} # bone_idx -> Vector3
var is_tpose_arms: bool = true
var mixamo_ref_hips_y: float = 0.0
var uses_mixamo: bool = false
var turn_rate_rad: float = 0.0

var carry_target_weight: float = 0.0
var drink_target_weight: float = 0.0
var look_target_weight: float = 0.0
var look_target_world: Vector3 = Vector3.ZERO
var has_look_target: bool = false

var _carry_w: float = 0.0
var _drink_w: float = 0.0
var _look_w: float = 0.0
var _pick_timer: float = 0.0
var _pick_duration: float = 0.45
var _sip_t: float = 0.0
var _look_yaw: float = 0.0
var _look_pitch: float = 0.0
var _smooth_turn: float = 0.0


func trigger_pick_pulse(duration: float = 0.45) -> void:
	_pick_duration = maxf(0.18, duration)
	_pick_timer = _pick_duration


func step_weights(delta: float) -> void:
	var k := clampf(delta * 8.0, 0.0, 1.0)
	_carry_w = lerpf(_carry_w, clampf(carry_target_weight, 0.0, 1.0), k)
	_drink_w = lerpf(_drink_w, clampf(drink_target_weight, 0.0, 1.0), k)
	var desired_look := look_target_weight if has_look_target else 0.0
	_look_w = lerpf(_look_w, clampf(desired_look, 0.0, 1.0), clampf(delta * 6.0, 0.0, 1.0))
	if _pick_timer > 0.0:
		_pick_timer = maxf(0.0, _pick_timer - delta)
	_smooth_turn = lerpf(_smooth_turn, clampf(turn_rate_rad, -3.5, 3.5), clampf(delta * 9.0, 0.0, 1.0))
	_sip_t += delta


func get_active_overlay_weights() -> Dictionary:
	return {
		"carry": _carry_w,
		"drink": _drink_w,
		"look": _look_w,
		"pick": _pick_pulse_weight(),
	}


func _pick_pulse_weight() -> float:
	if _pick_timer <= 0.0 or _pick_duration <= 0.0:
		return 0.0
	var u := 1.0 - (_pick_timer / _pick_duration)
	return sin(clampf(u, 0.0, 1.0) * PI)


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or bone_map.is_empty():
		return

	# 0. Exact per-character Hips grounding anchor (keeps soles planted flush on y=0 across all heights 1.61m..1.77m
	# while preserving scaled Mixamo vertical stride bob & seated hip drop, and stripping any residual horizontal drift)
	if uses_mixamo and mixamo_ref_hips_y > 0.35 and bone_map.has(&"Hips"):
		var hips_idx: int = bone_map[&"Hips"]
		var rpos: Vector3 = rest_pos.get(hips_idx, skel.get_bone_rest(hips_idx).origin)
		var cur_p: Vector3 = skel.get_bone_pose_position(hips_idx)
		var leg_scale := clampf(rpos.y / mixamo_ref_hips_y, 0.72, 1.18)
		var rel_y := cur_p.y - mixamo_ref_hips_y
		skel.set_bone_pose_position(hips_idx, Vector3(rpos.x, rpos.y + rel_y * leg_scale, rpos.z))

	# 0b. Subtle human turn-banking (Spine tilts slightly into turn, Head leads turn direction)
	if absf(_smooth_turn) > 0.04:
		var lean := clampf(_smooth_turn * 0.022, -0.075, 0.075)
		var head_lead := clampf(_smooth_turn * 0.06, -0.18, 0.18)
		if bone_map.has(&"Spine"):
			_blend_additive_euler(skel, &"Spine", Vector3(0.0, 0.0, -lean), 1.0)
		if bone_map.has(&"Head") and _look_w < 0.35:
			_blend_additive_euler(skel, &"Head", Vector3(0.0, head_lead, 0.0), 1.0 - _look_w)

	# 1. Head / Neck Look-At overlay (additive on top of Mixamo pose)
	if _look_w > 0.005 and has_look_target and bone_map.has(&"Head"):
		var head_idx: int = bone_map[&"Head"]
		var head_global := skel.global_transform * skel.get_bone_global_pose(head_idx)
		var to_target_local := skel.global_transform.basis.inverse() * (look_target_world - head_global.origin)
		if to_target_local.length_squared() > 0.04:
			var desired_yaw := clampf(atan2(to_target_local.x, maxf(0.25, to_target_local.z)), -0.92, 0.92)
			var horiz := maxf(0.25, Vector2(to_target_local.x, to_target_local.z).length())
			var desired_pitch := clampf(-atan2(to_target_local.y, horiz), -0.40, 0.40)
			_look_yaw = lerpf(_look_yaw, desired_yaw, 0.18)
			_look_pitch = lerpf(_look_pitch, desired_pitch, 0.18)
			if bone_map.has(&"Neck"):
				_blend_additive_euler(skel, &"Neck", Vector3(_look_pitch * 0.35, _look_yaw * 0.35, 0.0), _look_w)
			_blend_additive_euler(skel, &"Head", Vector3(_look_pitch * 0.65, _look_yaw * 0.65, 0.0), _look_w)

	# 2. Right-arm upper-body override (Carry / Drink / Pick reach)
	var pick_w := _pick_pulse_weight()
	var arm_w := maxf(maxf(_carry_w, _drink_w), pick_w)
	if arm_w > 0.005:
		var rua_euler := Vector3.ZERO
		var rla_euler := Vector3.ZERO
		var head_sip := 0.0

		if _drink_w >= _carry_w and _drink_w >= pick_w:
			var sip := clampf((sin(_sip_t * 1.65) + 0.25) * 0.85, 0.0, 1.0)
			rua_euler = Vector3(lerpf(-0.48, -1.08, sip), lerpf(-0.10, -0.32, sip), -0.06)
			rla_euler = Vector3(lerpf(-0.72, -1.32, sip), 0.0, 0.0)
			head_sip = lerpf(0.0, -0.14, sip) * _drink_w
		elif pick_w > _carry_w:
			rua_euler = Vector3(-0.92, -0.08, -0.05)
			rla_euler = Vector3(-0.32, 0.0, 0.0)
		else:
			# Relaxed carry pose (holding tea cup or food tray cleanly in front)
			rua_euler = Vector3(-0.42, -0.14, -0.06)
			rla_euler = Vector3(-0.98, 0.0, 0.0)

		_blend_override_arm(skel, &"RightUpperArm", rua_euler, arm_w)
		_blend_override_arm(skel, &"RightLowerArm", rla_euler, arm_w)
		if absf(head_sip) > 0.005:
			_blend_additive_euler(skel, &"Head", Vector3(head_sip, 0.0, 0.0), 1.0)


func _blend_additive_euler(skel: Skeleton3D, canonical: StringName, euler_rad: Vector3, weight: float) -> void:
	if not bone_map.has(canonical):
		return
	var idx: int = bone_map[canonical]
	var cur_q := skel.get_bone_pose_rotation(idx)
	var add_q := Quaternion.from_euler(euler_rad * weight)
	skel.set_bone_pose_rotation(idx, (cur_q * add_q).normalized())


func _blend_override_arm(skel: Skeleton3D, canonical: StringName, euler_rad: Vector3, weight: float) -> void:
	if not bone_map.has(canonical):
		return
	var idx: int = bone_map[canonical]
	var cur_q := skel.get_bone_pose_rotation(idx)
	var base_q: Quaternion = rest_rot.get(idx, Quaternion.IDENTITY)
	var delta_q: Quaternion
	if is_tpose_arms and canonical == &"RightUpperArm":
		delta_q = Quaternion(Vector3.RIGHT, euler_rad.x) * Quaternion(Vector3.UP, euler_rad.y) * Quaternion(Vector3.BACK, 1.32 + euler_rad.z)
	elif is_tpose_arms and canonical == &"RightLowerArm":
		delta_q = Quaternion(Vector3.UP, -euler_rad.x) * Quaternion(Vector3.RIGHT, euler_rad.y)
	else:
		delta_q = Quaternion.from_euler(euler_rad)
	var target_q := (base_q * delta_q).normalized()
	skel.set_bone_pose_rotation(idx, cur_q.slerp(target_q, clampf(weight, 0.0, 1.0)).normalized())
