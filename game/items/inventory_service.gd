class_name InventoryService
extends RefCounted
var items: ItemStore
var _aliases: Dictionary
func _init(store: ItemStore, aliases: Dictionary) -> void:
 items = store
 _aliases = aliases.duplicate(true)
func stock_count(location_id: StringName, ingredient_id: StringName) -> int:
 var total := 0
 var definition_id := str(_aliases.get(str(ingredient_id),str(ingredient_id)))
 for item in material_instances(StringName(definition_id)):
  var container := items.get_container(StringName(item.container_id))
  if container.get("location_id")==str(location_id) and container.get("kind") in ["dry","cold"] and items.raw_usable(item) and LiverPreparation.marker(item).is_empty(): total += int(item.quantity)
 var reserved := items.reserved_quantities()
 for id in reserved:
  var item := items.get_item(StringName(id))
  var container := items.get_container(StringName(item.container_id))
  if _matches(str(item.definition_id),definition_id) and container.location_id==str(location_id) and container.kind in ["dry","cold"] and items.raw_usable(item) and LiverPreparation.marker(item).is_empty():total-=int(reserved[id])
 return total
func held_id() -> StringName:
 var held := items.items_in(&"player_hand")
 return StringName(held[0].id) if not held.is_empty() else &""
func prepared_item(id: StringName) -> PreparedItem:
 var item := items.get_item(id)
 if item.get("kind")!="prepared": return null
 return PreparedItem.from_dict(item.attributes)
func consume_held(expected_id: StringName, notify: bool = true) -> ActionResult:
 if expected_id.is_empty() or held_id()!=expected_id: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"empty_hands")
 var change := items.candidate()
 change.state.items.erase(str(expected_id))
 return items.commit(change,notify)
func debit_legacy(ingredient_id: StringName, quantity: int) -> ActionResult:
 var definition_id := str(_aliases.get(str(ingredient_id),str(ingredient_id)))
 var change := items.candidate()
 var remaining := quantity
 var reserved:=items.reserved_quantities()
 for item in material_instances(StringName(definition_id)):
  var container := items.get_container(StringName(item.container_id))
  if container.location_id!="kiosk" or not container.kind in ["dry","cold"] or not items.raw_usable(item) or not LiverPreparation.marker(item).is_empty(): continue
  if item.attributes.has("raw_freshness") and not _usable_storage(container,&"kiosk","cold"):continue
  var taken := mini(remaining,int(item.quantity)-int(reserved.get(item.id,0)))
  change.state.items[item.id].quantity -= taken
  remaining -= taken
  if change.state.items[item.id].quantity==0: change.state.items.erase(item.id)
  if remaining==0: break
 if remaining!=0 or quantity<0: return ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"out_of_stock")
 return items.commit(change)
func restock_legacy(stock: Dictionary, source: String="grant") -> ActionResult:
 var grants: Array[Dictionary] = []
 var state := items.snapshot()
 var loads: Dictionary={}
 var containers: Array=state.containers.keys()
 containers.sort()
 for id in stock:
  if not ContentValidation.integer(stock[id]) or stock[id]<0: return ContentValidation.fail("stock")
  if stock[id]==0:continue
  var definition_id:=StringName(str(_aliases.get(id,id)))
  var definition:=items.definition(definition_id)
  if definition.get("kind")!="ingredient":return ContentValidation.fail("stock.definition")
  var remaining:=int(stock[id])
  for container_id in containers:
   var container: Dictionary=state.containers[container_id]
   if not _usable_storage(container,&"kiosk",str(definition.get("required_storage","dry"))):continue
   var used:=int(loads.get(container_id,items.container_load(state.items,str(container_id))))
   var fitted:=items.fit_storage(definition_id,remaining,maxi(0,int(container.capacity)-used))
   if fitted<=0:continue
   grants.append({"definition_id":str(definition_id),"quantity":fitted,"container_id":str(container_id),"attributes":{"acquisition":{"source_kind":source,"cost_known":source=="starter"}}})
   loads[container_id]=used+items.storage_load(definition_id,fitted)
   remaining-=fitted
   if remaining==0:break
  if remaining>0:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"container_full",{"definition_id":str(definition_id),"missing":remaining})
 if grants.is_empty(): return ActionResult.success()
 var result := items.prepare_grants(grants)
 return items.commit(result.details.change) if result.ok else result
