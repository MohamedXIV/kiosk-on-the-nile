extends RefCounted
## Cozy early-2000s Cairo Market Alley (سوق القاهرة — العتبة / خان الخليلي) 3D presentation (#77).
## Presentation-only live 3D scene rendered behind MarketHub and ShopPanel when browsing the market in 3D mode.
## Preserves 100% of existing shopping, inventory, lots, receipts, merchant referrals, and travel logic.

const COUNTER_GLB: PackedScene = preload("res://assets/three_d/kiosk/counter.glb")
const FRIDGE_GLB: PackedScene = preload("res://assets/three_d/kiosk/fridge.glb")
const TEA_GLB: PackedScene = preload("res://assets/three_d/kiosk/tea_station.glb")
const KEBDA_GLB: PackedScene = preload("res://assets/three_d/kiosk/kebda_grill.glb")
const TABLE_GLB: PackedScene = preload("res://assets/three_d/kiosk/cafe_table.glb")
const STOOL_GLB: PackedScene = preload("res://assets/three_d/kiosk/cafe_stool.glb")
const CRATE_GLB: PackedScene = preload("res://assets/three_d/kiosk/soda_crate.glb")
const POT_GLB: PackedScene = preload("res://assets/three_d/kiosk/rooftop_plant_pot.glb")
const LAMP_GLB: PackedScene = preload("res://assets/three_d/kiosk/corniche_lamp.glb")

const TEX_PAVEMENT: Texture2D = preload("res://assets/three_d/textures/pavement_limestone.png")
const TEX_PLASTER: Texture2D = preload("res://assets/three_d/textures/kiosk_wall_plaster.png")
const TEX_TEAL: Texture2D = preload("res://assets/three_d/textures/kiosk_wall_teal.png")


