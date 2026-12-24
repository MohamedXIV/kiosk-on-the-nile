extends Node3D
class_name CairoClothesline3D
## Organic, day-reactive early-2000s Cairo rooftop clothesline (منشر غسيل السطح).
## - Properly aligned galvanized-steel T-bar poles anchored in concrete blocks
## - Dual curved catenary ropes connecting exact pole crossbar eyelets
## - Sculpted subdivided cloth garments (shirt, galabeya, towel, bedsheet, trousers)
##   driven by a lightweight GL-Compatibility cloth wind shader (1 draw call for all cloth!)
## - Deterministic day-to-day variation (different outfits/colors each day, and empty on ~25% of days).

const CLOTH_SHADER := preload("res://game/world/three_d/shaders/cloth_wind_3d.gdshader")

const POLE_A := Vector3(-5.85, 0.0, 2.55)
const POLE_B := Vector3(-3.35, 0.0, 3.65)
const POLE_HEIGHT := 2.16
const CROSSBAR_HALF_W := 0.25
const ROPE_SAG := 0.13

const FABRIC_PALETTE := [
	Color("#e4dfd2"), # Sun-bleached cotton white/cream
	Color("#3e6e8c"), # Faded Nile denim blue
	Color("#c25840"), # Warm terracotta cotton
	Color("#d4a448"), # Sunlit ochre/mustard
	Color("#4d7a5e"), # Heritage sage green
	Color("#8e5b73"), # Muted plum/rose
	Color("#6c8899"), # Pale sky chambray
	Color("#b8895c"), # Warm linen tan
]

var _current_day: int = -1
var _cloth_mesh_inst: MeshInstance3D
var _pins_inst: MultiMeshInstance3D
var _dir: Vector3
var _perp: Vector3
var _span: float


func _init() -> void:
	name = "CairoClothesline3D"
	var delta := POLE_B - POLE_A
	_span = delta.length()
	_dir = delta / _span
	_perp = Vector3(-_dir.z, 0.0, _dir.x).normalized()


func build_structure() -> void:
	var static_boxes: Array = []
	var yaw := atan2(_dir.x, _dir.z)

	# 1. Two sturdy galvanized-steel T-bar poles in poured-concrete rooftop footings
	for p_base in [POLE_A, POLE_B]:
		# Concrete anchor footing
		static_boxes.append({"pos": p_base + Vector3(0.0, 0.07, 0.0), "size": Vector3(0.28, 0.14, 0.28), "rot_y": yaw, "color": Color("#9f9a90")})
		# Vertical galvanized steel pipe
		static_boxes.append({"pos": p_base + Vector3(0.0, POLE_HEIGHT * 0.5 + 0.05, 0.0), "size": Vector3(0.055, POLE_HEIGHT, 0.055), "rot_y": yaw, "color": Color("#636b70")})
		# Horizontal T-bar crossbar perpendicular to the clothesline span
		static_boxes.append({"pos": p_base + Vector3(0.0, POLE_HEIGHT + 0.04, 0.0), "size": Vector3(CROSSBAR_HALF_W * 2.0 + 0.10, 0.045, 0.045), "rot_y": yaw, "color": Color("#555d62")})
		# Small end-cap eyelets on the crossbar
		for side in [-1.0, 1.0]:
			var eye_pos: Vector3 = p_base + _perp * (side * CROSSBAR_HALF_W) + Vector3(0.0, POLE_HEIGHT + 0.04, 0.0)
			static_boxes.append({"pos": eye_pos, "size": Vector3(0.04, 0.06, 0.04), "rot_y": yaw, "color": Color("#3a4045")})

	# 2. Two curved catenary clotheslines connecting exact crossbar eyelets (10 segments each)
	var segs := 10
	for side in [-1.0, 1.0]:
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var p0 := _rope_point(side, t0)
			var p1 := _rope_point(side, t1)
			var mid := (p0 + p1) * 0.5
			var seg_v := p1 - p0
			var seg_len := seg_v.length()
			static_boxes.append({
				"pos": mid,
				"size": Vector3(0.016, 0.016, seg_len + 0.008),
				"look": seg_v.normalized(),
				"color": Color("#3c3832"),
			})

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.78
	bm.material = mat
	mm.mesh = bm
	mm.instance_count = static_boxes.size()
	for i in range(static_boxes.size()):
		var item: Dictionary = static_boxes[i]
		var b: Basis
		if item.has("look"):
			var f: Vector3 = item.look
			var right := Vector3.UP.cross(f).normalized()
			if right.length_squared() < 0.001:
				right = Vector3.RIGHT
			var up := f.cross(right).normalized()
			b = Basis(right, up, f) * Basis.from_scale(item.size)
		else:
			b = Basis(Vector3.UP, float(item.get("rot_y", 0.0))) * Basis.from_scale(item.size)
		mm.set_instance_transform(i, Transform3D(b, item.pos))
		mm.set_instance_color(i, item.color)
	var inst := MultiMeshInstance3D.new()
	inst.name = "ClotheslinePolesAndRopes"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(inst)

	_cloth_mesh_inst = MeshInstance3D.new()
	_cloth_mesh_inst.name = "HangingLaundryCloth"
	var cloth_mat := ShaderMaterial.new()
	cloth_mat.shader = CLOTH_SHADER
	cloth_mat.set_shader_parameter("wind_strength", 1.0)
	cloth_mat.set_shader_parameter("wind_speed", 1.35)
	cloth_mat.set_shader_parameter("wind_dir", _perp)
	_cloth_mesh_inst.material_override = cloth_mat
	_cloth_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_cloth_mesh_inst)

	_pins_inst = MultiMeshInstance3D.new()
	_pins_inst.name = "WoodenClothespins"
	_pins_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pins_inst)


