class_name StoryletDirector
extends RefCounted
## Pure scheduler for optional Layer-B storylets (slow-burn romance milestones & slice-of-life scenes).
## Strictly separates hard eligibility `reasons` from soft `holds`, ranks by
## `salience + window_urgency`, and re-validates at dispatch.

const HARD_REASONS: Array[String] = [
	"location",
	"audience",
	"time_window",
	"prereqs",
	"completed",
	"cooldown",
	"exclusive",
]

const SOFT_HOLDS: Array[String] = [
	"active_cooking",
	"active_talk",
	"pacing",
]

const DEFAULT_PACING_MINUTES: float = 30.0

var active_id: String = ""
var completed: Dictionary = {} # id -> {"at": float, "day": int}
var last_triggered: Dictionary = {} # id -> {"at": float, "day": int}
var last_any_at: float = -1.0
var queued_ids: Array[String] = []


static func evaluate(storylet: Dictionary, world: Dictionary, state: Dictionary = {}) -> Dictionary:
	var id := str(storylet.get("id", ""))
	var reasons: Array[String] = []
	var holds: Array[String] = []

	var completed_map: Dictionary = state.get("completed", {})
	var triggered_map: Dictionary = state.get("last_triggered", {})
	var current_active := str(state.get("active_id", ""))
	var last_any := float(state.get("last_any_at", -1.0))

	# --- Hard eligibility reasons ---
	# 1. location
	var locations: Array = storylet.get("locations", [])
	if locations.is_empty() and storylet.has("location") and not str(storylet.location).is_empty():
		locations = [str(storylet.location)]
	var cur_location := str(world.get("location_id", ""))
	if not locations.is_empty() and not (cur_location in locations):
		reasons.append("location")

	# 2. audience (required actors present + bystander privacy / max audience)
	var present: Array = world.get("present_actors", [])
	var req_actors: Array = storylet.get("required_actors", storylet.get("actors", []))
	var audience_ok := true
	for actor in req_actors:
		if not (str(actor) in present):
			audience_ok = false
			break
	if audience_ok and int(storylet.get("max_audience", 0)) > 0 and present.size() > int(storylet.max_audience):
		audience_ok = false
	if audience_ok and (bool(storylet.get("private", false)) or bool(storylet.get("romance", false))):
		var allowed_set := {"player": true}
		for actor in req_actors:
			allowed_set[str(actor)] = true
		for actor in storylet.get("allowed_bystanders", []):
			allowed_set[str(actor)] = true
		var hearing_radius := float(world.get("hearing_radius", 7.0))
		var bystanders: Array = world.get("bystanders", [])
		for b in bystanders:
			var bid := str(b.get("actor_id", b.get("id", ""))) if b is Dictionary else str(b)
			if bid.is_empty() or allowed_set.has(bid):
				continue
			if b is Dictionary and b.has("distance"):
				if float(b.distance) <= hearing_radius:
					audience_ok = false
					break
			else:
				audience_ok = false
				break
	if not audience_ok:
		reasons.append("audience")

	# 3. time_window
	var minutes := fposmod(float(world.get("minutes", 0.0)), 1440.0)
	var day := int(world.get("day", 1))
	var time_ok := true
	if int(storylet.get("min_day", 0)) > day:
		time_ok = false
	if int(storylet.get("max_day", 0)) > 0 and day > int(storylet.max_day):
		time_ok = false
	var window: Variant = storylet.get("time_window", [])
	var window_urgency := 0.0
	if time_ok and window is Array and window.size() == 2:
		var start_m := float(window[0])
		var end_m := float(window[1])
		if start_m <= end_m:
			if minutes < start_m or minutes > end_m:
				time_ok = false
			elif end_m > start_m:
				window_urgency = float(storylet.get("urgency", 1.0)) * clampf((minutes - start_m) / (end_m - start_m), 0.0, 1.0)
		else:
			# Wrap-around window (e.g., [1320, 120])
			if minutes < start_m and minutes > end_m:
				time_ok = false
			else:
				var span := (1440.0 - start_m) + end_m
				var elapsed := (minutes - start_m) if minutes >= start_m else ((1440.0 - start_m) + minutes)
				if span > 0.0:
					window_urgency = float(storylet.get("urgency", 1.0)) * clampf(elapsed / span, 0.0, 1.0)
	if not time_ok:
		reasons.append("time_window")

	# 4. prereqs
	var prereqs_ok := true
	var facts: Array = world.get("facts", [])
	for p in storylet.get("prereqs", []):
		var key := str(p)
		if not completed_map.has(key) and not (key in facts):
			prereqs_ok = false
			break
	if prereqs_ok and storylet.has("relationship_reqs") and storylet.relationship_reqs is Dictionary:
		var rels: Dictionary = world.get("relationships", {})
		for actor in storylet.relationship_reqs:
			var req: Dictionary = storylet.relationship_reqs[actor]
			var pair: Dictionary = rels.get(actor, {})
			if req.has("min_familiarity") and float(pair.get("familiarity", 0.0)) < float(req.min_familiarity):
				prereqs_ok = false
				break
			if req.has("min_trust") and float(pair.get("trust", 0.0)) < float(req.min_trust):
				prereqs_ok = false
				break
			if req.has("min_affection") and float(pair.get("affection", 0.0)) < float(req.min_affection):
				prereqs_ok = false
				break
	if not prereqs_ok:
		reasons.append("prereqs")

	# 5. completed
	if not bool(storylet.get("repeatable", false)) and completed_map.has(id):
		reasons.append("completed")

	# 6. cooldown
	var world_minutes := float(world.get("world_minutes", float(maxi(0, day - 1)) * 1440.0 + minutes))
	if triggered_map.has(id):
		var rec: Dictionary = triggered_map[id]
		var cd_min := float(storylet.get("cooldown_minutes", 0.0))
		var cd_days := int(storylet.get("cooldown_days", 0))
		if cd_min > 0.0 and (world_minutes - float(rec.get("at", -999999.0))) < cd_min:
			reasons.append("cooldown")
		elif cd_days > 0 and (day - int(rec.get("day", -9999))) < cd_days:
			reasons.append("cooldown")

	# 7. exclusive
	var exclusive_ok := true
	var ex_group := str(storylet.get("exclusive_group", ""))
	if not ex_group.is_empty():
		var group_members: Array = world.get("exclusive_groups", {}).get(ex_group, [])
		for other_id in group_members:
			var oid := str(other_id)
			if oid != id and (completed_map.has(oid) or current_active == oid):
				exclusive_ok = false
				break
		if exclusive_ok:
			for other_id in storylet.get("mutually_exclusive_with", []):
				var oid := str(other_id)
				if completed_map.has(oid) or current_active == oid:
					exclusive_ok = false
					break
	elif storylet.has("mutually_exclusive_with"):
		for other_id in storylet.mutually_exclusive_with:
			var oid := str(other_id)
			if completed_map.has(oid) or current_active == oid:
				exclusive_ok = false
				break
	if exclusive_ok and bool(storylet.get("exclusive_commitment", false)):
		var committed := str(world.get("committed_partner", ""))
		var owner_actor := str(storylet.get("actor_id", req_actors[0] if not req_actors.is_empty() else ""))
		if not committed.is_empty() and committed != owner_actor:
			exclusive_ok = false
	if not exclusive_ok:
		reasons.append("exclusive")

	# --- Soft holds (do NOT invalidate eligibility; only defer dispatch) ---
	if bool(world.get("active_cooking", false)) and not bool(storylet.get("allow_during_cooking", false)):
		holds.append("active_cooking")
	if bool(world.get("active_talk", false)) or not current_active.is_empty():
		holds.append("active_talk")
	var pacing_min := float(world.get("pacing_minutes", DEFAULT_PACING_MINUTES))
	if last_any >= 0.0 and pacing_min > 0.0 and not bool(storylet.get("bypass_pacing", false)):
		if (world_minutes - last_any) < pacing_min:
			holds.append("pacing")

	var salience := float(storylet.get("salience", 1.0))
	var priority := salience + window_urgency

	return {
		"id": id,
		"eligible": reasons.is_empty(),
		"dispatchable": reasons.is_empty() and holds.is_empty(),
		"reasons": reasons,
		"holds": holds,
		"salience": salience,
		"window_urgency": window_urgency,
		"priority": priority,
	}


