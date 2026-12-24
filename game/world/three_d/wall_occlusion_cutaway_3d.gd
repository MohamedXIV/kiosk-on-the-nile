class_name WallOcclusionCutaway3D
extends RefCounted
## Reusable analytic Ray-AABB wall occlusion cutaway controller for orthographic dimetric 3D scenes.
## Zero physics overhead, GL Compatibility & mobile friendly:
## Any registered interior wall segment that lies between the camera and the target/player
## switches its upper band (y = 0.44..2.70m) to SHADOW_CASTING_SETTING_SHADOWS_ONLY,
## preserving 100% real shadows, sunlight beams, and interior GI bounce while revealing the player!

const InteriorGIProbes = preload("res://game/world/three_d/interior_gi_probes_3d.gd")

var _entries: Array[Dictionary] = []

func register_wall(id: StringName, upper_node: Node3D, local_aabb: AABB, parent_node: Node3D) -> void:
	_entries.append({
		"id": id,
		"node": upper_node,
		"local_aabb": local_aabb,
		"parent": parent_node,
		"cut": false,
	})

func update(target_world_pos: Vector3, has_target: bool, cam_dir: Vector3, mode: String) -> Array[StringName]:
	## mode: "auto" (dynamic player occlusion), "cut" (all interior occluders cut), "full" (all solid)
	var cut_ids: Array[StringName] = []
	var ray_dir := cam_dir.normalized()
	var right_vec := Vector3.UP.cross(ray_dir).normalized()

	for entry in _entries:
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var should_cut := false
		if mode == "cut":
			should_cut = true
		elif mode == "full":
			should_cut = false
		elif has_target:
			var parent_n: Node3D = entry.parent
			var offset := parent_n.global_position if is_instance_valid(parent_n) else Vector3.ZERO
			var world_aabb := AABB(entry.local_aabb.position + offset, entry.local_aabb.size)
			# Only test walls on the same vertical story as the target
			if target_world_pos.y >= world_aabb.position.y - 0.8 and target_world_pos.y <= world_aabb.end.y + 0.4:
				# Expand slightly in XZ so the wall opens smoothly before the player clips behind it
				var padded := world_aabb.grow(0.32)
				# Sample 5 points around the player's body (feet, torso, head, left/right shoulders)
				var samples: Array[Vector3] = [
					target_world_pos + Vector3(0.0, 0.45, 0.0),
					target_world_pos + Vector3(0.0, 1.05, 0.0),
					target_world_pos + Vector3(0.0, 1.55, 0.0),
					target_world_pos + Vector3(0.0, 1.00, 0.0) + right_vec * 0.55,
					target_world_pos + Vector3(0.0, 1.00, 0.0) - right_vec * 0.55,
				]
				for sp in samples:
					if _ray_intersects_aabb(sp, ray_dir, padded):
						should_cut = true
						break
		if should_cut != bool(entry.cut):
			entry.cut = should_cut
			InteriorGIProbes.set_cutaway_shadow_only(node, should_cut)
		if should_cut:
			cut_ids.append(entry.id)
	return cut_ids

func force_refresh() -> void:
	for entry in _entries:
		if is_instance_valid(entry.node):
			InteriorGIProbes.set_cutaway_shadow_only(entry.node, bool(entry.cut))

static func _ray_intersects_aabb(origin: Vector3, dir: Vector3, box: AABB) -> bool:
	var tmin := 0.05
	var tmax := 30.0
	for axis in range(3):
		var o := origin[axis]
		var d := dir[axis]
		var bmin := box.position[axis]
		var bmax := box.end[axis]
		if absf(d) < 0.00001:
			if o < bmin or o > bmax:
				return false
		else:
			var inv_d := 1.0 / d
			var t1 := (bmin - o) * inv_d
			var t2 := (bmax - o) * inv_d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return false
	return tmax >= tmin
