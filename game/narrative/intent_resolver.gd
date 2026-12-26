class_name IntentResolver
extends RefCounted
## Pure, deterministic, side-effect-free intent resolver for Layer-C CNE dialogue.
## Enforces hard constraints (including bystander privacy) with zero score overrides,
## applies transparent additive scoring, and draws from the near-top shortlist using
## FNV-1a + Murmur3 avalanche hashing over deterministic string seeds.

const CHANNELS: Array[String] = [
	"free_chat",
	"ambient",
	"counter_reaction",
	"peer_overhear",
]

const TIME_BANDS: Array[String] = [
	"morning",
	"afternoon",
	"evening",
	"late_night",
]

const CLAIM_ALLOWED_ACTS: Array[String] = [
	"ask",
	"express_doubt",
	"check_in",
]

const NEAR_TOP_WINDOW: float = 2.0
const WEIGHT_RELEVANCE: float = 3.0
const WEIGHT_CONTINUITY: float = 1.0
const WEIGHT_VOICE: float = 1.0
const WEIGHT_GOAL_URGENCY: float = 2.0
const WEIGHT_MEMORY_CALLBACK: float = 1.5
const WEIGHT_NOVELTY: float = 1.0
const PENALTY_REPETITION: float = -2.0


static func time_band_for_minutes(minutes: float) -> String:
	var m := fposmod(minutes, 1440.0)
	if m < 720.0:
		return "morning"
	if m < 1020.0:
		return "afternoon"
	if m < 1260.0:
		return "evening"
	return "late_night"


static func seed_hash(seed_str: String) -> int:
	## Deterministic 32-bit FNV-1a followed by Murmur3 fmix32 avalanche.
	var h: int = 2166136261 # 0x811c9dc5
	var bytes: PackedByteArray = seed_str.to_utf8_buffer()
	for i in range(bytes.size()):
		h = (h ^ int(bytes[i])) & 0xFFFFFFFF
		h = _mul32(h, 16777619) # 0x01000193

	h = (h ^ ((h >> 16) & 0xFFFF)) & 0xFFFFFFFF
	h = _mul32(h, 2246822507) # 0x85EBCA6B
	h = (h ^ ((h >> 13) & 0x7FFFF)) & 0xFFFFFFFF
	h = _mul32(h, 3266489909) # 0xC2B2AE35
	h = (h ^ ((h >> 16) & 0xFFFF)) & 0xFFFFFFFF
	return h & 0xFFFFFFFF


static func seed_roll(seed_str: String) -> float:
	return float(seed_hash(seed_str)) / 4294967296.0


static func _mul32(a: int, b: int) -> int:
	## Overflow-safe uint32 multiplication in 64-bit signed GDScript int.
	var au := a & 0xFFFFFFFF
	var bu := b & 0xFFFFFFFF
	var lo := (au & 0xFFFF) * bu
	var hi := (((au >> 16) & 0xFFFF) * bu) & 0xFFFF
	return (lo + (hi << 16)) & 0xFFFFFFFF


