class_name CNEDialogueRuntime
extends RefCounted
## Offline CNE dialogue runtime managing rolling cross-session anti-repetition memory
## (last 24 intents), multi-turn free-chat prompt generation, bilingual EN/AR rendering
## with strict {slot} substitution, and static catalog validation.

const MAX_RECENT_HISTORY: int = 24
const ROMANCE_PROMPT_FAMILIARITY: float = 15.0
const SNAPSHOT_VERSION: int = 1

const PROMPT_KINDS: Array[String] = [
	"how_are_you",
	"ask_about_resident",
	"nile_evening",
	"food_kiosk",
	"warm_personal",
]

var _profiles: Dictionary = {}
var _intents: Array[Dictionary] = []
var _intent_index: Dictionary = {}
var _recent_history: Array[Dictionary] = []
var _turn_counter: int = 0


func configure(profiles: Variant, intents: Variant) -> ActionResult:
	var errors := validate_catalog(profiles, intents)
	if not errors.is_empty():
		return ActionResult.failure(ActionResult.Code.INVALID_CONTENT, &"invalid_cne_catalog", {"errors": errors})

	var profile_map := _extract_profiles(profiles)
	var intent_list := _extract_intents(intents)
	_profiles = profile_map.duplicate(true)
	_intents = []
	_intent_index = {}
	for entry in intent_list:
		var copy: Dictionary = entry.duplicate(true)
		_intents.append(copy)
		_intent_index[str(copy.id)] = copy
	return ActionResult.success()


func load_from_paths(
	profiles_path: String = "res://content/cne_profiles.json",
	intents_path: String = "res://content/cne_intents.json"
) -> ActionResult:
	var p_data: Variant = _read_json(profiles_path)
	if p_data == null:
		return ActionResult.failure(ActionResult.Code.INVALID_CONTENT, &"invalid_cne_profiles_file", {"path": profiles_path})
	var i_data: Variant = _read_json(intents_path)
	if i_data == null:
		return ActionResult.failure(ActionResult.Code.INVALID_CONTENT, &"invalid_cne_intents_file", {"path": intents_path})
	return configure(p_data, i_data)


func profiles() -> Dictionary:
	return _profiles.duplicate(true)


func intents() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _intents:
		out.append(entry.duplicate(true))
	return out


func turn_counter() -> int:
	return _turn_counter


func recent_history() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in _recent_history:
		out.append(item.duplicate(true))
	return out


func recent_intent_ids() -> Array[String]:
	var out: Array[String] = []
	for item in _recent_history:
		out.append(str(item.get("id", "")))
	return out


func record_spoken(intent_id: String, actor_id: String = "") -> void:
	if intent_id.is_empty():
		return
	_turn_counter += 1
	_recent_history.append({
		"id": intent_id,
		"actor": actor_id,
		"turn": _turn_counter,
	})
	while _recent_history.size() > MAX_RECENT_HISTORY:
		_recent_history.remove_at(0)


func project_mind(actor_id: String, inputs: Dictionary = {}) -> Dictionary:
	return CharacterMind.project(actor_id, _profiles, inputs)