func receive_prepared(item: PreparedItem) -> ActionResult:
 if not held_id().is_empty(): return ActionResult.failure(ActionResult.Code.HANDS_BUSY,&"hands_busy")
 var result := items.prepare_grants([{"id":str(item.id),"definition_id":"prepared_food","quantity":1,"container_id":"player_hand","attributes":item.snapshot()}])
 return items.commit(result.details.change) if result.ok else result
func next_food_id() -> StringName:
 return StringName("food_%d" % int(items.snapshot().next_id))
func restore_legacy(stock: Dictionary, held: PreparedItem, next_id: int) -> ActionResult:
 var change := items.candidate()
 for id in change.state.items.keys():
  var item: Dictionary = change.state.items[id]
  if item.kind=="prepared" or item.definition_id in _aliases.values(): change.state.items.erase(id)
 change.state.next_id = maxi(int(change.state.next_id),next_id)
 var result := items.commit(change,false)
 if not result.ok: return result
 result = restock_legacy(stock)
 if not result.ok: return result
 return receive_prepared(held) if held!=null else ActionResult.success()

var player_pose: ActorPose
var spaces: SpaceService
func put_down(surface_slot_id: StringName) -> ActionResult:
 var held := held_id()
 if held.is_empty(): return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"empty_hands")
 var available := _surface_available(surface_slot_id)
 if not available.ok: return available
 var result := items.prepare_moves([{"item_id":str(held),"quantity":1,"from_container":"player_hand","to_container":str(surface_slot_id)}])
 return items.commit(result.details.change) if result.ok else result
func pick_up(surface_slot_id: StringName) -> ActionResult:
 if not held_id().is_empty(): return ActionResult.failure(ActionResult.Code.HANDS_BUSY,&"hands_busy")
 var reach := _surface_reachable(surface_slot_id)
 if not reach.ok: return reach
 var food := items.items_in(surface_slot_id)
 if food.is_empty(): return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"empty_surface")
 var result := items.prepare_moves([{"item_id":food[0].id,"quantity":1,"from_container":str(surface_slot_id),"to_container":"player_hand"}])
 return items.commit(result.details.change) if result.ok else result
func _surface_available(id: StringName) -> ActionResult:
 var reach := _surface_reachable(id)
 if not reach.ok: return reach
 var container := items.get_container(id)
 if container.get("kind")!="surface" or spaces==null: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_surface")
 var host := spaces.placement(StringName(container.host_id))
 if equipment!=null and equipment.is_busy(StringName(container.host_id)):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"equipment_busy")
 if host.is_empty(): return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_surface")
 if not CookwareBinding.mounted(items,StringName(container.host_id)).is_empty():return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"surface_busy")
 for record in spaces.snapshot().placements.values():
  if record.host_id==container.host_id: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"surface_busy")
 return ActionResult.success()

func _surface_reachable(id: StringName) -> ActionResult:
 var container := items.get_container(id)
 if container.get("kind")!="surface" or spaces==null or player_pose==null: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_surface")
 var host := spaces.placement(StringName(container.host_id))
 if host.is_empty() or host.location_id!=str(player_pose.location_id) or spaces.ground(StringName(container.host_id)).distance_to(player_pose.ground)>1.6: return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_surface")
 return ActionResult.success()

