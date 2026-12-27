class_name CozyMastery
extends RefCounted
## Positive-only Cozy Mastery ("نَفَس حلو") bonus helper for RecipeWorkflow.
## Zero stress, zero penalty: normal actions behave identically to before,
## and hitting optional sweet-spots grants a small bonus quality + sparkle tag.
const MAX_BONUS := 12.0
const BONUS_PER_HIT := 4.0

static func state(job: Dictionary) -> Dictionary:
	var raw: Variant = job.get("craft_mastery", {})
	if raw is Dictionary:
		return {
			"hits": maxi(0, int(raw.get("hits", 0))),
			"checks": maxi(0, int(raw.get("checks", 0))),
			"bonus": clampf(float(raw.get("bonus", 0.0)), 0.0, MAX_BONUS),
		}
	return {"hits": 0, "checks": 0, "bonus": 0.0}

static func record(job: Dictionary, sweet_spot: bool) -> Dictionary:
	var current := state(job)
	current.checks = int(current.checks) + 1
	if sweet_spot:
		current.hits = int(current.hits) + 1
		current.bonus = minf(MAX_BONUS, float(current.hits) * BONUS_PER_HIT)
	job["craft_mastery"] = current
	return current

static func bonus(job: Dictionary) -> float:
	return float(state(job).bonus)

static func achieved(job: Dictionary, recipe_id: String = "") -> bool:
	var hits := int(state(job).hits)
	var id := recipe_id if not recipe_id.is_empty() else str(job.get("recipe_id", ""))
	if id == "tea":
		return hits >= 1
	return hits >= 2

static func valid_saved(raw: Variant) -> bool:
	if raw == null:
		return true
	if not (raw is Dictionary):
		return false
	var hits: Variant = raw.get("hits", 0)
	var checks: Variant = raw.get("checks", 0)
	var b: Variant = raw.get("bonus", 0.0)
	return ContentValidation.integer(hits) and int(hits) >= 0 and ContentValidation.integer(checks) and int(checks) >= int(hits) and ContentValidation.number(b) and float(b) >= 0.0 and float(b) <= MAX_BONUS
