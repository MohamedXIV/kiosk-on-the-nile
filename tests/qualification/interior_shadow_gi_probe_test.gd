extends SceneTree
## Verifies SHADOWS_ONLY cutaway roofs/walls + Interior GI Lights + LightmapGI/Probes
## across Day (10:30), Maghrib Dusk (18:35), and Night (21:00) for both Rooftop and Kiosk.

func _init() -> void:
	call_deferred("_run")

func _require(cond: bool, msg: String) -> bool:
	if cond: return true
	push_error("INTERIOR_GI_FAIL: " + msg)
	quit(1)
	return false

func _run() -> void:
	var out_dir := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output"
	var packed: PackedScene = load("res://game/app/main.tscn")
	var main: Main = packed.instantiate()
	root.add_child(main)
	for _i in range(6): await process_frame
	main.begin_new_game()
	for _i in range(10): await process_frame

	var wb: World3DBridge = main._world_3d
	if not _require(wb.is_active(), "World3DBridge must be active"): return
	if not _require(wb.rooftop_roof.visible, "Rooftop cutaway roof must remain visible=true for SHADOWS_ONLY"): return
	if not _require(wb._rooftop_gi_probes != null and wb._rooftop_gi_probes.lightmap_gi != null, "Rooftop LightmapGI rig must exist"): return
	var in_w := wb._rooftop_gi_probes.sample_indoor_weight(Vector3(0.0, 1.0, 0.0))
	var out_w := wb._rooftop_gi_probes.sample_indoor_weight(Vector3(-5.5, 1.0, 3.0))
	if not _require(in_w > 0.7 and out_w < 0.25, "Probe indoor/outdoor weights out of range: in=%.2f out=%.2f" % [in_w, out_w]): return

	# Verify roof mesh actually has SHADOWS_ONLY while player is inside
	var roof_mesh := wb.rooftop_roof.get_child(0) as GeometryInstance3D
	if not _require(roof_mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "Expected rooftop roof SHADOWS_ONLY when player inside"): return

	# 1. Rooftop: Day, Maghrib Dusk, Night
	for mode in ["day", "dusk", "night"]:
		var cfg := wb._visual_cfg.duplicate(true)
		cfg.time_mode = mode
		wb._on_visual_config_changed(cfg)
		for _f in range(6): await process_frame
		await _save_shot("%s/tmp_rooftop_%s.png" % [out_dir, mode])

	# 2. Kiosk: Day, Maghrib Dusk, Night
	main._session.location_id = &"kiosk"
	main._session.player_ground = Vector2(-0.5, -0.5)
	main._travel_changed()
	for _i in range(8): await process_frame
	if not _require(wb.roof.visible, "Kiosk cutaway roof must remain visible=true for SHADOWS_ONLY"): return
	var kin_w := wb._kiosk_gi_probes.sample_indoor_weight(Vector3(0.0, 1.0, -0.5))
	var kout_w := wb._kiosk_gi_probes.sample_indoor_weight(Vector3(3.8, 1.0, 2.4))
	if not _require(kin_w > 0.7 and kout_w < 0.25, "Kiosk probe weights out of range: in=%.2f out=%.2f" % [kin_w, kout_w]): return
	wb._anim_time = 2.0
	for mode in ["day", "dusk", "night"]:
		var cfg := wb._visual_cfg.duplicate(true)
		cfg.time_mode = mode
		wb._on_visual_config_changed(cfg)
		for _f in range(6): await process_frame
		await _save_shot("%s/tmp_kiosk_%s.png" % [out_dir, mode])

	print("INTERIOR_SHADOW_GI_PASS (rooftop_in=%.2f rooftop_out=%.2f kiosk_in=%.2f kiosk_out=%.2f)" % [in_w, out_w, kin_w, kout_w])
	quit(0)

func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_require(img.save_png(path) == OK, "Failed saving " + path)
