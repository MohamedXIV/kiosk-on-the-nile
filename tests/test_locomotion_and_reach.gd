extends RefCounted

const CharacterVisual = preload("res://game/world/three_d/character_visual_3d.gd")
const WorldTween = preload("res://game/world/three_d/world_tween_3d.gd")

func run(check, tree) -> void:
	var store := ContentStore.new()
	check.is_true(store.load_directory("res://content").ok)
	var config := SessionConfig.new(store.bundle(), store.fingerprint, store.source_root)

	check.case("natural_walk_speeds_and_reach")
	var sp: Dictionary = store.section("spatial")
	check.is_true(float(sp.player_speed) <= 2.0 and float(sp.player_speed) >= 1.2)
	check.is_true(float(sp.get("player_brisk_speed", 0.0)) > float(sp.player_speed))
	check.is_true(float(sp.npc_speed) <= 1.6 and float(sp.npc_speed) >= 0.9)
	var vis: Dictionary = store.section("visitors")
	check.is_true(float(vis.interaction_radius) <= 1.75)

	check.case("character_grounding_scale_and_mixamo_sync")
	for cid in [&"player", &"salma", &"amgad"]:
		var cv: CharacterVisual3D = CharacterVisual.new()
		tree.root.add_child(cv)
		cv.setup(cid, 1)
		check.is_true(cv.uses_external_glb)
		check.is_true(cv.uses_mixamo_animations)
		check.is_true(cv._proc_modifier.mixamo_ref_hips_y > 0.35)
		for rec in cv._tint_materials:
			var m: StandardMaterial3D = rec.mat
			check.is_true(m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL)
			check.is_true(not m.emission_enabled)
		var bounds := cv.get_local_bounds_y()
		check.is_true(absf(float(bounds.min_y)) <= 0.035)
		check.is_true(float(bounds.height) >= 1.55 and float(bounds.height) <= 1.85)
		cv.update_animation(0.2, true, false, false, false, 1.25)
		var slow_rate := cv.last_playback_speed
		cv.update_animation(0.2, true, false, false, false, 1.95)
		var fast_rate := cv.last_playback_speed
		check.is_true(fast_rate > slow_rate)
		check.is_true(cv.loaded_glb_path.ends_with(str(cid) + ".glb"))
		if cid == &"player":
			check.is_true(cv._active_mixamo_anim == &"walk_male")
			for _k in range(6):
				cv.update_animation(0.15, true, false, false, false, 3.05)
			check.is_true(cv.current_clip == &"jog" and cv._active_mixamo_anim == &"jog_male")
		cv.free()
	# Verify NPC phase desync so two characters never march in lockstep + non-looping one-shot talk clips
	var npc_a: CharacterVisual3D = CharacterVisual.new()
	var npc_b: CharacterVisual3D = CharacterVisual.new()
	tree.root.add_child(npc_a); tree.root.add_child(npc_b)
	npc_a.setup(&"passer", 101); npc_b.setup(&"passer", 202)
	check.is_true(absf(npc_a._phase_desync - npc_b._phase_desync) > 0.01)
	var talk_anim := npc_a._anim_player.get_animation(&"talk")
	check.is_true(talk_anim != null and talk_anim.loop_mode == Animation.LOOP_NONE)
	npc_a.update_animation(0.05, false, false, false, false, 0.0, true, "conv1:line1")
	check.is_true(npc_a.current_clip == &"talk")
	npc_a.update_animation(0.05, false, false, false, false, 0.0, false, "")
	check.is_true(npc_a.current_clip == &"idle")
	npc_a.free(); npc_b.free()

	check.case("procedural_ik_overlays")
	var cvp: CharacterVisual3D = CharacterVisual.new()
	tree.root.add_child(cvp)
	cvp.setup(&"player", 0)
	cvp.set_look_target(Vector3(1.0, 1.5, 2.0), 0.9)
	cvp.trigger_pick_pulse(0.45)
	cvp.update_animation(0.15, true, false, false, true, 1.65)
	var weights: Dictionary = cvp._proc_modifier.get_active_overlay_weights()
	check.is_true(float(weights.carry) > 0.2)
	check.is_true(float(weights.pick) > 0.2)
	check.is_true(float(weights.look) > 0.2)
	cvp.clear_look_target()
	cvp.free()

	check.case("wall_safe_interaction_los")
	var session := GameSession.new()
	tree.root.add_child(session)
	check.is_true(session.configure(config).ok)
	session.start_new()
	check.is_true(not session.spaces.interaction_line_clear(&"rooftop", Vector2(0.0, 0.5), Vector2(0.0, 3.65)))
	check.is_true(session.spaces.interaction_line_clear(&"rooftop", Vector2(0.0, 3.3), Vector2(0.0, 3.65)))
	check.is_true(session.spaces.interaction_line_clear(&"kiosk", Vector2(-0.4, -0.2), Vector2(-0.4, 2.2)))
	check.is_true(not session.spaces.interaction_line_clear(&"kiosk", Vector2(0.0, -0.5), Vector2(0.0, -2.8)))
	# Bathroom trigger must fire ONLY inside actual rooftop bathroom (-8.25..-6.25, -5.25..-3.25)
	var bridge_script = load("res://game/app/world_3d_bridge.gd")
	var bridge = bridge_script.new()
	bridge._session = session
	check.is_true(not bridge._is_inside_bathroom_trigger(Vector2(-3.2, -1.2), false))
	check.is_true(not bridge._is_inside_bathroom_trigger(Vector2(-5.8, -4.3), false))
	check.is_true(bridge._is_inside_bathroom_trigger(Vector2(-7.25, -4.35), false))
	check.is_true(not bridge._is_inside_bathroom_trigger(Vector2(4.6, -2.1), true))
	check.is_true(bridge._is_inside_bathroom_trigger(Vector2(-3.25, -4.90), true))
	# General automatic 2-slot interaction distributor ([E] door + [F] context bath -> zero collision!)
	var ui_text := UiText.new(store.section("ui"))
	var room := LocationView.new()
	room.configure(LocationDefinition.new(&"rooftop", store.section("locations").rooftop), session)
	var router := InteractionRouter.new(session, room, ui_text)
	router.context_action_provider = func(): return {"kind": &"bath", "label": "استخدام الحمام"}
	# Standing right inside bathroom doorway: door is in [E], bath is automatically assigned to [F]
	session.player_ground = Vector2(-6.5, -4.35)
	var t_both := router.nearest()
	check.is_true(t_both != null)
	if t_both != null:
		check.is_true(not t_both.primary.is_empty())
		check.is_true(t_both.secondary == "استخدام الحمام" and t_both.secondary_is_context)
	# Standing further inside bathroom away from door: bath automatically promoted to [E]
	session.player_ground = Vector2(-7.8, -4.8)
	var t_only := router.nearest()
	check.is_true(t_only != null and t_only.id == &"__world_context__" and t_only.primary == "استخدام الحمام")
	room.free()
	bridge.free()

	check.case("world_tween_api_and_exit_despawn")
	WorldTween.register_preset(&"custom_test", {"duration": 0.15, "trans": Tween.TRANS_LINEAR, "ease": Tween.EASE_IN})
	var p_cfg := WorldTween.get_preset(&"custom_test", {"duration": 0.25})
	check.is_true(absf(float(p_cfg.duration) - 0.25) < 0.001)
	var dummy := Node3D.new()
	tree.root.add_child(dummy)
	var tw := WorldTween.swing_door(dummy, 0.0, 1.4, {"duration": 0.05})
	check.is_true(tw != null)
	var tw_pop := WorldTween.pop_in(dummy, Vector3.ONE, {"duration": 0.05})
	check.is_true(tw_pop != null)
	var tw_bump := WorldTween.bump(dummy, {"duration": 0.04})
	check.is_true(tw_bump != null)
	WorldTween.cancel(dummy, &"door_swing")
	WorldTween.cancel(dummy, &"prop_place_pop")
	WorldTween.cancel(dummy, &"interact_bump")
	dummy.free()
	# Verify departing visitors cleanly despawn within exit zone without deadlocking at 0.15m
	session.location_id = &"kiosk"
	var leaving_v := session.visitors.spawn(&"amgad")
	leaving_v.phase = &"leaving"
	leaving_v.destination = Vector2(-10.0, 2.8)
	leaving_v.pose.ground = Vector2(-9.35, 2.8) # 0.65m from exit center (> 0.15m old arrival_radius, <= 0.90m exit zone)
	session.visitors.tick(0.05, 0.05)
	check.is_true(not session.visitors.visits.has(str(leaving_v.id)))

	# Verify dynamic Decor seating integrates cleanly into SeatCatalog
	session.visitors.seat_catalog.extra_seat_provider = func():
		return [{"id": "decor_kanaba_1:seat", "item_id": "decor_kanaba_1", "location_id": "kiosk", "access": Vector2(4.0, 2.5), "anchor": Vector2(4.0, 1.7), "facing": Vector2(0.0, 1.0), "height": 0.46, "table_id": ""}]
	session.visitors.seat_catalog.invalidate_extra()
	check.is_true(not session.visitors.seat_catalog.lookup("decor_kanaba_1:seat").is_empty())
	session.visitors.seat_catalog.extra_seat_provider = Callable()
	session.visitors.seat_catalog.invalidate_extra()

	session.free()
	store.free()