static func knowledge_verdict(context: Dictionary, candidate: Dictionary) -> Dictionary:
	## Hard privacy and witness-scoped knowledge gate.
	var mind: Dictionary = context.get("mind", {})
	var speaker_id := str(context.get("speaker_id", mind.get("actor_id", "")))
	var listener_id := str(context.get("listener_id", "player"))
	var hearing_radius := float(context.get("hearing_radius", 7.0))

	var is_private := bool(candidate.get("private", false)) or bool(candidate.get("romance", false))
	if is_private:
		var bystander := _unauthorized_bystander(context, candidate, speaker_id, listener_id, hearing_radius)
		if not bystander.is_empty():
			return {"allowed": false, "reason": "privacy", "detail": bystander}

	var belief_reqs: Array = _normalize_belief_reqs(candidate.get("requires_belief", null))
	if not belief_reqs.is_empty():
		var beliefs: Array = mind.get("beliefs", context.get("beliefs", []))
		var act := str(candidate.get("act", ""))
		var listeners := _active_listeners(context, speaker_id, listener_id, hearing_radius)
		for req in belief_reqs:
			var matched := _latest_matching_belief(beliefs, req)
			if matched.is_empty():
				return {"allowed": false, "reason": "knowledge", "detail": str(req.get("key", ""))}
			if str(matched.get("mode", "observation")) == "claim" and not (act in CLAIM_ALLOWED_ACTS) and not bool(candidate.get("allows_claim", false)):
				return {"allowed": false, "reason": "knowledge", "detail": "claim_disallowed"}
			if bool(matched.get("private", false)) or bool(req.get("require_witnessed", false)):
				var witnesses: Array = matched.get("witnesses", [])
				for listener in listeners:
					if listener == speaker_id:
						continue
					if not (listener in witnesses):
						return {"allowed": false, "reason": "privacy", "detail": listener}

	var custom_verdict: Variant = context.get("knowledge_verdict")
	if custom_verdict is Callable and custom_verdict.is_valid():
		var custom_result: Variant = custom_verdict.call(candidate)
		if custom_result is Dictionary and not bool(custom_result.get("allowed", true)):
			return {
				"allowed": false,
				"reason": str(custom_result.get("reason", "privacy")),
				"detail": str(custom_result.get("detail", "")),
			}
		elif custom_result is bool and not custom_result:
			return {"allowed": false, "reason": "privacy", "detail": "custom_verdict"}

	return {"allowed": true, "reason": "", "detail": ""}


static func resolve(
	context: Dictionary,
	candidates: Array,
	recent_history: Array = [],
	seed_str: String = "default"
) -> Dictionary:
	var accepted: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	var repeat_counts := _count_repeats(recent_history)
	var current_turn := _effective_turn(context, recent_history)

	for raw in candidates:
		if not raw is Dictionary:
			continue
		var id := str(raw.get("id", ""))
		if id.is_empty():
			continue

		var gate := _check_hard_constraints(context, raw, recent_history, current_turn)
		if not bool(gate.allowed):
			rejected.append({
				"id": id,
				"reason": str(gate.reason),
				"detail": str(gate.get("detail", "")),
			})
			continue

		var repeat_count := int(repeat_counts.get(id, 0))
		var breakdown := _score_candidate(context, raw, repeat_count)
		accepted.append({
			"id": id,
			"score": float(breakdown.total),
			"breakdown": breakdown,
			"candidate": raw,
		})

	if accepted.is_empty():
		return {
			"selected": {},
			"shortlist": [],
			"trace": {
				"seed": seed_str,
				"roll": seed_roll(seed_str),
				"selected_id": "",
				"top_score": 0.0,
				"accepted": [],
				"rejected": rejected,
			},
		}

	accepted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := float(a.score)
		var sb := float(b.score)
		if is_equal_approx(sa, sb):
			return str(a.id) < str(b.id)
		return sa > sb
	)

	var top_score := float(accepted[0].score)
	var shortlist: Array[Dictionary] = []
	for entry in accepted:
		if top_score - float(entry.score) <= NEAR_TOP_WINDOW + 0.000001:
			shortlist.append(entry)

	# Deterministic alphabetical order on shortlist before weighted roll.
	shortlist.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.id) < str(b.id)
	)

	var total_weight := 0.0
	var weighted_shortlist: Array[Dictionary] = []
	for entry in shortlist:
		var base_weight := maxf(0.01, float(entry.candidate.get("weight", 1.0)))
		var proximity := 1.0 + NEAR_TOP_WINDOW - (top_score - float(entry.score))
		var eff_weight := maxf(0.01, base_weight * proximity)
		total_weight += eff_weight
		weighted_shortlist.append({
			"id": str(entry.id),
			"score": float(entry.score),
			"weight": eff_weight,
			"breakdown": entry.breakdown.duplicate(true),
		})

	var roll := seed_roll(seed_str)
	var cursor := roll * total_weight
	var selected_entry: Dictionary = shortlist[shortlist.size() - 1]
	for i in range(shortlist.size()):
		cursor -= float(weighted_shortlist[i].weight)
		if cursor < 0.0:
			selected_entry = shortlist[i]
			break

	var accepted_trace: Array[Dictionary] = []
	for entry in accepted:
		accepted_trace.append({
			"id": str(entry.id),
			"score": float(entry.score),
			"breakdown": entry.breakdown.duplicate(true),
		})

	return {
		"selected": selected_entry.candidate.duplicate(true),
		"shortlist": weighted_shortlist,
		"trace": {
			"seed": seed_str,
			"roll": roll,
			"selected_id": str(selected_entry.id),
			"top_score": top_score,
			"accepted": accepted_trace,
			"rejected": rejected,
		},
	}


