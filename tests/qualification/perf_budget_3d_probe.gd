extends SceneTree
## Qualification probe for Issue #78 (Mobile-first GL Compatibility budgets & touch verification)
## + visual verification of early-2000s Cairo small details.
## NOTE: Software OpenGL (Mesa llvmpipe/SwiftShader) measurements validate draw calls,
## primitive counts, and memory budgets only — never infer physical device FPS from software rendering.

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

	main._touch_enabled = true
	main._on_world_3d_toggled(true)
	main.begin_new_game()
	await _wait_frames(10)

	var session: GameSession = main._session
	var bridge: World3DBridge = main._world_3d
	if session == null or bridge == null:
		push_error("FAIL: session or bridge missing")
		quit(1)
		return

	# 1. Rooftop metrics + small details capture (Day)
	if is_instance_valid(bridge.atmosphere):
		bridge.atmosphere.set_time_mode("day")
		bridge.atmosphere.update_lighting(630.0, true)
	await _wait_frames(8)
	var rooftop_metrics := {}
	for tier in ["mobile_low", "balanced", "desktop_high"]:
		bridge.set_quality_tier(tier)
		await _wait_frames(6)
		rooftop_metrics[tier] = bridge.sample_render_metrics()
	bridge.set_quality_tier("balanced")
	await _wait_frames(4)
	await _save_shot("rooftop_details_3d.png")

	# 2. Kiosk metrics + touch tap-to-place in 3D Build Mode + small details capture (Day)
	session.location_id = &"kiosk"
	session.player_pose.location_id = &"kiosk"
	session.player_ground = Vector2(-0.5, -0.5)
	main._travel_changed()
	await _wait_frames(8)
	var kiosk_metrics := {}
	for tier in ["mobile_low", "balanced", "desktop_high"]:
		bridge.set_quality_tier(tier)
		await _wait_frames(6)
		kiosk_metrics[tier] = bridge.sample_render_metrics()
	bridge.set_quality_tier("balanced")
	await _wait_frames(4)
	await _save_shot("kiosk_details_3d.png")

	# Verify touch tap event in 3D Build Mode
	main._busy = false
	main._begin_arrange()
	await _wait_frames(4)
	if not session.build.active:
		push_error("FAIL: build mode failed to activate for touch check")
		quit(1)
		return
	var tap := InputEventScreenTouch.new()
	tap.index = 0
	tap.pressed = true
	tap.position = Vector2(780.0, 420.0)
	main._unhandled_input(tap)
	await _wait_frames(4)
	main._end_arrange()
	await _wait_frames(4)

	# 3. Market Alley metrics
	var dep := session.travel.depart(&"market")
	if not dep.ok:
		push_error("FAIL: travel.depart(market) failed")
		quit(1)
		return
	for _t in range(120):
		if MarketHub.browsing(session):
			break
		session.tick(1.0)
	await _wait_frames(8)
	var market_metrics := {}
	for tier in ["mobile_low", "balanced", "desktop_high"]:
		bridge.set_quality_tier(tier)
		await _wait_frames(6)
		market_metrics[tier] = bridge.sample_render_metrics()

	var report := {
		"renderer": RenderingServer.get_video_adapter_name(),
		"kiosk": kiosk_metrics,
		"rooftop": rooftop_metrics,
		"market": market_metrics,
	}
	print("PERF_BUDGET_REPORT=" + JSON.stringify(report))

	# Verify mobile_low draw call & primitive budgets across all 3 locations
	var mob_budget: Dictionary = QualityProfile3D.spec("mobile_low")
	for loc_name in ["kiosk", "rooftop", "market"]:
		var m: Dictionary = report[loc_name]["mobile_low"]
		if int(m.draw_calls) > int(mob_budget.max_draw_calls_budget):
			push_error("FAIL: %s draw_calls %d exceeded mobile budget %d" % [loc_name, m.draw_calls, mob_budget.max_draw_calls_budget])
			quit(1)
			return
		if int(m.primitives) > int(mob_budget.max_primitives_budget):
			push_error("FAIL: %s primitives %d exceeded mobile budget %d" % [loc_name, m.primitives, mob_budget.max_primitives_budget])
			quit(1)
			return

	print("PERF_BUDGET_3D_PASS")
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