func free_chat_prompts(mind: Dictionary, context: Dictionary = {}, locale: String = "ar_EG") -> Array[Dictionary]:
	var actor_id := str(mind.get("actor_id", ""))
	var is_female := str(mind.get("gender", "m")) == "f"
	var fam := float(mind.get("relationships", {}).get("familiarity", 0.0))
	var romance_eligible := bool(mind.get("romance_eligible", false))

	var prompts: Array[Dictionary] = []

	# 1. Ask how they're doing
	var how_ar := "إزيك النهاردة؟ عاملة إيه؟" if is_female else "إزيك النهاردة؟ عامل إيه؟"
	var how_en := "How are you doing today?"
	prompts.append({
		"id": "how_are_you",
		"prompt_kind": "how_are_you",
		"topic": "check_in",
		"label": how_ar if locale == "ar_EG" else how_en,
		"label_ar": how_ar,
		"label_en": how_en,
		"private": false,
	})

	# 2. Ask about another resident (if target known or social link available)
	var target_id := str(context.get("target_resident", ""))
	if target_id.is_empty():
		var links: Array = mind.get("social_links", [])
		if not links.is_empty():
			target_id = str(links[0])
	if not target_id.is_empty() and target_id != actor_id and _profiles.has(target_id):
		var target_profile: Dictionary = _profiles[target_id]
		var t_ar := str(target_profile.get("name_ar", target_id))
		var t_en := str(target_profile.get("name_en", target_id))
		var ask_ar := "أخبار %s إيه؟ شوفتيهم قريب؟" % t_ar if is_female else "أخبار %s إيه؟ شوفته قريب؟" % t_ar
		if str(target_profile.get("gender", "m")) == "f":
			ask_ar = "أخبار %s إيه؟ شوفتيها قريب؟" % t_ar if is_female else "أخبار %s إيه؟ شوفتها قريب؟" % t_ar
		else:
			ask_ar = "أخبار %s إيه؟ شوفتيه قريب؟" % t_ar if is_female else "أخبار %s إيه؟ شوفته قريب؟" % t_ar
		var ask_en := "How is %s doing lately?" % t_en
		prompts.append({
			"id": "ask_about_resident",
			"prompt_kind": "ask_about_resident",
			"topic": "resident_news",
			"target_resident": target_id,
			"label": ask_ar if locale == "ar_EG" else ask_en,
			"label_ar": ask_ar,
			"label_en": ask_en,
			"private": false,
		})

	# 3. Nile / evening prompt
	var nile_ar := "الهوا ع النيل النهاردة يرد الروح، مش كده؟"
	var nile_en := "The breeze by the Nile feels lovely today, doesn't it?"
	prompts.append({
		"id": "nile_evening",
		"prompt_kind": "nile_evening",
		"topic": "nile",
		"label": nile_ar if locale == "ar_EG" else nile_en,
		"label_ar": nile_ar,
		"label_en": nile_en,
		"private": false,
	})

	# 4. Food / kiosk prompt
	var food_ar := "تحبي شاي ولا حاجة سخنة من الكشك؟" if is_female else "تحب شاي ولا حاجة سخنة من الكشك؟"
	var food_en := "Would you like tea or something warm from the kiosk?"
	prompts.append({
		"id": "food_kiosk",
		"prompt_kind": "food_kiosk",
		"topic": "food",
		"label": food_ar if locale == "ar_EG" else food_en,
		"label_ar": food_ar,
		"label_en": food_en,
		"private": false,
	})

	# 5. Warm personal / romance prompt when familiarity >= 15
	if fam >= ROMANCE_PROMPT_FAMILIARITY:
		var warm_ar := "وجودك هنا بيفرق في اليوم كله.. مرتاحة هنا؟" if (is_female and romance_eligible) else ("القعدة معاكي دايمًا بتهوّن اليوم." if is_female else "قعدتك هنا دايمًا بتهوّن اليوم.")
		var warm_en := "Having you around changes the whole evening... are you comfortable here?" if romance_eligible else "Sitting and talking with you always makes the day lighter."
		var has_bystander := not _private_bystanders_clear(actor_id, context)
		prompts.append({
			"id": "warm_personal",
			"prompt_kind": "warm_personal",
			"topic": "warm_personal",
			"label": warm_ar if locale == "ar_EG" else warm_en,
			"label_ar": warm_ar,
			"label_en": warm_en,
			"private": romance_eligible,
			"romance": romance_eligible,
			"privacy_blocked": romance_eligible and has_bystander,
		})

	return prompts