static func _check_hard_constraints(
	context: Dictionary,
	candidate: Dictionary,
	recent_history: Array,
	current_turn: int
) -> Dictionary:
	var mind: Dictionary = context.get("mind", {})
	var speaker_id := str(context.get("speaker_id", mind.get("actor_id", "")))
	var voice_tags: Array = mind.get("voice_tags", [])
	var rel: Dictionary = mind.get("relationships", {})
	var mood := str(context.get("mood", mind.get("mood", "calm")))

	# 1. Actor / voice tag constraints.
	var actors: Array = candidate.get("actors", [])
	if not actors.is_empty() and not (speaker_id in actors):
		return {"allowed": false, "reason": "actor", "detail": speaker_id}

	var exclude_actors: Array = candidate.get("exclude_actors", [])
	if not exclude_actors.is_empty() and (speaker_id in exclude_actors):
		return {"allowed": false, "reason": "actor", "detail": speaker_id}

	var req_tags: Array = candidate.get("required_voice_tags", candidate.get("voice_tags", []))
	if not req_tags.is_empty():
		var require_all := bool(candidate.get("require_all_voice_tags", false))
		if require_all:
			for tag in req_tags:
				if not (tag in voice_tags):
					return {"allowed": false, "reason": "voice_tags", "detail": str(tag)}
		else:
			var any_match := false
			for tag in req_tags:
				if tag in voice_tags:
					any_match = true
					break
			if not any_match:
				return {"allowed": false, "reason": "voice_tags", "detail": speaker_id}

	# 2. Channel constraint.
	var channel := str(context.get("channel", "free_chat"))
	var cand_channels: Array = candidate.get("channels", [])
	if cand_channels.is_empty() and candidate.has("channel") and not str(candidate.channel).is_empty():
		cand_channels = [str(candidate.channel)]
	if not cand_channels.is_empty() and not (channel in cand_channels):
		return {"allowed": false, "reason": "channel", "detail": channel}

	# 3. Time band constraint.
	var time_band := str(context.get("time_band", ""))
	if time_band.is_empty() and context.has("minutes"):
		time_band = time_band_for_minutes(float(context.minutes))
	var cand_bands: Array = candidate.get("time_bands", [])
	if cand_bands.is_empty() and candidate.has("time_band") and not str(candidate.time_band).is_empty():
		cand_bands = [str(candidate.time_band)]
	if not cand_bands.is_empty() and not time_band.is_empty() and not (time_band in cand_bands):
		return {"allowed": false, "reason": "time_band", "detail": time_band}

	# 4. Relationship bounds.
	var fam := float(rel.get("familiarity", context.get("familiarity", 0.0)))
	var trust := float(rel.get("trust", context.get("trust", 0.0)))
	var affection := float(rel.get("affection", context.get("affection", 0.0)))

	if candidate.has("min_familiarity") and fam < float(candidate.min_familiarity):
		return {"allowed": false, "reason": "familiarity", "detail": "min"}
	if candidate.has("max_familiarity") and fam > float(candidate.max_familiarity):
		return {"allowed": false, "reason": "familiarity", "detail": "max"}
	if candidate.has("min_trust") and trust < float(candidate.min_trust):
		return {"allowed": false, "reason": "trust", "detail": "min"}
	if candidate.has("max_trust") and trust > float(candidate.max_trust):
		return {"allowed": false, "reason": "trust", "detail": "max"}
	if candidate.has("min_affection") and affection < float(candidate.min_affection):
		return {"allowed": false, "reason": "affection", "detail": "min"}
	if candidate.has("max_affection") and affection > float(candidate.max_affection):
		return {"allowed": false, "reason": "affection", "detail": "max"}

	# 5. Romance eligibility & commitment exclusivity.
	if bool(candidate.get("romance", false)):
		if not bool(mind.get("romance_eligible", speaker_id in CharacterMind.ROMANCE_LEADS)):
			return {"allowed": false, "reason": "romance", "detail": "not_eligible"}
		var committed := str(context.get("committed_partner", mind.get("committed_partner", "")))
		if bool(candidate.get("exclusive_commitment", false)) and not committed.is_empty() and committed != speaker_id:
			return {"allowed": false, "reason": "commitment", "detail": committed}

	# 6. Mood constraint.
	var moods: Array = candidate.get("moods", [])
	if not moods.is_empty() and not (mood in moods):
		return {"allowed": false, "reason": "mood", "detail": mood}

	# 7. Boundary / prompt filter constraints.
	var boundary_only := bool(context.get("boundary_only", false))
	var is_boundary := bool(candidate.get("is_boundary", false))
	if boundary_only and not is_boundary:
		return {"allowed": false, "reason": "boundary", "detail": "boundary_only"}
	if not boundary_only and is_boundary:
		return {"allowed": false, "reason": "boundary", "detail": "normal_only"}

	var prompt_kind := str(context.get("prompt_kind", ""))
	var cand_prompts: Array = candidate.get("prompt_kinds", [])
	if cand_prompts.is_empty() and candidate.has("prompt_kind") and not str(candidate.prompt_kind).is_empty():
		cand_prompts = [str(candidate.prompt_kind)]
	if not cand_prompts.is_empty():
		if prompt_kind.is_empty() or not (prompt_kind in cand_prompts):
			if bool(candidate.get("strict_prompt", true)):
				return {"allowed": false, "reason": "prompt_kind", "detail": prompt_kind}

	var prev_id := str(context.get("previous_intent_id", ""))
	var after_ids: Array = candidate.get("after", [])
	if bool(candidate.get("strict_after", false)) and not after_ids.is_empty():
		if prev_id.is_empty() or not (prev_id in after_ids):
			return {"allowed": false, "reason": "continuity", "detail": prev_id}

	# 8. Required memory / slot availability.
	var req_memories: Array = candidate.get("requires_memory", [])
	if not req_memories.is_empty():
		var memories: Dictionary = context.get("memories", {})
		for mkey in req_memories:
			var val: Variant = memories.get(str(mkey), null)
			if val == null or (val is bool and not val) or (val is String and val.is_empty()):
				return {"allowed": false, "reason": "memory", "detail": str(mkey)}

	var req_mem_values: Variant = candidate.get("memory_values", {})
	if req_mem_values is Dictionary and not req_mem_values.is_empty():
		var memories: Dictionary = context.get("memories", {})
		for mkey in req_mem_values:
			if memories.get(str(mkey), null) != req_mem_values[mkey]:
				return {"allowed": false, "reason": "memory", "detail": str(mkey)}

	var req_slots: Array = candidate.get("slots", [])
	if not req_slots.is_empty():
		var slots: Dictionary = context.get("slots", {})
		for skey in req_slots:
			if not slots.has(str(skey)):
				return {"allowed": false, "reason": "slot", "detail": str(skey)}

	# 9. Cooldown constraint (turn - h.turn < cooldown_turns).
	var cooldown := int(candidate.get("cooldown_turns", 0))
	if cooldown > 0:
		var last_turn := _last_turn_for(str(candidate.get("id", "")), recent_history)
		if last_turn >= 0 and (current_turn - last_turn) < cooldown:
			return {"allowed": false, "reason": "cooldown", "detail": str(current_turn - last_turn)}

	# 10. Bystander privacy & witness-scoped knowledge verdict (hard gate, no score override).
	var kv := knowledge_verdict(context, candidate)
	if not bool(kv.allowed):
		return kv

	return {"allowed": true, "reason": "", "detail": ""}


