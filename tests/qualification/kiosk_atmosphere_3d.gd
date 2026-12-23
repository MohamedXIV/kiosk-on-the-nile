extends Node3D
## Presentation-only Daylight / Dusk / Night atmosphere, warm Cairo lamps,
## and live equipment visual states (glow + progress bar + pixel steam) (#76).
## Strictly reads content/atmosphere.json, session.clock.minutes, and session.workflow;
## creates zero colliders, zero gameplay state, and zero shadow passes on point lights.

const DAY_MINUTES := 630.0    # 10:30 warm Cairo morning/midday
const DUSK_MINUTES := 1115.0  # 18:35 Maghrib golden sunset
const NIGHT_MINUTES := 1260.0 # 21:00 cozy moonlit Nile night

const STEAM_PUFFS_PER_STATION := 6

var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _roof: Node3D
var _atmosphere_data: Dictionary = {}
var _time_mode: String = "auto"

var _lamp_lights: Array[Dictionary] = []
var _bulb_materials: Array[StandardMaterial3D] = []
var _sign_material: StandardMaterial3D
var _water_material: ShaderMaterial
var _water_glint_mult: float = 0.85
var _water_refl_mult: float = 1.0

var _equipment_root: Node3D
var _equipment_nodes: Dictionary = {} # instance_id -> Dictionary of indicator/steam visuals
var _last_minutes: float = -1.0
var _anim_time: float = 0.0
var _last_day_w: float = 1.0
var _last_dusk_w: float = 0.0
var _last_night_w: float = 0.0


func configure(world_env: WorldEnvironment, sun: DirectionalLight3D, roof: Node3D, atmosphere_data: Dictionary, location: Dictionary) -> void:
	_world_env = world_env
	_sun = sun
	_roof = roof
	_atmosphere_data = atmosphere_data.duplicate(true)
	_build_local_lamps(location)
	_find_sign_material()
	_find_water_material()
	_equipment_root = Node3D.new()
	_equipment_root.name = "EquipmentAtmosphereFX"
	add_child(_equipment_root)
	update_lighting(DAY_MINUTES, true)


func set_time_mode(mode: String) -> void:
	_time_mode = mode
	_last_minutes = -1.0


func effective_minutes(clock_minutes: float) -> float:
	match _time_mode:
		"day":
			return DAY_MINUTES
		"dusk":
			return DUSK_MINUTES
		"night":
			return NIGHT_MINUTES
		_:
			return clock_minutes


func step(session: GameSession, props_root: Node3D, delta: float) -> void:
	_anim_time += delta
	if session != null:
		update_lighting(effective_minutes(session.clock.minutes), false)
		_update_equipment_states(session, props_root, delta)