var equipment: EquipmentService
func available(location_id: StringName, requirements: Array[Dictionary], commercial: bool=false) -> ActionResult:
 var remaining: Dictionary={}
 var sources: Array[Dictionary]=[]
 var reserved := items.reserved_quantities()
 for requirement_index in range(requirements.size()):
  var requirement: Dictionary=requirements[requirement_index]
  var definition_id := str(requirement.get("definition_id",""))
  if not ContentValidation.integer(requirement.get("quantity")) or requirement.quantity<1 or items.definition(StringName(definition_id)).is_empty():return ContentValidation.fail("inventory.requirement")
  var needed := int(requirement.quantity)
  for item in material_instances(StringName(definition_id)):
   if commercial and item.attributes.get("personal_use",false):continue
   if requirement.has("item_id") and requirement.item_id!=item.id:continue
   if requirement.has("grade") and item.attributes.get("lot",{}).get("grade")!=requirement.grade:continue
   if not items.raw_usable(item) or not LiverPreparation.matches(item,requirement) or not LiverPreparation.ready(item,items.world_clock.world_minutes,items._definitions):continue
   if item.attributes.has("freshness") and not FoodFreshness.view(item.attributes,items.world_clock.world_minutes,items.food_definitions).sellable:continue
   var container := items.get_container(StringName(item.container_id))
   if not _usable_storage(container,location_id,str(requirement.get("required_storage",items.definition(StringName(definition_id)).get("required_storage","dry")))):continue
   var used := int(reserved.get(item.id,0))+int(remaining.get(item.id,0))
   var quantity := mini(needed,maxi(0,int(item.quantity)-used))
   if quantity<=0:continue
   sources.append({"item_id":item.id,"definition_id":item.definition_id,"requirement_id":definition_id,"requirement_index":requirement_index,"quantity":quantity})
   remaining[item.id]=int(remaining.get(item.id,0))+quantity
   needed-=quantity
   if needed==0:break
  if needed>0:return ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"out_of_stock",{"definition_id":definition_id,"missing":needed,"location_id":str(location_id)})
 return ActionResult.success({"sources":sources})
func reserve(job_id: StringName, location_id: StringName, requirements: Array[Dictionary]) -> ActionResult:
 if items.snapshot().reservations.has(str(job_id)):return ContentValidation.fail("inventory.duplicate_reservation")
 var result := available(location_id,requirements)
 if not result.ok:return result
 var change := items.candidate()
 change.state.reservations[str(job_id)]=result.details.sources
 return items.commit(change)
func consume_reservation(job_id: StringName, amounts: Array[Dictionary]) -> ActionResult:
 var change := items.candidate()
 if not change.state.reservations.has(str(job_id)):return ContentValidation.fail("inventory.missing_reservation")
 var lines: Array=change.state.reservations[str(job_id)]
 for amount in amounts:
  if not ContentValidation.integer(amount.get("quantity")) or amount.quantity<1:return ContentValidation.fail("inventory.consume")
  var needed := int(amount.quantity)
  for line in lines:
   if int(line.quantity)==0 or str(line.get("requirement_id",line.definition_id))!=str(amount.get("definition_id","")):continue
   if not LiverPreparation.marker(change.state.items[line.item_id]).is_empty():return LiverPreparation._fail()
   if not items.raw_usable(change.state.items[line.item_id]):return ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"raw_ingredient_expired")
   var taken := mini(needed,int(line.quantity))
   line.quantity-=taken
   change.state.items[line.item_id].quantity-=taken
   if change.state.items[line.item_id].quantity==0:change.state.items.erase(line.item_id)
   needed-=taken
   if needed==0:break
  if needed>0:return ContentValidation.fail("inventory.consume_over_reservation")
 var remaining: Array=[]
 for line in lines:
  if line.quantity>0:remaining.append(line)
 change.state.reservations[str(job_id)]=remaining
 return items.commit(change)
func release_reservation(job_id: StringName) -> ActionResult:
 var change := items.candidate()
 change.state.reservations.erase(str(job_id))
 return items.commit(change)
