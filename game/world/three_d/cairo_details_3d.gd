extends RefCounted
## Batched early-2000s Cairo lived-in small details for Kiosk, Rooftop, and Market Alley.
## Every location's clutter is merged into 1 MultiMeshInstance3D draw call (shadowless)
## to enrich visual storytelling without impacting mobile GL Compatibility budgets.


static func add_kiosk_details(parent: Node3D) -> void:
	var boxes: Array = []

	# 1. Classic Egyptian red-and-white painted Corniche curbstone segments along the sidewalk edge
	for i in range(18):
		var cx := -8.5 + float(i) * 1.0
		var col := Color("#b8392e") if i % 2 == 0 else Color("#e6dfd1")
		boxes.append([Vector3(cx, 0.055, 2.96), Vector3(0.96, 0.11, 0.14), col])

	# 2. Tea counter clutter (glass tea cups, sugar & tea tins, fresh mint jar) around (-1.6, 0.96, 0.15)
	boxes.append([Vector3(-1.82, 1.02, 0.22), Vector3(0.06, 0.10, 0.06), Color("#d7e8eb")])
	boxes.append([Vector3(-1.73, 1.02, 0.25), Vector3(0.06, 0.10, 0.06), Color("#b5622c")])
	boxes.append([Vector3(-1.64, 1.02, 0.21), Vector3(0.06, 0.10, 0.06), Color("#d7e8eb")])
	boxes.append([Vector3(-1.92, 1.04, 0.04), Vector3(0.11, 0.15, 0.11), Color("#c73a2b")]) # tea tin
	boxes.append([Vector3(-1.78, 1.04, 0.02), Vector3(0.11, 0.14, 0.11), Color("#2b6e56")]) # sugar tin
	boxes.append([Vector3(-1.32, 1.05, 0.18), Vector3(0.08, 0.14, 0.08), Color("#3f8a48")]) # fresh mint bunch

	# 3. Kebda station clutter (baladi bread stack, spicy pickled pepper tray, oil bottle) around (0.45, 0.96, 0.15)
	for b in range(3):
		boxes.append([Vector3(0.18, 0.99 + float(b) * 0.032, 0.24), Vector3(0.20, 0.026, 0.20), Color("#d4b17b")])
	boxes.append([Vector3(0.76, 1.00, 0.22), Vector3(0.22, 0.06, 0.16), Color("#9e9a90")]) # steel tray
	boxes.append([Vector3(0.76, 1.04, 0.22), Vector3(0.16, 0.04, 0.11), Color("#4f8734")]) # green peppers
	boxes.append([Vector3(0.92, 1.07, 0.06), Vector3(0.07, 0.20, 0.07), Color("#d9a938")]) # oil bottle

	# 4. Kiosk interior back-wall nostalgic props (vintage Cairo wall calendar, price board, cassette radio)
	boxes.append([Vector3(-1.45, 1.65, -1.86), Vector3(0.38, 0.48, 0.03), Color("#efe7d6")]) # wall calendar
	boxes.append([Vector3(-1.45, 1.78, -1.84), Vector3(0.34, 0.16, 0.02), Color("#2c5a6e")]) # calendar photo
	boxes.append([Vector3(-0.35, 1.72, -1.86), Vector3(0.72, 0.42, 0.04), Color("#24332a")]) # chalkboard menu
	boxes.append([Vector3(-0.35, 1.78, -1.83), Vector3(0.56, 0.035, 0.02), Color("#f2e9d0")]) # chalk line 1
	boxes.append([Vector3(-0.35, 1.69, -1.83), Vector3(0.48, 0.03, 0.02), Color("#e6c770")]) # chalk line 2
	# Small vintage cassette radio on back counter
	boxes.append([Vector3(-0.85, 1.06, -1.52), Vector3(0.32, 0.16, 0.12), Color("#2b2d30")])
	boxes.append([Vector3(-0.92, 1.06, -1.45), Vector3(0.08, 0.08, 0.02), Color("#5c6168")])
	boxes.append([Vector3(-0.78, 1.06, -1.45), Vector3(0.08, 0.08, 0.02), Color("#5c6168")])

	_batch_colored(parent, "CairoKioskSmallDetails", boxes)


