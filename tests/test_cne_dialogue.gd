extends RefCounted
## Headless Dialogue Lab test suite for the offline CNE stack:
## CharacterMind, IntentResolver, StoryletDirector, CNEDialogueRuntime,
## and bilingual content catalogs (cne_profiles.json, cne_intents.json).


func run(check, _tree) -> void:
	_test_catalog_validation_and_slot_parity(check)
	_test_character_mind_projection_and_witness_scoping(check)
	_test_zero_bystander_privacy_leaks(check)
	_test_intent_resolver_scoring_and_hard_constraints(check)
	_test_deterministic_multiseed_replay(check)
	_test_free_chat_prompts_rolling_antirepetition_and_boundaries(check)
	_test_storylet_director_reasons_vs_holds_and_ranking(check)
	_test_cne_runtime_snapshot_restore_validation(check)


func _test_catalog_validation_and_slot_parity(check) -> void:
	check.case("cne_catalog_validation_en_ar_slot_parity_and_12_residents")
	var rt := CNEDialogueRuntime.new()
	var loaded := rt.load_from_paths()
	check.is_true(loaded.ok)

	var profiles := rt.profiles()
	var intents := rt.intents()
	check.equal(CNEDialogueRuntime.validate_catalog(profiles, intents), [])
	check.equal(profiles.size(), 12)
	for resident in CharacterMind.RESIDENTS:
		check.is_true(profiles.has(resident))

	# Every resident must resolve a clean bilingual free-chat line with no unresolved {slot}.
	for resident in CharacterMind.RESIDENTS:
		var reply := rt.respond(
			resident,
			{
				"channel": "free_chat",
				"prompt_kind": "how_are_you",
				"familiarity": 10.0,
				"minutes": 1080.0,
			},
			"catalog_smoke:" + resident,
			false
		)
		check.is_true(reply.ok)
		check.is_true(not str(reply.text_ar).is_empty())
		check.is_true(not str(reply.text_en).is_empty())
		check.is_true(not ("{" in str(reply.text_ar)))
		check.is_true(not ("{" in str(reply.text_en)))

	# Slot mismatch between EN and AR must be rejected.
	var broken_intents: Array = intents.duplicate(true)
	broken_intents.append({
		"id": "bad_slot_parity",
		"actors": ["amgad"],
		"channels": ["free_chat"],
		"slots": ["food"],
		"lines": {
			"ar_EG": "الشاي ده طعمه حلو مع {food}.",
			"en": "This tea tastes lovely without a slot.",
		},
	})
	var parity_errors := CNEDialogueRuntime.validate_catalog(profiles, broken_intents)
	check.is_true(not parity_errors.is_empty())

	# Non-private romance intent must be rejected by validator.
	var public_romance: Array = intents.duplicate(true)
	public_romance.append({
		"id": "bad_public_romance",
		"actors": ["salma"],
		"channels": ["free_chat"],
		"romance": true,
		"private": false,
		"lines": {
			"ar_EG": "كلام خاص.",
			"en": "Private words.",
		},
	})
	var romance_errors := CNEDialogueRuntime.validate_catalog(profiles, public_romance)
	check.is_true(not romance_errors.is_empty())

	# Missing resident profile must be rejected.
	var missing_profiles := profiles.duplicate(true)
	missing_profiles.erase("nour")
	var missing_errors := CNEDialogueRuntime.validate_catalog(missing_profiles, intents)
	check.is_true(not missing_errors.is_empty())


