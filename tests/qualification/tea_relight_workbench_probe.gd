extends SceneTree
## Qualification & Visual Probe for the 1:1 Equipment-Accurate + 1:1 Inventory-Driven
## Modular Bin Rail Top-Down Pixel-Art Tea Workbench.
## Verifies:
##   1) Clean zero-baked-bins counters + shared 8-frame ingredient_bins_sheet.png load cleanly.
##   2) Locked ingredients are hidden, stock==0 shows Empty Wooden Bin + 0 badge, and >4 bins activate paging (1/2 -> 2/2).
##   3) Apparatus switching hides gas flame on electric_kettle and enables flame on stovetop_gas.
##   4) Captures Noon (Page 1/2 w/ 0-stock empty sugar bin) and Cairo Night (Page 2/2 w/ Karkadeh & Milk).

const OUT_DIR := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output/"

func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	# 1. Verify all Clean Counter + Modular Bin + Stovetop PBR-lite assets exist
	for p in [
		TeaWorkspaceArt.RELIGHT_SHADER_PATH,
		TeaWorkspaceArt.ELECTRIC_COUNTER_ALBEDO,
		TeaWorkspaceArt.ELECTRIC_COUNTER_NORMAL,
		TeaWorkspaceArt.ELECTRIC_COUNTER_MASK,
		TeaWorkspaceArt.ELECTRIC_KETTLE_SHEET,
		TeaWorkspaceArt.ELECTRIC_KETTLE_SHEET_NORMAL,
		TeaWorkspaceArt.ELECTRIC_KETTLE_SHEET_MASK,
		TeaWorkspaceArt.COUNTER_ALBEDO,
		TeaWorkspaceArt.COUNTER_NORMAL,
		TeaWorkspaceArt.COUNTER_MASK,
		WorkbenchBinRail.BINS_SHEET,
		WorkbenchBinRail.BINS_NORMAL,
		WorkbenchBinRail.BINS_MASK,
		TeaWorkspaceArt.CUP_ALBEDO,
		TeaWorkspaceArt.CUP_NORMAL,
		TeaWorkspaceArt.CUP_MASK,
	]:
		assert(ResourceLoader.exists(p), "Missing relit workbench asset: %s" % p)

	var bg := ColorRect.new()
	bg.color = CozyTheme.DUSK_SURFACE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var panel := PanelContainer.new()
	panel.theme = CozyTheme.make()
	panel.theme_type_variation = "CookingBoard"
	panel.position = Vector2(210, 65)
	panel.size = Vector2(860, 590)
	panel.add_child(SheetControls.dusk_dot_grid())
	root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var hdr_band := PanelContainer.new()
	hdr_band.theme_type_variation = "SectionClay"
	hdr_band.add_child(SheetControls.brass_rivets())
	col.add_child(hdr_band)
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	hdr_band.add_child(hdr_row)
	hdr_row.add_child(CozyTheme.pixel_icon("hunger", 24.0))
	var title := Label.new()
	title.theme_type_variation = "DuskHeading"
	title.add_theme_color_override("font_color", CozyTheme.ON_TERRACOTTA)
	title.text = "Electric Kettle Station — Modular Inventory Bins (1:1)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(title)
	var time_badge := Label.new()
	time_badge.theme_type_variation = "AmberBadge"
	time_badge.text = "☀ 13:00 Noon • Page 1/2"
	hdr_row.add_child(time_badge)

	var step_row := HBoxContainer.new()
	step_row.add_theme_constant_override("separation", 8)
	col.add_child(step_row)
	var step_labels: Array[Label] = []
	for pair in [["1. Measure", "RecipeStepNow"], ["2. Boil", "RecipeStepLater"], ["3. Brew & Stir", "RecipeStepLater"], ["4. Serve", "RecipeStepLater"]]:
		var l := Label.new()
		l.text = pair[0]
		l.theme_type_variation = pair[1]
		step_row.add_child(l)
		step_labels.append(l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_row.add_child(sp)
	var craft_badge := Label.new()
	craft_badge.theme_type_variation = "MintBadge"
	craft_badge.text = "Craft: Skilled • Quick Zone 24%"
	step_row.add_child(craft_badge)

	var art := TeaWorkspaceArt.new()
	art.custom_minimum_size = Vector2(820, 440)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(art)
	assert(art.apparatus() == "electric_kettle", "Default apparatus must be 1:1 electric_kettle")

	var footer := Label.new()
	footer.theme_type_variation = "DuskMuted"
	footer.text = "Dynamic Inventory Bins: 0 Stock -> Empty Box • Locked -> Hidden • >4 Items -> Smart-Pin Paged Rail (◀ / ▶)"
	col.add_child(footer)

	# --- Verify 1:1 Modular Bin Rail rules ---
	# 6 unlocked bins (Sugar has 0 stock -> Empty Wooden Bin!), plus 1 locked bin (must stay hidden!)
	var extra_bins: Array[Dictionary] = [
		{"id": "mint", "label_ar": "نعناع", "label_en": "Mint", "sprite_key": "mint", "stock": 5, "dose": 0, "pinned": false, "unlocked": true},
		{"id": "lemon", "label_ar": "ليمون", "label_en": "Lemon", "sprite_key": "lemon", "stock": 4, "dose": 0, "pinned": false, "unlocked": true},
		{"id": "karkadeh", "label_ar": "كركديه", "label_en": "Hibiscus", "sprite_key": "karkadeh", "stock": 6, "dose": 0, "pinned": false, "unlocked": true},
		{"id": "milk", "label_ar": "لبن", "label_en": "Milk", "sprite_key": "milk", "stock": 3, "dose": 0, "pinned": false, "unlocked": true},
		{"id": "spice_locked", "label_ar": "قرفة", "label_en": "Cinnamon", "sprite_key": "spice", "stock": 0, "dose": 0, "pinned": false, "unlocked": false},
	]
	art.set_inventory_stock(8, 0, extra_bins)
	var rail := art.bin_rail()
	assert(rail.visible_count() == 6, "Locked ingredient must be hidden; expected 6 visible bins, got %d" % rail.visible_count())
	assert(rail.page_count() == 2, "6 bins must paginate into 2 pages, got %d" % rail.page_count())

	# --- Verify apparatus toggle ---
	art.set_apparatus("stovetop_gas")
	art.set_state("heat", 2, 0, 0.50, false)
	art.set_lighting_for_minute(1290, true)
	await _wait_frames(2)
	assert(art._flame_rect.visible, "stovetop_gas must show animated gas flame while heating")

	art.set_apparatus("electric_kettle")
	art.set_state("heat", 2, 0, 0.50, false)
	art.set_lighting_for_minute(1290, true)
	await _wait_frames(2)
	assert(not art._flame_rect.visible, "electric_kettle must NEVER show gas flame")

	# --- Shot 1: Noon (13:00), Page 1/2 — Tea x8 (active), Sugar 0 (EMPTY WOODEN BIN!), Mint x5, Lemon x4 + ◀ 1/2 ▶ ---
	rail.set_page(0)
	art.set_state("measure", 2, 0, 0.0, false)
	art.set_lighting_for_minute(780, false)
	await _wait_frames(8)
	var img_noon := root.get_texture().get_image()
	if img_noon != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_noon.save_png(OUT_DIR + "tea_workbench_relight_noon.png")

	# --- Shot 2: Cairo Night (21:30), Page 2/2 — Hibiscus x6 & Milk x3 (other 2 slots clean wood!) + Kettle Ready ---
	rail.set_page(1)
	assert(rail.current_page() == 1, "Page switch to 2/2 must succeed")
	time_badge.text = "🌙 21:30 Cairo Night • Page 2/2"
	step_labels[0].theme_type_variation = "RecipeStepDone"
	step_labels[1].theme_type_variation = "RecipeStepDone"
	step_labels[2].theme_type_variation = "RecipeStepNow"
	art.set_state("brew", 2, 0, 0.82, true)
	art.set_stir_progress(1, 3)
	art.set_lighting_for_minute(1290, false)
	await _wait_frames(8)
	var img_night := root.get_texture().get_image()
	if img_night != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_night.save_png(OUT_DIR + "tea_workbench_relight_night_flame.png")

	assert(art._relight_mats.size() == 3, "Expected 3 relit PBR-lite ShaderMaterials (counter, kettle, cup), got %d" % art._relight_mats.size())
	print("TEA_RELIGHT_WORKBENCH_PASS mats=%d apparatus=%s bins=%d pages=%d" % [art._relight_mats.size(), art.apparatus(), rail.visible_count(), rail.page_count()])
	quit(0)