static func _score_candidate(context: Dictionary, candidate: Dictionary, repeat_count: int) -> Dictionary:
	var mind: Dictionary = context.get("mind", {})
	var speaker_id := str(context.get("speaker_id", mind.get("actor_id", "")))
	var voice_tags: Array = mind.get("voice_tags", [])
	var topic := str(context.get("topic", ""))
	var prompt_kind := str(context.get("prompt_kind", ""))
	var prev_id := str(context.get("previous_intent_id", ""))

	# Relevance (+3)
	var relevance := 0.0
	var cand_topic := str(candidate.get("topic", ""))
	var cand_topics: Array = candidate.get("topics", [])
	if not topic.is_empty() and (cand_topic == topic or (topic in cand_topics)):
		relevance = WEIGHT_RELEVANCE
	elif not prompt_kind.is_empty():
		var cand_prompts: Array = candidate.get("prompt_kinds", [])
		if str(candidate.get("prompt_kind", "")) == prompt_kind or (prompt_kind in cand_prompts):
			relevance = WEIGHT_RELEVANCE

	# Continuity (+1)
	var continuity := 0.0
	var after_ids: Array = candidate.get("after", [])
	if not prev_id.is_empty() and (prev_id in after_ids):
		continuity = WEIGHT_CONTINUITY

	# Voice (+1)
	var voice := 0.0
	var cand_actors: Array = candidate.get("actors", [])
	var cand_voice: Array = candidate.get("voice_tags", candidate.get("preferred_voice_tags", []))
	if speaker_id in cand_actors:
		voice = WEIGHT_VOICE
	elif not cand_voice.is_empty():
		for tag in cand_voice:
			if tag in voice_tags:
				voice = WEIGHT_VOICE
				break

	# Goal urgency (+2 * norm)
	var goal_urgency := 0.0
	var goal_need := str(candidate.get("goal_need", ""))
	if not goal_need.is_empty():
		var norm := _goal_urgency_for(mind, goal_need)
		goal_urgency = WEIGHT_GOAL_URGENCY * clampf(norm, 0.0, 1.0)

	# Memory callback (+1.5)
	var memory_callback := 0.0
	var memories: Dictionary = context.get("memories", {})
	var mem_keys: Array = candidate.get("memory_keys", candidate.get("requires_memory", []))
	var matched_mem := false
	for mkey in mem_keys:
		var val: Variant = memories.get(str(mkey), null)
		if val != null and not (val is bool and not val) and not (val is String and val.is_empty()):
			matched_mem = true
			break
	if matched_mem:
		memory_callback = WEIGHT_MEMORY_CALLBACK
	elif candidate.has("requires_belief") and candidate.requires_belief != null:
		var beliefs: Array = mind.get("beliefs", context.get("beliefs", []))
		var reqs := _normalize_belief_reqs(candidate.requires_belief)
		if not reqs.is_empty():
			var matched_belief := _latest_matching_belief(beliefs, reqs[0])
			if not matched_belief.is_empty():
				memory_callback = WEIGHT_MEMORY_CALLBACK * clampf(float(matched_belief.get("confidence", 1.0)), 0.0, 1.0)

	# Novelty (+1 if never spoken in rolling window)
	var novelty := WEIGHT_NOVELTY if repeat_count == 0 else 0.0

	# Repetition (-2 * count)
	var repetition := PENALTY_REPETITION * float(repeat_count)

	var total := relevance + continuity + voice + goal_urgency + memory_callback + novelty + repetition
	return {
		"relevance": relevance,
		"continuity": continuity,
		"voice": voice,
		"goal_urgency": goal_urgency,
		"memory_callback": memory_callback,
		"novelty": novelty,
		"repetition": repetition,
		"total": total,
	}