func update_lighting(minutes: float, force: bool = false) -> void:
	var m := fposmod(minutes, 1440.0)
	if not force and is_equal_approx(m, _last_minutes):
		return
	_last_minutes = m

	var night_cfg: Dictionary = _atmosphere_data.get("night", {})
	var n_start := float(night_cfg.get("start", 1080.0))      # 18:00
	var n_end := float(night_cfg.get("end", 1200.0))          # 20:00
	var morning_end := float(night_cfg.get("morning_end", 300.0)) # 05:00
	var night_bg := Color(str(night_cfg.get("color", "#0a0d18")))

	# Compute smooth daylight -> dusk (Maghrib) -> night weights.
	var dusk_w := 0.0
	var night_w := 0.0
	var dusk_start := n_start - 75.0 # 16:45 warm golden hour ramp-in
	var dusk_peak := lerpf(n_start, n_end, 0.30) # ~18:36 peak Maghrib sunset

	if m < morning_end:
		night_w = 1.0
	elif m < morning_end + 120.0:
		# 05:00 -> 07:00 dawn transition
		var t := (m - morning_end) / 120.0
		night_w = clampf(1.0 - t * 1.4, 0.0, 1.0)
		dusk_w = sin(clampf(t, 0.0, 1.0) * PI) * 0.65
	elif m >= dusk_start and m < n_end:
		if m < dusk_peak:
			dusk_w = smoothstep(dusk_start, dusk_peak, m)
			night_w = smoothstep(n_start, n_end, m) * 0.45
		else:
			var t_n := smoothstep(dusk_peak, n_end, m)
			dusk_w = 1.0 - t_n
			night_w = lerpf(0.25, 1.0, t_n)
	elif m >= n_end:
		night_w = 1.0

	var day_w := clampf(1.0 - dusk_w - night_w, 0.0, 1.0)
	var total := maxf(day_w + dusk_w + night_w, 0.001)
	day_w /= total
	dusk_w /= total
	night_w /= total
	_last_day_w = day_w
	_last_dusk_w = dusk_w
	_last_night_w = night_w

	# Directional sun/moon key light
	if _sun != null:
		var day_col := Color("#fff0d4")
		var dusk_col := Color("#ff9852")
		var night_col := Color("#7896cc")
		_sun.light_color = _blend3(day_col, dusk_col, night_col, day_w, dusk_w, night_w)
		_sun.light_energy = day_w * 1.12 + dusk_w * 0.96 + night_w * 0.30
		var pitch := day_w * -46.0 + dusk_w * -21.0 + night_w * -40.0
		var yaw := day_w * -32.0 + dusk_w * -58.0 + night_w * -18.0
		_sun.rotation_degrees = Vector3(pitch, yaw, 0.0)

	# Ambient & Nile horizon background
	if _world_env != null and _world_env.environment != null:
		var env := _world_env.environment
		var bg_day := Color("#234b58")
		var bg_dusk := Color("#2b3248")
		env.background_color = _blend3(bg_day, bg_dusk, night_bg, day_w, dusk_w, night_w)

		var amb_day := Color("#c9d6d8")
		var amb_dusk := Color("#c29388")
		var amb_night := Color("#3a4d75")
		env.ambient_light_color = _blend3(amb_day, amb_dusk, amb_night, day_w, dusk_w, night_w)
		env.ambient_light_energy = day_w * 0.42 + dusk_w * 0.36 + night_w * 0.25

	# Local warm Cairo lamps turn on warmly during dusk and reach full glow at night.
	var lamp_factor := clampf(dusk_w * 0.78 + night_w * 1.0, 0.0, 1.0)
	var light_cfg: Dictionary = _atmosphere_data.get("light", {})
	var base_lamp_col := Color(str(light_cfg.get("color", "#ffc46b")))
	var base_energy := clampf(float(light_cfg.get("energy", 0.7)) / 0.7, 0.5, 2.0)

	for entry in _lamp_lights:
		var light: OmniLight3D = entry.light
		if is_instance_valid(light):
			var floor_e := float(entry.get("day_floor", 0.0))
			var eff_factor := lerpf(floor_e, 1.0, lamp_factor)
			light.light_color = base_lamp_col.lerp(entry.tint, 0.35)
			light.light_energy = float(entry.peak_energy) * base_energy * eff_factor
			light.visible = eff_factor > 0.02

	for bmat in _bulb_materials:
		bmat.emission_energy_multiplier = 2.8 * lamp_factor
		bmat.albedo_color = Color("#e8dec8").lerp(base_lamp_col, lamp_factor)

	if _sign_material != null:
		_sign_material.emission_enabled = lamp_factor > 0.05
		_sign_material.emission = Color("#ffd591")
		_sign_material.emission_energy_multiplier = 0.42 * lamp_factor

	if _water_material != null:
		var sh_day := Color("#2e6a6d")
		var sh_dusk := Color("#3b6475")
		var sh_night := Color("#152c44")
		var md_day := Color("#1e4e5e")
		var md_dusk := Color("#284863")
		var md_night := Color("#0e1f36")
		var dp_day := Color("#143647")
		var dp_dusk := Color("#1a304a")
		var dp_night := Color("#081324")
		var fm_day := Color("#cbe0dc")
		var fm_dusk := Color("#d9b4a0")
		var fm_night := Color("#556e94")
		var gl_day := Color("#fff3d1")
		var gl_dusk := Color("#ffb878")
		var gl_night := Color("#9dbcf0")
		_water_material.set_shader_parameter("shallow_color", _blend3(sh_day, sh_dusk, sh_night, day_w, dusk_w, night_w))
		_water_material.set_shader_parameter("mid_color", _blend3(md_day, md_dusk, md_night, day_w, dusk_w, night_w))
		_water_material.set_shader_parameter("deep_color", _blend3(dp_day, dp_dusk, dp_night, day_w, dusk_w, night_w))
		_water_material.set_shader_parameter("foam_color", _blend3(fm_day, fm_dusk, fm_night, day_w, dusk_w, night_w))
		_water_material.set_shader_parameter("glint_color", _blend3(gl_day, gl_dusk, gl_night, day_w, dusk_w, night_w))
		_water_material.set_shader_parameter("glint_strength", (day_w * 0.78 + dusk_w * 0.96 + night_w * 0.48) * _water_glint_mult)
		_water_material.set_shader_parameter("lamp_glow", lamp_factor)
		_water_material.set_shader_parameter("reflection_strength", _water_refl_mult)
		_water_material.set_shader_parameter("lamp_color", base_lamp_col)


