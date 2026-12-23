extends SceneTree
## Verifies full opt-in 3D loop inside production Main: Rooftop (3D Day & Night) -> Kiosk (3D) -> Cooking -> Market (UI) -> Rooftop (3D).

func _init() -> void:
 call_deferred("_run")

func _require(cond: bool, msg: String) -> bool:
 if cond: return true
 push_error("MAIN_3D_INTEGRATION_FAIL: " + msg)
 quit(1)
 return false

func _run() -> void:
 var out_dir := "/working_dir/c_b4e173c893db9b82/artifacts/file_generation/ttl=63d/output"
 var packed: PackedScene = load("res://game/app/main.tscn")
 var main: Main = packed.instantiate()
 root.add_child(main)
 for _i in range(6):
  await process_frame
 if not _require(main._use_world_3d, "Expected --world-3d flag to enable opt-in 3D mode"): return
 if not _require(is_instance_valid(main._title), "Expected TitleScreen on boot"): return

 # Start new game naturally at 3D Rooftop / Home!
 main.begin_new_game()
 for _i in range(12):
  await process_frame
 if not _require(main._is_3d_active(), "Expected 3D bridge active on rooftop after begin_new_game"): return
 if not _require(main._session.location_id == &"rooftop", "Expected initial location rooftop"): return
 if not _require(not main._world.visible, "Expected 2D world hidden on 3D rooftop"): return
 if not _require(is_instance_valid(main._hud), "Expected full production HUD mounted"): return
 await _save_shot(out_dir + "/33_rooftop_cairo_city_day.png")

 # Capture Cairo Night on the 3D Rooftop with warm glowing interior/stairwell lights
 var night_cfg := main._world_3d._visual_cfg.duplicate(true)
 night_cfg.time_mode = "night"
 main._world_3d._on_visual_config_changed(night_cfg)
 for _i in range(6):
  await process_frame
 await _save_shot(out_dir + "/34_rooftop_cairo_city_night.png")
 var live_cfg := main._world_3d._visual_cfg.duplicate(true)
 live_cfg.time_mode = "live"
 main._world_3d._on_visual_config_changed(live_cfg)

 # Travel down to 3D Kiosk & verify cooking UI over 3D Kiosk
 main._session.location_id = &"kiosk"
 main._session.player_ground = Vector2(-0.5, -0.5)
 main._travel_changed()
 for _i in range(8):
  await process_frame
 if not _require(main._is_3d_active(), "Expected 3D bridge active at kiosk"): return
 if not _require(not main._world.visible, "Expected 2D world hidden at 3D kiosk"): return
 main._world_3d._anim_time = 2.0
 for _f in range(3): await process_frame
 await _save_shot(out_dir + "/35_kiosk_nile_felucca_day.png")
 main._recipe_panel.present(&"tea")
 for _i in range(4):
  await process_frame
 if not _require(main._recipe_panel.visible, "Expected RecipePanel visible over 3D Kiosk"): return
 main._recipe_panel.hide()
 await process_frame

 # Depart to Market (UI mode) -> 3D bridge deactivates cleanly
 var depart := main._session.travel.depart(&"market")
 if not _require(depart.ok, "Expected travel.depart(market) to succeed: " + str(depart.details)): return
 for _i in range(4):
  await process_frame
 if not _require(not main._is_3d_active(), "Expected 3D bridge deactivated while traveling to market"): return
 main._session.travel.journey.data.clear()

 # Return Home to 3D Rooftop -> 3D bridge reactivates cleanly
 main._session.location_id = &"rooftop"
 main._session.player_ground = Vector2(0.0, 0.5)
 main._travel_changed()
 for _i in range(6):
  await process_frame
 if not _require(main._is_3d_active(), "Expected 3D bridge reactivated upon returning to rooftop"): return
 if not _require(not main._world.visible, "Expected 2D world hidden again on rooftop"): return

 print("MAIN_3D_INTEGRATION_PASS")
 quit(0)

func _save_shot(path: String) -> void:
 await RenderingServer.frame_post_draw
 var img := root.get_texture().get_image()
 var err := img.save_png(path)
 _require(err == OK, "Failed to save screenshot: " + path)