func respond(
	actor_id: String,
	inputs: Dictionary,
	seed_str: String,
	commit_memory: bool = true
) -> Dictionary:
	var mind := project_mind(actor_id, inputs)
	var locale := str(inputs.get("locale", "ar_EG"))
	var channel := str(inputs.get("channel", "free_chat"))
	var prompt_kind := str(inputs.get("prompt_kind", ""))
	var topic := str(inputs.get("topic", _default_topic_for_prompt(prompt_kind)))
	var slots := _build_slots(actor_id, mind, inputs)
	var memories := _build_memories(inputs, slots)

	var willingness := CharacterMind.evaluate_willingness(mind, {
		"romance": bool(inputs.get("romance", prompt_kind == "warm_personal" and bool(mind.romance_eligible))),
		"prompt_kind": prompt_kind,
		"committed_partner": str(inputs.get("committed_partner", mind.get("committed_partner", ""))),
	})

	var resolver_ctx := {
		"mind": mind,
		"speaker_id": actor_id,
		"listener_id": str(inputs.get("listener_id", "player")),
		"channel": channel,
		"topic": topic,
		"prompt_kind": prompt_kind,
		"time_band": str(inputs.get("time_band", "")),
		"minutes": float(inputs.get("minutes", 1080.0)),
		"bystanders": inputs.get("bystanders", []),
		"audience": inputs.get("audience", []),
		"hearing_radius": float(inputs.get("hearing_radius", 7.0)),
		"previous_intent_id": str(inputs.get("previous_intent_id", "")),
		"turn": int(inputs.get("turn", _turn_counter + 1)),
		"memories": memories,
		"slots": slots,
		"committed_partner": str(inputs.get("committed_partner", mind.get("committed_partner", ""))),
		"boundary_only": not bool(willingness.willing),
	}
	if inputs.has("knowledge_verdict"):
		resolver_ctx["knowledge_verdict"] = inputs.knowledge_verdict
	if not bool(willingness.willing):
		resolver_ctx["topic"] = "boundary"
		resolver_ctx["prompt_kind"] = ""
		memories["boundary_reason"] = str(willingness.reason)

	var result := IntentResolver.resolve(resolver_ctx, _intents, _recent_history, seed_str)
	var selected: Dictionary = result.get("selected", {})

	# Graceful privacy fallback: if a private/romance prompt was blocked by bystanders,
	# fall back to a polite boundary line instead of dead-ending or leaking private speech.
	if selected.is_empty() and not bool(resolver_ctx.boundary_only):
		var privacy_blocked := false
		for rej in result.get("trace", {}).get("rejected", []):
			if str(rej.get("reason", "")) == "privacy":
				privacy_blocked = true
				break
		if privacy_blocked:
			var fallback_ctx := resolver_ctx.duplicate(true)
			fallback_ctx["boundary_only"] = true
			fallback_ctx["topic"] = "boundary"
			fallback_ctx["prompt_kind"] = ""
			fallback_ctx["memories"]["boundary_reason"] = "privacy"
			result = IntentResolver.resolve(fallback_ctx, _intents, _recent_history, seed_str + ":boundary")
			selected = result.get("selected", {})

	if selected.is_empty():
		return {
			"ok": false,
			"intent_id": "",
			"speaker_id": actor_id,
			"text": "",
			"text_ar": "",
			"text_en": "",
			"mood": str(mind.mood),
			"channel": channel,
			"is_private": false,
			"is_romance": false,
			"is_boundary": false,
			"willingness": willingness,
			"follow_up_prompts": free_chat_prompts(mind, inputs, locale),
			"resolver_result": result,
		}

	var intent_id := str(selected.get("id", ""))
	if commit_memory:
		record_spoken(intent_id, actor_id)

	var text_ar := render_line(selected, "ar_EG", slots)
	var text_en := render_line(selected, "en", slots)
	var active_text := text_ar if locale == "ar_EG" else text_en

	return {
		"ok": true,
		"intent_id": intent_id,
		"speaker_id": actor_id,
		"text": active_text,
		"text_ar": text_ar,
		"text_en": text_en,
		"mood": str(mind.mood),
		"channel": channel,
		"is_private": bool(selected.get("private", false)),
		"is_romance": bool(selected.get("romance", false)),
		"is_boundary": bool(selected.get("is_boundary", false)),
		"willingness": willingness,
		"follow_up_prompts": free_chat_prompts(mind, inputs, locale),
		"resolver_result": result,
	}


