class_name ItemStore
extends RefCounted
signal changed(revision: int)
var _definitions: Dictionary = {}
var _state: Dictionary = {"items":{},"containers":{},"reservations":{},"consumed":{},"discarded":{},"marinations":{},"next_id":1}
var revision: int = 0
var world_clock: GameClock
var food_definitions: Dictionary={}
var equipment_definitions: Dictionary={}
var cold_active: Callable
var serving_catalog: Dictionary={}
func configure(definitions: Dictionary, containers: Dictionary) -> ActionResult:
 var result := ItemContentValidation.validate(definitions,containers)
 if not result.ok: return result
 _definitions = definitions.duplicate(true)
 _state = {"items":{},"containers":containers.duplicate(true),"reservations":{},"consumed":{},"discarded":{},"marinations":{},"next_id":1}
 revision = 0
 return ActionResult.success()
func definition(id: StringName) -> Dictionary:
 return _definitions.get(str(id),{}).duplicate(true)
func storage_load(definition_id: StringName, amount: Variant) -> int:
 if not _definitions.has(str(definition_id)):return -1
 return MaterialQuantity.storage_load(_definitions[str(definition_id)],amount)
func fit_storage(definition_id: StringName, amount: Variant, free_slots: int) -> int:
 if not _definitions.has(str(definition_id)):return 0
 return MaterialQuantity.fit_amount(_definitions[str(definition_id)],amount,free_slots)
func container_load(records: Dictionary, container_id: String) -> int:
 var total := 0
 for record in records.values():
  if record.container_id!=container_id:continue
  var load := storage_load(StringName(record.definition_id),record.quantity)
  if load<0:return -1
  total+=load
 return total
func get_item(id: StringName) -> Dictionary:
 return _state.items.get(str(id),{}).duplicate(true)
func station_record(id: StringName) -> Dictionary:
 return CookingSlots.resolve(str(id),_state.items,_definitions).duplicate(true)
func station_ids(id: StringName) -> PackedStringArray:
 var item := get_item(id)
 if item.is_empty():return PackedStringArray()
 return CookingSlots.stations(str(id),_definitions[item.definition_id])
func get_container(id: StringName) -> Dictionary:
 return _state.containers.get(str(id),{}).duplicate(true)
func items_in(container_id: StringName) -> Array[Dictionary]:
 var result: Array[Dictionary] = []
 for id in _state.items:
  if _state.items[id].container_id==str(container_id): result.append(_state.items[id].duplicate(true))
 result.sort_custom(func(a,b):return a.id<b.id)
 return result
func instances(definition_id: StringName) -> Array[Dictionary]:
 var result: Array[Dictionary] = []
 for item in _state.items.values():
  if item.definition_id==str(definition_id): result.append(item.duplicate(true))
 return result
func reserved_quantities() -> Dictionary:
 var result := {}
 for lines in _state.reservations.values():
  for line in lines:result[str(line.item_id)]=int(result.get(str(line.item_id),0))+int(line.quantity)
 return result
func ingredient_family(id: String) -> String:
 return str(_definitions.get(id,{}).get("material",{}).get("family",id))
func ingredient_matches(actual: String, required: String) -> bool:
 return IngredientLots.matches(_definitions,actual,required)
func material_instances(required: StringName) -> Array[Dictionary]:
 var result: Array[Dictionary]=[]
 for item in _state.items.values():
  if ingredient_matches(str(item.definition_id),str(required)):result.append(item.duplicate(true))
 result.sort_custom(func(a,b):
  var first: Dictionary=a.attributes.get("lot",{})
  var second: Dictionary=b.attributes.get("lot",{})
  if float(first.get("acquired_at",0))!=float(second.get("acquired_at",0)):return float(first.get("acquired_at",0))<float(second.get("acquired_at",0))
  return str(a.id)<str(b.id))
 return result
func snapshot() -> Dictionary:
 return _state.duplicate(true)
func storage_view() -> Dictionary:
 # Current storage only; UI has no use for the unbounded consumption history.
 return {"items":_state.items.duplicate(true),"containers":_state.containers.duplicate(true),"reservations":_state.reservations.duplicate(true)}
