extends SceneTree
## Verifies opt-in 3D Kiosk integration inside production Main (HUD, cooking, market, rooftop, round-trip).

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
 await _save_shot(out_dir + "/28_main_title_3d_toggle.png")

 # Start new game directly into 3D kiosk (--start-kiosk).
 main.begin_new_game()
 for _i in range(12):
  await process_frame
 if not _require(main._is_3d_active(), "Expected 3D Kiosk bridge active after begin_new_game"): return
 if not _require(main._session.location_id == &"kiosk", "Expected kiosk location"): return
 if not _require(not main._world.visible, "Expected 2D world hidden while 3D Kiosk is active"): return
 if not _require(is_instance_valid(main._hud), "Expected full production HUD mounted"): return
 if not _require(is_instance_valid(main._recipe_panel), "Expected full RecipePanel mounted"): return
 if not _require(is_instance_valid(main._market_hub), "Expected full MarketHub mounted"): return
 await _save_shot(out_dir + "/29_main_full_game_3d_kiosk.png")

 # Open the real cooking RecipePanel over the live 3D Kiosk.
 main._recipe_panel.present(&"tea")
 for _i in range(4):
  await process_frame
 if not _require(main._recipe_panel.visible, "Expected RecipePanel visible over 3D Kiosk"): return
 await _save_shot(out_dir + "/30_main_3d_kiosk_cooking_ui.png")
 main._recipe_panel.hide()
 await process_frame

 # Round-trip: Kiosk (3D) -> Market departure (UI) -> Rooftop (2D fallback) -> Kiosk (3D).
 var depart := main._session.travel.depart(&"market")
 if not _require(depart.ok, "Expected travel.depart(market) to succeed: " + str(depart.details)): return
 for _i in range(4):
  await process_frame
 if not _require(not main._is_3d_active(), "Expected 3D bridge deactivated while traveling to market"): return
 main._session.travel.journey.data.clear()

 main._session.location_id = &"rooftop"
 main._travel_changed()
 for _i in range(4):
  await process_frame
 if not _require(not main._is_3d_active(), "Expected 3D bridge deactivated on rooftop"): return
 if not _require(main._world.visible, "Expected 2D world visible on rooftop"): return

 main._session.location_id = &"kiosk"
 main._session.player_ground = Vector2(-0.5, -0.5)
 main._travel_changed()
 for _i in range(6):
  await process_frame
 if not _require(main._is_3d_active(), "Expected 3D bridge reactivated upon returning to kiosk"): return
 if not _require(not main._world.visible, "Expected 2D world hidden again at kiosk"): return

 print("MAIN_3D_INTEGRATION_PASS")
 quit(0)

func _save_shot(path: String) -> void:
 await RenderingServer.frame_post_draw
 var img := root.get_texture().get_image()
 var err := img.save_png(path)
 _require(err == OK, "Failed to save screenshot: " + path)
