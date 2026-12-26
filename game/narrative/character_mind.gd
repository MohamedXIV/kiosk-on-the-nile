class_name CharacterMind
extends RefCounted
## Pure, read-only mind projection for a resident.
## Combines static profile traits with live needs/goals, directional relationships,
## transient mood/facet, and witness-scoped beliefs without mutating any owner.

const RESIDENTS: Array[String] = [
	"amgad",
	"mahmoud",
	"samir",
	"hassan",
	"farid",
	"youssef",
	"passer",
	"nadia",
	"salma",
	"mona",
	"dina",
	"nour",
]

const ROMANCE_LEADS: Array[String] = [
	"salma",
	"mona",
	"dina",
	"nour",
]

const MOODS: Array[String] = [
	"calm",
	"warm",
	"busy",
	"tired",
	"flustered",
	"curious",
]

const NEED_KEYS: Array[String] = [
	"hunger",
	"thirst",
	"tiredness",
	"social",
]

const GOAL_URGENCY_THRESHOLD: float = 0.45

var _profiles: Dictionary = {}


func _init(profiles: Dictionary = {}) -> void:
	configure(profiles)


func configure(profiles: Dictionary) -> void:
	if profiles.has("profiles") and profiles.profiles is Dictionary:
		_profiles = profiles.profiles.duplicate(true)
	else:
		_profiles = profiles.duplicate(true)


func read(actor_id: String, inputs: Dictionary = {}) -> Dictionary:
	return project(actor_id, _profiles, inputs)


static func project(actor_id: String, profiles: Dictionary, inputs: Dictionary = {}) -> Dictionary:
	var table: Dictionary = profiles.profiles if profiles.has("profiles") and profiles.profiles is Dictionary else profiles
	var profile: Dictionary = table.get(actor_id, {})
	if not profile is Dictionary:
		profile = {}

	var needs := _extract_needs(actor_id, inputs)
	var goals := _derive_goals(needs, inputs.get("goals", []))
	var relationships := _extract_relationships(actor_id, inputs)
	var beliefs := _extract_witness_scoped_beliefs(actor_id, inputs)
	var romance_eligible := bool(profile.get("romance_eligible", actor_id in ROMANCE_LEADS))
	var committed_partner := str(inputs.get("committed_partner", ""))
	var committed_to_player := bool(inputs.get("committed_to_player", false)) or (not committed_partner.is_empty() and committed_partner == actor_id)
	var romance_stage := _derive_romance_stage(romance_eligible, float(relationships.affection), committed_to_player)
	var mood := _derive_mood(profile, needs, relationships, beliefs, romance_eligible, inputs)

	var top_goal: Dictionary = goals[0].duplicate(true) if not goals.is_empty() else {}
	var top_urgency: float = float(top_goal.get("urgency", 0.0))

	return {
		"actor_id": actor_id,
		"name_ar": str(profile.get("name_ar", actor_id)),
		"name_en": str(profile.get("name_en", actor_id)),
		"gender": str(profile.get("gender", "m")),
		"role_ar": str(profile.get("role_ar", "")),
		"role_en": str(profile.get("role_en", "")),
		"voice_tags": _string_array(profile.get("voice_tags", [])),
		"backstory_hooks": _string_array(profile.get("backstory_hooks", [])),
		"favorite_topics": _string_array(profile.get("favorite_topics", [])),
		"favorite_foods": _string_array(profile.get("favorite_foods", [])),
		"social_links": _string_array(profile.get("social_links", [])),
		"channels": _string_array(profile.get("channels", ["free_chat", "ambient", "counter_reaction", "peer_overhear"])),
		"romance_eligible": romance_eligible,
		"romance_stage": romance_stage,
		"committed_to_player": committed_to_player,
		"committed_partner": committed_partner,
		"mood": mood,
		"needs": needs,
		"goals": goals,
		"top_goal": top_goal,
		"top_urgency": top_urgency,
		"relationships": relationships,
		"beliefs": beliefs,
		"willingness": _extract_willingness_rules(profile),
		"is_busy": bool(inputs.get("is_busy", false)),
		"available": bool(inputs.get("available", true)),
	}