func candidate() -> ItemChangeSet:
 return ItemChangeSet.new(revision,_state)
func raw_context(state: Dictionary, item: Dictionary) -> String:
 var container: Dictionary=state.containers.get(item.container_id,{})
 var host: Dictionary=state.items.get(container.get("host_id",""),{})
 return "cold" if container.get("kind")=="cold" and host.get("container_id")==str(container.get("location_id",""))+"_world" and host.get("attributes",{}).get("enabled",true) else "ambient"
func refresh_raw_context(state: Dictionary, item: Dictionary) -> void:
 if not item.attributes.has("raw_freshness"):return
 var context:=raw_context(state,item)
 if item.attributes.raw_freshness.context!=context:
  item.attributes.raw_freshness=FoodFreshness.transition(item.attributes.raw_freshness,context,world_clock.world_minutes)
func raw_usable(item: Dictionary) -> bool:
 return IngredientLots.raw_usable(item,_definitions.get(item.get("definition_id",""),{}),world_clock.world_minutes if world_clock!=null else 0)
## Presentation deadline: next expiry or completed cold preparation. No ticking or mutation.
func next_raw_expiry(location_id: StringName) -> float:
 var next:=INF
 var now:=world_clock.world_minutes
 for item in _state.items.values():
  if not item.attributes.has("raw_freshness"):continue
  var container: Dictionary=_state.containers[item.container_id]
  if container.kind!="cold" or container.location_id!=str(location_id):continue
  var age: Dictionary=item.attributes.raw_freshness
  var deadline:=float(age.at)+(float(_definitions[item.definition_id].raw_expiry_minutes)-float(age.exposure))/float(FoodFreshness.RATES[age.context])
  if deadline>now:next=minf(next,deadline)
  if deadline>now and age.context=="cold" and not LiverPreparation.ready(item,now,_definitions):
   next=minf(next,now+maxf(0.001,float(LiverPreparation.profile(_definitions).cold_minutes)-LiverPreparation.cold_minutes(item,now)))
 return next
func prepare_moves(moves: Array[Dictionary]) -> ActionResult:
 var change := candidate()
 for move in moves:
  var id := str(move.get("item_id",""))
  if not change.state.items.has(id): return _fail("missing_item")
  var item: Dictionary = change.state.items[id]
  if item.container_id!=str(move.get("from_container","")) or not ContentValidation.integer(move.get("quantity")) or int(move.quantity)!=int(item.quantity): return _fail("invalid_item_move")
  var destination := str(move.get("to_container",""))
  if change.state.containers.get(item.container_id,{}).get("kind")=="reheat" or change.state.containers.get(destination,{}).get("kind")=="reheat":return _fail("equipment_busy")
  if change.state.containers.get(item.container_id,{}).get("kind")=="cookware" or change.state.containers.get(destination,{}).get("kind")=="cookware":return _fail("equipment_busy")
  if item.kind=="batch" and item.attributes.has("cookware_id"):return _fail("equipment_busy")
  if item.attributes.has("freshness"):
   var container: Dictionary=change.state.containers.get(destination,{})
   var context := "cold" if container.get("kind")=="cold" and cold_active.is_valid() and cold_active.call(StringName(str(container.host_id))) else "ambient"
   PreparedTemperature.checkpoint(item.attributes,world_clock.world_minutes)
   item.attributes.freshness=FoodFreshness.transition(item.attributes.freshness,context,world_clock.world_minutes)
  item.container_id = destination
  refresh_raw_context(change.state,item)
 return _prepared(change)
