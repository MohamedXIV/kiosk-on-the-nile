extends SceneTree
## Qualification & Visual Probe for the 1:1 Equipment-Accurate Top-Down Pixel-Art
## + Aseprite Animated + 2.5D PBR-Lite Relit Tea Workbench.
## Verifies:
##   1) Both Electric Kettle (1:1 Kiosk starter `kettle`) and Stovetop Gas (`stovetop_tea_pot`) PBR-lite maps load cleanly.
##   2) Apparatus switching hides gas flame on electric_kettle and enables flame on stovetop_gas.
##   3) Captures Noon (13:00) and Cairo Night (21:30) GL Compatibility screenshots of the 1:1 Electric Kettle workbench.

const OUT_DIR := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output/"

func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	# 1. Verify all Electric Kettle + Stovetop Gas PBR-lite maps & shader exist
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
		TeaWorkspaceArt.KETTLE_ALBEDO,
		TeaWorkspaceArt.KETTLE_NORMAL,
		TeaWorkspaceArt.KETTLE_MASK,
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
	panel.position = Vector2(140, 70)
	panel.size = Vector2(1000, 580)
	panel.add_child(SheetControls.dusk_dot_grid())
	root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	# Stitch Terracotta Header Band with Brass Rivets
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
	title.text = "Electric Kettle Tea Station — 1:1 Kiosk Top-Down Pixel Art"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(title)
	var time_badge := Label.new()
	time_badge.theme_type_variation = "AmberBadge"
	time_badge.text = "☀ 13:00 Noon • Electric Kettle"
	hdr_row.add_child(time_badge)

	# Step Breadcrumb + Craft-to-Quick Mastery Bridge row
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

	# Relit 2.5D TeaWorkspaceArt canvas (defaults 1:1 to electric_kettle!)
	var art := TeaWorkspaceArt.new()
	art.custom_minimum_size = Vector2(960, 410)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(art)
	assert(art.apparatus() == "electric_kettle", "Default apparatus must be 1:1 electric_kettle")

	var footer := Label.new()
	footer.theme_type_variation = "DuskMuted"
	footer.text = "1:1 Kiosk Electric Kettle • Aseprite Animated Spritesheets • Albedo + Normal + Mask (AO / Spec / Emissive)"
	col.add_child(footer)

	# --- Verify apparatus toggle (stovetop_gas enables flame, electric_kettle disables flame) ---
	art.set_apparatus("stovetop_gas")
	art.set_state("heat", 2, 2, 0.50, false)
	art.set_lighting_for_minute(1290, true)
	await _wait_frames(2)
	assert(art._flame_rect.visible, "stovetop_gas must show animated gas flame while heating")

	art.set_apparatus("electric_kettle")
	art.set_state("heat", 2, 2, 0.50, false)
	art.set_lighting_for_minute(1290, true)
	await _wait_frames(2)
	assert(not art._flame_rect.visible, "electric_kettle must NEVER show gas flame")

	# --- Shot 1: Bright Noon (13:00), 1:1 Electric Kettle Idle, Measuring Tea & Sugar ---
	art.set_state("measure", 2, 2, 0.0, false)
	art.set_lighting_for_minute(780, false)
	await _wait_frames(8)
	var img_noon := root.get_texture().get_image()
	if img_noon != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_noon.save_png(OUT_DIR + "tea_workbench_relight_noon.png")

	# --- Shot 2: Cozy Cairo Night (21:30), 1:1 Electric Kettle Ready (Mint LED) + Steaming Brew + Stir Guide ---
	time_badge.text = "🌙 21:30 Cairo Night • Kettle Ready"
	step_labels[0].theme_type_variation = "RecipeStepDone"
	step_labels[1].theme_type_variation = "RecipeStepDone"
	step_labels[2].theme_type_variation = "RecipeStepNow"
	art.set_state("brew", 2, 2, 0.82, true)
	art.set_stir_progress(1, 3)
	art.set_lighting_for_minute(1290, false)
	await _wait_frames(8)
	var img_night := root.get_texture().get_image()
	if img_night != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_night.save_png(OUT_DIR + "tea_workbench_relight_night_flame.png")

	assert(art._relight_mats.size() == 3, "Expected 3 relit PBR-lite ShaderMaterials (counter, kettle, cup), got %d" % art._relight_mats.size())
	print("TEA_RELIGHT_WORKBENCH_PASS mats=%d apparatus=%s" % [art._relight_mats.size(), art.apparatus()])
	quit(0)