static func evaluate_willingness(mind: Dictionary, context: Dictionary = {}) -> Dictionary:
	## Keeps willingness (mood, tiredness, relationship comfort, commitment) distinct from physical availability.
	var rules: Dictionary = mind.get("willingness", {})
	var needs: Dictionary = mind.get("needs", {})
	var rel: Dictionary = mind.get("relationships", {})
	var mood := str(mind.get("mood", "calm"))
	var wants_romance := bool(context.get("romance", false)) or str(context.get("prompt_kind", "")) == "warm_personal"
	var tired_limit := float(rules.get("tired_block_threshold", 0.85))

	if float(needs.get("tiredness", 0.0)) >= tired_limit or (mood == "tired" and wants_romance and float(needs.get("tiredness", 0.0)) >= 0.72):
		return {"willing": false, "reason": "tired"}
	if bool(mind.get("is_busy", false)) or mood == "busy":
		return {"willing": false, "reason": "busy"}

	var min_fam := float(rules.get("min_familiarity", 0.0))
	var min_trust := float(rules.get("min_trust", 0.0))
	if float(rel.get("familiarity", 0.0)) < min_fam:
		return {"willing": false, "reason": "low_familiarity"}
	if float(rel.get("trust", 0.0)) < min_trust:
		return {"willing": false, "reason": "low_trust"}

	if wants_romance:
		var committed := str(context.get("committed_partner", mind.get("committed_partner", "")))
		if not committed.is_empty() and committed != str(mind.get("actor_id", "")):
			return {"willing": false, "reason": "committed_elsewhere"}
		if not bool(mind.get("romance_eligible", false)) and float(rel.get("familiarity", 0.0)) < 15.0:
			return {"willing": false, "reason": "platonic_boundary"}

	return {"willing": true, "reason": ""}


static func _extract_needs(actor_id: String, inputs: Dictionary) -> Dictionary:
	var raw_needs: Dictionary = {}
	if inputs.get("needs") is Dictionary:
		raw_needs = inputs.needs
	elif inputs.get("character_life") != null and inputs.character_life.has_method("state"):
		var life_state: Variant = inputs.character_life.state(StringName(actor_id))
		if life_state is Dictionary and life_state.get("needs") is Dictionary:
			raw_needs = life_state.needs

	var result: Dictionary = {}
	for key in NEED_KEYS:
		result[key] = _normalize_need(raw_needs.get(key, 0.25))
	return result


static func _normalize_need(value: Variant) -> float:
	if not (typeof(value) in [TYPE_INT, TYPE_FLOAT]):
		return 0.25
	var f := float(value)
	if not is_finite(f):
		return 0.25
	if f > 1.0:
		return clampf(f / 100.0, 0.0, 1.0)
	return clampf(f, 0.0, 1.0)


static func _derive_goals(needs: Dictionary, extra_goals: Variant) -> Array[Dictionary]:
	var goals: Array[Dictionary] = []
	for key in NEED_KEYS:
		var level := float(needs.get(key, 0.0))
		if level >= GOAL_URGENCY_THRESHOLD:
			goals.append({
				"id": "satisfy_" + key,
				"need": key,
				"urgency": level,
			})

	if extra_goals is Array:
		for entry in extra_goals:
			if entry is Dictionary and entry.get("id") is String and not str(entry.id).is_empty():
				goals.append({
					"id": str(entry.id),
					"need": str(entry.get("need", entry.id)),
					"urgency": _normalize_need(entry.get("urgency", 0.5)),
				})

	goals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ua := float(a.get("urgency", 0.0))
		var ub := float(b.get("urgency", 0.0))
		if is_equal_approx(ua, ub):
			return str(a.get("id", "")) < str(b.get("id", ""))
		return ua > ub
	)
	return goals


static func _extract_relationships(actor_id: String, inputs: Dictionary) -> Dictionary:
	var fam := 0.0
	var trust := 0.0
	var affection := 0.0
	var target_id := str(inputs.get("listener_id", "player"))
	var source: Variant = inputs.get("relationships")

	if source is RelationshipStore:
		fam = float(source.value(StringName(actor_id), StringName(target_id), &"familiarity"))
		trust = float(source.value(StringName(actor_id), StringName(target_id), &"trust"))
		affection = float(source.value(StringName(actor_id), StringName(target_id), &"affection"))
	elif source is Dictionary:
		if source.has("familiarity") or source.has("trust") or source.has("affection"):
			fam = float(source.get("familiarity", 0.0))
			trust = float(source.get("trust", 0.0))
			affection = float(source.get("affection", 0.0))
		elif source.get(actor_id) is Dictionary and source[actor_id].get(target_id) is Dictionary:
			var pair: Dictionary = source[actor_id][target_id]
			fam = float(pair.get("familiarity", 0.0))
			trust = float(pair.get("trust", 0.0))
			affection = float(pair.get("affection", 0.0))

	if inputs.has("familiarity"):
		fam = float(inputs.familiarity)
	if inputs.has("trust"):
		trust = float(inputs.trust)
	if inputs.has("affection"):
		affection = float(inputs.affection)

	return {
		"familiarity": clampf(fam, 0.0, 100.0),
		"trust": clampf(trust, 0.0, 100.0),
		"affection": clampf(affection, 0.0, 100.0),
	}