static func render_line(intent: Dictionary, locale: String, slots: Dictionary = {}) -> String:
	var lines: Dictionary = intent.get("lines", {})
	var template := str(lines.get(locale, lines.get("ar_EG", lines.get("en", ""))))
	if template.is_empty():
		return ""
	var resolved_slots := {}
	for key in slots:
		var val: Variant = slots[key]
		if val is Dictionary:
			resolved_slots[str(key)] = str(val.get(locale, val.get("ar_EG", val.get("en", ""))))
		else:
			resolved_slots[str(key)] = str(val)
	return template.format(resolved_slots)


func snapshot() -> Dictionary:
	return {
		"version": SNAPSHOT_VERSION,
		"turn": _turn_counter,
		"recent": recent_history(),
	}


func restore(data: Variant) -> ActionResult:
	if not data is Dictionary:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory")
	if int(data.get("version", -1)) != SNAPSHOT_VERSION:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory_version")
	if not ContentValidation.integer(data.get("turn")) or int(data.turn) < 0:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory_turn")
	if not data.get("recent") is Array or data.recent.size() > MAX_RECENT_HISTORY:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory_recent")

	var max_turn := int(data.turn)
	var prev_turn := 0
	var restored: Array[Dictionary] = []
	for item in data.recent:
		if not item is Dictionary:
			return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory_entry")
		var id := str(item.get("id", ""))
		var actor: Variant = item.get("actor", "")
		var t: Variant = item.get("turn", -1)
		if id.is_empty() or not actor is String or not ContentValidation.integer(t):
			return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory_entry")
		var ti := int(t)
		if ti < 1 or ti > max_turn or ti < prev_turn:
			return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_cne_memory_order")
		if not _intent_index.is_empty() and not _intent_index.has(id):
			return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"unknown_cne_intent")
		prev_turn = ti
		restored.append({
			"id": id,
			"actor": str(actor),
			"turn": ti,
		})

	_turn_counter = max_turn
	_recent_history = restored
	return ActionResult.success()