static func schedule(storylets: Array, world: Dictionary, state: Dictionary = {}) -> Dictionary:
	var ready: Array[Dictionary] = []
	var held: Array[Dictionary] = []
	var blocked: Array[Dictionary] = []
	var evaluations: Dictionary = {}

	for raw in storylets:
		if not raw is Dictionary:
			continue
		var id := str(raw.get("id", ""))
		if id.is_empty():
			continue
		var ev := evaluate(raw, world, state)
		evaluations[id] = ev
		if not bool(ev.eligible):
			blocked.append(ev)
		elif not bool(ev.dispatchable):
			held.append(ev)
		else:
			ready.append(ev)

	var rank_sort := func(a: Dictionary, b: Dictionary) -> bool:
		var pa := float(a.priority)
		var pb := float(b.priority)
		if is_equal_approx(pa, pb):
			return str(a.id) < str(b.id)
		return pa > pb

	ready.sort_custom(rank_sort)
	held.sort_custom(rank_sort)
	blocked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.id) < str(b.id))

	return {
		"next": ready[0].duplicate(true) if not ready.is_empty() else {},
		"ready": ready,
		"held": held,
		"blocked": blocked,
		"evaluations": evaluations,
	}


func state_view() -> Dictionary:
	return {
		"active_id": active_id,
		"completed": completed.duplicate(true),
		"last_triggered": last_triggered.duplicate(true),
		"last_any_at": last_any_at,
		"queued_ids": queued_ids.duplicate(),
	}