func _test_character_mind_projection_and_witness_scoping(check) -> void:
	check.case("character_mind_pure_projection_goals_relationships_moods_and_witnesses")
	var rt := CNEDialogueRuntime.new()
	check.is_true(rt.load_from_paths().ok)

	var rel_store := RelationshipStore.new(
		{
			"relationship_defaults": {"familiarity": 0, "trust": 0, "affection": 0},
			"relationship_bounds": [0, 100],
		},
		["player", "salma", "mahmoud"]
	)
	check.is_true(rel_store.adjust(&"salma", &"player", &"familiarity", 32.0).ok)
	check.is_true(rel_store.adjust(&"salma", &"player", &"trust", 14.0).ok)
	check.is_true(rel_store.adjust(&"salma", &"player", &"affection", 20.0).ok)
	var rel_before := rel_store.snapshot()

	var shared_beliefs: Array = [
		{
			"id": "b1",
			"observer": "salma",
			"key": "kiosk_tea_quality",
			"value": "great",
			"mode": "observation",
			"confidence": 1.0,
			"witnesses": ["salma", "player"],
			"at": 100.0,
		},
		{
			"id": "b2",
			"observer": "mahmoud",
			"key": "secret_match_bet",
			"value": true,
			"mode": "observation",
			"confidence": 1.0,
			"witnesses": ["mahmoud", "samir"],
			"at": 110.0,
		},
	]

	var mind := CharacterMind.project(
		"salma",
		rt.profiles(),
		{
			"needs": {"hunger": 0.20, "thirst": 0.80, "tiredness": 0.30, "social": 0.60},
			"relationships": rel_store,
			"beliefs": shared_beliefs,
			"is_private_moment": true,
		}
	)

	# Read-only guarantee: RelationshipStore untouched.
	check.equal(rel_store.snapshot(), rel_before)
	check.equal(mind.actor_id, "salma")
	check.equal(mind.mood, "flustered")
	check.equal(mind.romance_stage, "fondness")
	check.near(float(mind.relationships.familiarity), 32.0)
	check.near(float(mind.relationships.trust), 14.0)
	check.near(float(mind.relationships.affection), 20.0)

	# Derived goals sorted by urgency descending (thirst 0.80 > social 0.60).
	check.equal(mind.goals.size(), 2)
	check.equal(mind.goals[0].need, "thirst")
	check.near(float(mind.goals[0].urgency), 0.80)
	check.equal(mind.goals[1].need, "social")

	# Witness-scoped beliefs: Salma sees only b1, never Mahmoud's b2.
	check.equal(mind.beliefs.size(), 1)
	check.equal(mind.beliefs[0].id, "b1")

	# Verify tired and busy mood derivation.
	var tired_mind := CharacterMind.project("farid", rt.profiles(), {"needs": {"tiredness": 0.90}})
	check.equal(tired_mind.mood, "tired")
	var busy_mind := CharacterMind.project("nadia", rt.profiles(), {"is_busy": true})
	check.equal(busy_mind.mood, "busy")