static func validate_catalog(profiles: Variant, intents: Variant) -> Array[String]:
	var errors: Array[String] = []
	var profile_map := _extract_profiles(profiles)
	if profile_map.is_empty():
		errors.append("profiles: must be a non-empty Dictionary")
	else:
		for req_resident in CharacterMind.RESIDENTS:
			if not profile_map.has(req_resident):
				errors.append("profiles: missing resident '%s'" % req_resident)
		for actor_id in profile_map:
			var p: Variant = profile_map[actor_id]
			if not p is Dictionary:
				errors.append("profiles.%s: must be a Dictionary" % str(actor_id))
				continue
			for field in ["name_ar", "name_en"]:
				if not p.get(field) is String or str(p[field]).is_empty():
					errors.append("profiles.%s.%s: must be a non-empty String" % [str(actor_id), field])
			if not str(p.get("gender", "")) in ["m", "f"]:
				errors.append("profiles.%s.gender: must be 'm' or 'f'" % str(actor_id))
			if not p.get("voice_tags") is Array or p.voice_tags.is_empty():
				errors.append("profiles.%s.voice_tags: must be a non-empty Array" % str(actor_id))
			if not p.get("backstory_hooks") is Array or p.backstory_hooks.is_empty():
				errors.append("profiles.%s.backstory_hooks: must be a non-empty Array" % str(actor_id))
			if not p.get("favorite_topics") is Array or p.favorite_topics.is_empty():
				errors.append("profiles.%s.favorite_topics: must be a non-empty Array" % str(actor_id))
			var dm := str(p.get("default_mood", "calm"))
			if not (dm in CharacterMind.MOODS):
				errors.append("profiles.%s.default_mood: invalid mood '%s'" % [str(actor_id), dm])

	var intent_list := _extract_intents(intents)
	if intent_list.is_empty():
		errors.append("intents: must be a non-empty Array")
		return errors

	var slot_regex := RegEx.new()
	slot_regex.compile("\\{([A-Za-z_][A-Za-z0-9_]*)\\}")
	var seen_ids := {}

	for idx in range(intent_list.size()):
		var raw: Variant = intent_list[idx]
		if not raw is Dictionary:
			errors.append("intents[%d]: must be a Dictionary" % idx)
			continue
		var id := str(raw.get("id", ""))
		if id.is_empty():
			errors.append("intents[%d]: missing non-empty id" % idx)
			continue
		if seen_ids.has(id):
			errors.append("intents.%s: duplicate id" % id)
		seen_ids[id] = true

		# Channels
		var channels: Variant = raw.get("channels", [])
		if not channels is Array or channels.is_empty():
			errors.append("intents.%s.channels: must be a non-empty Array" % id)
		else:
			for ch in channels:
				if not str(ch) in IntentResolver.CHANNELS:
					errors.append("intents.%s.channels: unknown channel '%s'" % [id, str(ch)])

		# Actors
		var actors: Variant = raw.get("actors", [])
		if actors is Array:
			for a in actors:
				if not profile_map.is_empty() and not profile_map.has(str(a)):
					errors.append("intents.%s.actors: unknown actor '%s'" % [id, str(a)])
		else:
			errors.append("intents.%s.actors: must be an Array" % id)

		# Moods
		if raw.has("moods"):
			if not raw.moods is Array:
				errors.append("intents.%s.moods: must be an Array" % id)
			else:
				for m in raw.moods:
					if not str(m) in CharacterMind.MOODS:
						errors.append("intents.%s.moods: invalid mood '%s'" % [id, str(m)])

		# Time bands
		if raw.has("time_bands"):
			if not raw.time_bands is Array:
				errors.append("intents.%s.time_bands: must be an Array" % id)
			else:
				for tb in raw.time_bands:
					if not str(tb) in IntentResolver.TIME_BANDS:
						errors.append("intents.%s.time_bands: invalid time_band '%s'" % [id, str(tb)])

		# Relationship range sanity
		for axis_val in ["familiarity", "trust", "affection"]:
			var axis := str(axis_val)
			var min_k: String = "min_" + axis
			var max_k: String = "max_" + axis
			if raw.has(min_k) and (not ContentValidation.bounded(raw[min_k], 0.0, 100.0)):
				errors.append("intents.%s.%s: out of bounds [0, 100]" % [id, min_k])
			if raw.has(max_k) and (not ContentValidation.bounded(raw[max_k], 0.0, 100.0)):
				errors.append("intents.%s.%s: out of bounds [0, 100]" % [id, max_k])
			if raw.has(min_k) and raw.has(max_k) and float(raw[min_k]) > float(raw[max_k]):
				errors.append("intents.%s: %s > %s" % [id, min_k, max_k])

		if raw.has("cooldown_turns") and (not ContentValidation.integer(raw.cooldown_turns) or int(raw.cooldown_turns) < 0):
			errors.append("intents.%s.cooldown_turns: must be a non-negative integer" % id)
		if raw.has("weight") and (not ContentValidation.number(raw.weight) or float(raw.weight) <= 0.0):
			errors.append("intents.%s.weight: must be > 0" % id)

		# Romance privacy invariant
		if bool(raw.get("romance", false)) and not bool(raw.get("private", false)):
			errors.append("intents.%s: romance intent must set private=true" % id)

		# Bilingual lines + strict {slot} parity
		var lines: Variant = raw.get("lines")
		if not lines is Dictionary:
			errors.append("intents.%s.lines: must be a Dictionary" % id)
			continue
		var ar_line: Variant = lines.get("ar_EG")
		var en_line: Variant = lines.get("en")
		if not ar_line is String or str(ar_line).strip_edges().is_empty():
			errors.append("intents.%s.lines.ar_EG: missing non-empty text" % id)
		if not en_line is String or str(en_line).strip_edges().is_empty():
			errors.append("intents.%s.lines.en: missing non-empty text" % id)
		if ar_line is String and en_line is String:
			var ar_slots := _extract_slots(slot_regex, ar_line)
			var en_slots := _extract_slots(slot_regex, en_line)
			if ar_slots != en_slots:
				errors.append("intents.%s: EN/AR slot mismatch ar=%s en=%s" % [id, str(ar_slots), str(en_slots)])
			if raw.has("slots"):
				if not raw.slots is Array:
					errors.append("intents.%s.slots: must be an Array" % id)
				else:
					var declared: Array[String] = []
					for s in raw.slots:
						declared.append(str(s))
					declared.sort()
					var unique_used := _unique_sorted(ar_slots)
					if declared != unique_used:
						errors.append("intents.%s.slots: declared %s != used %s" % [id, str(declared), str(unique_used)])

	return errors


