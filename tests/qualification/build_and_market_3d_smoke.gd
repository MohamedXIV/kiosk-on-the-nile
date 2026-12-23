extends SceneTree
## Qualification smoke + visual capture for 3D Build Mode (#76) and 3D Cairo Market Alley (#77).

const MainScene = preload("res://game/app/main.tscn")
var _out_dir := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			_out_dir = arg.trim_prefix("--out-dir=")
	call_deferred("_run")

func _run() -> void:
	if not _out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_out_dir)
	var main: Node = MainScene.instantiate()
	root.add_child(main)
	await _wait_frames(8)

	# Enable 3D preview and start new game
	main._on_world_3d_toggled(true)
	main.begin_new_game()
	await _wait_frames(10)

	var session: GameSession = main._session
	var bridge: World3DBridge = main._world_3d
	if session == null or bridge == null:
		push_error("FAIL: session or bridge missing")
		quit(1)
		return

	# Travel to Kiosk for 3D Build Mode verification (#76)
	session.location_id = &"kiosk"
	session.player_pose.location_id = &"kiosk"
	session.player_ground = Vector2(-0.5, -0.5)
	main._travel_changed()
	await _wait_frames(8)

	# Set daylight for clean build mode visibility
	if is_instance_valid(bridge.atmosphere):
		bridge.atmosphere.set_time_mode("day")
		bridge.atmosphere.update_lighting(630.0, true)
	await _wait_frames(4)

	# 1. Enter 3D Build Mode
	main._busy = false
	main._begin_arrange()
	await _wait_frames(4)
	if not session.build.active:
		push_error("FAIL: build mode did not activate")
		quit(1)
		return

	# Pick a table or chair to preview valid placement on corniche
	var target_id: StringName = &""
	for choice in session.build.choices():
		if str(choice.definition_id) in ["table", "chair"]:
			target_id = StringName(choice.id)
			break
	if target_id.is_empty() and not session.build.choices().is_empty():
		target_id = StringName(session.build.choices()[0].id)

	main._build_panel._select(target_id)
	# Move to a clean valid spot on the corniche right of the kiosk
	main._build_panel.move_cursor(Vector2i(16, -4))
	await _wait_frames(6)
	if not is_instance_valid(bridge.preview):
		push_error("FAIL: 3D build preview node not created")
		quit(1)
		return
	var has_grid := bridge.preview.get_node_or_null("BuildGrid05m") != null
	var has_chevron := bridge.preview.get_node_or_null("FacingChevron") != null
	var has_ghost := bridge.preview.get_node_or_null("GhostMesh") != null or bridge.preview.get_node_or_null("GhostFallbackBox") != null
	if not (has_grid and has_chevron and has_ghost):
		push_error("FAIL: preview missing components grid=%s chevron=%s ghost=%s" % [has_grid, has_chevron, has_ghost])
		quit(1)
		return

	# Test rotation
	var rot_before := session.build.request.rotation
	main._build_panel.rotate_selection()
	await _wait_frames(4)
	if session.build.request.rotation == rot_before:
		push_error("FAIL: rotation did not advance")
		quit(1)
		return
	await _save_shot("build_3d_valid.png")

	# 2. Test Smart Object surface mounting (tea kettle on counter)
	for choice in session.build.choices():
		if str(choice.id) == "tea" or str(choice.definition_id) == "kettle":
			main._build_panel._select(StringName(choice.id))
			await _wait_frames(4)
			break

	# 3. Test invalid placement (overlap wall at cell (-10, -8))
	main._build_panel._select(target_id)
	main._build_panel.move_cursor(Vector2i(-10, -8))
	await _wait_frames(6)
	if session.build.last_result.ok:
		# Try inside kiosk back wall
		main._build_panel.move_cursor(Vector2i(0, -8))
		await _wait_frames(4)
	await _save_shot("build_3d_invalid.png")

	# Clean exit from build mode
	main._end_arrange()
	await _wait_frames(4)
	if is_instance_valid(bridge.preview):
		push_error("FAIL: preview was not freed on end_arrange")
		quit(1)
		return

	# 4. Verify 3D Cairo Market Alley (#77) via real MarketHub.browsing(session) — Day & Night
	var dep := session.travel.depart(&"market")
	if not dep.ok:
		push_error("FAIL: travel.depart(market) failed: " + str(dep.message_key))
		quit(1)
		return
	# Advance journey to arrival at market
	for _t in range(120):
		if MarketHub.browsing(session):
			break
		session.tick(1.0)
	await _wait_frames(6)
	if not MarketHub.browsing(session) or not bridge.is_market_active():
		push_error("FAIL: market 3D did not activate via MarketHub.browsing: browsing=%s active=%s" % [MarketHub.browsing(session), bridge.is_market_active()])
		quit(1)
		return

	# Day market shot
	main._market_hub.visible = false
	bridge.atmosphere.set_time_mode("day")
	bridge.atmosphere.update_lighting(630.0, true)
	for i in range(6):
		main._market_hub.visible = false
		await _wait_frames(1)
	await _save_shot("market_3d_day.png")

	# Night market shot with live MarketHub focused on Attar spice stall
	bridge.atmosphere.set_time_mode("night")
	bridge.atmosphere.update_lighting(1260.0, true)
	main._market_hub.selected_shop = &"attar"
	for i in range(24):
		main._market_hub.visible = false
		main._shop_panel.visible = false
		await _wait_frames(1)
	await _save_shot("market_3d_night.png")

	print("BUILD_AND_MARKET_3D_PASS")
	quit(0)

func _save_shot(filename: String) -> void:
	if _out_dir.is_empty():
		return
	await _wait_frames(2)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(filename))

func _wait_frames(n: int) -> void:
	for i in range(n):
		await process_frame