func _test_zero_bystander_privacy_leaks(check) -> void:
	check.case("zero_bystander_privacy_leaks_across_all_romance_leads_and_seeds")
	var rt := CNEDialogueRuntime.new()
	check.is_true(rt.load_from_paths().ok)

	for lead in CharacterMind.ROMANCE_LEADS:
		# 1. Alone -> romance line is allowed and selected.
		var private_reply := rt.respond(
			lead,
			{
				"channel": "free_chat",
				"prompt_kind": "warm_personal",
				"familiarity": 45.0,
				"trust": 20.0,
				"affection": 45.0,
				"bystanders": [],
				"hearing_radius": 7.0,
				"minutes": 1140.0,
			},
			"privacy_alone:" + lead,
			false
		)
		check.is_true(private_reply.ok)
		check.is_true(bool(private_reply.is_private))
		check.is_true(bool(private_reply.is_romance))

		# 2. Bystander outside hearing radius (distance 9.5 > 7.0) -> still allowed!
		var far_bystander_reply := rt.respond(
			lead,
			{
				"channel": "free_chat",
				"prompt_kind": "warm_personal",
				"familiarity": 45.0,
				"trust": 20.0,
				"affection": 45.0,
				"bystanders": [{"actor_id": "mahmoud", "distance": 9.5}],
				"hearing_radius": 7.0,
				"minutes": 1140.0,
			},
			"privacy_far:" + lead,
			false
		)
		check.is_true(far_bystander_reply.ok)
		check.is_true(bool(far_bystander_reply.is_romance))

		# 3. Unauthorized bystander within hearing radius -> ZERO privacy leaks across 10 seeds!
		for s in range(10):
			var seed_name := "privacy_blocked:%s:%d" % [lead, s]
			var mind := rt.project_mind(lead, {"familiarity": 50.0, "trust": 25.0, "affection": 50.0})
			var raw_res := IntentResolver.resolve(
				{
					"mind": mind,
					"speaker_id": lead,
					"listener_id": "player",
					"channel": "free_chat",
					"topic": "warm_personal",
					"prompt_kind": "warm_personal",
					"bystanders": [{"actor_id": "mahmoud", "distance": 3.2}],
					"hearing_radius": 7.0,
				},
				rt.intents(),
				[],
				seed_name
			)
			check.is_true(raw_res.selected.is_empty())
			var saw_privacy_reject := false
			for rej in raw_res.trace.rejected:
				if str(rej.reason) == "privacy":
					saw_privacy_reject = true
					break
			check.is_true(saw_privacy_reject)

			# Runtime gracefully emits polite boundary line, never private/romance line.
			var guarded := rt.respond(
				lead,
				{
					"channel": "free_chat",
					"prompt_kind": "warm_personal",
					"familiarity": 50.0,
					"trust": 25.0,
					"affection": 50.0,
					"bystanders": [{"actor_id": "mahmoud", "distance": 3.2}],
					"hearing_radius": 7.0,
					"minutes": 1140.0,
				},
				seed_name,
				false
			)
			check.is_true(guarded.ok)
			check.is_true(not bool(guarded.is_private))
			check.is_true(not bool(guarded.is_romance))
			check.is_true(bool(guarded.is_boundary))
			check.equal(guarded.intent_id, "boundary_privacy_polite")

	# 4. Witness-scoped belief privacy & claim-mode gating.
	var belief_cand := {
		"id": "share_secret_belief",
		"actors": ["salma"],
		"channels": ["free_chat"],
		"act": "inform",
		"requires_belief": {"key": "private_note", "require_witnessed": true},
		"lines": {"ar_EG": "معلومة.", "en": "A note."},
	}
	var mind_with_secret := {
		"actor_id": "salma",
		"voice_tags": ["gentle"],
		"mood": "calm",
		"relationships": {"familiarity": 30.0, "trust": 15.0, "affection": 10.0},
		"beliefs": [
			{
				"id": "sec1",
				"observer": "salma",
				"key": "private_note",
				"value": true,
				"mode": "observation",
				"confidence": 1.0,
				"witnesses": ["salma", "player"],
				"private": true,
				"at": 10.0,
			},
		],
	}
	var leaked_verdict := IntentResolver.knowledge_verdict(
		{"mind": mind_with_secret, "speaker_id": "salma", "listener_id": "player", "bystanders": ["samir"]},
		belief_cand
	)
	check.is_true(not bool(leaked_verdict.allowed))
	check.equal(leaked_verdict.reason, "privacy")

	var clean_verdict := IntentResolver.knowledge_verdict(
		{"mind": mind_with_secret, "speaker_id": "salma", "listener_id": "player", "bystanders": []},
		belief_cand
	)
	check.is_true(bool(clean_verdict.allowed))

	# Claim mode rejected for 'inform', allowed for 'ask'.
	var claim_mind := mind_with_secret.duplicate(true)
	claim_mind.beliefs[0].mode = "claim"
	var claim_inform := IntentResolver.knowledge_verdict(
		{"mind": claim_mind, "speaker_id": "salma", "listener_id": "player"},
		belief_cand
	)
	check.is_true(not bool(claim_inform.allowed))
	check.equal(claim_inform.reason, "knowledge")

	var claim_ask_cand := belief_cand.duplicate(true)
	claim_ask_cand.act = "ask"
	var claim_ask := IntentResolver.knowledge_verdict(
		{"mind": claim_mind, "speaker_id": "salma", "listener_id": "player"},
		claim_ask_cand
	)
	check.is_true(bool(claim_ask.allowed))