func unpack_purchase_bag(bag_id: StringName, location_id: StringName) -> ActionResult:
 if player_pose==null or player_pose.location_id!=location_id:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"invalid_destination")
 var bag := items.get_container(bag_id)
 if bag.get("kind")!="purchase_bag":return ContentValidation.fail("inventory.not_bag")
 var change := items.candidate()
 var moved: Array=[]
 var remaining: Array=[]
 var containers: Array=change.state.containers.keys()
 containers.sort()
 for item in items.items_in(bag_id):
  var quantity := int(item.quantity)
  if item.kind in ["furniture","equipment"]:
   var destination := str(location_id)+"_furniture"
   if not change.state.containers.has(destination):return ContentValidation.fail("inventory.furniture_storage")
   change.state.items[item.id].container_id=destination
   for hosted in change.state.containers.values():
    if hosted.host_id==item.id:hosted.location_id=str(location_id)
   moved.append({"definition_id":item.definition_id,"quantity":1})
   continue
  var storage := str(items.definition(StringName(item.definition_id)).get("required_storage","dry"))
  for id in containers:
   var container: Dictionary=change.state.containers[id]
   if not _usable_storage(container,location_id,storage):continue
   var used := items.container_load(change.state.items,str(id))
   if used<0:return ContentValidation.fail("inventory.capacity")
   var fitted := items.fit_storage(StringName(item.definition_id),quantity,maxi(0,int(container.capacity)-used))
   if fitted==0:continue
   if fitted==quantity and quantity==int(item.quantity):
    change.state.items[item.id].container_id=id
    items.refresh_raw_context(change.state,change.state.items[item.id])
   else:
    var copy: Dictionary=item.duplicate(true)
    if copy.attributes.has("supply_occurrence") and not copy.attributes.has("supply_grant_id"):copy.attributes["supply_grant_id"]=str(item.id)
    var new_id := "item_%d" % int(change.state.next_id)
    change.state.next_id=int(change.state.next_id)+1
    copy.id=new_id
    copy.quantity=fitted
    copy.container_id=id
    items.refresh_raw_context(change.state,copy)
    change.state.items[new_id]=copy
    change.state.items[item.id].quantity-=fitted
    if change.state.items[item.id].quantity==0:change.state.items.erase(item.id)
   quantity-=fitted
   moved.append({"definition_id":item.definition_id,"quantity":fitted})
   if quantity==0:break
  if quantity>0:remaining.append({"definition_id":item.definition_id,"quantity":quantity})
 var result := items.commit(change)
 return ActionResult.success({"moved":moved,"remaining":remaining}) if result.ok else result
## Explicit local transfer into a physical retail display. Reuse existing lot
## identity and measured capacity; never mint stock or touch the wallet.
func display_reachable(container: Dictionary) -> bool:
 if player_pose==null or spaces==null or player_pose.location_id!=&"kiosk" or container.get("location_id")!="kiosk" or not container.get("kind") in ["retail_shelf","retail_cooler"]:return false
 var host := StringName(str(container.get("host_id","")))
 return not spaces.placement(host).is_empty() and spaces.ground(host).distance_to(player_pose.ground)<=1.6
func display_restock_options(item: Dictionary, source: Dictionary) -> Array[Dictionary]:
 var options: Array[Dictionary]=[]
 if player_pose==null or player_pose.location_id!=&"kiosk" or item.is_empty() or item.container_id!=source.get("id") or not source.get("kind") in ["dry","purchase_bag"] or not source.get("location_id") in ["kiosk","player"] or item.attributes.get("personal_use",false):return options
 var kind: String=str(items.definition(StringName(item.definition_id)).get("retail_display",""))
 if kind.is_empty() or int(items.reserved_quantities().get(item.id,0))>0:return options
 var state := items.storage_view()
 for id in state.containers:
  var container: Dictionary=state.containers[id]
  if container.kind!=kind or not display_reachable(container):continue
  var available:=int(container.capacity)-items.container_load(state.items,str(id))
  var count:=items.fit_storage(StringName(item.definition_id),item.quantity,available)
  if count>0:options.append({"container_id":str(id),"host_id":container.host_id,"quantity":count})
 return options
func restock_display(item_id: StringName, source_id: StringName, display_id: StringName, quantity: int) -> ActionResult:
 var item := items.get_item(item_id)
 var source := items.get_container(source_id)
 if quantity<1 or item.is_empty() or item.container_id!=str(source_id) or quantity>int(item.quantity):return ContentValidation.fail("inventory.retail_quantity")
 var display := items.get_container(display_id)
 if not display_reachable(display) or items.definition(StringName(item.definition_id)).get("retail_display")!=display.kind:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"retail_display_unavailable")
 var fits := false
 for option in display_restock_options(item,source):
  if option.container_id==str(display_id) and quantity<=int(option.quantity):fits=true;break
 if not fits:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"retail_display_full")
 var change := items.candidate()
 if quantity==int(item.quantity):
  change.state.items[str(item_id)].container_id=str(display_id)
 else:
  var copy:=item.duplicate(true)
  if copy.attributes.has("supply_occurrence") and not copy.attributes.has("supply_grant_id"):copy.attributes["supply_grant_id"]=str(item_id)
  var new_id := "item_%d" % int(change.state.next_id)
  change.state.next_id=int(change.state.next_id)+1
  copy.id=new_id;copy.quantity=quantity;copy.container_id=str(display_id)
  change.state.items[new_id]=copy
  change.state.items[str(item_id)].quantity-=quantity
 return items.commit(change)
