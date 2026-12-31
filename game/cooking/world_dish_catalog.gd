class_name WorldDishCatalog
extends RefCounted
## Regional & Mediterranean dish catalog + lightweight sidecar unlock persistence.
## Keeps SaveCodec schema 4/revision 30 untouched while enabling:
## 1) Front-and-center spotlight ordering (universally appealing dishes first,
##    kebda/sausage preserved under "classic_local" rather than front-promoted).
## 2) Unlockable hidden gems from Egypt, Levant, North Africa & Mediterranean.
## 3) Unified 3-verb tactile cooking mapping ("pour", "rhythm", "timing").

const CATALOG_PATH := "res://content/world_dishes.json"
const DEFAULT_SAVE_PATH := "user://world_dish_unlocks.json"

var _regions: Array[Dictionary] = []
var _verbs: Dictionary = {}
var _dishes: Array[Dictionary] = []
var _dish_by_id: Dictionary = {}
var _unlocked_ids: Dictionary = {}
var _mastery_stars: int = 0
var _save_path: String = DEFAULT_SAVE_PATH


func _init(save_path: String = DEFAULT_SAVE_PATH) -> void:
	_save_path = save_path
	_load_catalog()
	load_unlocks()


func _load_catalog() -> void:
	_regions.clear()
	_verbs.clear()
	_dishes.clear()
	_dish_by_id.clear()
	if not FileAccess.file_exists(CATALOG_PATH):
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if not (raw is Dictionary):
		return
	for r in raw.get("regions", []):
		if r is Dictionary:
			_regions.append(r)
	var verbs_raw: Variant = raw.get("verbs", {})
	if verbs_raw is Dictionary:
		_verbs = verbs_raw
	for d in raw.get("dishes", []):
		if d is Dictionary and d.has("id"):
			var entry: Dictionary = d.duplicate(true)
			_dishes.append(entry)
			_dish_by_id[str(entry.id)] = entry
			if bool(entry.get("starter_unlocked", false)):
				_unlocked_ids[str(entry.id)] = true


func set_save_path(path: String) -> void:
	_save_path = path


func load_unlocks() -> void:
	# Always preserve starter dishes
	for d in _dishes:
		if bool(d.get("starter_unlocked", false)):
			_unlocked_ids[str(d.id)] = true
	if _save_path.is_empty() or not FileAccess.file_exists(_save_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save_path))
	if not (parsed is Dictionary):
		return
	for id_val in parsed.get("unlocked", []):
		var id_s := str(id_val)
		if _dish_by_id.has(id_s):
			_unlocked_ids[id_s] = true
	_mastery_stars = maxi(0, int(parsed.get("mastery_stars", 0)))


func save_unlocks() -> bool:
	if _save_path.is_empty():
		return false
	var list: Array[String] = []
	for k in _unlocked_ids.keys():
		if bool(_unlocked_ids[k]):
			list.append(str(k))
	list.sort()
	var payload := {
		"version": 1,
		"unlocked": list,
		"mastery_stars": _mastery_stars,
	}
	var f := FileAccess.open(_save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true


func regions() -> Array[Dictionary]:
	return _regions.duplicate(true)


func verb_info(verb_id: String) -> Dictionary:
	return _verbs.get(verb_id, {}).duplicate(true)


func dish(dish_id: String) -> Dictionary:
	return _dish_by_id.get(dish_id, {}).duplicate(true)


func is_unlocked(dish_id: String) -> bool:
	return bool(_unlocked_ids.get(dish_id, false))


func mastery_stars() -> int:
	return _mastery_stars


func add_mastery_star(amount: int = 1) -> int:
	_mastery_stars = maxi(0, _mastery_stars + maxi(0, amount))
	save_unlocks()
	return _mastery_stars


func can_unlock(dish_id: String, player_egp: float = 9999.0) -> Dictionary:
	var d := dish(dish_id)
	if d.is_empty():
		return {"ok": false, "reason": "unknown_dish"}
	if is_unlocked(dish_id):
		return {"ok": false, "reason": "already_unlocked"}
	var req_stars := int(d.get("unlock_stars", 0))
	var req_egp := float(d.get("unlock_cost_egp", 0))
	if _mastery_stars < req_stars:
		return {"ok": false, "reason": "needs_stars", "required_stars": req_stars, "current_stars": _mastery_stars}
	if player_egp < req_egp:
		return {"ok": false, "reason": "needs_egp", "required_egp": req_egp}
	return {"ok": true, "cost_egp": req_egp, "required_stars": req_stars}


func unlock_dish(dish_id: String, player_egp: float = 9999.0) -> Dictionary:
	var check := can_unlock(dish_id, player_egp)
	if not bool(check.get("ok", false)):
		return check
	_unlocked_ids[dish_id] = true
	save_unlocks()
	return {"ok": true, "dish_id": dish_id, "cost_egp": float(check.get("cost_egp", 0.0))}


func dishes_sorted(filter_region: String = "all", include_classic_local: bool = true, active_order_food_ids: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for d in _dishes:
		if filter_region != "all" and filter_region != "classic_local" and str(d.get("region", "")) != filter_region:
			continue
		if filter_region == "classic_local" and str(d.get("spotlight", "")) != "classic_local":
			continue
		if not include_classic_local and str(d.get("spotlight", "")) == "classic_local":
			continue
		var item: Dictionary = d.duplicate(true)
		var cid := str(item.get("canonical_food_id", item.get("id", "")))
		item["is_ordered"] = cid in active_order_food_ids or str(item.get("id", "")) in active_order_food_ids
		item["unlocked"] = is_unlocked(str(item.get("id", "")))
		result.append(item)

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		# 1. Active customer orders always come first (Order-First!)
		var ao := bool(a.get("is_ordered", false))
		var bo := bool(b.get("is_ordered", false))
		if ao != bo:
			return ao
		# 2. Unlocked dishes before locked dishes
		var au := bool(a.get("unlocked", false))
		var bu := bool(b.get("unlocked", false))
		if au != bu:
			return au
		# 3. Spotlight priority (hero & world_gem well ahead of classic_local kebda/sausage)
		var ap := int(a.get("spotlight_priority", 50))
		var bp := int(b.get("spotlight_priority", 50))
		if ap != bp:
			return ap < bp
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return result


static func localized_name(dish_entry: Dictionary, arabic: bool) -> String:
	return str(dish_entry.get("name_ar", dish_entry.get("name_en", ""))) if arabic else str(dish_entry.get("name_en", ""))


static func localized_tagline(dish_entry: Dictionary, arabic: bool) -> String:
	return str(dish_entry.get("tagline_ar", dish_entry.get("tagline_en", ""))) if arabic else str(dish_entry.get("tagline_en", ""))


static func is_arabic() -> bool:
	if LocaleService.current != null:
		return str(LocaleService.current.locale).begins_with("ar")
	return false