static func build_static_alley(parent: Node3D) -> Dictionary:
	# 1. Warm Cairo limestone cobble alley floor (-14..14, -7..8)
	_textured_box(parent, "MarketAlleyFloor", Vector3(0.0, -0.10, 0.5), Vector3(28.0, 0.20, 15.0), TEX_PAVEMENT, 0.30, Color("#d8ccb4"), false)
	# Central stone runner path down the bazaar
	_box(parent, "MarketCenterRunner", Vector3(0.0, 0.006, 0.6), Vector3(24.0, 0.012, 2.4), Color("#b4a38a"), 0.95, false)

	# 2. North row of historic Cairo bazaar shopfronts (-Z = -3.4) with 2nd-story residential facades & mashrabiya shutters
	_textured_box(parent, "NorthFacadeLower", Vector3(0.0, 1.50, -3.7), Vector3(24.0, 3.0, 0.5), TEX_PLASTER, 0.28, Color("#d9c7ab"), true)
	_textured_box(parent, "NorthFacadeUpper", Vector3(0.0, 4.70, -3.75), Vector3(24.0, 3.4, 0.6), TEX_PLASTER, 0.28, Color("#c7b293"), false)
	_box(parent, "NorthCornice", Vector3(0.0, 3.02, -3.40), Vector3(24.2, 0.16, 0.36), Color("#9d8568"), 0.92, false)
	_box(parent, "NorthParapet", Vector3(0.0, 6.50, -3.55), Vector3(24.2, 0.22, 0.55), Color("#b59f80"), 0.92, false)

	# West cross-alley building closing the far-left skyline
	_textured_box(parent, "WestFacade", Vector3(-11.8, 3.1, 0.4), Vector3(0.8, 6.4, 12.0), TEX_PLASTER, 0.28, Color("#bfaa8c"), false)
	_box(parent, "WestArchTrim", Vector3(-11.35, 2.7, 0.6), Vector3(0.25, 0.4, 4.6), Color("#6b4c32"), 0.90, false)

	# 3. Six distinct Cairo shopfronts matching MarketHub.STORES:
	#    market (produce/grocer), attar (spices), cookware (copper/brass), homewares (pottery/rugs), appliances, second_hand
	var stall_specs := [
		{"id": "market",      "x": -7.5, "awning": Color("#2e6b4e"), "stripe": Color("#e8dcc2"), "sign": Color("#214f3a")},
		{"id": "attar",       "x": -4.5, "awning": Color("#9c3d2e"), "stripe": Color("#e8b85a"), "sign": Color("#6e261c")},
		{"id": "cookware",    "x": -1.5, "awning": Color("#b56c2c"), "stripe": Color("#f0dec0"), "sign": Color("#75441a")},
		{"id": "homewares",   "x":  1.5, "awning": Color("#2a556e"), "stripe": Color("#e8dcc2"), "sign": Color("#1d3c4f")},
		{"id": "appliances",  "x":  4.5, "awning": Color("#465d6e"), "stripe": Color("#d9e0e5"), "sign": Color("#2c3c47")},
		{"id": "second_hand", "x":  7.5, "awning": Color("#7d4f38"), "stripe": Color("#dec69e"), "sign": Color("#543322")},
	]

	var shutter_boxes: Array = []
	var lit_window_boxes: Array = []
	var awning_boxes: Array = []
	var prop_boxes: Array = []

	for idx in range(stall_specs.size()):
		var st: Dictionary = stall_specs[idx]
		var sx: float = st.x
		# Dark recessed shop doorway + wooden jambs
		shutter_boxes.append([Vector3(sx, 1.25, -3.40), Vector3(2.2, 2.5, 0.16), Color("#261c16")])
		shutter_boxes.append([Vector3(sx - 1.18, 1.35, -3.32), Vector3(0.16, 2.7, 0.24), Color("#5e4028")])
		shutter_boxes.append([Vector3(sx + 1.18, 1.35, -3.32), Vector3(0.16, 2.7, 0.24), Color("#5e4028")])
		# Shop fascia signboard above awning
		prop_boxes.append([Vector3(sx, 2.78, -3.28), Vector3(2.55, 0.34, 0.10), st.sign])

		# Slanted striped Cairo fabric awning (alternating 5 strips for authentic bazaar look)
		var strip_w := 2.65 / 5.0
		for s_i in range(5):
			var strip_x := sx - 1.325 + strip_w * (float(s_i) + 0.5)
			var col: Color = st.awning if s_i % 2 == 0 else st.stripe
			var aw := _box(parent, "Awning_%s_%d" % [st.id, s_i], Vector3(strip_x, 2.34, -2.55), Vector3(strip_w + 0.01, 0.07, 1.75), col, 0.90, true)
			aw.rotation.x = deg_to_rad(14.0)
		# Awning side timber posts
		shutter_boxes.append([Vector3(sx - 1.26, 1.10, -1.78), Vector3(0.08, 2.20, 0.08), Color("#4a3320")])
		shutter_boxes.append([Vector3(sx + 1.26, 1.10, -1.78), Vector3(0.08, 2.20, 0.08), Color("#4a3320")])

		# Upper apartment shuttered windows + warm glowing night glass
		shutter_boxes.append([Vector3(sx, 4.55, -3.38), Vector3(1.25, 1.55, 0.14), Color("#2d4741") if idx % 2 == 0 else Color("#523a28")])
		lit_window_boxes.append([Vector3(sx, 4.55, -3.33), Vector3(0.82, 1.12, 0.08), Color("#ffcf7a")])
		if idx % 2 == 1:
			# Small Cairo balcony slab & railing
			shutter_boxes.append([Vector3(sx, 3.68, -3.05), Vector3(1.95, 0.14, 0.68), Color("#b4a38c")])
			shutter_boxes.append([Vector3(sx, 4.08, -2.74), Vector3(1.95, 0.68, 0.08), Color("#273033")])

		# Shop-specific display counters & sculpted GLB goods out front
		_place_stall_props(parent, st.id, sx, prop_boxes)

	# 4. Foreground south-side low market crates, tea cart, & potted herbs (framing the lower alley without blocking camera)
	_instance_glb(parent, TABLE_GLB, Vector3(-5.8, 0.0, 2.75), deg_to_rad(8.0))
	_instance_glb(parent, STOOL_GLB, Vector3(-6.45, 0.0, 2.85), deg_to_rad(20.0))
	_instance_glb(parent, STOOL_GLB, Vector3(-5.15, 0.0, 2.85), deg_to_rad(-15.0))
	_instance_glb(parent, TEA_GLB, Vector3(-5.8, 0.72, 2.75), deg_to_rad(12.0))
	_instance_glb(parent, CRATE_GLB, Vector3(0.8, 0.0, 2.95), deg_to_rad(-10.0))
	_instance_glb(parent, CRATE_GLB, Vector3(1.32, 0.0, 2.90), deg_to_rad(6.0))
	_instance_glb(parent, CRATE_GLB, Vector3(1.05, 0.28, 2.92), deg_to_rad(14.0))
	_instance_glb(parent, POT_GLB, Vector3(-9.6, 0.0, -1.6), 0.4)
	_instance_glb(parent, POT_GLB, Vector3(9.4, 0.0, -1.6), 1.9)
	_instance_glb(parent, LAMP_GLB, Vector3(-9.5, 0.0, 2.4), 0.0)
	_instance_glb(parent, LAMP_GLB, Vector3(6.8, 0.0, 2.4), 0.0)

	# Batch all static architectural trim, shutters, and colorful bazaar goods into 3 draw calls!
	_batch_colored(parent, "MarketShuttersAndPosts", shutter_boxes, true)
	_batch_colored(parent, "MarketStallGoods", prop_boxes, true)
	var lit_mat := StandardMaterial3D.new()
	lit_mat.albedo_color = Color("#24333a")
	lit_mat.roughness = 0.6
	lit_mat.emission_enabled = true
	lit_mat.emission = Color("#ffbe5c")
	lit_mat.emission_energy_multiplier = 0.0
	_batch_uniform(parent, "MarketUpperWindowsLit", lit_window_boxes, lit_mat, false)

	# 5. Overhead Cairo festival string lights zigzagging across the alley + warm OmniLight3Ds
	var bulb_mats: Array[StandardMaterial3D] = []
	var alley_lights: Array[OmniLight3D] = []
	var wire_boxes: Array = []
	for i in range(7):
		var bx := -7.5 + float(i) * 2.5
		var sag := sin(float(i) * 0.9) * 0.14
		var bp := Vector3(bx, 3.05 - sag, -0.35 + (0.65 if i % 2 == 0 else -0.65))
		wire_boxes.append([bp + Vector3(0.0, 0.12, 0.0), Vector3(2.6, 0.025, 0.025), Color("#26221e")])

		var bmesh := SphereMesh.new()
		bmesh.radius = 0.085
		bmesh.height = 0.17
		bmesh.radial_segments = 8
		bmesh.rings = 4
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("#f0e3c2")
		bmat.emission_enabled = true
		bmat.emission = Color("#ffbe66")
		bmat.emission_energy_multiplier = 1.2
		bmat.roughness = 0.35
		bmesh.material = bmat
		var bnode := MeshInstance3D.new()
		bnode.name = "MarketStringBulb_%d" % i
		bnode.mesh = bmesh
		bnode.position = bp
		bnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(bnode)
		bulb_mats.append(bmat)

	_batch_colored(parent, "MarketStringWires", wire_boxes, false)

	for lx in [-6.0, 0.0, 6.0]:
		var light := OmniLight3D.new()
		light.name = "MarketAlleyLamp_%d" % int(lx)
		light.position = Vector3(lx, 2.75, -0.8)
		light.light_color = Color("#ffc46b")
		light.light_energy = 0.65
		light.omni_range = 8.5
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		parent.add_child(light)
		alley_lights.append(light)

	return {
		"lights": alley_lights,
		"bulb_mats": bulb_mats,
		"lit_mat": lit_mat,
	}


