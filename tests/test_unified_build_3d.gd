extends RefCounted

const Candidate3D = preload("res://game/world/three_d/compact_runtime_layout_3d.gd")
const UnifiedBuildDock = preload("res://game/world/three_d/unified_build_dock_3d.gd")
const BuildFloatingBarScript = preload("res://game/ui/build_floating_bar.gd")
const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")
const DecorPersistence = preload("res://game/world/three_d/decor_persistence_3d.gd")
const SimsDecor = preload("res://game/world/three_d/sims_decor_dock_3d.gd")


func run(check, tree) -> void:
	var store := ContentStore.new()
	check.is_true(store.load_directory("res://content").ok)
	var locale := LocaleService.new()
	check.is_true(locale.configure(store.bundle()).ok)

	var session := GameSession.new()
	tree.root.add_child(session)
	var cfg := SessionConfig.new(Candidate3D.bundle(store.bundle()), store.fingerprint, store.source_root)
	check.is_true(session.configure(cfg).ok)
	session.start_new()
	session.running = false
	session.location_id = &"kiosk"
	session.player_pose.location_id = &"kiosk"
	session.player_ground = Vector2(-0.5, -0.5)
	session.wallet.credit(50000)

	var world_root := Node3D.new()
	var rooftop_root := Node3D.new()
	var kiosk_root := Node3D.new()
	world_root.add_child(rooftop_root)
	world_root.add_child(kiosk_root)
	tree.root.add_child(world_root)

	var surface_cat: CairoSurfaceCatalog3D = SurfaceCatalog.new()
	var floor_mesh := MeshInstance3D.new()
	rooftop_root.add_child(floor_mesh)
	surface_cat.register_floor_mesh(&"home_room", floor_mesh, 0.0, Rect2(-3.0, -2.0, 6.0, 4.0), "غرفة السطح")
	surface_cat.register_wall_segment(&"home_north", &"home_room", 0.0, Vector2(-3.0, -2.0), Vector2(3.0, -2.0), "الحائط الشمالي")

	var floating_bar: BuildFloatingBar = BuildFloatingBarScript.new()
	tree.root.add_child(floating_bar)
	floating_bar.configure()

	var dock: UnifiedBuildDock3D = UnifiedBuildDock.new()
	tree.root.add_child(dock)
	dock.configure(surface_cat, rooftop_root, session, kiosk_root, floating_bar)

	# 1. Unified gameplay item pick-up, hover move, rotate, confirm, undo, and store
	check.case("unified_build_gameplay_pickup_move_rotate_confirm_store")
	dock.open_for_kiosk(&"classic_green")
	dock._switch_tab(&"my_items")
	check.is_true(session.build.active)
	check.equal(dock.find_children("*", "OptionButton", true, false).size(), 0)

	var orig_chair := session.spaces.placement(&"chair_1")
	check.is_true(not orig_chair.is_empty())
	var chair_center := _placement_center(session, &"kiosk", &"chair_1")

	# Pick up chair_1 via world click
	check.is_true(dock.handle_world_click(chair_center, 0.0))
	check.is_true(dock.has_active_selection())
	check.is_true(session.build.request != null)
	check.equal(session.build.request.instance_id, &"chair_1")
	check.is_true(floating_bar.visible)

	# Hover move to a nearby clear outdoor spot on the corniche (x=5.5, z=-1.0 -> cell [22, -4])
	dock.handle_world_hover(Vector2(5.5, -1.0), 0.0)
	check.equal(session.build.request.cell, Vector2i(22, -4))

	# Rotate
	var rot_before := session.build.request.rotation
	check.is_true(dock.rotate_selected())
	check.equal(session.build.request.rotation, (rot_before + 1) % 4)

	# Confirm move
	check.is_true(dock.confirm_active())
	check.equal(dock.has_active_selection(), false)
	var moved_chair := session.spaces.placement(&"chair_1")
	check.equal(Vector2i(int(moved_chair.cell[0]), int(moved_chair.cell[1])), Vector2i(22, -4))
	check.equal(int(moved_chair.rotation), (rot_before + 1) % 4)

	# Undo gameplay move -> exact previous cell & rotation restored
	check.is_true(dock.undo())
	var restored_chair := session.spaces.placement(&"chair_1")
	check.equal(restored_chair.cell, orig_chair.cell)
	check.equal(int(restored_chair.rotation), int(orig_chair.rotation))

	# Pick up chair_1 again and store it, then undo store
	check.is_true(dock.handle_world_click(chair_center, 0.0))
	check.is_true(dock.store_active())
	check.is_true(session.spaces.placement(&"chair_1").is_empty())
	check.is_true(dock.undo())
	check.is_true(not session.spaces.placement(&"chair_1").is_empty())
	check.equal(session.spaces.placement(&"chair_1").cell, orig_chair.cell)

	# 2. Automatic counter mounting (tea hovered over counter_1 / counter_2, zero Host dropdown)
	check.case("unified_build_auto_counter_mounting")
	var counter1_center := _placement_center(session, &"kiosk", &"counter_1")
	var counter2_center := _placement_center(session, &"kiosk", &"counter_2")
	dock._begin_gameplay_selection(&"tea")
	check.is_true(session.build.request != null)
	check.equal(session.build.request.instance_id, &"tea")

	# Hover over counter_1 -> auto-resolves host_id = &"counter_1", slot_id = &"top"
	dock.handle_world_hover(counter1_center, 0.0)
	check.equal(session.build.request.host_id, &"counter_1")
	check.equal(session.build.request.slot_id, &"top")
	check.is_true(session.build.last_result.ok)

	# Hover over counter_2 -> auto-resolves host_id = &"counter_2", slot_id = &"top" and can confirm
	dock.handle_world_hover(counter2_center, 0.0)
	check.equal(session.build.request.host_id, &"counter_2")
	check.equal(session.build.request.slot_id, &"top")
	check.is_true(session.build.last_result.ok)

	# Moving off counter clears host_id = &""
	dock.handle_world_hover(Vector2(5.5, 1.5), 0.0)
	check.equal(session.build.request.host_id, &"")
	check.equal(session.build.request.slot_id, &"")
	dock.cancel_active()

	# 3. Sims 4 Buy & Place (no charge on pickup, 0 on cancel, exact price on confirm, +1 inventory on store)
	check.case("unified_build_buy_and_place_and_store")
	var chair_price := _catalog_price(&"chair")
	check.is_true(chair_price > 0)
	check.equal(surface_cat.get_furniture_count(&"chair"), 0)
	var bal_start := session.wallet.balance

	# Pickup unowned catalog item -> does NOT deduct EGP
	dock._begin_decor_placement(&"chair", true)
	check.is_true(dock.has_active_selection())
	check.equal(session.wallet.balance, bal_start)

	# Cancel -> charges 0 and spawns nothing
	check.is_true(dock.cancel_active())
	check.equal(session.wallet.balance, bal_start)
	check.equal(dock.get_placed_items().size(), 0)

	# Pickup again, hover valid kiosk spot, confirm -> deducts exact price and spawns item
	dock._begin_decor_placement(&"chair", true)
	dock.handle_world_hover(Vector2(2.0, 1.5), 0.0)
	check.equal(session.wallet.balance, bal_start)
	check.is_true(dock.confirm_active())
	check.equal(session.wallet.balance, bal_start - chair_price)
	check.equal(dock.get_placed_items().size(), 1)
	check.equal(dock.get_placed_items()[0].catalog_id, &"chair")

	# Pick up placed item & store -> packs into Household Inventory (+1)
	check.is_true(dock.handle_world_click(Vector2(2.0, 1.5), 0.0))
	check.is_true(dock.store_active())
	check.equal(dock.get_placed_items().size(), 0)
	check.equal(surface_cat.get_furniture_count(&"chair"), 1)

	# Undo store -> re-spawns placed item and consumes inventory back to 0
	check.is_true(dock.undo())
	check.equal(dock.get_placed_items().size(), 1)
	check.equal(surface_cat.get_furniture_count(&"chair"), 0)

	# Move & rotate placed decor, confirm, then undo move -> restores exact pos & rot
	check.is_true(dock.handle_world_click(Vector2(2.0, 1.5), 0.0))
	dock.handle_world_hover(Vector2(3.5, 1.0), 0.0)
	check.is_true(dock.rotate_selected())
	check.is_true(dock.confirm_active())
	check.equal(dock.get_placed_items()[0].pos, Vector2(3.5, 1.0))
	check.equal(int(dock.get_placed_items()[0].rot_steps), 1)
	check.is_true(dock.undo())
	check.equal(dock.get_placed_items()[0].pos, Vector2(2.0, 1.5))
	check.equal(int(dock.get_placed_items()[0].rot_steps), 0)

	# Undo Buy & Place -> removes item and refunds exact EGP
	check.is_true(dock.undo())
	check.equal(dock.get_placed_items().size(), 0)
	check.equal(session.wallet.balance, bal_start)

	# 4. Undo for kiosk paint, wall paint, floor change, and 20-step undo cap
	check.case("unified_build_undo_surfaces_kiosk_paint_and_cap")
	var painted_events: Array[StringName] = []
	dock.kiosk_paint_selected.connect(func(pid: StringName): painted_events.append(pid))
	# Trigger a kiosk paint change via card button
	var next_paint: StringName = &"nile_teal"
	if not dock._kiosk_paint_cards.has(next_paint):
		for k in dock._kiosk_paint_cards.keys():
			if k != &"classic_green":
				next_paint = k
				break
	(dock._kiosk_paint_cards[next_paint].btn as Button).pressed.emit()
	check.equal(dock.selected_kiosk_paint, next_paint)
	check.is_true(dock.undo())
	check.equal(dock.selected_kiosk_paint, &"classic_green")
	check.is_true(painted_events.size() >= 2 and painted_events[painted_events.size() - 1] == &"classic_green")

	# Switch to rooftop for wall paint & floor change undo
	session.location_id = &"rooftop"
	session.player_pose.location_id = &"rooftop"
	session.player_ground = Vector2(0.0, 0.0)
	dock.open_for_floor(0.0)

	# Wall paint (room scope, auto-unlocks paid wall style) -> undo restores wall + refunds EGP
	var bal_wall := session.wallet.balance
	dock._switch_tab(&"walls")
	dock.wall_scope = &"room"
	dock.selected_wall_style = &"pistachio_mint"
	check.is_true(dock.handle_world_click(Vector2(0.0, 0.0), 0.0))
	check.equal(surface_cat.room_walls[&"home_room"], &"pistachio_mint")
	check.equal(session.wallet.balance, bal_wall - int(SurfaceCatalog.WALL_STYLES[&"pistachio_mint"].price_minor))
	check.is_true(dock.undo())
	check.equal(surface_cat.room_walls[&"home_room"], &"cream_limestone")
	check.equal(surface_cat.is_wall_unlocked(&"pistachio_mint"), false)
	check.equal(session.wallet.balance, bal_wall)

	# Floor change (auto-unlocks paid floor style) -> undo restores floor + refunds EGP
	var bal_floor := session.wallet.balance
	dock._switch_tab(&"floors")
	dock.selected_floor_style = &"ceramic_checker"
	check.is_true(dock.handle_world_click(Vector2(0.0, 0.0), 0.0))
	check.equal(surface_cat.resolve_floor_id(&"home_room"), &"ceramic_checker")
	check.equal(session.wallet.balance, bal_floor - int(SurfaceCatalog.FLOOR_STYLES[&"ceramic_checker"].price_minor))
	check.is_true(dock.undo())
	check.equal(surface_cat.resolve_floor_id(&"home_room"), &"baladi_white")
	check.equal(surface_cat.is_floor_unlocked(&"ceramic_checker"), false)
	check.equal(session.wallet.balance, bal_floor)

	# 20-step cap check
	dock._undo_stack.clear()
	for i in range(25):
		dock._push_undo({"kind": &"kiosk_paint", "prev_paint_id": &"classic_green"})
	check.equal(dock._undo_stack.size(), 20)
	dock._undo_stack.clear()

	# 5. DecorPersistence3D round-trip compatibility
	check.case("decor_persistence_3d_round_trip")
	var temp_path := "user://test_unified_build_decor_rt.json"
	DecorPersistence.clear_state(temp_path)
	surface_cat.add_furniture_to_inventory(&"plant", 2)
	surface_cat.unlock_wall_style(&"warm_apricot")
	surface_cat.apply_room_paint(&"home_room", &"warm_apricot", true)
	surface_cat.unlock_floor_style(&"wood_parquet")
	surface_cat.apply_room_floor(&"home_room", &"wood_parquet", true)
	check.is_true(dock.place_catalog_item(&"plant", Vector2(1.0, 1.0), 0.0, 2) >= 0)

	dock.open_for_kiosk(&"nile_teal")
	check.is_true(dock.place_catalog_item(&"plant", Vector2(2.5, 1.0), 0.0, 1) >= 0)

	var payload := {
		"surface_catalog": surface_cat.to_dict(),
		"placed_rooftop": dock.export_placed_items(&"rooftop"),
		"placed_kiosk": dock.export_placed_items(&"kiosk"),
		"leases": {"apt2": surface_cat.is_apartment_owned(&"apt2")},
		"kiosk_paint_id": "nile_teal",
	}
	check.is_true(DecorPersistence.save_state(payload, temp_path))
	var loaded := DecorPersistence.load_state(temp_path)
	check.is_true(not loaded.is_empty())
	check.equal(str(loaded.get("kiosk_paint_id", "")), "nile_teal")

	var surface_cat_2: CairoSurfaceCatalog3D = SurfaceCatalog.new()
	surface_cat_2.from_dict(loaded.surface_catalog)
	check.equal(surface_cat_2.room_walls[&"home_room"], &"warm_apricot")
	check.equal(surface_cat_2.resolve_floor_id(&"home_room"), &"wood_parquet")
	check.equal(surface_cat_2.get_furniture_count(&"plant"), 0)

	var dock2: UnifiedBuildDock3D = UnifiedBuildDock.new()
	tree.root.add_child(dock2)
	var rt_root_2 := Node3D.new()
	var kk_root_2 := Node3D.new()
	world_root.add_child(rt_root_2)
	world_root.add_child(kk_root_2)
	dock2.configure(surface_cat_2, rt_root_2, session, kk_root_2, null)
	dock2.restore_placed_items(loaded.placed_rooftop, &"rooftop", rt_root_2)
	dock2.restore_placed_items(loaded.placed_kiosk, &"kiosk", kk_root_2)

	var rt_items := dock2.export_placed_items(&"rooftop")
	var kk_items := dock2.export_placed_items(&"kiosk")
	check.equal(rt_items.size(), 1)
	check.equal(str(rt_items[0].catalog_id), "plant")
	check.equal(int(rt_items[0].rot_steps), 2)
	check.equal(kk_items.size(), 1)
	check.equal(str(kk_items[0].catalog_id), "plant")
	check.equal(int(kk_items[0].rot_steps), 1)
	DecorPersistence.clear_state(temp_path)

	# 6. Zero AI sparkle icons or copy in newly added 3D build/camera scripts
	check.case("zero_ai_sparkle_in_new_3d_files")
	for script_path in [
		"res://game/world/three_d/camera_rig_3d.gd",
		"res://game/ui/camera_hud_bar.gd",
		"res://game/world/three_d/build_preview_3d.gd",
		"res://game/ui/build_floating_bar.gd",
		"res://game/world/three_d/unified_build_dock_3d.gd",
	]:
		var f := FileAccess.open(script_path, FileAccess.READ)
		check.is_true(f != null)
		if f != null:
			var text := f.get_as_text()
			f.close()
			check.equal(text.contains("✨"), false)
			check.equal(text.to_lower().contains("sparkle"), false)

	dock.close_dock()
	dock2.close_dock()
	dock.queue_free()
	dock2.queue_free()
	floating_bar.queue_free()
	world_root.queue_free()
	session.queue_free()
	store.free()
	await tree.process_frame


func _placement_center(session: GameSession, loc_id: StringName, instance_id: StringName) -> Vector2:
	var rec := session.spaces.placement(instance_id)
	var item := session.items.get_item(instance_id)
	var def := session.items.definition(StringName(item.definition_id))
	var space: Dictionary = session.spaces.definitions().locations[str(loc_id)]
	return GridPlacementRules.footprint(rec, def, space).get_center()


func _catalog_price(cid: StringName) -> int:
	for item in SimsDecor.CATALOG_ITEMS:
		if item.id == cid:
			return int(item.get("price_minor", 0))
	return 0
