class_name InteriorGIProbes3D
extends Node3D
## Cutaway shadow-only roof/wall helper + GL Compatibility Interior GI & Light Probe rig.
## Mounts a real Godot LightmapGI + LightmapProbe network (ready for Vulkan Editor baking)
## AND provides lightweight runtime Unity-style Light Probe interpolation for dynamic actors
## across Day / Maghrib Dusk / Night on GL Compatibility & Android.

var lightmap_gi: LightmapGI
var probes: Array[Dictionary] = []


static func set_cutaway_shadow_only(root: Node, is_cutaway: bool) -> void:
	if not is_instance_valid(root):
		return
	if root is Node3D:
		(root as Node3D).visible = true
	_apply_shadow_only_recursive(root, is_cutaway)


static func _apply_shadow_only_recursive(node: Node, is_cutaway: bool) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.has_meta(&"no_shadow_only"):
			gi.visible = not is_cutaway
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			gi.visible = true
			gi.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				if is_cutaway
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			)
	for child in node.get_children():
		_apply_shadow_only_recursive(child, is_cutaway)


static func build_rig(parent: Node3D, rig_name: String, probe_specs: Array) -> InteriorGIProbes3D:
	var rig := InteriorGIProbes3D.new()
	rig.name = rig_name
	parent.add_child(rig)

	# Real Godot LightmapGI + LightmapProbe nodes (GL Compatibility friendly: non-directional SH probes).
	var lm := LightmapGI.new()
	lm.name = rig_name + "_LightmapGI"
	lm.quality = LightmapGI.BAKE_QUALITY_MEDIUM
	lm.bounces = 2
	lm.directional = false
	lm.interior = false
	lm.use_denoiser = true
	lm.generate_probes_subdiv = LightmapGI.GENERATE_PROBES_SUBDIV_4
	rig.add_child(lm)
	rig.lightmap_gi = lm

	for i in range(probe_specs.size()):
		var spec: Dictionary = probe_specs[i]
		var pos: Vector3 = spec.get("pos", Vector3.ZERO)
		var lp := LightmapProbe.new()
		lp.name = "Probe_%02d_%s" % [i, str(spec.get("tag", "pt"))]
		lp.position = pos
		rig.add_child(lp)
		rig.probes.append({
			"pos": pos,
			"radius": float(spec.get("radius", 3.5)),
			"indoor": float(spec.get("indoor", 0.0)),
			"warmth": float(spec.get("warmth", 1.0)),
		})
	return rig


func sample_indoor_weight(world_pos: Vector3) -> float:
	if probes.is_empty():
		return 0.0
	var num := 0.0
	var den := 0.0
	for p in probes:
		var d := world_pos.distance_to(p.pos)
		var r: float = maxf(p.radius, 0.25)
		var w := 1.0 / (0.15 + (d / r) * (d / r))
		num += float(p.indoor) * w
		den += w
	return clampf(num / maxf(den, 0.0001), 0.0, 1.0)


func sample_actor_tint(world_pos: Vector3, day_w: float, dusk_w: float, night_w: float) -> Color:
	var indoor := sample_indoor_weight(world_pos)
	var out_day := Color("#ffffff")
	var out_dusk := Color("#ffd7b3")
	var out_night := Color("#a8bce0")
	var outdoor_col := Color(
		out_day.r * day_w + out_dusk.r * dusk_w + out_night.r * night_w,
		out_day.g * day_w + out_dusk.g * dusk_w + out_night.g * night_w,
		out_day.b * day_w + out_dusk.b * dusk_w + out_night.b * night_w,
		1.0
	)
	# Warm tungsten + plaster bounce tint inside enclosed rooms
	var indoor_col := Color("#ffe2b8").lerp(Color("#ffd194"), clampf(dusk_w * 0.5 + night_w, 0.0, 1.0))
	return outdoor_col.lerp(indoor_col, indoor * 0.72)