func _test_intent_resolver_scoring_and_hard_constraints(check) -> void:
	check.case("intent_resolver_exact_additive_scoring_hard_gates_and_purity")
	var mind := {
		"actor_id": "amgad",
		"voice_tags": ["elder", "tea_lover"],
		"mood": "warm",
		"relationships": {"familiarity": 20.0, "trust": 10.0, "affection": 0.0},
		"needs": {"thirst": 0.75},
		"goals": [{"id": "satisfy_thirst", "need": "thirst", "urgency": 0.75}],
		"beliefs": [],
	}
	var ctx := {
		"mind": mind,
		"speaker_id": "amgad",
		"listener_id": "player",
		"channel": "free_chat",
		"topic": "food",
		"time_band": "evening",
		"previous_intent_id": "prev_greet",
		"turn": 5,
		"memories": {"food_tea": true},
	}
	var candidates: Array = [
		{
			"id": "full_score_candidate",
			"actors": ["amgad"],
			"channels": ["free_chat"],
			"topic": "food",
			"after": ["prev_greet"],
			"goal_need": "thirst",
			"memory_keys": ["food_tea"],
			"lines": {"ar_EG": "شاي.", "en": "Tea."},
		},
		{
			"id": "blocked_by_trust",
			"actors": ["amgad"],
			"channels": ["free_chat"],
			"topic": "food",
			"after": ["prev_greet"],
			"goal_need": "thirst",
			"memory_keys": ["food_tea"],
			"min_trust": 50.0,
			"lines": {"ar_EG": "ممنوع.", "en": "Blocked."},
		},
		{
			"id": "blocked_by_cooldown",
			"actors": ["amgad"],
			"channels": ["free_chat"],
			"topic": "food",
			"cooldown_turns": 3,
			"lines": {"ar_EG": "متكرر.", "en": "On cooldown."},
		},
		{
			"id": "repeated_once",
			"actors": ["amgad"],
			"channels": ["free_chat"],
			"topic": "food",
			"lines": {"ar_EG": "تاني.", "en": "Again."},
		},
	]
	var history: Array = [
		{"id": "repeated_once", "turn": 1},
		{"id": "blocked_by_cooldown", "turn": 3},
	]
	var ctx_before := StableJson.stringify(ctx)
	var cand_before := StableJson.stringify(candidates)
	var hist_before := StableJson.stringify(history)

	var res := IntentResolver.resolve(ctx, candidates, history, "score_check")

	# Strict purity check: zero mutation of inputs.
	check.equal(StableJson.stringify(ctx), ctx_before)
	check.equal(StableJson.stringify(candidates), cand_before)
	check.equal(StableJson.stringify(history), hist_before)

	check.equal(res.selected.id, "full_score_candidate")
	# Expected score: relevance(3) + continuity(1) + voice(1) + goal_urgency(2*0.75=1.5) + memory(1.5) + novelty(1) + rep(0) = 9.0
	var b: Dictionary = res.trace.accepted[0].breakdown
	check.near(float(b.relevance), 3.0)
	check.near(float(b.continuity), 1.0)
	check.near(float(b.voice), 1.0)
	check.near(float(b.goal_urgency), 1.5)
	check.near(float(b.memory_callback), 1.5)
	check.near(float(b.novelty), 1.0)
	check.near(float(b.repetition), 0.0)
	check.near(float(b.total), 9.0)

	# Repeated once score: relevance(3) + voice(1) + novelty(0) + repetition(-2) = 2.0 (excluded from near-top window of 9.0 - 2.0 = 7.0)
	check.equal(res.shortlist.size(), 1)
	check.equal(res.shortlist[0].id, "full_score_candidate")

	# Hard rejections recorded accurately.
	var rej_map := {}
	for r in res.trace.rejected:
		rej_map[str(r.id)] = str(r.reason)
	check.equal(rej_map.get("blocked_by_trust", ""), "trust")
	check.equal(rej_map.get("blocked_by_cooldown", ""), "cooldown")


func _test_deterministic_multiseed_replay(check) -> void:
	check.case("deterministic_multiseed_replay_and_shortlist_window")
	var mind := {
		"actor_id": "dina",
		"voice_tags": ["witty", "bookish"],
		"mood": "curious",
		"relationships": {"familiarity": 20.0, "trust": 10.0, "affection": 5.0},
		"needs": {"social": 0.4},
		"goals": [],
		"beliefs": [],
	}
	var ctx := {
		"mind": mind,
		"speaker_id": "dina",
		"channel": "free_chat",
		"topic": "books",
	}
	var cands: Array = [
		{"id": "cand_a", "actors": ["dina"], "channels": ["free_chat"], "topic": "books", "weight": 1.0, "lines": {"ar_EG": "أ", "en": "A"}},
		{"id": "cand_b", "actors": ["dina"], "channels": ["free_chat"], "topic": "books", "weight": 1.0, "lines": {"ar_EG": "ب", "en": "B"}},
		{"id": "cand_c", "actors": ["dina"], "channels": ["free_chat"], "topic": "books", "weight": 1.0, "lines": {"ar_EG": "ج", "en": "C"}},
		{"id": "cand_low", "actors": ["dina"], "channels": ["free_chat"], "topic": "other", "weight": 5.0, "lines": {"ar_EG": "د", "en": "D"}},
	]

	# Same seed -> exact same hash, roll, shortlist, and winner every single time.
	var first_picks: Array[String] = []
	var seen_distinct := {}
	for i in range(30):
		var seed_str := "session_42:turn_%d" % i
		var r1 := IntentResolver.resolve(ctx, cands, [], seed_str)
		var r2 := IntentResolver.resolve(ctx, cands, [], seed_str)
		check.equal(r1.selected.id, r2.selected.id)
		check.near(float(r1.trace.roll), float(r2.trace.roll))
		check.equal(r1.shortlist.size(), 3) # cand_low is 3.0 points below top (> 2.0 window)
		check.is_true(str(r1.selected.id) != "cand_low")
		first_picks.append(str(r1.selected.id))
		seen_distinct[str(r1.selected.id)] = true

	# Across 30 seeds, FNV-1a + Murmur3 avalanche hits all 3 equal-score candidates.
	check.equal(seen_distinct.size(), 3)