static func add_rooftop_details(parent: Node3D) -> void:
	var boxes: Array = []

	# 1. Woven Egyptian kilim rug centered in the rooftop room floor
	boxes.append([Vector3(0.0, 0.014, 0.15), Vector3(2.15, 0.018, 1.45), Color("#8c3228")])
	boxes.append([Vector3(0.0, 0.019, 0.15), Vector3(1.85, 0.012, 1.15), Color("#c48a3b")])
	boxes.append([Vector3(0.0, 0.023, 0.15), Vector3(1.25, 0.010, 0.68), Color("#2c4f57")])
	boxes.append([Vector3(0.0, 0.026, 0.15), Vector3(0.55, 0.008, 0.34), Color("#e3d2b0")])

	# 2. Terracotta Cairo water cooler (قُلة فخار) on a small wooden stand near the room door
	boxes.append([Vector3(-0.95, 0.18, 1.58), Vector3(0.36, 0.36, 0.36), Color("#6b4c32")])
	boxes.append([Vector3(-0.95, 0.50, 1.58), Vector3(0.20, 0.28, 0.20), Color("#b86b43")])
	boxes.append([Vector3(-0.95, 0.68, 1.58), Vector3(0.10, 0.12, 0.10), Color("#a65b36")])

	# 3. Desk nostalgic clutter (books, cassette radio, warm tea mug) near (1.9, 0.78, 0.6)
	boxes.append([Vector3(1.82, 0.80, 0.45), Vector3(0.24, 0.04, 0.18), Color("#2d5470")])
	boxes.append([Vector3(1.83, 0.84, 0.46), Vector3(0.22, 0.04, 0.16), Color("#9c3d2e")])
	boxes.append([Vector3(2.05, 0.85, 0.78), Vector3(0.26, 0.14, 0.11), Color("#2e3033")])
	boxes.append([Vector3(1.66, 0.83, 0.72), Vector3(0.08, 0.10, 0.08), Color("#e6dcc5")])

	# 4. Rooftop terrace clothesline with colorful early-2000s Cairo laundry (غسيل السطح)
	boxes.append([Vector3(-5.8, 1.15, 2.9), Vector3(0.08, 2.30, 0.08), Color("#59412b")])
	boxes.append([Vector3(-2.6, 1.15, 3.8), Vector3(0.08, 2.30, 0.08), Color("#59412b")])
	boxes.append([Vector3(-4.2, 2.08, 3.35), Vector3(3.35, 0.022, 0.022), Color("#38342e")])
	var laundry_cols := [Color("#d9d3c5"), Color("#3e6e8c"), Color("#c4553d"), Color("#d6a847"), Color("#4a7a5c")]
	for i in range(laundry_cols.size()):
		var t := (float(i) + 0.5) / float(laundry_cols.size())
		var lx := lerpf(-5.5, -2.9, t)
		var lz := lerpf(2.98, 3.72, t)
		var lh := 0.52 if i % 2 == 0 else 0.40
		boxes.append([Vector3(lx, 2.04 - lh * 0.5, lz), Vector3(0.42, lh, 0.04), laundry_cols[i]])

	# 5. Classic Cairo wooden rooftop pigeon coop (غية حمام) silhouette on a neighboring building
	boxes.append([Vector3(-8.2, 1.1, -6.2), Vector3(0.14, 2.2, 0.14), Color("#4a3624")])
	boxes.append([Vector3(-6.8, 1.1, -6.2), Vector3(0.14, 2.2, 0.14), Color("#4a3624")])
	boxes.append([Vector3(-7.5, 2.35, -6.2), Vector3(1.75, 0.95, 1.25), Color("#6e5034")])
	boxes.append([Vector3(-7.5, 2.92, -6.2), Vector3(1.95, 0.14, 1.45), Color("#523a24")])

	_batch_colored(parent, "CairoRooftopSmallDetails", boxes)


static func add_market_details(parent: Node3D) -> void:
	var boxes: Array = []

	# 1. Hanging brass Cairo lanterns (فوانيس نحاس) suspended beneath each of the 6 shopfront awnings
	for sx in [-7.5, -4.5, -1.5, 1.5, 4.5, 7.5]:
		boxes.append([Vector3(sx, 2.18, -1.85), Vector3(0.02, 0.24, 0.02), Color("#302820")])
		boxes.append([Vector3(sx, 1.98, -1.85), Vector3(0.14, 0.22, 0.14), Color("#d49a38")])
		boxes.append([Vector3(sx, 1.98, -1.85), Vector3(0.16, 0.04, 0.16), Color("#8c5e1c")])

	# 2. Hanging kilim carpet & colorful fabric bolts at homewares stall (x = 1.5)
	boxes.append([Vector3(2.45, 1.45, -3.22), Vector3(0.58, 1.15, 0.05), Color("#9c2e28")])
	boxes.append([Vector3(2.45, 1.45, -3.19), Vector3(0.38, 0.78, 0.03), Color("#d9a13b")])
	boxes.append([Vector3(2.45, 1.45, -3.17), Vector3(0.18, 0.42, 0.02), Color("#264f5e")])

	# 3. Brass scoops & woven spice baskets beside Attar sacks (x = -4.5)
	boxes.append([Vector3(-5.15, 0.16, -1.78), Vector3(0.32, 0.30, 0.32), Color("#9e7a4b")])
	boxes.append([Vector3(-5.15, 0.33, -1.78), Vector3(0.24, 0.08, 0.24), Color("#c94628")])

	# 4. Small street tea tray on foreground cafe table (-5.8, 0.72, 2.75)
	boxes.append([Vector3(-5.62, 0.76, 2.86), Vector3(0.24, 0.02, 0.24), Color("#b59a5c")])
	boxes.append([Vector3(-5.65, 0.82, 2.84), Vector3(0.05, 0.09, 0.05), Color("#c76e2c")])
	boxes.append([Vector3(-5.58, 0.82, 2.89), Vector3(0.05, 0.09, 0.05), Color("#c76e2c")])

	_batch_colored(parent, "CairoMarketSmallDetails", boxes)


static func _batch_colored(parent: Node3D, label: String, entries: Array) -> void:
	if entries.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