static func _goal_urgency_for(mind: Dictionary, goal_need: String) -> float:
	var goals: Array = mind.get("goals", [])
	for g in goals:
		if g is Dictionary and (str(g.get("need", "")) == goal_need or str(g.get("id", "")) == goal_need):
			return float(g.get("urgency", 0.0))
	var needs: Dictionary = mind.get("needs", {})
	if needs.has(goal_need):
		return float(needs.get(goal_need, 0.0))
	return 0.0


static func _unauthorized_bystander(
	context: Dictionary,
	candidate: Dictionary,
	speaker_id: String,
	listener_id: String,
	hearing_radius: float
) -> String:
	var authorized := {speaker_id: true, listener_id: true, "player": true}
	for a in context.get("authorized_listeners", []):
		authorized[str(a)] = true
	for a in candidate.get("allowed_bystanders", []):
		authorized[str(a)] = true

	var bystanders: Variant = context.get("bystanders", [])
	if bystanders is Array:
		for entry in bystanders:
			if entry is String:
				if not entry.is_empty() and not authorized.has(entry):
					return entry
			elif entry is Dictionary:
				var bid := str(entry.get("actor_id", entry.get("id", "")))
				if bid.is_empty() or authorized.has(bid):
					continue
				if entry.has("distance"):
					if float(entry.distance) <= hearing_radius:
						return bid
				elif bool(entry.get("hearing", true)):
					return bid

	var audience: Variant = context.get("audience", [])
	if audience is Array:
		for entry in audience:
			var aid := str(entry.get("actor_id", entry.get("id", ""))) if entry is Dictionary else str(entry)
			if aid.is_empty() or authorized.has(aid):
				continue
			if entry is Dictionary and entry.has("distance"):
				if float(entry.distance) <= hearing_radius:
					return aid
			else:
				return aid

	return ""