func _test_free_chat_prompts_rolling_antirepetition_and_boundaries(check) -> void:
	check.case("free_chat_prompts_slot_rendering_rolling_window_and_willingness_boundaries")
	var rt := CNEDialogueRuntime.new()
	check.is_true(rt.load_from_paths().ok)

	# Familiarity < 15 -> NO warm_personal prompt.
	var low_mind := rt.project_mind("salma", {"familiarity": 10.0, "trust": 5.0})
	var low_prompts := rt.free_chat_prompts(low_mind, {"target_resident": "nadia"}, "ar_EG")
	var low_ids: Array[String] = []
	for p in low_prompts:
		low_ids.append(str(p.id))
	check.is_true("how_are_you" in low_ids)
	check.is_true("ask_about_resident" in low_ids)
	check.is_true("nile_evening" in low_ids)
	check.is_true("food_kiosk" in low_ids)
	check.is_true(not ("warm_personal" in low_ids))
	# Female resident gets natural feminine Arabic prompt.
	check.is_true("عاملة إيه" in str(low_prompts[0].label_ar))

	# Male resident gets natural masculine Arabic prompt.
	var male_mind := rt.project_mind("amgad", {"familiarity": 20.0})
	var male_prompts := rt.free_chat_prompts(male_mind, {}, "ar_EG")
	check.is_true("عامل إيه" in str(male_prompts[0].label_ar))

	# Familiarity >= 15 -> warm_personal prompt appears, with privacy_blocked when bystander nearby.
	var high_mind := rt.project_mind("salma", {"familiarity": 18.0, "trust": 8.0})
	var high_prompts := rt.free_chat_prompts(high_mind, {"bystanders": ["samir"]}, "en")
	var warm_prompt: Dictionary = {}
	for p in high_prompts:
		if str(p.id) == "warm_personal":
			warm_prompt = p
	check.is_true(not warm_prompt.is_empty())
	check.is_true(bool(warm_prompt.private))
	check.is_true(bool(warm_prompt.privacy_blocked))

	# Localized {food} and {resident} slot substitution (no English word stitching in Arabic).
	var food_reply := rt.respond(
		"samir",
		{
			"channel": "free_chat",
			"prompt_kind": "food_kiosk",
			"food_id": "kebda",
			"needs": {"hunger": 0.85},
		},
		"slot_food:1",
		true
	)
	check.is_true(food_reply.ok)
	check.equal(food_reply.intent_id, "samir_food_kebda_memory")
	check.is_true("سندوتش الكبدة" in str(food_reply.text_ar))
	check.is_true("the kebda sandwich" in str(food_reply.text_en))

	var res_reply := rt.respond(
		"farid",
		{
			"channel": "free_chat",
			"prompt_kind": "ask_about_resident",
			"target_resident": "youssef",
		},
		"slot_resident:1",
		true
	)
	check.is_true(res_reply.ok)
	check.is_true("يوسف" in str(res_reply.text_ar))
	check.is_true("Youssef" in str(res_reply.text_en))

	# Polite willingness boundaries: tired, busy, committed_elsewhere.
	var tired_reply := rt.respond(
		"farid",
		{"channel": "free_chat", "prompt_kind": "how_are_you", "needs": {"tiredness": 0.92}},
		"bound_tired",
		false
	)
	check.is_true(tired_reply.ok and bool(tired_reply.is_boundary))
	check.equal(tired_reply.intent_id, "boundary_tired_polite")

	var committed_reply := rt.respond(
		"dina",
		{
			"channel": "free_chat",
			"prompt_kind": "warm_personal",
			"familiarity": 35.0,
			"affection": 20.0,
			"committed_partner": "salma",
		},
		"bound_committed",
		false
	)
	check.is_true(committed_reply.ok and bool(committed_reply.is_boundary))
	check.equal(committed_reply.intent_id, "boundary_committed_warm_friend")

	# Rolling anti-repetition memory trims strictly to MAX_RECENT_HISTORY (24).
	for i in range(30):
		rt.record_spoken("amgad_checkin_office" if i % 2 == 0 else "amgad_checkin_radio", "amgad")
	check.equal(rt.recent_intent_ids().size(), CNEDialogueRuntime.MAX_RECENT_HISTORY)
	check.equal(rt.turn_counter(), 32) # 2 committed earlier + 30 recorded