func prepare_grants(grants: Array[Dictionary]) -> ActionResult:
 var change := candidate()
 var granted_ids: Array[String]=[]
 for grant in grants:
  var definition_id := str(grant.get("definition_id",""))
  if not _definitions.has(definition_id): return _fail("unknown_item")
  var id := str(grant.get("id","item_%d" % int(change.state.next_id)))
  if id.contains(CookingSlots.SEPARATOR):return _fail("invalid_item_id")
  if change.state.items.has(id): return _fail("duplicate_item")
  granted_ids.append(id)
  change.state.next_id = int(change.state.next_id)+1
  change.state.items[id] = {"id":id,"definition_id":definition_id,"kind":_definitions[definition_id].kind,"quantity":grant.get("quantity",0),"container_id":str(grant.get("container_id","")),"attributes":grant.get("attributes",{}).duplicate(true)}
  if _definitions[definition_id].has("material"):
   var attributes: Dictionary=change.state.items[id].attributes
   if attributes.has("lot") or attributes.has("marination"):return _fail("ingredient_lot_already_stamped")
   var acquisition: Variant=attributes.get("acquisition",{})
   if not acquisition is Dictionary:return _fail("invalid_ingredient_acquisition")
   if acquisition.has("cost_minor") and not ContentValidation.integer(acquisition.cost_minor):return _fail("invalid_ingredient_cost")
   var lot := IngredientLots.stamp(_definitions[definition_id],id,world_clock.world_minutes if world_clock!=null else 0,int(acquisition.get("cost_minor",0)))
   for key in ["cost_units","cost_known","source_kind","source_ref"]:
    if acquisition.has(key):lot[key]=acquisition[key]
   attributes.erase("acquisition")
   attributes["lot"]=lot
   if _definitions[definition_id].has("raw_expiry_minutes"):
    if attributes.has("raw_freshness"):return _fail("invalid_ingredient_lot_raw_freshness")
    attributes["raw_freshness"]=FoodFreshness.begin(float(lot.acquired_at),raw_context(change.state,change.state.items[id]))
  if _definitions[definition_id].get("surface",false) or _definitions[definition_id].get("gathering_surface",false):
   var owner: Dictionary=change.state.containers.get(str(grant.get("container_id","")),{})
   var slot_id := id+":top"
   change.state.containers[slot_id]={"id":slot_id,"location_id":owner.get("location_id",""),"kind":"surface","capacity":1,"allowed_tags":["prepared","batch","ingredient"],"host_id":id}
  var container_spec: Dictionary=_definitions[definition_id].get("container",{})
  if not container_spec.is_empty():
   var owner: Dictionary=change.state.containers.get(str(grant.get("container_id","")),{})
   var container_id := id+":"+str(container_spec.kind)
   change.state.containers[container_id]={"id":container_id,"location_id":owner.get("location_id",""),"kind":container_spec.kind,"capacity":container_spec.capacity,"allowed_tags":container_spec.allowed_tags.duplicate(),"host_id":id}
 var result := _prepared(change)
 if result.ok:result.details["granted_ids"]=granted_ids
 return result
func validate_change(change: ItemChangeSet) -> ActionResult:
 if change==null or change.revision!=revision:return _fail("stale_item_change")
 var valid := _validate_state(change.state)
 if not valid.ok:return valid
 if not change.state.get("marinations",{}).is_empty() or not _state.get("marinations",{}).is_empty():
  var prepared:=LiverPreparation.validate_transition(_state,change.state,world_clock.world_minutes)
  if not prepared.ok:return prepared
 for id in _state.items:
  if not str(_state.items[id].attributes.get("temperature",{}).get("active","")).is_empty() and not change.state.items.has(id):return _fail("equipment_busy")
 for id in change.state.items:
  if not _state.items.has(id) and not str(change.state.items[id].attributes.get("temperature",{}).get("active","")).is_empty():return _fail("invalid_food_freshness")
  if _state.items.has(id) and LiverPreparation.marker(_state.items[id])!=LiverPreparation.marker(change.state.items[id]):return _fail("invalid_liver_preparation")
  if _state.items.has(id) and _state.items[id].attributes.has("lot"):
   if not IngredientLots._same_lot(_state.items[id].attributes.lot,change.state.items[id].attributes.get("lot",{})):return _fail("immutable_ingredient_lot")
  if _state.items.has(id) and _state.items[id].attributes.has("raw_freshness"):
   var before_raw: Dictionary=_state.items[id].attributes.raw_freshness
   var after_raw: Dictionary=change.state.items[id].attributes.raw_freshness
   if not is_equal_approx(FoodFreshness.exposure(before_raw,world_clock.world_minutes),FoodFreshness.exposure(after_raw,world_clock.world_minutes)):return _fail("invalid_ingredient_lot_raw_freshness")
  if _state.items.has(id) and _state.items[id].attributes.has("freshness"):
   var before: Dictionary=_state.items[id].attributes
   var after: Dictionary=change.state.items[id].attributes
   if not after.has("freshness") or after.get("prepared_at")!=before.get("prepared_at") or after.get("initial_quality")!=before.get("initial_quality"):return _fail("immutable_food_origin")
   if not is_equal_approx(FoodFreshness.exposure(before.freshness,world_clock.world_minutes),FoodFreshness.exposure(after.freshness,world_clock.world_minutes)):return _fail("food_rejuvenation")
   if not PreparedTemperature.transition_valid(_state.items[id],change.state.items[id],world_clock.world_minutes):return _fail("food_rejuvenation")
   if before.has("temperature") and str(before.temperature.active).is_empty() and not str(after.temperature.active).is_empty() and not FoodFreshness.view(before,world_clock.world_minutes,food_definitions).sellable:return _fail("food_unservable")
   if before.has("holding")!=after.has("holding"):return _fail("immutable_holding_origin")
   if before.has("holding"):
    var old_heat:=HoldingHeat.view(before.holding,world_clock.world_minutes)
    var new_heat:=HoldingHeat.view(after.holding,world_clock.world_minutes)
    if before.holding.profile!=after.holding.profile or not is_equal_approx(float(old_heat.damage),float(new_heat.damage)) or not is_equal_approx(float(old_heat.warmth),float(new_heat.warmth)):return _fail("food_rejuvenation")
 return ActionResult.success()