func plan(storylets: Array, world: Dictionary) -> Dictionary:
	return schedule(storylets, world, state_view())


func dispatch(storylet: Dictionary, world: Dictionary) -> ActionResult:
	var ev := evaluate(storylet, world, state_view())
	if not bool(ev.eligible):
		return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"storylet_blocked", {"reasons": ev.reasons})
	if not bool(ev.dispatchable):
		return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"storylet_held", {"holds": ev.holds})
	var id := str(storylet.get("id", ""))
	var day := int(world.get("day", 1))
	var minutes := fposmod(float(world.get("minutes", 0.0)), 1440.0)
	var world_minutes := float(world.get("world_minutes", float(maxi(0, day - 1)) * 1440.0 + minutes))
	active_id = id
	last_triggered[id] = {"at": world_minutes, "day": day}
	last_any_at = world_minutes
	queued_ids.erase(id)
	return ActionResult.success({"id": id, "priority": ev.priority})


func complete(storylet_id: String, world_minutes: float, day: int) -> void:
	completed[storylet_id] = {"at": world_minutes, "day": day}
	last_triggered[storylet_id] = {"at": world_minutes, "day": day}
	last_any_at = world_minutes
	if active_id == storylet_id:
		active_id = ""


func snapshot() -> Dictionary:
	return state_view()


func restore(data: Variant) -> ActionResult:
	if not data is Dictionary:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_storylet_state")
	if not data.get("active_id") is String or not data.get("completed") is Dictionary or not data.get("last_triggered") is Dictionary or not data.get("queued_ids") is Array:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_storylet_state")
	if not ContentValidation.number(data.get("last_any_at")) or float(data.last_any_at) < -1.0:
		return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_storylet_state")

	for map_name in ["completed", "last_triggered"]:
		var m: Dictionary = data[map_name]
		for key in m:
			var rec: Variant = m[key]
			if not key is String or key.is_empty() or not rec is Dictionary:
				return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_storylet_state")
			if not ContentValidation.number(rec.get("at")) or float(rec.at) < 0.0 or not ContentValidation.integer(rec.get("day")) or int(rec.day) < 1:
				return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_storylet_state")

	var restored_queue: Array[String] = []
	for q in data.queued_ids:
		if not q is String or q.is_empty():
			return ActionResult.failure(ActionResult.Code.INVALID_SAVE, &"invalid_storylet_state")
		restored_queue.append(q)

	active_id = str(data.active_id)
	completed = data.completed.duplicate(true)
	last_triggered = data.last_triggered.duplicate(true)
	last_any_at = float(data.last_any_at)
	queued_ids = restored_queue
	return ActionResult.success()