static func _active_listeners(
	context: Dictionary,
	speaker_id: String,
	listener_id: String,
	hearing_radius: float
) -> Array[String]:
	var seen := {}
	var out: Array[String] = []
	if not listener_id.is_empty() and listener_id != speaker_id:
		seen[listener_id] = true
		out.append(listener_id)

	for list_key in ["bystanders", "audience"]:
		var entries: Variant = context.get(list_key, [])
		if not entries is Array:
			continue
		for entry in entries:
			var aid := ""
			var in_range := true
			if entry is String:
				aid = entry
			elif entry is Dictionary:
				aid = str(entry.get("actor_id", entry.get("id", "")))
				if entry.has("distance"):
					in_range = float(entry.distance) <= hearing_radius
				else:
					in_range = bool(entry.get("hearing", true))
			if in_range and not aid.is_empty() and aid != speaker_id and not seen.has(aid):
				seen[aid] = true
				out.append(aid)
	return out


static func _normalize_belief_reqs(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Dictionary and not raw.is_empty():
		out.append(raw)
	elif raw is Array:
		for item in raw:
			if item is Dictionary and not item.is_empty():
				out.append(item)
	return out


static func _latest_matching_belief(beliefs: Array, req: Dictionary) -> Dictionary:
	var req_key := str(req.get("key", ""))
	if req_key.is_empty():
		return {}
	var has_val := req.has("value")
	var req_mode := str(req.get("mode", ""))
	var min_conf := float(req.get("min_confidence", 0.0))
	var best: Dictionary = {}
	var best_at := -1.0

	for b in beliefs:
		if not b is Dictionary:
			continue
		if str(b.get("key", "")) != req_key:
			continue
		if has_val and b.get("value") != req.value:
			continue
		if not req_mode.is_empty() and str(b.get("mode", "")) != req_mode:
			continue
		if float(b.get("confidence", 1.0)) < min_conf:
			continue
		var at := float(b.get("at", 0.0))
		if best.is_empty() or at >= best_at:
			best = b
			best_at = at
	return best


static func _count_repeats(recent_history: Array) -> Dictionary:
	var counts := {}
	for entry in recent_history:
		var id := str(entry.get("id", "")) if entry is Dictionary else str(entry)
		if id.is_empty():
			continue
		counts[id] = int(counts.get(id, 0)) + 1
	return counts


static func _effective_turn(context: Dictionary, recent_history: Array) -> int:
	if context.has("turn"):
		return int(context.turn)
	var max_turn := -1
	for i in range(recent_history.size()):
		var entry: Variant = recent_history[i]
		if entry is Dictionary and entry.has("turn"):
			max_turn = maxi(max_turn, int(entry.turn))
		else:
			max_turn = maxi(max_turn, i)
	return max_turn + 1


static func _last_turn_for(intent_id: String, recent_history: Array) -> int:
	var last := -1
	for i in range(recent_history.size()):
		var entry: Variant = recent_history[i]
		if entry is Dictionary:
			if str(entry.get("id", "")) == intent_id:
				var t := int(entry.get("turn", i))
				if t > last:
					last = t
		elif str(entry) == intent_id:
			if i > last:
				last = i
	return last