func pack(item_id: StringName) -> ActionResult:
 var item := items.get_item(item_id)
 if item.is_empty() or player_pose==null:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_item")
 var container := items.get_container(StringName(item.container_id))
 if container.location_id!=str(player_pose.location_id) or not container.kind in ["dry","cold","storage","retail_shelf","retail_cooler"]:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"item_wrong_location")
 if container.kind in ["retail_shelf","retail_cooler"] and not display_reachable(container):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"retail_display_unavailable")
 for lines in items.snapshot().reservations.values():
  for line in lines:
   if line.item_id==str(item_id):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"ingredient_reserved")
 if item.kind in ["furniture","equipment"]:
  if spaces==null or not spaces.placement(item_id).is_empty() or (equipment!=null and equipment.is_busy(item_id)):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"equipment_busy")
  var change := items.candidate()
  for hosted in change.state.containers.values():
   if hosted.host_id==str(item_id) and not items.items_in(StringName(hosted.id)).is_empty():return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"surface_not_empty")
  if not change.state.containers.has("player_furniture_bag"):
   change.state.containers["player_furniture_bag"]={"id":"player_furniture_bag","location_id":"player","kind":"purchase_bag","capacity":1,"allowed_tags":["furniture","equipment"],"host_id":""}
  change.state.items[str(item_id)].container_id="player_furniture_bag"
  return items.commit(change)
 var result := items.prepare_moves([{"item_id":str(item_id),"quantity":int(item.quantity),"from_container":item.container_id,"to_container":"player_bag"}])
 return items.commit(result.details.change) if result.ok else result
func _usable_storage(container: Dictionary, location_id: StringName, storage: String) -> bool:
 if storage=="hand":return container.get("id")=="player_hand" and player_pose!=null and player_pose.location_id==location_id
 if container.get("location_id")!=str(location_id) or container.get("kind")!=storage:return false
 if storage=="cold":return equipment!=null and equipment.is_usable(StringName(container.host_id),location_id,&"cold_storage")
 return storage=="dry"

func store_held(container_id: StringName) -> ActionResult:
 var id := held_id()
 var item := items.get_item(id)
 var container := items.get_container(container_id)
 if not item.get("kind") in ["batch","prepared"] or player_pose==null or not _usable_storage(container,player_pose.location_id,"cold") or spaces.ground(StringName(container.host_id)).distance_to(player_pose.ground)>1.6:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"storage_out_of_reach")
 var result := items.prepare_moves([{"item_id":str(id),"quantity":1,"from_container":"player_hand","to_container":str(container_id)}])
 return items.commit(result.details.change) if result.ok else result
func pick_up_storage(item_id: StringName) -> ActionResult:
 if not held_id().is_empty():return ActionResult.failure(ActionResult.Code.HANDS_BUSY,&"hands_busy")
 var item := items.get_item(item_id)
 if not item.get("kind") in ["batch","prepared"] or player_pose==null:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_item")
 var container := items.get_container(StringName(item.container_id))
 if container.get("kind")!="cold" or container.get("location_id")!=str(player_pose.location_id) or spaces.placement(StringName(container.host_id)).is_empty() or spaces.ground(StringName(container.host_id)).distance_to(player_pose.ground)>1.6:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"storage_out_of_reach")
 var result := items.prepare_moves([{"item_id":str(item_id),"quantity":1,"from_container":item.container_id,"to_container":"player_hand"}])
 return items.commit(result.details.change) if result.ok else result