func _build_slots(actor_id: String, mind: Dictionary, inputs: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if inputs.get("slots") is Dictionary:
		out = inputs.slots.duplicate(true)

	var target_id := str(inputs.get("target_resident", ""))
	if not target_id.is_empty() and _profiles.has(target_id) and not out.has("resident"):
		var tp: Dictionary = _profiles[target_id]
		out["resident"] = {"ar_EG": str(tp.get("name_ar", target_id)), "en": str(tp.get("name_en", target_id))}

	var food_id := str(inputs.get("food_id", inputs.get("last_served_food", "")))
	if not food_id.is_empty() and not out.has("food"):
		out["food"] = _localized_food_name(food_id)

	if not out.has("speaker"):
		out["speaker"] = {"ar_EG": str(mind.get("name_ar", actor_id)), "en": str(mind.get("name_en", actor_id))}

	return out


func _build_memories(inputs: Dictionary, slots: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if inputs.get("memories") is Dictionary:
		out = inputs.memories.duplicate(true)
	var food_id := str(inputs.get("food_id", inputs.get("last_served_food", "")))
	if not food_id.is_empty():
		out["food_" + food_id] = true
		out["served_food"] = food_id
	if slots.has("resident"):
		out["target_resident"] = true
	return out


static func _localized_food_name(food_id: String) -> Dictionary:
	match food_id:
		"tea":
			return {"ar_EG": "الشاي", "en": "the tea"}
		"kebda":
			return {"ar_EG": "سندوتش الكبدة", "en": "the kebda sandwich"}
		"shawarma":
			return {"ar_EG": "الشاورما", "en": "the shawarma"}
		"potato_baked", "potato_fried":
			return {"ar_EG": "البطاطس", "en": "the potatoes"}
		_:
			return {"ar_EG": food_id, "en": food_id}


static func _default_topic_for_prompt(prompt_kind: String) -> String:
	match prompt_kind:
		"how_are_you":
			return "check_in"
		"ask_about_resident":
			return "resident_news"
		"nile_evening":
			return "nile"
		"food_kiosk":
			return "food"
		"warm_personal":
			return "warm_personal"
		_:
			return ""


static func _private_bystanders_clear(actor_id: String, context: Dictionary) -> bool:
	var probe := IntentResolver.knowledge_verdict(
		{
			"speaker_id": actor_id,
			"listener_id": str(context.get("listener_id", "player")),
			"bystanders": context.get("bystanders", []),
			"audience": context.get("audience", []),
			"hearing_radius": float(context.get("hearing_radius", 7.0)),
		},
		{"private": true}
	)
	return bool(probe.allowed)


static func _extract_profiles(profiles: Variant) -> Dictionary:
	if profiles is Dictionary:
		if profiles.has("profiles") and profiles.profiles is Dictionary:
			return profiles.profiles
		return profiles
	return {}


static func _extract_intents(intents: Variant) -> Array:
	if intents is Array:
		return intents
	if intents is Dictionary and intents.get("intents") is Array:
		return intents.intents
	return []


static func _extract_slots(regex: RegEx, text: String) -> Array[String]:
	var found: Array[String] = []
	for m in regex.search_all(text):
		found.append(m.get_string(1))
	found.sort()
	return found


static func _unique_sorted(items: Array[String]) -> Array[String]:
	var seen := {}
	var out: Array[String] = []
	for item in items:
		if not seen.has(item):
			seen[item] = true
			out.append(item)
	out.sort()
	return out


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return null
	return JSON.parse_string(text)
