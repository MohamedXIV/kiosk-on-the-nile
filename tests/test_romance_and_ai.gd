extends RefCounted

func _find_nodes_with_meta(root: Node, meta_key: StringName) -> Array[Node]:
 var found: Array[Node] = []
 if root.has_meta(meta_key):
  found.append(root)
 for child in root.get_children():
  found.append_array(_find_nodes_with_meta(child, meta_key))
 return found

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

 check.case("affection_axis_defaults_bounds_and_direction")
 # Older content configs without affection still default cleanly to 0.
 check.near(session.relationships.value(&"salma", &"player", &"affection"), 0.0)
 check.is_true(session.relationships.can_adjust(&"salma", &"player", &"affection", 12.0))
 # Strictly actor -> player direction.
 check.is_true(not session.relationships.can_adjust(&"player", &"salma", &"affection", 5.0))
 check.is_true(not session.relationships.can_adjust(&"salma", &"mona", &"affection", 5.0))
 check.is_true(not session.relationships.adjust(&"player", &"salma", &"affection", 5.0).ok)
 check.is_true(not session.relationships.adjust(&"salma", &"mona", &"affection", 5.0).ok)
 # Clamped to [0, 100].
 check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 140.0).ok)
 check.near(session.relationships.value(&"salma", &"player", &"affection"), 100.0)
 check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", -150.0).ok)
 check.near(session.relationships.value(&"salma", &"player", &"affection"), 0.0)
 # Restore rejects wrong direction for affection.
 var bad_rel := session.relationships.snapshot()
 bad_rel.values["player"] = {"salma": {"affection": 10.0}}
 check.is_true(not session.relationships.fork().restore(bad_rel).ok)

 check.case("hidden_until_spark_and_romance_stages")
 session.social_life.heard("salma")
 session.social_life.heard("mona")
 session.social_life.heard("farid")
 var hidden_stage := session.social_life.romance_stage_for("salma")
 check.is_true(not hidden_stage.visible)
 check.equal(hidden_stage.id, "hidden")
 check.equal(hidden_stage.label, "")
 var people_before := NotebookView.people(session)
 var salma_before: Dictionary = {}
 for p in people_before:
  if p.actor_id == "salma": salma_before = p
 check.is_true(not salma_before.is_empty())
 check.is_true(not salma_before.show_romance)
 check.near(float(salma_before.affection), 0.0)
 # Non-romance actor never shows romance even if affection adjusted.
 check.is_true(session.relationships.adjust(&"farid", &"player", &"affection", 20.0).ok)
 check.is_true(not session.social_life.romance_stage_for("farid").visible)
 check.is_true(session.relationships.adjust(&"farid", &"player", &"affection", -20.0).ok)
 # Stage thresholds: 1 warmth, 15 growing_fondness, 40 quiet_affection, 70 mutual_commitment.
 check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 5.0).ok)
 check.equal(session.social_life.romance_stage_for("salma").id, "warmth")
 check.is_true(session.social_life.romance_stage_for("salma").visible)
 check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 15.0).ok)
 check.equal(session.social_life.romance_stage_for("salma").id, "growing_fondness")
 check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 25.0).ok)
 check.equal(session.social_life.romance_stage_for("salma").id, "quiet_affection")
 check.is_true(session.relationships.adjust(&"salma", &"player", &"affection", 30.0).ok)
 check.equal(session.social_life.romance_stage_for("salma").id, "mutual_commitment")

 check.case("mutual_commitment_exclusivity_without_friend_penalty")
 # Multiple romance leads can hold early affection simultaneously.
 check.is_true(session.relationships.adjust(&"mona", &"player", &"familiarity", 35.0).ok)
 check.is_true(session.relationships.adjust(&"mona", &"player", &"trust", 18.0).ok)
 check.is_true(session.relationships.adjust(&"mona", &"player", &"affection", 72.0).ok)
 check.is_true(session.social_life.memory.can_commit_romance("salma"))
 check.is_true(session.social_life.memory.can_commit_romance("mona"))
 check.is_true(session.social_life.memory.can_commit_romance("dina"))
 check.is_true(session.social_life.memory.can_commit_romance("nour"))
 check.is_true(not session.social_life.memory.can_commit_romance("farid"))
 check.is_true(not session.social_life.memory.set_commitment("farid").ok)
 # Commit to salma -> exclusive, idempotent, no penalty to mona.
 var mona_fam_before := session.relationships.value(&"mona", &"player", &"familiarity")
 var mona_trust_before := session.relationships.value(&"mona", &"player", &"trust")
 var mona_aff_before := session.relationships.value(&"mona", &"player", &"affection")
 check.is_true(session.social_life.memory.set_commitment("salma").ok)
 check.equal(session.social_life.memory.committed_partner, "salma")
 check.is_true(session.social_life.memory.is_committed_to("salma"))
 check.is_true(not session.social_life.memory.is_committed_to("mona"))
 check.is_true(session.social_life.memory.set_commitment("salma").details.get("duplicate", false))
 check.is_true(not session.social_life.memory.can_commit_romance("mona"))
 var second_commit := session.social_life.memory.set_commitment("mona")
 check.is_true(not second_commit.ok)
 check.equal(second_commit.message_key, &"already_committed")
 # Mona keeps all friendship/warmth values without penalty, but caps below mutual_commitment.
 check.near(session.relationships.value(&"mona", &"player", &"familiarity"), mona_fam_before)
 check.near(session.relationships.value(&"mona", &"player", &"trust"), mona_trust_before)
 check.near(session.relationships.value(&"mona", &"player", &"affection"), mona_aff_before)
 check.equal(session.social_life.romance_stage_for("mona").id, "quiet_affection")
 check.is_true(not session.social_life.romance_stage_for("mona").committed)
 check.is_true(session.social_life.romance_stage_for("salma").committed)

 check.case("character_life_satisfy_social_clamped_and_valid")
 var salma_visit := session.visitors.spawn(&"salma")
 check.is_true(salma_visit != null)
 var salma_state: Dictionary = session.character_life._states["salma"]
 salma_state.needs.social = 0.80
 session.character_life._states["salma"] = salma_state
 session.character_life.satisfy_social(&"salma")
 check.near(session.character_life.social_need(&"salma"), 0.52)
 session.character_life.satisfy_social(&"salma", 200.0)
 check.near(session.character_life.social_need(&"salma"), 0.0)
 # Unknown actor and non-positive amounts do not crash or raise social need.
 session.character_life.satisfy_social(&"nobody", 28.0)
 session.character_life.satisfy_social(&"salma", -10.0)
 check.near(session.character_life.social_need(&"salma"), 0.0)
 # Restore accepts post-satisfy_social snapshot cleanly.
 var life_copy := CharacterLife.new()
 check.is_true(life_copy.configure(store.section("character_life"), session.foods, session.clock).ok)
 check.is_true(life_copy.restore(session.character_life.snapshot()).ok)

 check.case("visitor_meetings_generalized_scoring_and_los_gating")
 var meetings := VisitorMeetings.new()
 var meeting_cfg: Dictionary = store.section("visitors").meetings.duplicate(true)
 meeting_cfg.actors = ["farid"]
 meeting_cfg.chance = 1.0
 meeting_cfg.delay_seconds = [0.0, 0.0]
 meetings.configure(meeting_cfg)
 meetings.set_companionship_actors(["salma", "mona"])
 check.is_true(meetings.is_eligible_actor("farid"))
 check.is_true(meetings.is_eligible_actor("salma"))
 check.is_true(meetings.is_eligible_actor("mona"))
 check.is_true(not meetings.is_eligible_actor("passer"))
 var awareness := SpatialAwareness.new()
 awareness.configure({"enabled": true, "sample_seconds": 0.1, "sight_radius": 10.0, "memory_seconds": 30.0})
 var v_salma := VisitState.new(); v_salma.id = &"visit_10"; v_salma.character_id = &"salma"; v_salma.phase = &"staying"; v_salma.pose.location_id = &"kiosk"; v_salma.pose.ground = Vector2(1.0, 1.0)
 var v_mona := VisitState.new(); v_mona.id = &"visit_11"; v_mona.character_id = &"mona"; v_mona.phase = &"staying"; v_mona.pose.location_id = &"kiosk"; v_mona.pose.ground = Vector2(2.0, 1.0)
 var m_visits := {"visit_10": v_salma, "visit_11": v_mona}
 # Without LOS recall, meetings must not start.
 meetings.step(1.0, m_visits, awareness, func(_v): return true, func(_a, _b): return true, func(_p, _id): return true)
 check.is_true(not meetings.active(v_salma.id) and not meetings.active(v_mona.id))
 # Observe player with LOS; Mona has higher social need + offer readiness, so Mona is chosen first.
 var player_pose := ActorPose.new(); player_pose.location_id = &"kiosk"; player_pose.ground = Vector2(1.5, 2.5)
 for _scan in range(m_visits.size()):
  awareness.step(0.06, m_visits, {"player": player_pose}, func(_a, _b): return true)
 meetings.social_need_provider = func(actor: StringName) -> float: return 0.9 if actor == &"mona" else 0.2
 meetings.offer_readiness_provider = func(v: VisitState) -> float: return 0.75 if v.character_id == &"mona" else 0.0
 meetings.step(1.0, m_visits, awareness, func(_v): return true, func(_a, _b): return true, func(_p, _id): return true)
 check.is_true(meetings.active(v_mona.id))
 check.is_true(not meetings.active(v_salma.id))
 # Save bound records.size() <= 4 enforced on restore.
 var too_many := {"active": "", "records": {}}
 var five_visits := {}
 for i in range(1, 6):
  var vid := "visit_%d" % i
  var v := VisitState.new(); v.id = StringName(vid); v.character_id = &"salma"; v.phase = &"staying"
  five_visits[vid] = v
  too_many.records[vid] = {"remaining": 0.0, "attempted": false, "elapsed": 0.0, "waiting": 0.0, "retarget": 0.0, "goal": [], "observed": []}
 check.is_true(not meetings.restore(too_many, five_visits).ok)

 check.case("multi_pair_peer_validation_and_selection")
 var multi_bundle := store.bundle()
 multi_bundle.visitors.peer_encounters.pairs["mahmoud_hassan"] = {
  "initiator": "mahmoud",
  "target": "hassan",
  "encounter": "river_company",
 }
 check.is_true(PeerContentValidation.validate(multi_bundle).ok)
 # Reject self-pair initiator == target.
 var self_bundle := store.bundle()
 self_bundle.visitors.peer_encounters.pairs["bad_self"] = {
  "initiator": "mahmoud",
  "target": "mahmoud",
  "encounter": "football",
 }
 check.is_true(not PeerContentValidation.validate(self_bundle).ok)
 # Allow up to 12 pairs, reject 13.
 var cap_bundle := store.bundle()
 cap_bundle.visitors.peer_encounters.pairs.clear()
 var targets := ["samir", "hassan", "amgad", "nadia", "salma", "mona", "farid", "youssef", "passer", "samir", "hassan", "amgad"]
 for i in range(12):
  cap_bundle.visitors.peer_encounters.pairs["pair_%d" % i] = {"initiator": "mahmoud", "target": targets[i], "encounter": "football"}
 check.is_true(PeerContentValidation.validate(cap_bundle).ok)
 cap_bundle.visitors.peer_encounters.pairs["pair_12"] = {"initiator": "mahmoud", "target": "nadia", "encounter": "football"}
 check.is_true(not PeerContentValidation.validate(cap_bundle).ok)
 # PeerEncounters picks best available eligible partner without duplicating active conversation.
 var peers := PeerEncounters.new()
 var peer_cfg: Dictionary = multi_bundle.visitors.peer_encounters.duplicate(true)
 peer_cfg.chance = 1.0
 peer_cfg.delay_seconds = [0.0, 0.0]
 peers.configure(peer_cfg)
 var peer_awareness := SpatialAwareness.new()
 peer_awareness.configure({"enabled": true, "sample_seconds": 0.1, "sight_radius": 10.0, "memory_seconds": 30.0})
 var vm := VisitState.new(); vm.id = &"visit_20"; vm.character_id = &"mahmoud"; vm.phase = &"staying"; vm.pose.location_id = &"kiosk"; vm.pose.ground = Vector2(0.0, 0.0)
 var vs := VisitState.new(); vs.id = &"visit_21"; vs.character_id = &"samir"; vs.phase = &"staying"; vs.pose.location_id = &"kiosk"; vs.pose.ground = Vector2(4.0, 0.0)
 var vh := VisitState.new(); vh.id = &"visit_22"; vh.character_id = &"hassan"; vh.phase = &"staying"; vh.pose.location_id = &"kiosk"; vh.pose.ground = Vector2(1.5, 0.0)
 var p_visits := {"visit_20": vm, "visit_21": vs, "visit_22": vh}
 var peer_actors := {"mahmoud": vm.pose, "samir": vs.pose, "hassan": vh.pose}
 for _scan in range(p_visits.size()):
  peer_awareness.step(0.05, p_visits, peer_actors, func(_a, _b): return true)
 peers.step(1.0, p_visits, peer_awareness, func(_v, _own): return true, func(_a, _b): return true, func(_p, _id): return true)
 # Hassan is closer than Samir -> Mahmoud selects Hassan without starting a second conversation.
 check.is_true(peers.active(vm.id))
 check.is_true(peers.active(vh.id))
 check.is_true(not peers.active(vs.id))
 var active_id := str(peers.snapshot().active.get("id", ""))
 check.is_true(not active_id.is_empty())
 peers.step(1.0, p_visits, peer_awareness, func(_v, _own): return true, func(_a, _b): return true, func(_p, _id): return true)
 check.equal(str(peers.snapshot().active.get("id", "")), active_id)

 check.case("notebook_layout_and_romance_ui_rendering")
 check.is_true(NotebookView.validate_layout(store.bundle()).ok)
 var custom_layout := store.bundle()
 custom_layout.social_life.relationships["romance_stages"] = [
  {"at": 0, "label": ""},
  {"at": 1, "label": "ودّ خفيف"},
  {"at": 40, "label": "ودّ صافي"},
 ]
 check.is_true(NotebookView.validate_layout(custom_layout).ok)
 custom_layout.social_life.relationships["romance_stages"] = [
  {"at": 10, "label": "أ"},
  {"at": 5, "label": "ب"},
 ]
 check.is_true(not NotebookView.validate_layout(custom_layout).ok)
 # Render Notebook People tab: Salma & Mona show affection bar, Farid does not.
 var text := UiText.new(store.section("ui"))
 var viewport := SubViewport.new(); viewport.size = Vector2i(1024, 720); tree.root.add_child(viewport)
 var host := Control.new(); host.theme = text.make_theme(); viewport.add_child(host); host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var notebook := Notebook.new(); host.add_child(notebook); notebook.configure(text); notebook.bind_session(session)
 notebook._tabs.current_tab = 1
 notebook.open()
 await tree.process_frame
 await tree.process_frame
 var bars := _find_nodes_with_meta(notebook._people, &"romance_progress_bar")
 var stage_labels := _find_nodes_with_meta(notebook._people, &"romance_stage_label")
 check.equal(bars.size(), 2)
 check.equal(stage_labels.size(), 2)
 # Verify English localization fallback for romance stage labels.
 check.is_true(locale.set_locale("en").ok)
 UiText.refresh_tree(notebook)
 await tree.process_frame
 var en_people := NotebookView.people(session)
 var salma_en: Dictionary = {}
 for p in en_people:
  if p.actor_id == "salma": salma_en = p
 check.equal(salma_en.romance_stage, "Mutual commitment")
 check.is_true(salma_en.committed)
 check.is_true(salma_en.show_romance)
 # Verify generalized SemanticSocialMemory message thread connection projection.
 var msg_key := SemanticSocialMemory.message_key({"thread": "music_notes", "subject": "oud", "sender": "salma", "recipient": "mona", "courier": "player"})
 session.social_life.memory._indexes.messages[msg_key] = {"request": {"id": "r1", "source": "s1", "at": 100.0}}
 var threaded_en := NotebookView.people(session)
 var salma_thread := ""
 for p in threaded_en:
  if p.actor_id == "salma": salma_thread = str(p.connection)
 check.is_true("Mona" in salma_thread)
 session.social_life.memory._indexes.messages.erase(msg_key)
 check.is_true(locale.set_locale("ar_EG").ok)

 check.case("save_codec_r30_roundtrip_and_r29_rejection")
 var codec := SaveCodec.new()
 tree.root.add_child(codec)
 var saved := codec.encode(session)
 check.equal(saved.schema_version, 4)
 check.equal(saved.schema_revision, 30)
 var decoded := SaveCodec.decode_text(StableJson.stringify(saved))
 check.is_true(decoded.ok)
 var restored := await codec.create_candidate(decoded.details.data, config, tree.root)
 check.is_true(restored.ok)
 if restored.ok:
  var active: GameSession = restored.details.session
  check.near(active.relationships.value(&"salma", &"player", &"affection"), 75.0)
  check.near(active.relationships.value(&"mona", &"player", &"affection"), 72.0)
  check.equal(active.social_life.memory.committed_partner, "salma")
  check.is_true(active.social_life.memory.is_committed_to("salma"))
  check.is_true(not active.social_life.memory.can_commit_romance("mona"))
  check.near(active.character_life.social_need(&"salma"), 0.0)
  active.queue_free()
 else:
  print("r30 restore failed: ", restored.message_key, " ", restored.details)
 # Reject revision 29 cleanly with requires_new_game.
 var old_r29 := saved.duplicate(true)
 old_r29.schema_revision = 29
 old_r29.erase("checksum")
 old_r29["checksum"] = StableJson.stringify(old_r29).sha256_text()
 var r29_result := await codec.create_candidate(old_r29, config, tree.root)
 check.is_true(not r29_result.ok)
 check.equal(r29_result.message_key, &"complete_preview_requires_new_game")
 check.equal(int(r29_result.details.get("required_revision", 0)), 30)
 # Reject tampered invalid committed_partner.
 var bad_partner := saved.duplicate(true)
 bad_partner.state.social_life.semantic_memory.committed_partner = "amgad"
 bad_partner.erase("checksum")
 bad_partner["checksum"] = StableJson.stringify(bad_partner).sha256_text()
 var bad_partner_result := await codec.create_candidate(bad_partner, config, tree.root)
 check.is_true(not bad_partner_result.ok)
 # Optional cne_memory hook: accepts Dictionary, rejects non-Dictionary.
 var with_cne := saved.duplicate(true)
 with_cne.state["cne_memory"] = {"recent": []}
 with_cne.erase("checksum")
 with_cne["checksum"] = StableJson.stringify(with_cne).sha256_text()
 var cne_ok := await codec.create_candidate(with_cne, config, tree.root)
 check.is_true(cne_ok.ok)
 if cne_ok.ok: cne_ok.details.session.queue_free()
 var bad_cne := saved.duplicate(true)
 bad_cne.state["cne_memory"] = "not_a_dict"
 bad_cne.erase("checksum")
 bad_cne["checksum"] = StableJson.stringify(bad_cne).sha256_text()
 var cne_bad := await codec.create_candidate(bad_cne, config, tree.root)
 check.is_true(not cne_bad.ok)
 check.equal(cne_bad.message_key, &"invalid_cne_memory")

 viewport.free()
 codec.queue_free()
 session.queue_free()
 store.free()
 await tree.process_frame