static func _extract_witness_scoped_beliefs(actor_id: String, inputs: Dictionary) -> Array[Dictionary]:
	## Only beliefs explicitly witnessed/owned by actor_id are projected.
	var projected: Array[Dictionary] = []

	var raw_beliefs: Variant = inputs.get("beliefs", [])
	if raw_beliefs is Array:
		for item in raw_beliefs:
			if not item is Dictionary:
				continue
			var observer := str(item.get("observer", item.get("knower", "")))
			var witnesses: Array[String] = _string_array(item.get("witnesses", []))
			var allowed := false
			if not observer.is_empty():
				allowed = (observer == actor_id)
			elif not witnesses.is_empty():
				allowed = (actor_id in witnesses)
			else:
				allowed = false
			if not allowed:
				continue
			var norm_witnesses := witnesses.duplicate()
			if norm_witnesses.is_empty():
				norm_witnesses.append(actor_id)
			elif not (actor_id in norm_witnesses):
				norm_witnesses.append(actor_id)
			projected.append({
				"id": str(item.get("id", "")),
				"observer": actor_id,
				"key": str(item.get("key", "")),
				"value": item.get("value", true),
				"mode": str(item.get("mode", "observation")),
				"confidence": clampf(float(item.get("confidence", 1.0)), 0.0, 1.0),
				"source": str(item.get("source", "")),
				"at": float(item.get("at", 0.0)),
				"witnesses": norm_witnesses,
				"private": bool(item.get("private", false)),
			})

	var ka: Variant = inputs.get("knowledge_assertions")
	if ka is KnowledgeAssertions:
		var snap: Dictionary = ka.snapshot()
		var records: Dictionary = snap.get("records", {})
		var receipts: Dictionary = snap.get("receipts", {})
		for rec_id in records:
			var rec: Dictionary = records[rec_id]
			if str(rec.get("knower", "")) != actor_id:
				continue
			var receipt: Dictionary = receipts.get(str(rec.get("source", "")), {})
			var witnesses := _string_array(receipt.get("participants", [actor_id]))
			if not (actor_id in witnesses):
				witnesses.append(actor_id)
			var fact: Dictionary = rec.get("fact", {})
			var kind := str(rec.get("kind", "initial"))
			projected.append({
				"id": str(rec.get("id", rec_id)),
				"observer": actor_id,
				"key": str(fact.get("type", "")),
				"value": fact.get("args", {}).duplicate(true),
				"mode": "claim" if kind == "relayed" else "observation",
				"confidence": 0.75 if kind == "relayed" else 1.0,
				"source": str(rec.get("source", "")),
				"at": float(rec.get("at", 0.0)),
				"witnesses": witnesses,
				"private": false,
			})

	projected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := float(a.get("at", 0.0))
		var tb := float(b.get("at", 0.0))
		if is_equal_approx(ta, tb):
			return str(a.get("id", "")) < str(b.get("id", ""))
		return ta < tb
	)
	return projected


static func _derive_romance_stage(romance_eligible: bool, affection: float, committed_to_player: bool) -> String:
	if not romance_eligible:
		return "none"
	if committed_to_player or affection >= 70.0:
		return "committed"
	if affection >= 40.0:
		return "affection"
	if affection >= 15.0:
		return "fondness"
	if affection >= 1.0:
		return "warmth"
	return "none"


static func _derive_mood(
	profile: Dictionary,
	needs: Dictionary,
	relationships: Dictionary,
	beliefs: Array[Dictionary],
	romance_eligible: bool,
	inputs: Dictionary
) -> String:
	var explicit := str(inputs.get("mood", ""))
	if explicit in MOODS:
		return explicit

	if float(needs.get("tiredness", 0.0)) >= 0.72:
		return "tired"
	if bool(inputs.get("is_busy", false)) or str(inputs.get("activity_intent", "")) == "busy":
		return "busy"
	if romance_eligible and float(relationships.get("affection", 0.0)) >= 15.0 and (
		bool(inputs.get("is_private_moment", false)) or bool(inputs.get("recent_compliment", false))
	):
		return "flustered"
	if float(relationships.get("familiarity", 0.0)) >= 25.0 or float(relationships.get("affection", 0.0)) >= 10.0:
		return "warm"
	if float(needs.get("social", 0.0)) >= 0.55 or (not beliefs.is_empty() and bool(inputs.get("has_news", false))):
		return "curious"

	var fallback := str(profile.get("default_mood", "calm"))
	return fallback if fallback in MOODS else "calm"


static func _extract_willingness_rules(profile: Dictionary) -> Dictionary:
	var raw: Variant = profile.get("willingness", {})
	var d: Dictionary = raw if raw is Dictionary else {}
	return {
		"min_familiarity": float(d.get("min_familiarity", 0.0)),
		"min_trust": float(d.get("min_trust", 0.0)),
		"tired_block_threshold": float(d.get("tired_block_threshold", 0.85)),
	}


static func _string_array(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		for item in value:
			var s := str(item)
			if not s.is_empty():
				out.append(s)
	return out