func commit(change: ItemChangeSet, notify: bool = true) -> ActionResult:
 if change==null or change.revision!=revision: return _fail("stale_item_change")
 var result := validate_change(change)
 if not result.ok: return result
 _state = change.state.duplicate(true)
 revision += 1
 if notify: changed.emit(revision)
 return ActionResult.success()
func restore(data: Dictionary) -> ActionResult:
 var result := _validate_state(data)
 if not result.ok: return result
 _state = data.duplicate(true)
 if not _state.has("consumed"):_state["consumed"]={}
 if not _state.has("discarded"):_state["discarded"]={}
 if not _state.has("marinations"):_state["marinations"]={}
 revision += 1
 return ActionResult.success()
func _prepared(change: ItemChangeSet) -> ActionResult:
 var result := validate_change(change)
 return ActionResult.success({"change":change}) if result.ok else result
func is_bake_station(data: Dictionary, endpoint: String) -> bool:
 var host:=CookingSlots.resolve(endpoint,data.items,_definitions)
 if host.is_empty():return false
 var definition: Dictionary=_definitions.get(host.get("definition_id",""),{})
 var spec: Dictionary=equipment_definitions.get(host.get("definition_id",""),{})
 if not "bake" in spec.get("capabilities",[]):return false
 return CookingSlots.capability(endpoint,definition)=="bake" if definition.has("cooking_slots") else endpoint==str(host.id)
func station_reheat_mode(id: StringName) -> String:
 return reheat_mode(_state,str(id))
func reheat_mode(data: Dictionary, endpoint: String) -> String:
 if is_bake_station(data,endpoint):return "oven"
 var host:=CookingSlots.resolve(endpoint,data.items,_definitions)
 if host.is_empty() or endpoint!=str(host.id):return ""
 var spec: Dictionary=equipment_definitions.get(host.get("definition_id",""),{})
 return "microwave" if "reheat" in spec.get("capabilities",[]) else ""
func valid_reheat_devices(data: Dictionary, attributes: Dictionary) -> bool:
 if not attributes.has("temperature"):return true
 var state: Dictionary=attributes.temperature
 if state.cycles.is_empty() and str(state.active).is_empty():return true
 if not PreparedTemperature.eligible(attributes,food_definitions):return false
 if not str(state.active).is_empty() and reheat_mode(data,str(state.active))!=str(state.get("mode","oven")):return false
 for cycle in state.cycles:
  if reheat_mode(data,str(cycle.device))!=str(cycle.get("mode","oven")):return false
 return true
