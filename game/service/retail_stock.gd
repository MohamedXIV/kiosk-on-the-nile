class_name RetailStock
extends RefCounted
## Pure catalog and physical stock projections. ServiceSystem owns settlement;
## ItemStore owns units and acquisition evidence. No timer or extra stock pool.
static func catalog(definitions: Dictionary) -> Dictionary:
 var result := {}
 for id in definitions:
  var definition: Dictionary=definitions[id]
  if not definition.has("retail_display"):continue
  result[id]={"price_minor":int(definition.retail_price_minor),"category":"drink" if definition.retail_display=="retail_cooler" else "snack","temperature":"cold" if definition.retail_display=="retail_cooler" else "ambient","spice":0.0}
 return result

static func available(items: ItemStore, spaces: SpaceService) -> Array[Dictionary]:
 var result: Array[Dictionary]=[]
 var state:=items.storage_view()
 var reserved:=items.reserved_quantities()
 for item in state.items.values():
  var definition:=items.definition(StringName(item.definition_id))
  if not definition.has("retail_display") or item.attributes.get("personal_use",false) or int(item.quantity)<=int(reserved.get(item.id,0)):continue
  var container: Dictionary=state.containers.get(item.container_id,{})
  if container.get("kind")!=definition.retail_display or container.get("location_id")!="kiosk":continue
  var host: Dictionary=state.items.get(container.get("host_id",""),{})
  if host.get("container_id")!="kiosk_world" or spaces.placement(StringName(container.host_id)).is_empty():continue
  if not item.attributes.has("lot") or item.attributes.lot.source_kind!="shop":continue
  result.append(item)
 result.sort_custom(func(a,b):
  var first:float=float(a.attributes.lot.acquired_at);var second:float=float(b.attributes.lot.acquired_at)
  return str(a.id)<str(b.id) if first==second else first<second)
 return result

static func valid_receipt(receipt: Variant, visit_id: String, items: ItemStore, clock: GameClock) -> bool:
 if not receipt is Dictionary or not CharacterLifeValidation.keys(receipt,["id","visit_id","character_id","product_id","stock","display_id","payment","at"]):return false
 if receipt.id!="retail/"+visit_id or receipt.visit_id!=visit_id or not visit_id.begins_with("visit_") or not visit_id.trim_prefix("visit_").is_valid_int() or int(visit_id.trim_prefix("visit_"))<1:return false
 if not receipt.character_id is String or receipt.character_id.is_empty() or not receipt.product_id is String or not receipt.display_id is String or not ContentValidation.bounded(receipt.at,0,clock.world_minutes):return false
 var definition:=items.definition(StringName(receipt.product_id))
 if not definition.has("retail_display") or not ContentValidation.integer(receipt.payment) or receipt.payment!=definition.retail_price_minor:return false
 var stock:Variant=receipt.stock
 if not stock is Dictionary or not CharacterLifeValidation.keys(stock,["id","definition_id","kind","quantity","container_id","attributes"]):return false
 if stock.definition_id!=receipt.product_id or stock.kind!="ingredient" or stock.quantity!=1 or not stock.id is String or not stock.id.begins_with("item_") or not stock.id.trim_prefix("item_").is_valid_int() or int(stock.id.trim_prefix("item_"))<1:return false
 if not stock.attributes is Dictionary or stock.attributes.get("personal_use",false) or not IngredientLots.validate(stock,items._definitions,float(receipt.at)).ok or stock.attributes.lot.source_kind!="shop":return false
 if stock.container_id!=receipt.display_id+":"+str(definition.retail_display):return false
 return true

static func validate_links(session: GameSession) -> ActionResult:
 var next:=int(session.visitors.snapshot().next_id)
 var characters:Dictionary=session.config.section("visitors").characters
 var state:=session.items.storage_view()
 var orders:Dictionary=session.service.snapshot().orders
 var next_item:=int(session.items.snapshot().next_id)
 for visit_id in session.service.retail_sales:
  var receipt:Dictionary=session.service.retail_sales[visit_id]
  if int(visit_id.trim_prefix("visit_"))>=next or not characters.has(receipt.character_id):return _invalid()
  var host:Dictionary=state.items.get(receipt.display_id,{})
  if host.is_empty() or session.items.definition(StringName(host.definition_id)).get("container",{}).get("kind")!=session.items.definition(StringName(receipt.product_id)).retail_display:return _invalid()
  if int(receipt.stock.id.trim_prefix("item_"))>=next_item:return _invalid()
  for order in orders.values():
   if order.visit_id==visit_id:return _invalid()
  var visit:VisitState=session.visitors.visits.get(visit_id)
  if visit!=null and (str(visit.character_id)!=receipt.character_id or not visit.served or visit.order_id!=&"" or visit.retail_product!=&"" or visit.food_id!=&"" or visit.needs_hospitality or not visit.shopping_state in [&"served",&"declined"]):return _invalid()
 for visit in session.visitors.visits.values():
  if visit.retail_product!=&"":
   var decision:Dictionary=session.character_life.state(visit.character_id).get("decision",{})
   if not session.service.is_retail_product(visit.retail_product) or visit.shopping_state!=&"approaching" or visit.served or visit.order_id!=&"" or visit.food_id!=&"" or visit.needs_hospitality or decision.get("food_id")!=str(visit.retail_product) or session.service.retail_sales.has(str(visit.id)):return _invalid()
  if visit.served and visit.order_id==&"" and not session.service.retail_sales.has(str(visit.id)):return _invalid()
 return ActionResult.success()

static func _invalid() -> ActionResult:
 return ActionResult.failure(ActionResult.Code.INVALID_SAVE,&"invalid_retail_receipt")
