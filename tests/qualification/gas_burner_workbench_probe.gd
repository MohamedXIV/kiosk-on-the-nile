extends SceneTree
## Qualification & Visual Probe for 1:1 Gas Burner Workbenches:
##   1) PanWorkspaceArt (`gas_burner` + `frying_pan`) with Aseprite sizzle, flame, steam & modular WorkbenchBinRail.
##   2) PotWorkspaceArt (`gas_burner` + `ful_pot`) with Aseprite copper simmering pot, flame, steam & modular WorkbenchBinRail.

const OUT_DIR := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output/"

func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _make_board(title_text: String, badge_text: String, footer_text: String) -> Dictionary:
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
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(title)
	var time_badge := Label.new()
	time_badge.theme_type_variation = "AmberBadge"
	time_badge.text = badge_text
	hdr_row.add_child(time_badge)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(820, 440)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(holder)

	var footer := Label.new()
	footer.theme_type_variation = "DuskMuted"
	footer.text = footer_text
	col.add_child(footer)
	return {"panel": panel, "holder": holder}


func _run() -> void:
	for p in [
		PanWorkspaceArt.GAS_COUNTER_ALBEDO,
		PanWorkspaceArt.PAN_SHEET,
		PanWorkspaceArt.PAN_SHEET_NORMAL,
		PanWorkspaceArt.PAN_SHEET_MASK,
		PotWorkspaceArt.POT_SHEET,
		PotWorkspaceArt.POT_SHEET_NORMAL,
		PotWorkspaceArt.POT_SHEET_MASK,
		WorkbenchBinRail.BINS_SHEET,
	]:
		assert(ResourceLoader.exists(p), "Missing gas burner workbench asset: %s" % p)

	var bg := ColorRect.new()
	bg.color = CozyTheme.DUSK_SURFACE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	# --- 1. PanWorkspaceArt (Cairo Night + Sizzling Cast-Iron Skillet + Flame + 0-stock Pepper Empty Bin) ---
	var pan_ui := _make_board(
		"Gas Burner Skillet — 1:1 Top-Down Pixel Art + Modular Bins",
		"🌙 21:00 Cairo Night • Medium Flame",
		"1:1 Kiosk Gas Burner + Cast-Iron Pan • Aseprite Flame & Sizzle • Dynamic Inventory Bins"
	)
	var pan := PanWorkspaceArt.new()
	pan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pan_ui.holder.add_child(pan)
	pan.set_inventory_bins([
		{"id": "oil", "label_ar": "زيت", "label_en": "Oil", "sprite_key": "oil", "stock": 6, "dose": 1, "pinned": true, "unlocked": true},
		{"id": "onion", "label_ar": "بصل", "label_en": "Onion", "sprite_key": "onion", "stock": 4, "dose": 1, "pinned": true, "unlocked": true},
		{"id": "green_pepper", "label_ar": "فلفل", "label_en": "Pepper", "sprite_key": "pepper", "stock": 0, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "spice", "label_ar": "توابل", "label_en": "Spices", "sprite_key": "spice", "stock": 9, "dose": 1, "pinned": false, "unlocked": true},
	])
	pan.set_lighting_for_minute(1260)
	pan.update_state({
		"kind": "passive_heat",
		"heat": "medium",
		"elapsed": 6.2,
		"duration": 10.0,
		"pan_base_duration": 10.0,
		"pan_loaded": ["oil", "onion", "spice"],
		"pan_turns": 1,
		"pan_target": 3,
		"portions": 4,
		"pan_portions_total": 4,
		"pan_portions_reference": 4,
	}, ["oil", "onion", "green_pepper", "spice"])
	await _wait_frames(8)
	var img_pan := root.get_texture().get_image()
	if img_pan != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_pan.save_png(OUT_DIR + "gas_burner_pan_night.png")
	assert(pan._flame_rect.visible, "Pan flame must be visible when heat is medium")
	assert(pan._relight_mats.size() == 3, "Expected 3 relit mats on PanWorkspaceArt (counter, pan, food)")
	pan_ui.panel.queue_free()
	await _wait_frames(2)

	# --- 2. PotWorkspaceArt (Morning/Noon + Simmering Copper Egyptian Ful Pot + Flame + Steam) ---
	var pot_ui := _make_board(
		"Gas Burner Ful Pot — 1:1 Egyptian Copper Idra + Modular Bins",
		"☀ 10:30 Cairo Morning • Simmering",
		"1:1 Kiosk Gas Burner + Hammered Copper Ful Pot • Aseprite Simmer & Steam • Dynamic Inventory Bins"
	)
	var pot := PotWorkspaceArt.new()
	pot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pot_ui.holder.add_child(pot)
	pot.set_inventory_bins([
		{"id": "ful_beans", "label_ar": "فول", "label_en": "Ful Beans", "sprite_key": "beans", "stock": 12, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "oil", "label_ar": "زيت", "label_en": "Oil", "sprite_key": "oil", "stock": 6, "dose": 0, "pinned": true, "unlocked": true},
		{"id": "spice", "label_ar": "كمون", "label_en": "Cumin", "sprite_key": "spice", "stock": 9, "dose": 0, "pinned": false, "unlocked": true},
		{"id": "lemon", "label_ar": "ليمون", "label_en": "Lemon", "sprite_key": "lemon", "stock": 4, "dose": 0, "pinned": false, "unlocked": true},
	])
	pot.set_lighting_for_minute(630)
	pot.update_state({
		"kind": "passive_heat",
		"ratio": 0.78,
		"heat": "low",
		"portions": 6,
		"total": 6,
		"capacity": 6,
		"sellable": true,
		"temperature": "hot",
		"dry": false,
		"burnt": false,
	})
	await _wait_frames(8)
	var img_pot := root.get_texture().get_image()
	if img_pot != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_pot.save_png(OUT_DIR + "gas_burner_ful_pot_noon.png")
	assert(pot._flame_rect.visible, "Pot flame must be visible when heat is low")
	assert(pot._relight_mats.size() == 2, "Expected 2 relit mats on PotWorkspaceArt")

	print("GAS_BURNER_WORKBENCH_PASS pan_mats=%d pot_mats=%d" % [2, pot._relight_mats.size()])
	quit(0)