func _build_local_lamps(location: Dictionary) -> void:
	var light_cfg: Dictionary = _atmosphere_data.get("light", {})
	var warm_col := Color(str(light_cfg.get("color", "#ffc46b")))

	# 1. Corniche street lamps (anchored directly from location.props lamp coordinates)
	for prop in location.get("props", []):
		if str(prop.get("kind", "")) == "lamp":
			var lg: Array = prop.ground
			var lx := float(lg[0])
			var lz := float(lg[1])
			_add_lamp("CornicheLampLightL", Vector3(lx, 3.12, lz + 0.36), 9.5, 2.15, warm_col, 0.13)
			_add_lamp("CornicheLampLightR", Vector3(-lx, 3.12, lz + 0.36), 9.5, 2.15, warm_col, 0.13)

	# 2. Kiosk warm hanging bulb inside the roof-shaded room (always warmly on during day too!)
	_add_lamp("KioskInteriorBulb", Vector3(0.0, 2.18, -0.35), 6.4, 1.85, Color("#ffc46b"), 0.08, 0.48)

	# 2b. Soft interior bounce GI fill inside the shaded kiosk (warm wood/plaster indirect light)
	_add_lamp("KioskBounceFill", Vector3(0.15, 0.90, -0.55), 4.4, 0.78, Color("#ffad60"), 0.0, 0.42)

	# 3. Warm service-window spill illuminating the front counter & limestone promenade at dusk/night
	_add_lamp("KioskServiceSpill", Vector3(-0.35, 1.55, 1.55), 6.2, 1.10, Color("#ffaa4c"), 0.0, 0.0)


func get_time_weights() -> Dictionary:
	return {"day": _last_day_w, "dusk": _last_dusk_w, "night": _last_night_w}