func _test_storylet_director_reasons_vs_holds_and_ranking(check) -> void:
	check.case("storylet_director_separates_hard_reasons_from_soft_holds_and_ranks_priority")
	var director := StoryletDirector.new()
	var storylets: Array = [
		{
			"id": "salma_dusk_tea",
			"locations": ["kiosk"],
			"required_actors": ["salma"],
			"private": true,
			"romance": true,
			"time_window": [1020, 1200],
			"salience": 2.0,
			"urgency": 2.0,
			"prereqs": ["met_salma"],
			"relationship_reqs": {"salma": {"min_familiarity": 20.0, "min_affection": 10.0}},
		},
		{
			"id": "amgad_radio_evening",
			"locations": ["kiosk"],
			"required_actors": ["amgad"],
			"time_window": [1080, 1260],
			"salience": 2.5,
			"urgency": 1.0,
		},
		{
			"id": "mona_exclusive_beat",
			"locations": ["kiosk"],
			"required_actors": ["mona"],
			"time_window": [1020, 1260],
			"salience": 3.0,
			"exclusive_group": "dusk_walk",
			"mutually_exclusive_with": ["other_dusk_walk"],
		},
	]

	var base_world := {
		"location_id": "kiosk",
		"present_actors": ["salma", "amgad", "mona"],
		"bystanders": [],
		"hearing_radius": 7.0,
		"minutes": 1182.0, # 90% through salma's [1020..1200] window -> high window_urgency!
		"day": 3,
		"world_minutes": 4062.0,
		"facts": ["met_salma"],
		"relationships": {"salma": {"familiarity": 25.0, "trust": 10.0, "affection": 15.0}},
		"active_cooking": false,
		"active_talk": false,
	}

	# 1. Soft hold (active_cooking) defers dispatch WITHOUT invalidating eligibility.
	var cooking_world := base_world.duplicate(true)
	cooking_world.active_cooking = true
	var held_plan := director.plan(storylets, cooking_world)
	check.is_true(held_plan.next.is_empty())
	check.equal(held_plan.ready.size(), 0)
	check.equal(held_plan.held.size(), 3)
	check.is_true(bool(held_plan.evaluations["salma_dusk_tea"].eligible))
	check.is_true("active_cooking" in held_plan.evaluations["salma_dusk_tea"].holds)
	check.equal(held_plan.evaluations["salma_dusk_tea"].reasons, [])

	# 2. Clear cooking hold -> window_urgency boosts salma_dusk_tea (2.0 + 2.0*0.9 = 3.8) above mona (3.0+0.675=3.675) and amgad (2.5+0.567=3.067)!
	var ready_plan := director.plan(storylets, base_world)
	check.equal(ready_plan.next.id, "salma_dusk_tea")
	check.near(float(ready_plan.next.priority), 3.8, 0.01)

	# 3. Hard reasons: location, audience (bystander), time_window, prereqs, completed, cooldown, exclusive.
	var blocked_world := base_world.duplicate(true)
	blocked_world.location_id = "rooftop"
	blocked_world.bystanders = [{"actor_id": "samir", "distance": 2.0}]
	blocked_world.minutes = 600.0
	blocked_world.facts = []
	var blocked_ev := StoryletDirector.evaluate(storylets[0], blocked_world, {"completed": {"salma_dusk_tea": {"at": 100.0, "day": 1}}})
	check.is_true(not bool(blocked_ev.eligible))
	for expected_reason in ["location", "audience", "time_window", "prereqs", "completed"]:
		check.is_true(expected_reason in blocked_ev.reasons)

	# Exclusive check
	var ex_ev := StoryletDirector.evaluate(storylets[2], base_world, {"completed": {"other_dusk_walk": {"at": 200.0, "day": 1}}})
	check.is_true("exclusive" in ex_ev.reasons)

	# Dispatch -> triggers active_talk hold; complete -> triggers pacing & completed/cooldown; snapshot/restore round-trip.
	var dispatched := director.dispatch(storylets[0], base_world)
	check.is_true(dispatched.ok)
	var during_talk := director.plan(storylets, base_world)
	check.is_true("active_talk" in during_talk.evaluations["amgad_radio_evening"].holds)

	director.complete("salma_dusk_tea", 4070.0, 3)
	var after_complete := director.plan(storylets, {
		"location_id": "kiosk",
		"present_actors": ["salma", "amgad"],
		"minutes": 1195.0,
		"day": 3,
		"world_minutes": 4080.0, # only 10 min after last_any_at -> pacing hold!
		"facts": ["met_salma"],
		"relationships": {"salma": {"familiarity": 25.0, "trust": 10.0, "affection": 15.0}},
	})
	check.is_true("completed" in after_complete.evaluations["salma_dusk_tea"].reasons)
	check.is_true("pacing" in after_complete.evaluations["amgad_radio_evening"].holds)

	var snap := director.snapshot()
	var restored := StoryletDirector.new()
	check.is_true(restored.restore(snap).ok)
	check.equal(restored.snapshot(), snap)
	check.is_true(not restored.restore({"active_id": 123}).ok)