func _rope_point(side: float, t: float) -> Vector3:
	var base := POLE_A.lerp(POLE_B, t) + _perp * (side * CROSSBAR_HALF_W)
	var sag := -ROPE_SAG * 4.0 * t * (1.0 - t)
	return Vector3(base.x, POLE_HEIGHT + 0.035 + sag, base.z)


func sync_day(day: int) -> void:
	if day == _current_day:
		return
	_current_day = day
	_rebuild_laundry_for_day(day)


func _rebuild_laundry_for_day(day: int) -> void:
	if not is_instance_valid(_cloth_mesh_inst):
		return
	# Deterministic RNG per in-game day:
	# Day 1 always shows a rich lived-in wash; other days vary cleanly and ~25% of days are empty (taken down).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(day * 7919 + 104729)
	var is_empty := (day > 1) and (rng.randf() < 0.28)
	if is_empty:
		_cloth_mesh_inst.mesh = null
		_cloth_mesh_inst.visible = false
		_pins_inst.visible = false
		return

	var garments: Array = []
	if day == 1:
		# Curated warm early-2000s Cairo wash on Day 1 across both lines
		garments = [
			{"side": 1.0,  "t": 0.18, "kind": "shirt",    "w": 0.44, "h": 0.56, "col": Color("#e4dfd2"), "accent": Color("#c8c1b2")},
			{"side": 1.0,  "t": 0.46, "kind": "galabeya", "w": 0.46, "h": 0.82, "col": Color("#3e6e8c"), "accent": Color("#2d546d")},
			{"side": 1.0,  "t": 0.78, "kind": "towel",    "w": 0.36, "h": 0.54, "col": Color("#c25840"), "accent": Color("#e3d2b0")},
			{"side": -1.0, "t": 0.30, "kind": "sheet",    "w": 0.74, "h": 0.72, "col": Color("#d6a847"), "accent": Color("#c49334")},
			{"side": -1.0, "t": 0.72, "kind": "trousers", "w": 0.40, "h": 0.70, "col": Color("#4a7a5c"), "accent": Color("#386147")},
		]
	else:
		var kinds := ["shirt", "galabeya", "towel", "sheet", "trousers"]
		var count := rng.randi_range(2, 5)
		var front_slots := [0.20, 0.50, 0.80]
		var back_slots := [0.28, 0.70]
		var all_slots: Array = []
		for t_f in front_slots:
			all_slots.append({"side": 1.0, "t": t_f + rng.randf_range(-0.04, 0.04)})
		for t_b in back_slots:
			all_slots.append({"side": -1.0, "t": t_b + rng.randf_range(-0.05, 0.05)})
		# Shuffle slots deterministically
		for i in range(all_slots.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = all_slots[i]
			all_slots[i] = all_slots[j]
			all_slots[j] = tmp
		for i in range(mini(count, all_slots.size())):
			var slot: Dictionary = all_slots[i]
			var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var base_col: Color = FABRIC_PALETTE[rng.randi_range(0, FABRIC_PALETTE.size() - 1)]
			var w := 0.42
			var h := 0.56
			match kind:
				"galabeya":
					w = 0.46; h = 0.82
				"sheet":
					w = 0.72; h = 0.70
				"trousers":
					w = 0.40; h = 0.70
				"towel":
					w = 0.36; h = 0.52
			garments.append({
				"side": slot.side,
				"t": clampf(float(slot.t), 0.14, 0.86),
				"kind": kind,
				"w": w,
				"h": h,
				"col": base_col,
				"accent": base_col.darkened(0.18),
			})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pin_transforms: Array = []

	for g_idx in range(garments.size()):
		var g: Dictionary = garments[g_idx]
		var phase := float(g_idx) * 1.73 + float(day) * 0.61
		_append_organic_garment(st, pin_transforms, g, phase)

	st.generate_normals()
	_cloth_mesh_inst.mesh = st.commit()
	_cloth_mesh_inst.visible = true

	# Build wooden clothespins MultiMesh
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := BoxMesh.new()
	pm.size = Vector3(0.022, 0.075, 0.026)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("#b58952")
	pmat.roughness = 0.86
	pm.material = pmat
	pmm.mesh = pm
	pmm.instance_count = pin_transforms.size()
	for i in range(pin_transforms.size()):
		pmm.set_instance_transform(i, pin_transforms[i])
	_pins_inst.multimesh = pmm
	_pins_inst.visible = true


func _append_organic_garment(st: SurfaceTool, pin_transforms: Array, g: Dictionary, phase: float) -> void:
	var side := float(g.side)
	var t_center := float(g.t)
	var w := float(g.w)
	var h := float(g.h)
	var kind := str(g.kind)
	var col: Color = g.col
	var accent: Color = g.accent

	var half_dt := (w * 0.5) / _span
	var t_left := clampf(t_center - half_dt, 0.05, 0.95)
	var t_right := clampf(t_center + half_dt, 0.05, 0.95)

	# Add two wooden clothespins gripping the rope near the garment's top corners
	var yaw := atan2(_dir.x, _dir.z)
	for pt in [lerpf(t_left, t_right, 0.16), lerpf(t_left, t_right, 0.84)]:
		var p_rope := _rope_point(side, pt)
		pin_transforms.append(Transform3D(Basis(Vector3.UP, yaw), p_rope + Vector3(0.0, 0.018, 0.0)))

	# Build a subdivided organic 8x10 cloth grid with sculpted silhouette & natural 3D vertical drape folds
	var nx := 8
	var ny := 10
	var grid_verts: Array = []
	var grid_uvs: Array = []
	var grid_cols: Array = []
	var grid_mask: Array = []

	for iy in range(ny + 1):
		var v := float(iy) / float(ny) # 0 = top rope, 1 = bottom hem
		var row_v: Array = []
		var row_uv: Array = []
		var row_c: Array = []
		var row_m: Array = []
		for ix in range(nx + 1):
			var u := float(ix) / float(nx) # 0 = left edge, 1 = right edge
			var cx := (u - 0.5) * 2.0      # -1 .. +1
			var t_rope := lerpf(t_left, t_right, u)
			var top_p := _rope_point(side, t_rope)

			# Sculpt silhouette width modulation & organic garment cut
			var width_scale := 1.0
			var keep := true
			var top_sag := 0.0
			var hem_curve := 0.0
			var vert_col := col

			match kind:
				"shirt":
					# Flared short sleeves at top (v < 0.36), narrower torso below
					if v < 0.34:
						width_scale = lerpf(1.0, 1.24, sin((v / 0.34) * PI))
					else:
						width_scale = 0.78 + 0.05 * sin(v * PI)
					# Gentle collar dip at top center
					if v < 0.12 and absf(cx) < 0.30:
						top_sag = 0.045 * (1.0 - absf(cx) / 0.30) * (1.0 - v / 0.12)
					hem_curve = 0.025 * (1.0 - cx * cx)
				"galabeya":
					# Slightly wider shoulders tapering softly then flaring gently at the bottom hem
					width_scale = 0.86 + 0.20 * v
					if v < 0.10 and absf(cx) < 0.25:
						top_sag = 0.04 * (1.0 - absf(cx) / 0.25)
					# Subtle neckline/chest embroidery stripe
					if v > 0.10 and v < 0.24 and absf(cx) < 0.14:
						vert_col = accent
					hem_curve = 0.03 * cos(cx * PI * 0.5)
				"towel":
					width_scale = 0.96 + 0.04 * sin(v * PI)
					# Woven decorative horizontal stripe bands near bottom & top
					if (v > 0.76 and v < 0.86) or (v > 0.12 and v < 0.18):
						vert_col = accent
				"sheet":
					# Wide bedsheet sagging softly in the middle between the two clothespins
					width_scale = 1.0 + 0.04 * sin(v * PI)
					top_sag = 0.055 * (1.0 - cx * cx) * (1.0 - v * 0.65)
					hem_curve = 0.035 * (1.0 - cx * cx)
				"trousers":
					width_scale = 0.96 - 0.10 * v
					# Clean open gap between the two trouser legs below the crotch (v > 0.38)
					if v > 0.38 and absf(cx) < 0.14:
						keep = false
					if v < 0.12:
						vert_col = accent # waistband

			# Natural organic vertical cloth drape folds (subtle 3D waviness perpendicular to the rope)
			var fold_amp := 0.028 * (0.25 + 0.75 * v)
			var fold := sin(u * PI * 3.0 + phase * 0.5) * fold_amp + cos(u * PI * 5.0 - v * 1.4) * (fold_amp * 0.45)
			# Subtle fabric shading baked into folds so it reads richly in pixelized 3D
			var fold_shade := clampf(1.0 + (fold / 0.045) * 0.07 - v * 0.05, 0.84, 1.08)
			vert_col = Color(vert_col.r * fold_shade, vert_col.g * fold_shade, vert_col.b * fold_shade, 1.0)

			var center_top := _rope_point(side, t_center)
			var along_offset := (top_p - center_top) * width_scale
			var pos := center_top + along_offset + Vector3(0.0, -(v * h + top_sag + hem_curve), 0.0) + _perp * fold

			row_v.append(pos)
			row_uv.append(Vector2(u, v))
			row_c.append(vert_col)
			row_m.append(keep)
		grid_verts.append(row_v)
		grid_uvs.append(row_uv)
		grid_cols.append(row_c)
		grid_mask.append(row_m)

	var uv2 := Vector2(phase, 0.0)
	for iy in range(ny):
		for ix in range(nx):
			if not (grid_mask[iy][ix] and grid_mask[iy][ix + 1] and grid_mask[iy + 1][ix] and grid_mask[iy + 1][ix + 1]):
				continue
			var v00: Vector3 = grid_verts[iy][ix]
			var v10: Vector3 = grid_verts[iy][ix + 1]
			var v01: Vector3 = grid_verts[iy + 1][ix]
			var v11: Vector3 = grid_verts[iy + 1][ix + 1]
			var u00: Vector2 = grid_uvs[iy][ix]
			var u10: Vector2 = grid_uvs[iy][ix + 1]
			var u01: Vector2 = grid_uvs[iy + 1][ix]
			var u11: Vector2 = grid_uvs[iy + 1][ix + 1]
			var c00: Color = grid_cols[iy][ix]
			var c10: Color = grid_cols[iy][ix + 1]
			var c01: Color = grid_cols[iy + 1][ix]
			var c11: Color = grid_cols[iy + 1][ix + 1]

			# Triangle 1
			st.set_color(c00); st.set_uv(u00); st.set_uv2(uv2); st.add_vertex(v00)
			st.set_color(c10); st.set_uv(u10); st.set_uv2(uv2); st.add_vertex(v10)
			st.set_color(c11); st.set_uv(u11); st.set_uv2(uv2); st.add_vertex(v11)
			# Triangle 2
			st.set_color(c00); st.set_uv(u00); st.set_uv2(uv2); st.add_vertex(v00)
			st.set_color(c11); st.set_uv(u11); st.set_uv2(uv2); st.add_vertex(v11)
			st.set_color(c01); st.set_uv(u01); st.set_uv2(uv2); st.add_vertex(v01)