func _add_lamp(label: String, pos: Vector3, light_range: float, peak_energy: float, tint: Color, bulb_radius: float, day_floor: float = 0.0) -> void:
	var light := OmniLight3D.new()
	light.name = label
	light.position = pos
	light.light_color = tint
	light.light_energy = 0.0
	light.omni_range = light_range
	light.omni_attenuation = 1.45
	# Mobile-first GL Compatibility: keep point lights shadowless (zero extra shadow passes).
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	_lamp_lights.append({"light": light, "peak_energy": peak_energy, "tint": tint, "day_floor": day_floor})

	if bulb_radius > 0.0:
		var mesh := SphereMesh.new()
		mesh.radius = bulb_radius
		mesh.height = bulb_radius * 2.0
		mesh.radial_segments = 8
		mesh.rings = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#e8dec8")
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 0.0
		mat.roughness = 0.35
		mesh.material = mat
		var node := MeshInstance3D.new()
		node.name = label + "Globe"
		node.mesh = mesh
		node.position = pos + Vector3(0.0, 0.08, 0.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_bulb_materials.append(mat)


func set_water_pixel_snap(density: float) -> void:
	if _water_material != null:
		_water_material.set_shader_parameter("pixel_snap_density", density)


func apply_water_config(cfg: Dictionary) -> void:
	var style := str(cfg.get("water_style", "hybrid"))
	var density := 16.0 if style == "hybrid" else 12.0 if style == "calm_pixel" else 0.0
	var speed := clampf(float(cfg.get("water_speed", 0.48)), 0.0, 1.5)
	var foam := clampf(float(cfg.get("water_foam", 0.58)), 0.0, 1.0)
	_water_glint_mult = clampf(float(cfg.get("water_glint", 0.85)), 0.0, 1.5)
	_water_refl_mult = clampf(float(cfg.get("water_reflections", 1.0)), 0.0, 1.5)
	if style == "calm_pixel":
		speed *= 0.65
		_water_glint_mult *= 0.55
	if _water_material != null:
		_water_material.set_shader_parameter("pixel_snap_density", density)
		_water_material.set_shader_parameter("wave_speed", speed)
		_water_material.set_shader_parameter("foam_strength", foam)
		_water_material.set_shader_parameter("reflection_strength", _water_refl_mult)
	_last_minutes = -1.0


func _find_water_material() -> void:
	if _roof == null or _roof.get_parent() == null:
		return
	var water_node := _roof.get_parent().get_node_or_null("NileWaterSurface") as MeshInstance3D
	if water_node != null and water_node.mesh != null:
		var mat := water_node.mesh.surface_get_material(0)
		if mat is ShaderMaterial:
			_water_material = mat


func _find_sign_material() -> void:
	if _roof == null:
		return
	var sign_node := _roof.get_node_or_null("KioskSignArabic") as MeshInstance3D
	if sign_node != null and sign_node.mesh != null:
		var mat := sign_node.mesh.surface_get_material(0)
		if mat is StandardMaterial3D:
			_sign_material = mat


func _update_equipment_states(session: GameSession, props_root: Node3D, delta: float) -> void:
	if props_root == null or _equipment_root == null:
		return
	var eq_cfg: Dictionary = _atmosphere_data.get("equipment", {})
	var steam_cfg: Dictionary = _atmosphere_data.get("steam", {})
	var col_working := Color(str(eq_cfg.get("working", "#d9a24a")))
	var col_ready := Color(str(eq_cfg.get("ready", "#83bf7a")))
	var col_burnt := Color(str(eq_cfg.get("burnt", "#ca5141")))
	var rise_speed := clampf(float(steam_cfg.get("rise_speed", 35.0)) * 0.015, 0.25, 1.2)
	var lifetime := maxf(float(steam_cfg.get("lifetime", 1.3)), 0.4)

	var seen: Dictionary = {}
	for child in props_root.get_children():
		if not (child is Node3D):
			continue
		var cname := str(child.name)
		if not cname.begins_with("Prop_"):
			continue
		var instance_id := cname.trim_prefix("Prop_")
		var stations := session.items.station_ids(StringName(instance_id))
		if stations.is_empty():
			continue

		# Read live workflow state across this piece's stations (matches EquipmentView).
		var active_state: Dictionary = {}
		for st in stations:
			var s := session.workflow.active_at(StringName(st))
			if not s.is_empty():
				active_state = s
				break

		seen[instance_id] = true
		var fx := _ensure_equipment_fx(instance_id)
		var root_node: Node3D = fx.root
		root_node.position = (child as Node3D).position

		if active_state.is_empty():
			root_node.visible = false
			continue

		root_node.visible = true
		var step_data: Dictionary = active_state.definition.steps[int(active_state.step_index)]
		var elapsed := float(active_state.elapsed)
		var duration := maxf(float(step_data.duration), 0.01)
		var progress := clampf(elapsed / duration, 0.0, 1.0)
		var is_ready := elapsed >= duration
		var is_burnt := step_data.has("burnt_after") and elapsed >= float(step_data.burnt_after)

		var state_col := col_burnt if is_burnt else col_ready if is_ready else col_working
		var pulse := 0.85 + 0.25 * sin(_anim_time * (7.0 if is_burnt else 4.0))

		# Update status orb & progress fill bar
		var fill_mat: StandardMaterial3D = fx.fill_mat
		fill_mat.albedo_color = state_col
		fill_mat.emission = state_col
		fill_mat.emission_energy_multiplier = 1.4 * pulse

		var fill_bar: MeshInstance3D = fx.fill_bar
		fill_bar.scale.x = maxf(progress, 0.05)
		fill_bar.position.x = -0.22 * (1.0 - maxf(progress, 0.05))

		var glow_mat: StandardMaterial3D = fx.glow_mat
		glow_mat.albedo_color = state_col
		glow_mat.emission = state_col
		glow_mat.emission_energy_multiplier = 2.0 * pulse

		# Update lightweight pooled pixel steam puffs
		var puffs: Array = fx.puffs
		for i in range(puffs.size()):
			var puff: MeshInstance3D = puffs[i]
			var phase := fposmod((_anim_time / lifetime) + float(i) / float(puffs.size()), 1.0)
			var y_off := 0.34 + phase * rise_speed * lifetime
			var drift_x := sin(_anim_time * 2.2 + float(i) * 1.7) * 0.055 * phase
			var drift_z := cos(_anim_time * 1.9 + float(i) * 1.3) * 0.045 * phase
			puff.position = Vector3(drift_x, y_off, drift_z)
			var s := lerpf(0.055, 0.115, phase) * (1.0 - maxf(phase - 0.72, 0.0) / 0.28)
			puff.scale = Vector3.ONE * maxf(s, 0.01)
			var pmat: StandardMaterial3D = fx.puff_mat
			pmat.albedo_color = Color("#4a3b36") if is_burnt else Color("#f2eee4")

	# Hide FX for any removed/stored equipment
	for existing_id in _equipment_nodes.keys():
		if not seen.has(existing_id):
			(_equipment_nodes[existing_id].root as Node3D).visible = false


func _ensure_equipment_fx(instance_id: String) -> Dictionary:
	if _equipment_nodes.has(instance_id):
		return _equipment_nodes[instance_id]

	var root := Node3D.new()
	root.name = "FX_" + instance_id
	root.visible = false
	_equipment_root.add_child(root)

	# 1. Warm burner / kettle base glow disc
	var glow_mesh := CylinderMesh.new()
	glow_mesh.top_radius = 0.14
	glow_mesh.bottom_radius = 0.15
	glow_mesh.height = 0.025
	glow_mesh.radial_segments = 8
	var glow_mat := StandardMaterial3D.new()
	glow_mat.emission_enabled = true
	glow_mat.roughness = 0.4
	glow_mesh.material = glow_mat
	var glow := MeshInstance3D.new()
	glow.mesh = glow_mesh
	glow.position = Vector3(0.0, 0.03, 0.0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)

	# 2. Clean floating progress bar (unshaded, faces dimetric camera cleanly)
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0.0, 0.62, 0.0)
	bar_root.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	root.add_child(bar_root)

	var bg_mesh := BoxMesh.new()
	bg_mesh.size = Vector3(0.48, 0.065, 0.025)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color("#1e1a16")
	bg_mesh.material = bg_mat
	var bg_bar := MeshInstance3D.new()
	bg_bar.mesh = bg_mesh
	bg_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_root.add_child(bg_bar)

	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(0.44, 0.042, 0.032)
	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.emission_enabled = true
	fill_mesh.material = fill_mat
	var fill_bar := MeshInstance3D.new()
	fill_bar.mesh = fill_mesh
	fill_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_root.add_child(fill_bar)

	# 3. Lightweight pooled rising pixel steam cubes
	var puff_mesh := BoxMesh.new()
	puff_mesh.size = Vector3.ONE
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color("#f2eee4")
	puff_mat.roughness = 0.95
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mesh.material = puff_mat
	var puffs: Array = []
	for i in range(STEAM_PUFFS_PER_STATION):
		var p := MeshInstance3D.new()
		p.mesh = puff_mesh
		p.scale = Vector3.ONE * 0.06
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
		puffs.append(p)

	var bundle := {
		"root": root,
		"glow_mat": glow_mat,
		"fill_mat": fill_mat,
		"fill_bar": fill_bar,
		"puff_mat": puff_mat,
		"puffs": puffs,
	}
	_equipment_nodes[instance_id] = bundle
	return bundle


static func _blend3(a: Color, b: Color, c: Color, wa: float, wb: float, wc: float) -> Color:
	return Color(
		a.r * wa + b.r * wb + c.r * wc,
		a.g * wa + b.g * wb + c.g * wc,
		a.b * wa + b.b * wb + c.b * wc,
		1.0
	)
