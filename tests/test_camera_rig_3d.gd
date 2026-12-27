extends RefCounted

const EXPECTED_ENVELOPES := {
	&"kiosk": {
		"base": Vector3(0.3, 0.15, 0.1),
		"yaw": 45.0, "pitch": 30.0, "size": 10.0,
		"yaw_range": Vector2(-32.0, 45.0),
		"pitch_range": Vector2(29.0, 46.0),
		"size_range": Vector2(5.0, 10.0),
		"pan_x": Vector2(-2.0, 1.6),
		"pan_z": Vector2(-0.6, 0.5),
	},
	&"rooftop": {
		"base": Vector3(0.0, 0.15, 0.55),
		"yaw": 45.0, "pitch": 30.0, "size": 11.2,
		"yaw_range": Vector2(-50.0, 55.0),
		"pitch_range": Vector2(22.0, 46.0),
		"size_range": Vector2(5.2, 13.0),
		"pan_x": Vector2(-5.0, 5.0),
		"pan_z": Vector2(-2.6, 3.4),
	},
	&"apartments": {
		"base": Vector3(0.0, -2.65, 0.55),
		"yaw": 45.0, "pitch": 30.0, "size": 12.8,
		"yaw_range": Vector2(-50.0, 55.0),
		"pitch_range": Vector2(24.0, 48.0),
		"size_range": Vector2(5.4, 13.5),
		"pan_x": Vector2(-5.0, 5.0),
		"pan_z": Vector2(-2.6, 3.4),
	},
	&"market": {
		"base": Vector3(0.0, 1.15, -1.0),
		"yaw": 28.0, "pitch": 28.0, "size": 9.6,
		"yaw_range": Vector2(-16.0, 38.0),
		"pitch_range": Vector2(22.0, 40.0),
		"size_range": Vector2(6.0, 10.8),
		"pan_x": Vector2(-7.2, 7.2),
		"pan_z": Vector2(-1.0, 1.2),
	},
}