func consume_for_player(expected_id: StringName, at: float) -> ActionResult:
 if expected_id.is_empty() or held_id()!=expected_id:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"empty_hands")
 var change := items.candidate()
 var item: Dictionary=change.state.items[str(expected_id)]
 if item.kind!="prepared":return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"unknown_food")
 change.state.consumed[str(expected_id)]={"item":item.duplicate(true),"at":at}
 change.state.items.erase(str(expected_id))
 return items.commit(change,false)

func _matches(actual: String, required: String) -> bool:
 return items.ingredient_matches(actual,required)
func material_instances(required: StringName) -> Array[Dictionary]:
 return items.material_instances(required)

## Remove an expired measured lot explicitly; preserve its origin and quantity.
func discard_expired_raw(item_id: StringName) -> ActionResult:
 var item:=items.get_item(item_id)
 if item.is_empty() or not item.attributes.has("raw_freshness") or items.raw_usable(item):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"raw_lot_not_expired")
 var container:=items.get_container(StringName(item.container_id))
 if player_pose==null or (container.get("kind")!="purchase_bag" and (container.get("kind")!="cold" or container.get("location_id")!=str(player_pose.location_id))):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"item_wrong_location")
 if int(items.reserved_quantities().get(str(item_id),0))>0:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"ingredient_reserved")
 var change:=items.candidate()
 change.state.discarded[str(item_id)]={"item":item,"at":items.world_clock.world_minutes,"reason":"raw_expired"}
 change.state.items.erase(str(item_id))
 return items.commit(change)
func discard_held() -> ActionResult:
 var item := items.get_item(held_id())
 if not item.get("kind") in ["prepared","ingredient"] or not item.get("attributes",{}).has("freshness"):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"empty_hands")
 var change := items.candidate()
 change.state.discarded[str(item.id)]={"item":item.duplicate(true),"at":items.world_clock.world_minutes}
 change.state.items.erase(str(item.id))
 return items.commit(change)

## Prepare a measured raw lot at an available nearby prep surface, then return
## it to the same real cold container in one validated stock transaction.
func marinate_liver(station: StringName, item_id: StringName, amount: int) -> ActionResult:
 var p:=LiverPreparation.profile(items._definitions)
 if not p.get("amounts",{}).has(str(amount)):return LiverPreparation._fail()
 if player_pose==null or equipment==null or spaces==null or not equipment.is_usable(station,player_pose.location_id,&"prep_surface") or equipment.is_busy(station) or spaces.ground(station).distance_to(player_pose.ground)>1.6:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"equipment_out_of_reach")
 var item:=items.get_item(item_id)
 if item.is_empty() or items.ingredient_family(item.definition_id)!=LiverPreparation.FAMILY or not LiverPreparation.marker(item).is_empty() or not items.raw_usable(item) or int(item.quantity)<amount:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"out_of_stock")
 if int(items.reserved_quantities().get(str(item_id),0))>0:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"ingredient_reserved")
 var container:=items.get_container(StringName(item.container_id))
 if not _usable_storage(container,player_pose.location_id,"cold"):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"ingredient_storage_unavailable")
 var seasoning:=available(player_pose.location_id,[{"definition_id":p.seasoning,"quantity":int(p.amounts[str(amount)]),"required_storage":"dry"}])
 if not seasoning.ok:return seasoning
 var change:=items.candidate()
 var at:=items.world_clock.world_minutes
 var source:=item.duplicate(true)
 source.quantity=amount
 source.attributes.raw_freshness=FoodFreshness.transition(source.attributes.raw_freshness,"cold",at)
 var proofs: Array=[]
 var personal: bool=source.attributes.get("personal_use",false)
 for line in seasoning.details.sources:
  var proof: Dictionary=change.state.items[line.item_id].duplicate(true)
  proof.quantity=int(line.quantity);proofs.append(proof)
  personal=personal or proof.attributes.get("personal_use",false)
  change.state.items[line.item_id].quantity-=int(line.quantity)
  if change.state.items[line.item_id].quantity==0:change.state.items.erase(line.item_id)
 var number:=int(change.state.next_id)
 var prep_id:="prep_%d" % number
 var output_id:="item_%d" % number
 change.state.next_id=number+1
 var prepared:=source.duplicate(true)
 prepared.id=output_id
 if prepared.attributes.has("supply_occurrence") and not prepared.attributes.has("supply_grant_id"):prepared.attributes["supply_grant_id"]=str(item.id)
 prepared.attributes["marination"]={"id":prep_id,"at":at,"exposure":float(source.attributes.raw_freshness.exposure),"quality":LiverPreparation.combined_quality(source,proofs,items._definitions)}
 prepared.attributes["personal_use"]=personal
 change.state.items[str(item_id)].quantity-=amount
 if change.state.items[str(item_id)].quantity==0:change.state.items.erase(str(item_id))
 change.state.items[output_id]=prepared
 change.state.marinations[prep_id]={"at":at,"source":source,"seasoning":proofs,"profile":p.duplicate(true)}
 var result:=items.commit(change)
 return ActionResult.success({"item_id":output_id,"preparation_id":prep_id,"cue":"chime"}) if result.ok else result