func _test_cne_runtime_snapshot_restore_validation(check) -> void:
	check.case("cne_runtime_snapshot_restore_roundtrip_and_strict_save_rejection")
	var rt := CNEDialogueRuntime.new()
	check.is_true(rt.load_from_paths().ok)

	var r1 := rt.respond("salma", {"channel": "free_chat", "prompt_kind": "how_are_you"}, "save_rt:1", true)
	var r2 := rt.respond("dina", {"channel": "free_chat", "prompt_kind": "nile_evening"}, "save_rt:2", true)
	var r3 := rt.respond("nour", {"channel": "free_chat", "prompt_kind": "food_kiosk", "food_id": "shawarma"}, "save_rt:3", true)
	check.is_true(r1.ok and r2.ok and r3.ok)

	var snap := rt.snapshot()
	var rt2 := CNEDialogueRuntime.new()
	check.is_true(rt2.load_from_paths().ok)
	check.is_true(rt2.restore(snap).ok)
	check.equal(rt2.snapshot(), snap)

	# Next turn on both runtimes resolves identically after restore.
	var next_a := rt.respond("salma", {"channel": "free_chat", "prompt_kind": "how_are_you"}, "save_rt:4", false)
	var next_b := rt2.respond("salma", {"channel": "free_chat", "prompt_kind": "how_are_you"}, "save_rt:4", false)
	check.equal(next_a.intent_id, next_b.intent_id)
	check.equal(next_a.text_ar, next_b.text_ar)
	check.equal(next_a.text_en, next_b.text_en)

	# Corrupt / invalid snapshots must fail with INVALID_SAVE and never corrupt existing state.
	var bad_version := snap.duplicate(true)
	bad_version.version = 99
	check.equal(rt2.restore(bad_version).code, ActionResult.Code.INVALID_SAVE)

	var unknown_intent := snap.duplicate(true)
	unknown_intent.recent[0].id = "nonexistent_intent_xyz"
	check.equal(rt2.restore(unknown_intent).code, ActionResult.Code.INVALID_SAVE)

	var non_monotonic := {
		"version": 1,
		"turn": 5,
		"recent": [
			{"id": "amgad_checkin_office", "actor": "amgad", "turn": 4},
			{"id": "amgad_checkin_radio", "actor": "amgad", "turn": 2},
		],
	}
	check.equal(rt2.restore(non_monotonic).code, ActionResult.Code.INVALID_SAVE)

	var too_many: Array = []
	for i in range(25):
		too_many.append({"id": "amgad_checkin_office", "actor": "amgad", "turn": i + 1})
	check.equal(rt2.restore({"version": 1, "turn": 25, "recent": too_many}).code, ActionResult.Code.INVALID_SAVE)

	# State remains completely intact after rejected restores.
	check.equal(rt2.snapshot(), snap)
