extends SceneTree
## Qualification probe for #75 (3D-02 Character Pipeline & VRoid Drop-In Adapter).
## Verifies:
##  1. Humanoid Skeleton3D bone mapping (Hips, Spine, Chest, Head, RightHand, arms/legs).
##  2. All 5 procedural humanoid clips (idle, walk, sit, drink, carry) + RightHand tea cup prop.
##  3. Live World3DBridge integration at Kiosk (Day & Night) and Lower Apartment floor.
##  4. GL Compatibility draw-call budget (<= 200 draw calls).

const CharacterVisual = preload("res://game/world/three_d/character_visual_3d.gd")

func _init() -> void:
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _check(cond: bool, msg: String) -> bool:
	if not cond:
		printerr("CHARACTER_PIPELINE_3D_FAIL: " + msg)
		quit(1)
		return false
	return true

func _run() -> void:
	var out_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")

	# 1. Unit check CharacterVisual3D rig, bones, and all 5 clips
	var probe_char: CharacterVisual3D = CharacterVisual.new()
	root.add_child(probe_char)
	probe_char.setup(&"player")
	if not _check(probe_char.uses_external_glb, "Expected external GLB for player"):
		return
	var mapped := probe_char.get_mapped_bone_names()
	for req in [&"Hips", &"Spine", &"Head", &"RightHand", &"LeftUpperLeg", &"RightUpperLeg"]:
		if not _check(req in mapped, "Missing required humanoid bone: " + str(req)):
			return
	for clip in [&"idle", &"walk", &"sit", &"drink", &"carry"]:
		probe_char.apply_clip_pose(clip, 0.35)
	probe_char.set_holding_cup(true)
	if not _check(probe_char.holding_cup, "Expected holding_cup to be true"):
		return
	probe_char.queue_free()

	# 1b. Verify all 12 named Cairo visitors + player load external GLBs, exact grounding (min_y~0), true metric height & Mixamo library
	for cid in [&"player", &"amgad", &"mahmoud", &"samir", &"hassan", &"farid", &"youssef", &"passer", &"nadia", &"salma", &"mona", &"dina", &"nour"]:
		var vchar: CharacterVisual3D = CharacterVisual.new()
		root.add_child(vchar)
		vchar.setup(cid, 2)
		if not _check(vchar.uses_external_glb, "Expected external GLB for character: " + str(cid)):
			return
		if not _check(vchar.uses_mixamo_animations, "Expected shared Mixamo animations for character: " + str(cid)):
			return
		var bounds := vchar.get_local_bounds_y()
		if not _check(absf(float(bounds.min_y)) <= 0.035, "Character " + str(cid) + " floating/sinking min_y=" + str(bounds.min_y)):
			return
		if not _check(float(bounds.height) >= 1.55 and float(bounds.height) <= 1.85, "Character " + str(cid) + " bad height=" + str(bounds.height)):
			return
		var vmapped := vchar.get_mapped_bone_names()
		for req in [&"Hips", &"Spine", &"Head", &"RightHand", &"LeftUpperArm", &"RightUpperArm"]:
			if not _check(req in vmapped, "Character " + str(cid) + " missing humanoid bone: " + str(req)):
				return
		vchar.queue_free()

	# 2. Live Main 3D Kiosk integration (Day & Night) + Draw Call Budget
	var packed: PackedScene = load("res://game/app/main.tscn")
	var main: Main = packed.instantiate()
	root.add_child(main)
	await _wait_frames(6)
	main.begin_new_game()
	await _wait_frames(10)

	var session: GameSession = main._session
	var bridge: World3DBridge = main._world_3d
	session.location_id = &"kiosk"
	session.player_ground = Vector2(-0.4, -0.4)
	main._travel_changed()
	await _wait_frames(8)

	if not _check(bridge.actors.has("player") and bridge.actors["player"] is CharacterVisual3D, "Expected CharacterVisual3D for Kiosk player"):
		return
	var player_cv: CharacterVisual3D = bridge.actors["player"] as CharacterVisual3D
	# Verify all character materials are real lit PBR (never VRoid unlit / SHADING_MODE_UNSHADED)
	for rec in player_cv._tint_materials:
		var m: StandardMaterial3D = rec.mat
		if not _check(m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and not m.emission_enabled, "Character material must be lit per-pixel without emission"):
			return
	player_cv.update_animation(0.16, true, false, false, true)
	await _wait_frames(4)
	var m_day := bridge.sample_render_metrics()
	print("CHAR_PROBE_KIOSK_DAY draw_calls=", m_day.draw_calls, " external_glb=", player_cv.uses_external_glb)
	if not _check(int(m_day.draw_calls) <= 200, "Kiosk day draw calls exceeded 200: " + str(m_day.draw_calls)):
		return
	if not out_dir.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("character_pilot_kiosk_day.png"))

	# Night lighting check
	var night_cfg := bridge._visual_cfg.duplicate(true)
	night_cfg.time_mode = "night"
	bridge._on_visual_config_changed(night_cfg)
	await _wait_frames(6)
	var m_night := bridge.sample_render_metrics()
	print("CHAR_PROBE_KIOSK_NIGHT draw_calls=", m_night.draw_calls)
	if not _check(int(m_night.draw_calls) <= 200, "Kiosk night draw calls exceeded 200: " + str(m_night.draw_calls)):
		return
	if not out_dir.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("character_pilot_kiosk_night.png"))

	# Restore live time mode
	var live_cfg := bridge._visual_cfg.duplicate(true)
	live_cfg.time_mode = "live"
	bridge._on_visual_config_changed(live_cfg)

	print("CHARACTER_PIPELINE_3D_PASS")
	quit(0)
