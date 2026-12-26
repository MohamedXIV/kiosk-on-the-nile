extends RefCounted
## End-to-end verification for Wave 2 CNE session wiring:
## - CNEDialogueRuntime owned on GameSession + ContentValidation catalog enforcement
## - Free-chat flow across VisitorPanel, DialoguePanel, GameSession, NarrativeDirector
## - Bystander privacy filtering via live VisitorService / SpatialAwareness positions
## - CNE ambient & counter reaction fallback
## - CharacterLife.satisfy_social() on CNE turns, personal talks, and peer encounters
## - Full SaveCodec v4/r30 round-trip preserving cne_memory, affection, and committed_partner


func _spawn_at(session: GameSession, actor_id: StringName, pos: Vector2) -> VisitState:
	var visit := session.visitors.spawn(actor_id)
	if visit == null:
		return null
	visit.phase = &"staying"
	visit.pose.location_id = &"kiosk"
	visit.pose.ground = pos
	visit.destination = pos
	return visit


func run(check, tree) -> void:
	var store := ContentStore.new()
	check.is_true(store.load_directory("res://content").ok)
	var locale := LocaleService.new()
	check.is_true(locale.configure(store.bundle()).ok)
	check.is_true(locale.set_locale("ar_EG").ok)
	var config := SessionConfig.new(store.bundle(), store.fingerprint, store.source_root)
	var session := GameSession.new()
	tree.root.add_child(session)
	check.is_true(session.configure(config).ok)
	session.start_new()
	session.location_id = &"kiosk"
	session.player_ground = Vector2(0.0, 2.6)
	session.kiosk_open = true

	check.case("cne_runtime_loaded_and_content_validation_enforces_slot_parity")
	check.is_true(session.cne_ready())
	check.equal(session.cne_runtime.profiles().size(), 12)
	check.is_true(ContentValidation.validate(store.bundle()).ok)
	var bad_bundle := store.bundle()
	bad_bundle["cne_profiles"] = session.cne_runtime.profiles()
	var bad_intents := session.cne_runtime.intents()
	bad_intents.append({
		"id": "broken_wiring_slot_parity",
		"actors": ["amgad"],
		"channels": ["free_chat"],
		"slots": ["food"],
		"lines": {
			"ar_EG": "الشاي مع {food} مظبوط.",
			"en": "Tea without the matching slot.",
		},
	})
	bad_bundle["cne_intents"] = bad_intents
	var bad_res := ContentValidation.validate(bad_bundle)
	check.is_true(not bad_res.ok)
	check.equal(bad_res.message_key, &"invalid_cne_catalog")

	check.case("cne_free_chat_end_to_end_ui_prompts_and_food_memory")
	var salma := _spawn_at(session, &"salma", Vector2(1.0, 2.6))
	check.is_true(salma != null)
	# Seed Salma social need high so we can observe satisfy_social() on free-chat turn.
	var salma_life: Dictionary = session.character_life._states["salma"]
	salma_life.needs.social = 0.80
	session.character_life._states["salma"] = salma_life

	# VisitorPanel exposes localized Free chat button; DialoguePanel shows free-chat topic.
	var text := UiText.new(store.section("ui"))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 720)
	tree.root.add_child(viewport)
	var host := Control.new()
	host.theme = text.make_theme()
	viewport.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var visitor_panel := VisitorPanel.new()
	host.add_child(visitor_panel)
	visitor_panel.configure(text, session)
	visitor_panel.present(salma.id)
	await tree.process_frame
	check.is_true(visitor_panel.visible)
	check.equal(visitor_panel._free_chat.text, "دردشة حرة")
	check.is_true(not visitor_panel._free_chat.disabled)
	check.is_true(locale.set_locale("en").ok)
	await tree.process_frame
	check.equal(visitor_panel._free_chat.text, "Free chat")
	check.is_true(locale.set_locale("ar_EG").ok)
	visitor_panel.hide()

	# Personal topic hub includes cne_free_chat.
	var manual_topics := session.narrative.manual_topics_for(salma.id)
	check.is_true(manual_topics.any(func(t): return str(t.get("key", "")) == "cne_free_chat"))

	# Familiarity < 15 -> warm_personal prompt is NOT offered yet.
	var early_prompts := session.cne_free_chat_prompts(salma.id, "ar_EG")
	check.is_true(not early_prompts.any(func(p): return str(p.get("prompt_kind", "")) == "warm_personal"))
	check.is_true(early_prompts.any(func(p): return str(p.get("prompt_kind", "")) == "how_are_you"))

	# Start free-chat through GameSession and verify DialoguePanel renders it.
	var started := session.start_free_chat(salma.id)
	check.is_true(started.ok)
	var chat_id := StringName(str(started.details.session_id))
	check.is_true(session.personal.active())
	check.is_true(session.narrative.sessions.has(str(chat_id)))
	var dialogue := DialoguePanel.new()
	host.add_child(dialogue)
	dialogue.configure(text)
	dialogue.present_personal(session.personal.view(), session.narrative)
	await tree.process_frame
	check.is_true(dialogue.visible)

	# Send a how_are_you turn -> verifies dynamic reply, cne_memory update, and satisfy_social().
	var turn1 := session.cne_choose_prompt(chat_id, "how_are_you")
	check.is_true(turn1.ok)
	var reply1: Dictionary = turn1.details.reply
	check.is_true(bool(reply1.get("ok", false)))
	check.is_true(not str(reply1.get("text_ar", "")).is_empty())
	check.is_true(not str(reply1.get("text_en", "")).is_empty())
	check.is_true(not ("{" in str(reply1.get("text_ar", ""))))
	check.is_true(not ("{" in str(reply1.get("text_en", ""))))
	check.equal(session.cne_runtime.turn_counter(), 1)
	check.near(session.character_life.social_need(&"salma"), 0.52)

	# Send a food_kiosk turn and an ask_about_resident turn; verify bilingual DialoguePanel update.
	var turn2 := session.cne_choose_prompt(chat_id, "nile_evening")
	check.is_true(turn2.ok)
	check.equal(session.cne_runtime.turn_counter(), 2)
	check.near(session.character_life.social_need(&"salma"), 0.24)
	dialogue.present_personal(session.personal.view(), session.narrative)
	await tree.process_frame
	check.equal(dialogue._current_line.text, str(turn2.details.reply.text_ar))
	check.is_true(locale.set_locale("en").ok)
	dialogue.present_personal(session.personal.view(), session.narrative)
	await tree.process_frame
	check.equal(dialogue._current_line.text, str(turn2.details.reply.text_en))
	check.is_true(locale.set_locale("ar_EG").ok)

	check.case("bystander_privacy_blocks_romance_when_nearby_and_allows_when_alone")
	check.is_true(session.relationships.adjust(&"salma", &"player", &"familiarity", 30.0).ok)
	check.is_true(session.relationships.adjust(&"salma", &"player", &"trust", 20.0).ok)
	check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 25.0).ok)
	# Spawn Mahmoud within hearing_radius (3.4m) of Salma (at 1.0, 2.6 -> dist 1.2m).
	var mahmoud := _spawn_at(session, &"mahmoud", Vector2(2.2, 2.6))
	check.is_true(mahmoud != null)
	var nearby := session.cne_bystanders_for(salma.id)
	check.equal(nearby.size(), 1)
	check.equal(str(nearby[0].actor_id), "mahmoud")

	# Refresh prompts by advancing one neutral turn (or starting fresh prompts): warm_personal now appears, marked privacy_blocked.
	var prompts_with_bystander := session.cne_free_chat_prompts(salma.id, "ar_EG")
	var warm_entry: Dictionary = {}
	for p in prompts_with_bystander:
		if str(p.get("prompt_kind", "")) == "warm_personal":
			warm_entry = p
	check.is_true(not warm_entry.is_empty())
	check.is_true(bool(warm_entry.get("privacy_blocked", false)))

	# Trigger warm_personal while Mahmoud is within earshot -> MUST fall back to polite boundary, ZERO private leak!
	var blocked_turn := session.start_free_chat(salma.id, "warm_personal")
	check.is_true(blocked_turn.ok)
	var blocked_reply: Dictionary = blocked_turn.details.reply
	check.is_true(bool(blocked_reply.get("ok", false)))
	check.is_true(not bool(blocked_reply.get("is_private", false)))
	check.is_true(not bool(blocked_reply.get("is_romance", false)))
	check.is_true(bool(blocked_reply.get("is_boundary", false)))

	# Move Mahmoud well outside hearing_radius (dist = 7.5m > 3.4m) -> private romance now succeeds!
	mahmoud.pose.ground = Vector2(8.5, 2.6)
	mahmoud.destination = Vector2(8.5, 2.6)
	check.equal(session.cne_bystanders_for(salma.id).size(), 0)
	var private_turn := session.cne_choose_prompt(chat_id, "warm_personal")
	check.is_true(private_turn.ok)
	var private_reply: Dictionary = private_turn.details.reply
	check.is_true(bool(private_reply.get("ok", false)))
	check.is_true(bool(private_reply.get("is_private", false)))
	check.is_true(bool(private_reply.get("is_romance", false)))
	check.is_true(not bool(private_reply.get("is_boundary", false)))

	# End free-chat cleanly via end_chat choice.
	var ended := session.cne_choose_prompt(chat_id, "end_chat")
	check.is_true(ended.ok)
	check.is_true(not session.narrative.sessions.has(str(chat_id)))

	check.case("cne_ambient_and_counter_reaction_fallback")
	var amgad := _spawn_at(session, &"amgad", Vector2(-1.2, 2.6))
	check.is_true(amgad != null)
	var amb := session.narrative.start_cne_ambient(amgad.id, "ambient")
	check.is_true(amb.ok)
	var amb_id := StringName(str(amb.details.session_id))
	check.is_true(session.narrative.sessions.has(str(amb_id)))
	check.is_true(not session.narrative.manual(session.narrative.sessions[str(amb_id)]))
	# Tick past ambient duration -> finishes cleanly.
	session.narrative.tick(6.0)
	check.is_true(not session.narrative.sessions.has(str(amb_id)))
	var ctr := session.narrative.start_cne_ambient(amgad.id, "counter_reaction", {"food_id": "tea"})
	check.is_true(ctr.ok)
	session.narrative.tick(6.0)
	check.is_true(not session.narrative.sessions.has(str(ctr.details.session_id)))

	check.case("character_life_satisfy_social_on_personal_and_peer_talk_completion")
	var samir := _spawn_at(session, &"samir", Vector2(4.0, 2.6))
	check.is_true(samir != null)
	var m_state: Dictionary = session.character_life._states["mahmoud"]
	m_state.needs.social = 0.75
	session.character_life._states["mahmoud"] = m_state
	var s_state: Dictionary = session.character_life._states["samir"]
	s_state.needs.social = 0.70
	session.character_life._states["samir"] = s_state

	# Completed peer encounter satisfies social for BOTH participants.
	var peer_conv := ConversationSession.new()
	peer_conv.id = &"conversation_990"
	peer_conv.encounter_id = &"football"
	peer_conv.participants = PackedStringArray([str(mahmoud.id), str(samir.id)])
	peer_conv.context_extra = {"peer_id": "peer_1"}
	session.narrative.sessions[str(peer_conv.id)] = peer_conv
	session.narrative._finish(peer_conv, &"completed")
	check.near(session.character_life.social_need(&"mahmoud"), 0.47)
	check.near(session.character_life.social_need(&"samir"), 0.42)

	# Cancelled conversation must NOT satisfy social.
	var cancel_conv := ConversationSession.new()
	cancel_conv.id = &"conversation_991"
	cancel_conv.encounter_id = &"visitors"
	cancel_conv.participants = PackedStringArray([str(samir.id)])
	session.narrative.sessions[str(cancel_conv.id)] = cancel_conv
	session.narrative._finish(cancel_conv, &"cancelled")
	check.near(session.character_life.social_need(&"samir"), 0.42)

	# Completed personal conversation satisfies social for participant.
	var personal_conv := ConversationSession.new()
	personal_conv.id = &"conversation_992"
	personal_conv.encounter_id = &"visitors"
	personal_conv.participants = PackedStringArray([str(samir.id)])
	session.narrative.sessions[str(personal_conv.id)] = personal_conv
	session.narrative._finish(personal_conv, &"completed")
	check.near(session.character_life.social_need(&"samir"), 0.14)

	check.case("save_codec_v4_r30_roundtrip_preserves_cne_memory_affection_and_commitment")
	check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 50.0).ok)
	check.is_true(session.relationships.adjust(&"mona", &"player", &"affection", 18.0).ok)
	check.is_true(session.social_life.memory.set_commitment("salma").ok)
	var expected_turns := session.cne_runtime.turn_counter()
	var expected_ids := session.cne_runtime.recent_intent_ids()
	check.is_true(expected_turns >= 4)
	check.is_true(not expected_ids.is_empty())

	var codec := SaveCodec.new()
	tree.root.add_child(codec)
	var saved := codec.encode(session)
	check.equal(saved.schema_version, 4)
	check.equal(saved.schema_revision, 30)
	check.is_true(saved.state.has("cne_memory"))
	check.equal(int(saved.state.cne_memory.turn), expected_turns)

	var decoded := SaveCodec.decode_text(StableJson.stringify(saved))
	check.is_true(decoded.ok)
	var restored := await codec.create_candidate(decoded.details.data, config, tree.root)
	check.is_true(restored.ok)
	if restored.ok:
		var loaded: GameSession = restored.details.session
		check.equal(loaded.cne_runtime.turn_counter(), expected_turns)
		check.equal(loaded.cne_runtime.recent_intent_ids(), expected_ids)
		check.near(loaded.relationships.value(&"salma", &"player", &"affection"), 75.0)
		check.near(loaded.relationships.value(&"mona", &"player", &"affection"), 18.0)
		check.equal(loaded.social_life.memory.committed_partner, "salma")
		check.is_true(loaded.social_life.memory.is_committed_to("salma"))
		check.near(loaded.character_life.social_need(&"samir"), 0.14)
		loaded.queue_free()
	else:
		print("cne r30 restore failed: ", restored.message_key, " ", restored.details)

	# Tampered cne_memory (unknown intent id) must be rejected cleanly on restore.
	var bad_cne := saved.duplicate(true)
	bad_cne.state.cne_memory.recent = [{"id": "nonexistent_intent_xyz", "actor": "salma", "turn": 1}]
	bad_cne.state.cne_memory.turn = 1
	bad_cne.erase("checksum")
	bad_cne["checksum"] = StableJson.stringify(bad_cne).sha256_text()
	var bad_restore := await codec.create_candidate(bad_cne, config, tree.root)
	check.is_true(not bad_restore.ok)
	check.equal(bad_restore.message_key, &"unknown_cne_intent")

	dialogue.hide()
	for _i in range(3):
		await tree.process_frame
	viewport.free()
	codec.queue_free()
	session.queue_free()
	store.free()
	await tree.process_frame