static func update_atmosphere(handles: Dictionary, day_w: float, dusk_w: float, night_w: float) -> void:
	if handles.is_empty():
		return
	var lamp_f := clampf(dusk_w * 0.80 + night_w * 1.0, 0.0, 1.0)
	var alley_e := day_w * 0.42 + dusk_w * 1.45 + night_w * 2.15
	for light in handles.get("lights", []):
		if is_instance_valid(light):
			light.light_energy = alley_e
			light.visible = true
	for bmat in handles.get("bulb_mats", []):
		if bmat is StandardMaterial3D:
			bmat.emission_energy_multiplier = 0.65 + 2.4 * lamp_f
			bmat.albedo_color = Color("#f0e3c2").lerp(Color("#ffc46b"), lamp_f)
	var lit_mat: Variant = handles.get("lit_mat")
	if lit_mat is StandardMaterial3D:
		lit_mat.emission_energy_multiplier = dusk_w * 0.70 + night_w * 1.75
		lit_mat.albedo_color = Color("#24333a").lerp(Color("#ffcf7a"), clampf(dusk_w * 0.6 + night_w, 0.0, 1.0))


static func _place_stall_props(parent: Node3D, stall_id: String, sx: float, prop_boxes: Array) -> void:
	match stall_id:
		"market":
			# Produce crates with tomatoes, greens, lemons, and bread
			_instance_glb(parent, CRATE_GLB, Vector3(sx - 0.65, 0.0, -2.15), deg_to_rad(5.0))
			_instance_glb(parent, CRATE_GLB, Vector3(sx + 0.05, 0.0, -2.18), deg_to_rad(-4.0))
			_instance_glb(parent, CRATE_GLB, Vector3(sx + 0.70, 0.0, -2.12), deg_to_rad(8.0))
			prop_boxes.append([Vector3(sx - 0.65, 0.34, -2.15), Vector3(0.42, 0.14, 0.32), Color("#c93c2b")])
			prop_boxes.append([Vector3(sx + 0.05, 0.34, -2.18), Vector3(0.42, 0.14, 0.32), Color("#4c8544")])
			prop_boxes.append([Vector3(sx + 0.70, 0.34, -2.12), Vector3(0.42, 0.14, 0.32), Color("#dfb23b")])
		"attar":
			# Cairo spice merchant burlap sacks (turmeric, hibiscus, cumin, sumac)
			var spice_cols := [Color("#d99a26"), Color("#8c2329"), Color("#b86b2b"), Color("#547842")]
			for i in range(4):
				var ox := sx - 0.85 + float(i) * 0.56
				prop_boxes.append([Vector3(ox, 0.28, -2.15), Vector3(0.42, 0.56, 0.42), Color("#bfa682")])
				prop_boxes.append([Vector3(ox, 0.60, -2.15), Vector3(0.32, 0.14, 0.32), spice_cols[i]])
		"cookware":
			# Copper/brass display counter with tea kettle & kebda grill
			_instance_glb(parent, COUNTER_GLB, Vector3(sx, 0.0, -2.45), 0.0)
			_instance_glb(parent, TEA_GLB, Vector3(sx - 0.55, 0.96, -2.45), deg_to_rad(15.0))
			_instance_glb(parent, KEBDA_GLB, Vector3(sx + 0.45, 0.96, -2.45), deg_to_rad(-10.0))
		"homewares":
			# Terracotta pots, stacked kilim rugs, & wooden table
			_instance_glb(parent, TABLE_GLB, Vector3(sx - 0.35, 0.0, -2.20), deg_to_rad(6.0))
			_instance_glb(parent, POT_GLB, Vector3(sx + 0.65, 0.0, -2.15), 0.5)
			prop_boxes.append([Vector3(sx - 0.35, 0.80, -2.20), Vector3(0.68, 0.12, 0.52), Color("#8c362c")])
			prop_boxes.append([Vector3(sx - 0.35, 0.90, -2.20), Vector3(0.62, 0.10, 0.46), Color("#c28942")])
		"appliances":
			# Display fridge & metal stand
			_instance_glb(parent, FRIDGE_GLB, Vector3(sx - 0.50, 0.0, -2.55), 0.0)
			_instance_glb(parent, COUNTER_GLB, Vector3(sx + 0.55, 0.0, -2.55), 0.0)
		"second_hand":
			# Eclectic second-hand stools, table, and stacked crates
			_instance_glb(parent, TABLE_GLB, Vector3(sx - 0.45, 0.0, -2.25), deg_to_rad(-12.0))
			_instance_glb(parent, STOOL_GLB, Vector3(sx + 0.35, 0.0, -2.05), deg_to_rad(25.0))
			_instance_glb(parent, CRATE_GLB, Vector3(sx + 0.85, 0.0, -2.30), deg_to_rad(-18.0))


static func _instance_glb(parent: Node3D, scene: PackedScene, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	if scene == null:
		return null
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = rot_y
	parent.add_child(inst)
	return inst


static func _textured_box(parent: Node3D, label: String, pos: Vector3, dim: Vector3, tex: Texture2D, scale: float, tint: Color, shadows: bool) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dim
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.roughness = 0.94
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = pos
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _box(parent: Node3D, label: String, pos: Vector3, dim: Vector3, col: Color, roughness: float = 0.92, shadows: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dim
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = pos
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _batch_colored(parent: Node3D, label: String, entries: Array, shadows: bool) -> void:
	if entries.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mesh.material = mat
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = entries.size()
	for i in range(entries.size()):
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(entries[i][1]), entries[i][0]))
		multi.set_instance_color(i, entries[i][2])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _batch_uniform(parent: Node3D, label: String, entries: Array, mat: StandardMaterial3D, shadows: bool) -> void:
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
		multi.set_instance_transform(i, Transform3D(Basis.from_scale(entries[i][1]), entries[i][0]))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
