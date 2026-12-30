extends SceneTree
## Qualification probe for the Experimental Unified Dave-the-Diver Cooking System:
## 1) WorldDishCatalog regional & Mediterranean dishes, spotlight ordering (kebda/sausage de-emphasized), unlock persistence.
## 2) Craft-to-Quick Mastery Bridge (RecipeLearning -> UnifiedCookingStage dynamic sweet-spot width, speed, beat count).
## 3) UnifiedCookingStage 3 tactile verbs ("pour", "rhythm", "timing") + CozyMastery sweet spots.
## 4) Live Main + 3D Kiosk + KioskStationHud3D + Stitch Tactile UnifiedCookingOverlay <= 200 draw calls.

const OUT_DIR := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output/"

func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run() -> void:
	# 1. Verify WorldDishCatalog
	var tmp_save := "user://tmp_world_dish_probe.json"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
	var catalog := WorldDishCatalog.new(tmp_save)
	var featured := catalog.dishes_sorted("all", false, PackedStringArray(["tea"]))
	var local_classics := catalog.dishes_sorted("classic_local", true)
	assert(featured.size() >= 14, "Expected >=14 featured/world dishes, got %d" % featured.size())
	assert(local_classics.size() == 3, "Expected 3 local classic dishes (kebda, kebda_pane, sausage), got %d" % local_classics.size())
	assert(str(featured[0].id) == "tea", "Active order 'tea' must sort first!")
	for d in featured:
		assert(str(d.id) != "kebda" and str(d.id) != "sausage", "kebda/sausage should not dominate featured spotlight!")

	# Test unlock flow (Taameya requires 1 mastery star + 35 EGP)
	var pre_unlock := catalog.unlock_dish("taameya", 100.0)
	assert(not bool(pre_unlock.ok) and str(pre_unlock.reason) == "needs_stars", "Taameya should require 1 mastery star before unlock")
	catalog.add_mastery_star(1)
	var post_unlock := catalog.unlock_dish("taameya", 100.0)
	assert(bool(post_unlock.ok) and catalog.is_unlocked("taameya"), "Taameya should unlock cleanly after earning 1 star!")

	# Verify persistence reload
	var reloaded := WorldDishCatalog.new(tmp_save)
	assert(reloaded.is_unlocked("taameya"), "Unlocked dish must persist in sidecar JSON!")

	# 2. Verify Craft-to-Quick Mastery Bridge scaling (Novice vs Master)
	var novice_prof := RecipeLearning.default_craft_mastery_profile(0)
	var master_prof := RecipeLearning.default_craft_mastery_profile(3)
	var stage := UnifiedCookingStage.new()

	stage.start_dish(catalog.dish("shawarma"), novice_prof)
	var nov_w := stage.sweet_spot_width()
	var nov_spd := stage.speed_scale()
	var nov_beats := stage.beat_count()

	stage.start_dish(catalog.dish("shawarma"), master_prof)
	var mas_w := stage.sweet_spot_width()
	var mas_spd := stage.speed_scale()
	var mas_beats := stage.beat_count()

	assert(mas_w > nov_w + 0.15, "Master tier must widen Golden Sweet-Spot Band (nov=%.2f mas=%.2f)" % [nov_w, mas_w])
	assert(mas_spd < nov_spd - 0.35, "Master tier must calm mini-game speed (nov=%.2f mas=%.2f)" % [nov_spd, mas_spd])
	assert(nov_beats == 3 and mas_beats == 2, "Master tier should reduce rhythm beats from 3 to 2 (got %d -> %d)" % [nov_beats, mas_beats])

	# 3. Verify all 3 tactile verbs deterministically
	var completed_verbs: Array[String] = []
	stage.dish_completed.connect(func(d: Dictionary, mastery: int, tier: int):
		assert(mastery >= 1 and tier >= 2, "Expected mastery hit on sweet spot for %s" % str(d.id))
		completed_verbs.append(str(d.verb))
	)

	# Verb 1: POUR (Tea) -> hold until level reaches ~0.74 inside Golden Zone, then release
	stage.start_dish(catalog.dish("tea"), master_prof)
	stage.set_holding(true)
	for _i in range(42):
		stage.step_sim(0.05)
	stage.set_holding(false)

	# Verb 2: RHYTHM (Shawarma) -> hit all beats
	stage.start_dish(catalog.dish("shawarma"), master_prof)
	for _i in range(200):
		if not stage.is_active():
			break
		stage.step_sim(0.02)
		for b_pos in stage._beats:
			if absf(stage._cursor - float(b_pos)) <= 0.04:
				stage.trigger_rhythm_tap()
				break

	# Verb 3: TIMING (Taameya) -> let heat reach ~0.74 inside Golden Zone, then pull
	stage.start_dish(catalog.dish("taameya"), master_prof)
	for _i in range(74):
		stage.step_sim(0.05)
	stage.trigger_timing_pull()

	assert("pour" in completed_verbs and "rhythm" in completed_verbs and "timing" in completed_verbs, "All 3 verbs must complete: %s" % str(completed_verbs))
	stage.queue_free()

	# 4. Live Main + 3D Kiosk + Stitch Tactile UnifiedCookingOverlay + KioskStationHud3D visual & perf check
	var packed: PackedScene = load("res://game/app/main.tscn")
	var main: Main = packed.instantiate()
	root.add_child(main)
	await _wait_frames(6)
	main.begin_new_game()
	await _wait_frames(12)

	var bridge: World3DBridge = main._world_3d
	var overlay: UnifiedCookingOverlay = main._unified_cooking
	main._session.location_id = &"kiosk"
	bridge.activate(main._session)
	await _wait_frames(6)
	assert(bridge != null and overlay != null, "Expected live World3DBridge and UnifiedCookingOverlay on Main")
	assert(overlay.theme_type_variation == &"CookingBoard", "UnifiedCookingOverlay must adhere to Stitch CookingBoard variation!")

	# Verify live RecipeLearning.craft_mastery_profile returns valid Novice profile on fresh session
	var live_prof := overlay.craft_mastery_for_dish(catalog.dish("tea"))
	assert(int(live_prof.get("tier", -1)) == 0, "Fresh session should start at Craft Mastery Tier 0")

	# Show live 3D station badges above the Kiosk counter
	if bridge.station_hud_3d() != null:
		bridge.station_hud_3d().show_demo_badge("kettle", Vector3(-1.1, 0.9, -0.4), "✨ جاهز!" if WorldDishCatalog.is_arabic() else "✨ Ready!")
		bridge.station_hud_3d().show_demo_badge("griddle", Vector3(0.6, 0.9, -0.4), "🔥 72%", Color(1.0, 0.74, 0.36))

	overlay.present(&"kettle_1")
	for _f in range(10):
		await process_frame

	var dc_shelf := int(bridge.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	if dc_shelf > 200:
		printerr("UNIFIED_COOKING_FAIL dc_shelf=%d > 200" % dc_shelf)
		quit(1)
		return
	var img_shelf := root.get_texture().get_image()
	if img_shelf != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_shelf.save_png(OUT_DIR + "unified_cooking_3d_shelf.png")

	# Switch into active Pour mini-game at Master tier so screenshot shows Stitch UI + wide Golden Zone!
	overlay.start_cooking_dish(catalog.dish("tea"), master_prof)
	overlay.stage().set_holding(true)
	for _f in range(38):
		overlay.stage().step_sim(0.05)
	overlay.stage()._holding = false
	await _wait_frames(2)

	var dc_mini := int(bridge.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	if dc_mini > 200:
		printerr("UNIFIED_COOKING_FAIL dc_mini=%d > 200" % dc_mini)
		quit(1)
		return
	var img_mini := root.get_texture().get_image()
	if img_mini != null and DirAccess.dir_exists_absolute(OUT_DIR):
		img_mini.save_png(OUT_DIR + "unified_cooking_3d_minigame.png")

	print("UNIFIED_COOKING_DAVE_3D_PASS verbs=%s mastery=%.2f->%.2f speed=%.2f->%.2f beats=%d->%d featured=%d local_classics=%d dc_shelf=%d dc_mini=%d" % [
		str(completed_verbs), nov_w, mas_w, nov_spd, mas_spd, nov_beats, mas_beats, featured.size(), local_classics.size(), dc_shelf, dc_mini
	])
	quit(0)