## Appliance reheating owns a real finished portion, not a second cooking batch.
func reheat_at(device: StringName) -> Dictionary:
 var records:=items.items_in(StringName(PreparedTemperature.slot(str(device))))
 return records[0] if not records.is_empty() else {}
func reheat_mode(device: StringName) -> String:
 return items.station_reheat_mode(device)
func reheat_usable(device: StringName) -> bool:
 if player_pose==null or equipment==null:return false
 var mode:=reheat_mode(device)
 return not mode.is_empty() and equipment.is_usable(device,player_pose.location_id,&"reheat" if mode=="microwave" else &"bake")
func _reheat_reachable(device: StringName) -> bool:
 return spaces!=null and reheat_usable(device) and spaces.ground(StringName(CookingSlots.parent_id(str(device)))).distance_to(player_pose.ground)<=1.6
func can_reheat(device: StringName, expected_id: StringName) -> ActionResult:
 if not _reheat_reachable(device):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"equipment_out_of_reach")
 if equipment.is_busy(device) or (equipment.external_busy.is_valid() and equipment.external_busy.call(device)):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"equipment_busy")
 var item:=items.get_item(expected_id)
 if expected_id.is_empty() or held_id()!=expected_id or item.get("kind")!="prepared" or not PreparedTemperature.eligible(item.attributes,items.food_definitions):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"reheat_incompatible")
 var now:=items.world_clock.world_minutes
 if not FoodFreshness.view(item.attributes,now,items.food_definitions).sellable:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"food_unservable")
 if PreparedTemperature.warmth(item.attributes,now)>=PreparedTemperature.HOT_THRESHOLD:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"reheat_already_hot")
 return ActionResult.success()
func reheat_held(device: StringName, expected_id: StringName) -> ActionResult:
 var allowed:=can_reheat(device,expected_id)
 if not allowed.ok:return allowed
 var change:=items.candidate()
 var slot_id:=PreparedTemperature.slot(str(device))
 change.state.containers[slot_id]={"id":slot_id,"location_id":str(player_pose.location_id),"kind":"reheat","capacity":1,"allowed_tags":["prepared"],"host_id":CookingSlots.parent_id(str(device))}
 var item: Dictionary=change.state.items[str(expected_id)]
 item.container_id=slot_id
 PreparedTemperature.start(item.attributes,str(device),items.world_clock.world_minutes,reheat_mode(device))
 return items.commit(change)
func take_reheated(device: StringName, expected_id: StringName) -> ActionResult:
 if not _reheat_reachable(device):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"equipment_out_of_reach")
 if not held_id().is_empty():return ActionResult.failure(ActionResult.Code.HANDS_BUSY,&"hands_busy")
 var item:=reheat_at(device)
 if item.is_empty() or item.id!=str(expected_id):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_item")
 var change:=items.candidate()
 var stored: Dictionary=change.state.items[item.id]
 stored.container_id="player_hand"
 PreparedTemperature.finish(stored.attributes,items.world_clock.world_minutes)
 change.state.containers.erase(PreparedTemperature.slot(str(device)))
 return items.commit(change)