func _validate_state(data: Dictionary) -> ActionResult:
 if not data.get("items") is Dictionary or not data.get("containers") is Dictionary or not data.get("reservations") is Dictionary or not ContentValidation.integer(data.get("next_id")) or data.next_id<1: return _fail("invalid_items")
 var result := ItemContentValidation.validate(_definitions,data.containers)
 if not result.ok: return result
 var used: Dictionary = {}
 for id in data.items:
  var item: Variant = data.items[id]
  if str(id).contains(CookingSlots.SEPARATOR):return _fail("invalid_item_id")
  if not item is Dictionary or item.get("id")!=id or not _definitions.has(str(item.get("definition_id",""))) or not ContentValidation.integer(item.get("quantity")) or item.quantity<1 or not item.get("attributes") is Dictionary: return _fail("invalid_item")
  if str(id).begins_with("food_") or str(id).begins_with("item_"):
   var suffix := str(id).substr(str(id).find("_")+1)
   if not suffix.is_valid_int() or int(suffix)<1 or int(suffix)>=int(data.next_id):return _fail("invalid_item_counter")
  if item.attributes.has("material_quality") and not ContentValidation.bounded(item.attributes.material_quality,0,1):return _fail("invalid_material_quality")
  if item.attributes.has("freshness") and (not ContentValidation.bounded(item.attributes.get("initial_quality"),0,100) or not ContentValidation.number(item.attributes.get("prepared_at"))):return _fail("invalid_food_origin")
  if item.attributes.has("freshness") and not FoodFreshness.valid(item.attributes.freshness,float(item.attributes.get("prepared_at",-1)),world_clock.world_minutes if world_clock!=null else INF):return _fail("invalid_food_freshness")
  if item.attributes.has("holding") and (item.get("kind")!="batch" or not item.attributes.has("freshness") or not HoldingHeat.valid(item.attributes.holding,float(item.attributes.get("prepared_at",-1)),world_clock.world_minutes if world_clock!=null else INF)):return _fail("invalid_holding_state")
  if item.get("kind")=="prepared" and not item.attributes.has("freshness"):return _fail("missing_food_freshness")
  if item.attributes.has("temperature") and (item.get("kind")!="prepared" or not PreparedTemperature.valid(item.attributes,world_clock.world_minutes if world_clock!=null else INF) or not valid_reheat_devices(data,item.attributes)):return _fail("invalid_food_freshness")
  var definition: Dictionary = _definitions[item.definition_id]
  if item.get("kind")!=definition.kind or (definition.kind!="ingredient" and int(item.quantity)!=1) or not data.containers.has(str(item.get("container_id",""))): return _fail("invalid_item_owner")
  var container: Dictionary = data.containers[item.container_id]
  if item.attributes.has("temperature"):
   var active: String=item.attributes.temperature.active
   var context:=raw_context(data,item)
   if item.attributes.freshness.context!=context:return _fail("invalid_food_freshness")
   if not active.is_empty() and (not PreparedTemperature.eligible(item.attributes,food_definitions) or item.container_id!=PreparedTemperature.slot(active) or container.kind!="reheat"):return _fail("invalid_food_freshness")
   if active.is_empty() and container.kind=="reheat":return _fail("invalid_food_freshness")
  elif container.kind=="reheat":return _fail("invalid_food_freshness")
  if not str(item.kind) in container.allowed_tags: return _fail("incompatible_container")
  if container.kind in ["retail_shelf","retail_cooler"] and (definition.get("retail_display")!=container.kind or item.attributes.get("personal_use",false)):return _fail("incompatible_container")
  if definition.kind=="ingredient" and definition.get("required_storage") in ["dry","cold"] and container.kind in ["dry","cold"] and definition.required_storage!=container.kind:return _fail("incompatible_ingredient_storage")
  var lot_result := IngredientLots.validate(item,_definitions,world_clock.world_minutes if world_clock!=null else INF)
  if not lot_result.ok:return lot_result
  if item.attributes.has("raw_freshness") and item.attributes.raw_freshness.context!=raw_context(data,item):return _fail("invalid_ingredient_lot_raw_freshness")
  var load := storage_load(StringName(item.definition_id),item.quantity)
  if load<0:return _fail("invalid_item_quantity")
  used[item.container_id] = int(used.get(item.container_id,0))+load
  if int(used[item.container_id])>int(container.capacity): return _fail("container_full")
 # A retail display is a real hosted container, never an independent stock pool.
 for id in data.items:
  var owner: Dictionary=data.items[id]
  var spec: Dictionary=_definitions[owner.definition_id].get("container",{})
  if spec.get("kind") in ["retail_shelf","retail_cooler"]:
   var hosted: Dictionary=data.containers.get(str(id)+":"+str(spec.kind),{})
   if hosted.get("kind")!=spec.kind or hosted.get("host_id")!=id:return _fail("invalid_retail_display")
 for slot in data.containers.values():
  var host_item: Dictionary=data.items.get(slot.get("host_id",""),{})
  var host_spec: Dictionary=_definitions.get(host_item.get("definition_id",""),{}).get("container",{})
  if host_spec.get("kind") in ["retail_shelf","retail_cooler"] and slot.id!=str(slot.host_id)+":"+str(host_spec.kind):return _fail("invalid_retail_display")
  if slot.kind in ["retail_shelf","retail_cooler"]:
   var owner: Dictionary=data.items.get(slot.host_id,{})
   var display: Dictionary=_definitions.get(owner.get("definition_id",""),{}).get("container",{})
   if display.get("kind")!=slot.kind or slot.id!=str(slot.host_id)+":"+str(slot.kind) or slot.capacity!=display.get("capacity") or slot.allowed_tags!=display.get("allowed_tags"):return _fail("invalid_retail_display")
   if owner.get("container_id")=="kiosk_world" and slot.location_id!="kiosk":return _fail("invalid_retail_display")
   if int(used.get(slot.id,0))>0 and owner.get("container_id")!="kiosk_world":return _fail("invalid_retail_display")
  if slot.kind=="reheat":
   var endpoint: String=str(slot.id).trim_suffix(":reheat")
   var host:=CookingSlots.resolve(endpoint,data.items,_definitions)
   var spec: Dictionary=equipment_definitions.get(host.get("definition_id",""),{})
   if host.is_empty() or slot.id!=PreparedTemperature.slot(endpoint) or slot.host_id!=CookingSlots.parent_id(endpoint) or slot.capacity!=1 or slot.allowed_tags!=["prepared"] or int(used.get(slot.id,0))!=1:return _fail("invalid_appliance_slot")
   if reheat_mode(data,endpoint).is_empty():return _fail("invalid_appliance_slot")
   if host.container_id!=slot.location_id+"_world" or not host.attributes.get("enabled",spec.get("enabled_by_default",true)) or int(used.get(endpoint+":batch",0))>0:return _fail("invalid_appliance_slot")
  if slot.kind!="appliance" or not str(slot.id).contains(CookingSlots.SEPARATOR):continue
  var endpoint: String=str(slot.id).trim_suffix(":batch")
  var host := CookingSlots.resolve(endpoint,data.items,_definitions)
  if host.is_empty() or slot.host_id!=CookingSlots.parent_id(endpoint) or not str(slot.id).ends_with(":batch") or slot.capacity!=1 or slot.allowed_tags!=["batch"]:return _fail("invalid_appliance_slot")
  if int(used.get(slot.id,0))>0 and host.container_id!=slot.location_id+"_world":return _fail("invalid_appliance_slot")
 var cookware := CookwareBinding.validate_slots(_definitions,data,used)
 if not cookware.ok:return cookware
 var reserved: Dictionary = {}
 if not data.get("discarded") is Dictionary:return _fail("invalid_discard_history")
 for id in data.discarded:
  var receipt: Variant=data.discarded[id]
  if receipt is Dictionary and receipt.get("reason")=="raw_expired":
   var raw_item: Variant=receipt.get("item")
   if not raw_item is Dictionary or not raw_item.get("attributes") is Dictionary or raw_item.get("id")!=id or data.items.has(id) or data.get("consumed",{}).has(id) or not ContentValidation.bounded(receipt.get("at"),0,world_clock.world_minutes):return _fail("invalid_discard")
   var raw_definition: Dictionary=_definitions.get(raw_item.get("definition_id",""),{})
   if raw_item.get("kind")!="ingredient" or not raw_definition.has("raw_expiry_minutes") or not MaterialQuantity.valid_amount(raw_item.get("quantity")) or not raw_item.get("container_id") is String:return _fail("invalid_discard")
   var raw_valid:=IngredientLots.validate(raw_item,_definitions,float(receipt.at))
   if not raw_valid.ok:return raw_valid
   if IngredientLots.raw_usable(raw_item,raw_definition,float(receipt.at)):return _fail("invalid_discard_freshness")
   continue
  if not receipt is Dictionary or not receipt.get("item") is Dictionary or not receipt.get("item",{}).get("attributes") is Dictionary or receipt.item.get("id")!=id or data.items.has(id) or data.get("consumed",{}).has(id) or receipt.item.get("container_id")!="player_hand" or not receipt.item.get("kind") in ["prepared","ingredient"] or receipt.item.get("quantity")!=1 or not ContentValidation.bounded(receipt.get("at"),0,world_clock.world_minutes):return _fail("invalid_discard")
  if not _definitions.has(str(receipt.item.get("definition_id",""))) or _definitions[str(receipt.item.definition_id)].kind!=receipt.item.kind:return _fail("invalid_removed_definition")
  var raw: Dictionary=receipt.item.attributes
  if not ContentValidation.bounded(raw.get("initial_quality"),0,100) or not ContentValidation.number(raw.get("prepared_at")) or not FoodFreshness.valid(raw.get("freshness"),float(raw.prepared_at),float(receipt.at)):return _fail("invalid_discard_freshness")
  if not PreparedTemperature.valid(raw,float(receipt.at)) or not valid_reheat_devices(data,raw) or not str(raw.get("temperature",{}).get("active","")).is_empty():return _fail("invalid_discard_freshness")
 if not data.get("consumed",{}) is Dictionary:return _fail("invalid_consumption_history")
 for id in data.get("consumed",{}):
  var receipt: Variant=data.consumed[id]
  if not receipt is Dictionary or not receipt.get("item") is Dictionary or receipt.item.get("id")!=id or data.items.has(id) or receipt.item.get("container_id")!="player_hand" or receipt.item.get("kind")!="prepared" or receipt.item.get("quantity")!=1 or not receipt.item.get("attributes") is Dictionary or not ContentValidation.number(receipt.get("at")) or receipt.at<0:return _fail("invalid_consumption_receipt")
  if not _definitions.has(str(receipt.item.get("definition_id",""))) or _definitions[str(receipt.item.definition_id)].kind!=receipt.item.kind:return _fail("invalid_removed_definition")
  var raw: Dictionary=receipt.item.attributes
  if not ContentValidation.bounded(raw.get("initial_quality"),0,100) or not ContentValidation.number(raw.get("prepared_at")) or not FoodFreshness.valid(raw.get("freshness"),float(raw.prepared_at),float(receipt.at)):return _fail("invalid_consumed_freshness")
  if not PreparedTemperature.valid(raw,float(receipt.at)) or not valid_reheat_devices(data,raw) or not str(raw.get("temperature",{}).get("active","")).is_empty():return _fail("invalid_consumed_freshness")
  var suffix := str(id).trim_prefix("food_")
  if not str(id).begins_with("food_") or not suffix.is_valid_int() or int(suffix)<1 or int(suffix)>=int(data.next_id):return _fail("invalid_consumption_id")
 for job_id in data.reservations:
  if not data.reservations[job_id] is Array: return _fail("invalid_reservation")
  for line in data.reservations[job_id]:
   if not line is Dictionary or not data.items.has(str(line.get("item_id",""))) or not ContentValidation.integer(line.get("quantity")) or line.quantity<1: return _fail("invalid_reservation")
   var id := str(line.item_id)
   var actual := str(data.items[id].definition_id)
   if line.get("definition_id")!=actual or not IngredientLots.matches(_definitions,actual,str(line.get("requirement_id",actual))):return _fail("invalid_reservation_material")
   reserved[id] = int(reserved.get(id,0))+int(line.quantity)
   if reserved[id]>data.items[id].quantity: return _fail("over_reserved_item")
 return LiverPreparation.validate_receipts(data,_definitions,world_clock.world_minutes if world_clock!=null else INF)
func _fail(key: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.INVALID_CONTENT,StringName(key))
