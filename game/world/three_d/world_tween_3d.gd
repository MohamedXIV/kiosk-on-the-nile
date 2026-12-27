class_name WorldTween3D
extends RefCounted
## Reusable, configurable 3D Tween API for doors, props, cameras, and tactile feedback.
## Any 3D node or system can call WorldTween3D.animate(node, preset_id, targets, overrides)
## or register custom presets via WorldTween3D.register_preset().

static var PRESETS: Dictionary = {
	&"door_swing": {
		"duration": 0.34,
		"trans": Tween.TRANS_BACK,
		"ease": Tween.EASE_OUT,
		"delay": 0.0,
	},
	&"prop_place_pop": {
		"duration": 0.28,
		"trans": Tween.TRANS_BACK,
		"ease": Tween.EASE_OUT,
		"delay": 0.0,
		"from_scale": Vector3(0.72, 0.72, 0.72),
	},
	&"camera_focus": {
		"duration": 0.42,
		"trans": Tween.TRANS_CUBIC,
		"ease": Tween.EASE_IN_OUT,
		"delay": 0.0,
	},
	&"fan_ramp": {
		"duration": 0.65,
		"trans": Tween.TRANS_QUAD,
		"ease": Tween.EASE_OUT,
		"delay": 0.0,
	},
	&"interact_bump": {
		"duration": 0.11,
		"trans": Tween.TRANS_SINE,
		"ease": Tween.EASE_OUT,
		"delay": 0.0,
		"scale_peak": Vector3(1.06, 0.95, 1.06),
	},
}


static func register_preset(preset_id: StringName, config: Dictionary) -> void:
	PRESETS[preset_id] = config.duplicate(true)


static func get_preset(preset_id: StringName, overrides: Dictionary = {}) -> Dictionary:
	var base: Dictionary = (PRESETS.get(preset_id, {
		"duration": 0.28,
		"trans": Tween.TRANS_QUAD,
		"ease": Tween.EASE_OUT,
		"delay": 0.0,
	}) as Dictionary).duplicate(true)
	for k in overrides:
		base[k] = overrides[k]
	return base


static func cancel(node: Node, channel: StringName = &"default") -> void:
	if not is_instance_valid(node):
		return
	var meta_key := StringName("__wt3d_" + str(channel))
	if node.has_meta(meta_key):
		var old_tw: Variant = node.get_meta(meta_key)
		if old_tw is Tween and is_instance_valid(old_tw):
			(old_tw as Tween).kill()
		node.remove_meta(meta_key)


static func animate(node: Node, preset_id: StringName, targets: Dictionary, overrides: Dictionary = {}) -> Tween:
	if not is_instance_valid(node) or not node.is_inside_tree() or targets.is_empty():
		return null
	var cfg := get_preset(preset_id, overrides)
	var channel: StringName = StringName(str(cfg.get("channel", preset_id)))
	cancel(node, channel)
	var duration := maxf(0.01, float(cfg.get("duration", 0.28)))
	var trans := int(cfg.get("trans", Tween.TRANS_QUAD))
	var ease_mode := int(cfg.get("ease", Tween.EASE_OUT))
	var delay := maxf(0.0, float(cfg.get("delay", 0.0)))

	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.set_trans(trans)
	tw.set_ease(ease_mode)
	for prop_path in targets:
		var pt := tw.tween_property(node, str(prop_path), targets[prop_path], duration)
		if delay > 0.0:
			pt.set_delay(delay)
	node.set_meta(StringName("__wt3d_" + str(channel)), tw)
	return tw


static func swing_door(door_pivot: Node3D, from_yaw: float, to_yaw: float, overrides: Dictionary = {}) -> Tween:
	if not is_instance_valid(door_pivot):
		return null
	door_pivot.rotation.y = from_yaw
	if not door_pivot.is_inside_tree():
		door_pivot.rotation.y = to_yaw
		return null
	return animate(door_pivot, &"door_swing", {"rotation:y": to_yaw}, overrides)


static func pop_in(node: Node3D, final_scale: Vector3 = Vector3.ONE, overrides: Dictionary = {}) -> Tween:
	if not is_instance_valid(node):
		return null
	var cfg := get_preset(&"prop_place_pop", overrides)
	var start_scale: Vector3 = cfg.get("from_scale", Vector3(0.72, 0.72, 0.72))
	node.scale = Vector3(final_scale.x * start_scale.x, final_scale.y * start_scale.y, final_scale.z * start_scale.z)
	if not node.is_inside_tree():
		node.scale = final_scale
		return null
	return animate(node, &"prop_place_pop", {"scale": final_scale}, overrides)


static func bump(node: Node3D, overrides: Dictionary = {}) -> Tween:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return null
	var cfg := get_preset(&"interact_bump", overrides)
	var base_scale := node.scale
	var peak_mult: Vector3 = cfg.get("scale_peak", Vector3(1.06, 0.95, 1.06))
	var peak := Vector3(base_scale.x * peak_mult.x, base_scale.y * peak_mult.y, base_scale.z * peak_mult.z)
	var half_dur := maxf(0.02, float(cfg.get("duration", 0.11)))
	cancel(node, &"interact_bump")
	var tw := node.create_tween()
	tw.set_trans(int(cfg.get("trans", Tween.TRANS_SINE)))
	tw.set_ease(int(cfg.get("ease", Tween.EASE_OUT)))
	tw.tween_property(node, "scale", peak, half_dur)
	tw.tween_property(node, "scale", base_scale, half_dur)
	node.set_meta(&"__wt3d_interact_bump", tw)
	return tw
