extends SceneTree
## Visual & functional qualification probe for the 3 upgraded advanced stations:
##   1. Electric Deep Fryer (FryerWorkspaceArt) — Cairo Night bubbling oil
##   2. Brick & Cast-Iron Oven (OvenWorkspaceArt) — Cairo Noon warm baking
##   3. Shawarma Rotisserie (ShawarmaWorkspaceArt) — Cairo Night roasting & plating

const OUT_DIR := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output"


func _init() -> void:
	call_deferred("_run")


func _make_card(title_text: String, badge_text: String, footer_text: String, art: Control) -> Control:
	var bg := ColorRect.new()
	bg.color = Color("#162936")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CozyTheme.DUSK_LOW
	sb.border_color = CozyTheme.ESPRESSO_INK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(14)
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = Vector2(204, 68)
	frame.size = Vector2(872, 584)
	bg.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	frame.add_child(vb)

	var hdr_panel := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = CozyTheme.TERRACOTTA
	hsb.border_color = CozyTheme.ESPRESSO_INK
	hsb.set_border_width_all(2)
	hsb.set_corner_radius_all(10)
	hsb.set_content_margin_all(10)
	hdr_panel.add_theme_stylebox_override("panel", hsb)
	vb.add_child(hdr_panel)

	var hb := HBoxContainer.new()
	hdr_panel.add_child(hb)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.add_theme_font_override("font", CozyTheme.display_font())
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", CozyTheme.IVORY)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)

	var pill := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = CozyTheme.AMBER
	psb.border_color = CozyTheme.ESPRESSO_INK
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(12)
	psb.content_margin_left = 12
	psb.content_margin_right = 12
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", psb)
	hb.add_child(pill)

	var plbl := Label.new()
	plbl.text = badge_text
	plbl.add_theme_font_override("font", CozyTheme.display_font())
	plbl.add_theme_font_size_override("font_size", 13)
	plbl.add_theme_color_override("font_color", CozyTheme.ESPRESSO_INK)
	pill.add_child(plbl)

	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(art)

	var foot := Label.new()
	foot.text = footer_text
	foot.add_theme_font_override("font", CozyTheme.body_font())
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", CozyTheme.MUTED)
	vb.add_child(foot)

	return bg


func _capture_card(card: Control, filename: String) -> void:
	root.add_child(card)
	for _i in range(6):
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	root.remove_child(card)
	card.queue_free()
	await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	root.size = Vector2i(1280, 720)
	await process_frame

	# 1. Electric Deep Fryer — Cairo Night, bubbling medium oil
	var fryer := FryerWorkspaceArt.new()
	fryer.set_lighting_for_minute(21 * 60 + 15)
	fryer.set_inventory_bins([
		{"id": "oil", "label_ar": "زيت", "label_en": "Oil", "sprite_key": "oil", "stock": 8, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "spices", "label_ar": "توابل", "label_en": "Spices", "sprite_key": "spice", "stock": 5, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "lemon", "label_ar": "ليمون", "label_en": "Lemon", "sprite_key": "lemon", "stock": 0, "dose": 0, "pinned": false, "unlocked": true},
	])
	fryer.update_state({
		"kind": "passive_heat",
		"food": "potato_fried",
		"heat": "medium",
		"ratio": 0.72,
		"portions": 4,
		"total": 4,
		"capacity": 4,
		"sellable": true,
		"texture_stage": "golden",
	})
	var c1 := _make_card(
		"Electric Deep Fryer — 1:1 Countertop Vat + Aseprite Bubbles",
		"21:15 Cairo Night · Oil Medium",
		"1:1 Kiosk Electric Fryer · Aseprite Animated Basket & Steam · Modular Inventory Bins",
		fryer
	)
	await _capture_card(c1, "fryer_workbench_night.png")

	# 2. Brick & Cast-Iron Oven — Cairo Noon, baking 6 golden baladi loaves
	var oven := OvenWorkspaceArt.new()
	oven.set_lighting_for_minute(12 * 60 + 30)
	oven.set_inventory_bins([
		{"id": "oil", "label_ar": "زيت", "label_en": "Oil", "sprite_key": "oil", "stock": 6, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "spices", "label_ar": "توابل", "label_en": "Spices", "sprite_key": "spice", "stock": 9, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "onion", "label_ar": "بصل", "label_en": "Onion", "sprite_key": "onion", "stock": 4, "dose": 0, "pinned": false, "unlocked": true},
	])
	oven.update_state({
		"kind": "batch_hold",
		"device": "oven",
		"heat": "low",
		"ratio": 1.0,
		"portions": 6,
		"total": 6,
		"capacity": 6,
		"sellable": true,
	})
	var c2 := _make_card(
		"Brick & Cast-Iron Oven — 1:1 Egyptian Bakery Hearth + Baladi Tray",
		"12:30 Cairo Noon · Freshly Baked",
		"1:1 Kiosk Brick Oven · Aseprite Animated Baking Tray & Steam · Modular Inventory Bins",
		oven
	)
	await _capture_card(c2, "oven_workbench_noon.png")

	# 3. Shawarma Rotisserie — Cairo Night, sizzling vertical spit + wrap plating
	var shawarma := ShawarmaWorkspaceArt.new()
	shawarma.set_lighting_for_minute(20 * 60 + 45)
	shawarma.set_inventory_bins([
		{"id": "onion", "label_ar": "بصل", "label_en": "Onion", "sprite_key": "onion", "stock": 7, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "pepper", "label_ar": "فلفل", "label_en": "Pepper", "sprite_key": "pepper", "stock": 5, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "spices", "label_ar": "توابل", "label_en": "Spices", "sprite_key": "spice", "stock": 11, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "oil", "label_ar": "زيت", "label_en": "Oil", "sprite_key": "oil", "stock": 6, "dose": 0, "pinned": false, "unlocked": true},
	])
	shawarma.update_state({
		"kind": "batch_heat",
		"transfer": "",
		"present": true,
		"heat_on": true,
		"ratio": 1.0,
		"portions": 8,
		"total": 10,
		"overdone": 0.0,
		"sellable": true,
		"slicing": false,
	})
	var c3 := _make_card(
		"Shawarma Rotisserie — 1:1 Vertical Spit + Wrap Plating Mat",
		"20:45 Cairo Night · Ready to Slice",
		"1:1 Kiosk Shawarma Rotisserie · Aseprite Rotating Spit & Steam · Modular Inventory Bins",
		shawarma
	)
	await _capture_card(c3, "shawarma_workbench_night.png")

	print("ADVANCED_STATIONS_WORKBENCH_PASS")
	quit(0)