func run(check, tree) -> void:
	check.case("camera_rig_envelopes_and_clamping")
	var rig := CameraRig3D.new()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 360)
	viewport.own_world_3d = true
	tree.root.add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)

	for loc_key in EXPECTED_ENVELOPES:
		var env: Dictionary = EXPECTED_ENVELOPES[loc_key]
		rig.set_location(loc_key, true)
		var state := rig.get_state()
		check.equal(state.location, loc_key)
		check.equal(state.base, env.base)
		check.near(float(state.yaw), float(env.yaw), 0.0001)
		check.near(float(state.pitch), float(env.pitch), 0.0001)
		check.near(float(state.size), float(env.size), 0.0001)
		check.equal(state.pan, Vector2.ZERO)

		rig.orbit(999.0, 999.0)
		rig.zoom_by(999.0)
		rig.pan_world(Vector2(999.0, 999.0))
		rig.step_camera(camera, 5.0)
		state = rig.get_state()
		var yr: Vector2 = env.yaw_range
		var pr: Vector2 = env.pitch_range
		var sr: Vector2 = env.size_range
		var px: Vector2 = env.pan_x
		var pz: Vector2 = env.pan_z
		check.near(float(state.target_yaw), yr.y, 0.0001)
		check.near(float(state.target_pitch), pr.y, 0.0001)
		check.near(float(state.target_size), sr.y, 0.0001)
		check.near(float(state.yaw), yr.y, 0.0001)
		check.near(float(state.pitch), pr.y, 0.0001)
		check.near(float(state.size), sr.y, 0.0001)
		check.near(state.target_pan.x, px.y, 0.0001)
		check.near(state.target_pan.y, pz.y, 0.0001)

		rig.orbit(-999.0, -999.0)
		rig.set_target_size(-50.0)
		rig.pan_world(Vector2(-999.0, -999.0))
		rig.step_camera(camera, 5.0)
		state = rig.get_state()
		check.near(float(state.target_yaw), yr.x, 0.0001)
		check.near(float(state.target_pitch), pr.x, 0.0001)
		check.near(float(state.target_size), sr.x, 0.0001)
		check.near(state.target_pan.x, px.x, 0.0001)
		check.near(state.target_pan.y, pz.x, 0.0001)

		rig.set_focus_x(100.0)
		check.near(rig.get_state().target_pan.x, px.y, 0.0001)
		rig.set_focus_x(-100.0)
		check.near(rig.get_state().target_pan.x, px.x, 0.0001)

		rig.recenter(Vector2(0.5, -0.2))
		check.near(rig.get_state().target_pan.x, 0.5, 0.0001)
		check.near(rig.get_state().target_pan.y, -0.2, 0.0001)

	rig.set_location(&"unknown_place", true)
	check.equal(rig.get_state().location, &"kiosk")

	check.case("camera_rig_presets_and_anchor_cycle")
	for loc_key in EXPECTED_ENVELOPES:
		var env: Dictionary = EXPECTED_ENVELOPES[loc_key]
		var pr: Vector2 = env.pitch_range
		var sr: Vector2 = env.size_range
		rig.set_location(loc_key, true)
		check.equal(rig.current_anchor(), &"iso")

		rig.apply_preset(&"front")
		check.equal(rig.current_anchor(), &"front")
		var fs := rig.get_state()
		check.near(float(fs.target_yaw), 0.0, 0.0001)
		check.near(float(fs.target_pitch), clampf(24.0, pr.x, pr.y), 0.0001)
		check.near(float(fs.target_size), clampf(minf(float(env.size) * 0.80, 8.6), sr.x, sr.y), 0.0001)

		rig.apply_preset(&"build_top")
		var bs := rig.get_state()
		check.near(float(bs.target_yaw), 30.0, 0.0001)
		check.near(float(bs.target_pitch), clampf(44.0, pr.x, pr.y), 0.0001)
		check.near(float(bs.target_size), float(env.size), 0.0001)

		rig.apply_preset(&"iso")
		check.equal(rig.current_anchor(), &"iso")
		var is_state := rig.get_state()
		check.near(float(is_state.target_yaw), float(env.yaw), 0.0001)
		check.near(float(is_state.target_pitch), float(env.pitch), 0.0001)
		check.near(float(is_state.target_size), float(env.size), 0.0001)

	rig.set_location(&"kiosk", true)
	check.equal(rig.cycle_anchor(), &"front")
	check.equal(rig.current_anchor(), &"front")
	check.equal(rig.cycle_anchor(), &"iso")
	check.equal(rig.current_anchor(), &"iso")

	check.case("camera_rig_cutaway_threshold")
	rig.set_location(&"kiosk", true)
	rig.set_target_size(7.2)
	rig.step_camera(camera, 5.0)
	check.equal(rig.wants_interior_cutaway(), false)
	rig.set_target_size(7.19)
	rig.step_camera(camera, 5.0)
	check.equal(rig.wants_interior_cutaway(), true)
	rig.set_target_size(8.0)
	rig.step_camera(camera, 5.0)
	check.equal(rig.wants_interior_cutaway(), false)

	check.case("camera_rig_update_follow")
	rig.set_location(&"kiosk", true)
	rig.recenter(Vector2(2.0, 1.0))
	var before_pan: Vector2 = rig.get_state().target_pan
	# Stationary keeps manual pan
	rig.update_follow(Vector3(0.3, 0.0, 0.1), false, false, 0.5)
	check.equal(rig.get_state().target_pan, before_pan)
	# Build mode keeps manual pan even while moving
	rig.update_follow(Vector3(0.3, 0.0, 0.1), true, true, 0.5)
	check.equal(rig.get_state().target_pan, before_pan)
	# Moving outside build mode damps toward player XZ relative to base
	rig.update_follow(Vector3(-1.7, 0.0, -0.4), true, false, 0.25)
	var after_pan: Vector2 = rig.get_state().target_pan
	check.is_true(after_pan.x < before_pan.x)
	check.is_true(after_pan.y < before_pan.y)
	# Clamps far player positions to envelope
	rig.update_follow(Vector3(500.0, 0.0, -500.0), true, false, 10.0)
	var clamped_pan: Vector2 = rig.get_state().target_pan
	check.near(clamped_pan.x, 1.6, 0.0001)
	check.near(clamped_pan.y, -0.6, 0.0001)

	check.case("camera_rig_direction_and_step_camera")
	rig.set_location(&"kiosk", true)
	var dir := rig.camera_direction()
	check.near(dir.length(), 1.0, 0.00001)
	check.near(dir.distance_to(GroundSpace3D.camera_direction().normalized()), 0.0, 0.00001)

	rig.orbit(10.0, 6.0)
	rig.zoom_by(-2.0)
	rig.pan_world(Vector2(1.5, -0.5))
	var step_rig := CameraRig3D.new()
	step_rig.set_location(&"kiosk", true)
	step_rig.orbit(10.0, 6.0)
	step_rig.zoom_by(-2.0)
	step_rig.pan_world(Vector2(1.5, -0.5))
	var dummy_cam := Camera3D.new()
	viewport.add_child(dummy_cam)
	rig.step_camera(camera, 1.0)
	for _i in range(60):
		step_rig.step_camera(dummy_cam, 1.0 / 60.0)
	check.near(camera.size, dummy_cam.size, 0.0001)
	check.near(camera.position.distance_to(dummy_cam.position), 0.0, 0.001)
	check.equal(camera.projection, Camera3D.PROJECTION_ORTHOGONAL)
	check.near(camera.near, 1.0, 0.0001)
	check.near(camera.far, 95.0, 0.0001)
	var cam_target: Vector3 = rig.get_state().target
	check.near(camera.position.distance_to(cam_target), 22.0, 0.001)
	var aim := -camera.global_basis.z.normalized()
	var to_target := (cam_target - camera.position).normalized()
	check.near(aim.distance_to(to_target), 0.0, 0.001)

	# pan_screen sanity check
	rig.set_location(&"kiosk", true)
	rig.step_camera(camera, 0.0)
	var pan_before: Vector2 = rig.get_state().target_pan
	rig.pan_screen(Vector2(0.1, 0.0), camera)
	check.is_true(rig.get_state().target_pan != pan_before)

	check.case("camera_hud_bar_contract_and_touch_targets")
	var bar := CameraHudBar.new()
	tree.root.add_child(bar)
	bar.configure()
	var emitted: Array[String] = []
	bar.build_toggled.connect(func(): emitted.append("build"))
	bar.anchor_cycled.connect(func(): emitted.append("anchor"))
	bar.recenter_pressed.connect(func(): emitted.append("recenter"))
	bar.walls_cycled.connect(func(): emitted.append("walls"))
	bar.floor_toggled.connect(func(): emitted.append("floor"))
	bar.zoom_in_pressed.connect(func(): emitted.append("zoom_in"))
	bar.zoom_out_pressed.connect(func(): emitted.append("zoom_out"))

	for child in bar.find_children("*", "Button", true, false):
		var btn := child as Button
		check.is_true(btn.custom_minimum_size.x >= 44.0)
		check.is_true(btn.custom_minimum_size.y >= 44.0)
		check.equal(btn.autowrap_mode, TextServer.AUTOWRAP_OFF)
		btn.pressed.emit()
	check.equal(emitted.size(), 7)

	bar.set_location_mode(&"rooftop", false)
	bar.set_anchor_state(&"front")
	bar.set_walls_mode("cut")
	bar.set_floor_lower(true)
	bar.set_build_active(true)
	bar.set_location_mode(&"market", true)
	bar.set_suppressed(true)
	check.equal(bar.visible, false)
	bar.set_suppressed(false)
	check.equal(bar.visible, true)

	bar.queue_free()
	dummy_cam.queue_free()
	viewport.queue_free()
	await tree.process_frame
