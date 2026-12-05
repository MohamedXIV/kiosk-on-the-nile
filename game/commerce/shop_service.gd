class_name ShopService
extends RefCounted
signal changed
var referral_provider: Callable
var _data: Dictionary
var _wallet: WalletService
var _items: ItemStore
var _travel: TravelService
var _clock: GameClock
var _stock: Dictionary={}
var _receipts: Dictionary={}
var _delivered: Dictionary={}
var _revision: int=1
var _next_quote: int=1
var _next_receipt: int=1
var _next_restock_at: float
var _referrals: Dictionary={}
func configure(data: Dictionary, wallet: WalletService, items: ItemStore, travel: TravelService, clock: GameClock) -> ActionResult:
 _data=data.duplicate(true)
 _wallet=wallet
 _items=items
 _travel=travel
 _clock=clock
 for shop_id in _data.shops:
  _stock[shop_id]=_data.shops[shop_id].stock.duplicate(true)
  for id in _data.shops[shop_id].offers:
   var offer: Dictionary=_data.shops[shop_id].offers[id]
   if offer.has("referral"):_referrals[offer.required_fact]={"shop":shop_id,"offer":id}
 _next_restock_at=float(clock.day)*1440+float(data.restock_minutes)
 travel.returned.connect(_return_purchases)
 return ActionResult.success()
func revision() -> int:return _revision
func offers(shop_id: StringName) -> Array[Dictionary]:
 var result: Array[Dictionary]=[]
 if not _data.shops.has(str(shop_id)):return result
 for id in _data.shops[str(shop_id)].offers:
  var offer: Dictionary=_data.shops[str(shop_id)].offers[id].duplicate(true)
  if not _eligible(str(shop_id),str(id),offer):continue
  offer["id"]=id
  offer["available"]=_available(str(shop_id),id,offer)
  result.append(offer)
 return result
func quote(shop_id: StringName, lines: Array[Dictionary]) -> ActionResult:
 if not _travel.can_shop(shop_id) or lines.is_empty() or not _data.shops.has(str(shop_id)):return _fail("shop_unavailable")
 var quote := ShopQuote.new()
 quote.id="quote_%d" % _next_quote
 quote.shop_id=str(shop_id)
 quote.journey_id=str(_travel.journey.data.id)
 quote.offer_revision=_revision
 var demand: Dictionary={}
 var seen: Dictionary={}
 for line in lines:
  var id := str(line.get("offer_id",""))
  if seen.has(id) or not _data.shops[str(shop_id)].offers.has(id) or not ContentValidation.integer(line.get("quantity")) or line.quantity<1:return _fail("invalid_shop_quantity")
  seen[id]=true
  var offer: Dictionary=_data.shops[str(shop_id)].offers[id]
  if not _eligible(str(shop_id),id,offer):return _fail("shop_unavailable")
  if line.quantity>_available(str(shop_id),id,offer):return ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"out_of_stock")
  for part in offer.contents:
   var quantity := MaterialQuantity.package_total(part.quantity,line.quantity)
   if quantity==0:return _fail("invalid_shop_quantity")
   demand[part.definition_id]=int(demand.get(part.definition_id,0))+quantity
  var quoted: Dictionary={"offer_id":id,"definition_id":offer.contents[0].definition_id,"quantity":int(line.quantity),"unit_price_minor":int(offer.price_minor),"contents":offer.contents.duplicate(true)}
  if offer.has("referral"):
   var proof:=_referral_source(str(shop_id),id,offer,_clock.world_minutes)
   if proof.is_empty():return _fail("shop_unavailable")
   quoted["pricing_source"]=proof
  quote.lines.append(quoted)
  quote.total_minor+=int(offer.price_minor)*int(line.quantity)
 for id in demand:
  if int(_stock[str(shop_id)][id])<int(demand[id]):return ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"out_of_stock")
 _next_quote+=1
 return ActionResult.success({"quote":quote})
func purchase(quote: ShopQuote, request_id: StringName) -> ActionResult:
 if quote==null or request_id.is_empty():return _fail("invalid_shop_quote")
 if _receipts.has(str(request_id)):
  var receipt: Dictionary=_receipts[str(request_id)]
  if receipt.quote!=quote.snapshot():return _fail("reused_purchase_id")
  return ActionResult.success({"receipt":receipt.duplicate(true),"duplicate":true})
 if quote.journey_id!=str(_travel.journey.data.get("id","")) or quote.offer_revision!=_revision or not _travel.can_shop(StringName(quote.shop_id)):return _fail("stale_shop_quote")
 var lines: Array[Dictionary]=[]
 for line in quote.lines:lines.append({"offer_id":line.offer_id,"quantity":line.quantity})
 var validation := self.quote(StringName(quote.shop_id),lines)
 if not validation.ok:return validation
 var current: ShopQuote=validation.details.quote
 if current.total_minor!=quote.total_minor or current.lines!=quote.lines:return _fail("stale_shop_quote")
 if _wallet.balance<quote.total_minor:return ActionResult.failure(ActionResult.Code.INSUFFICIENT_FUNDS,&"insufficient_funds")
 var grants: Array[Dictionary]=[]
 var stock := _stock.duplicate(true)
 var journey: Dictionary=_travel.snapshot().journey
 for line in quote.lines:
  var offer: Dictionary=_data.shops[quote.shop_id].offers[line.offer_id]
  var units := 0
  for part in line.contents:units+=int(part.quantity)
  for part in line.contents:
   var quantity := MaterialQuantity.package_total(part.quantity,line.quantity)
   stock[quote.shop_id][part.definition_id]-=quantity
   var definition := _items.definition(StringName(part.definition_id))
   var part_cost := int(part.get("cost_minor",offer.price_minor))
   var cost_units := int(part.quantity) if part.has("cost_minor") else units
   if definition.kind=="ingredient":grants.append({"offer_id":line.offer_id,"definition_id":part.definition_id,"quantity":quantity,"container_id":journey.purchase_container_id,"attributes":{"acquisition":{"source_kind":"shop","source_ref":str(request_id),"cost_known":true,"cost_minor":part_cost,"cost_units":cost_units}}})
   else:
    for i in range(quantity):grants.append({"offer_id":line.offer_id,"definition_id":part.definition_id,"quantity":1,"container_id":journey.purchase_container_id,"attributes":{"enabled":false} if part.definition_id in ["fan","radio"] else {}})
 var prepared := _items.prepare_grants(grants)
 if not prepared.ok:return prepared
 var granted: Array=[]
 for index in range(grants.size()):
  var id: String=prepared.details.granted_ids[index]
  var item: Dictionary=prepared.details.change.state.items[id]
  granted.append({"item_id":id,"offer_id":grants[index].offer_id,"definition_id":item.definition_id,"quantity":item.quantity,"lot":item.attributes.get("lot",{}).duplicate(true)})
 var receipt := {"grants_known":true,"granted":granted,"id":"receipt_%d" % _next_receipt,"request_id":str(request_id),"journey_id":journey.id,"bag_id":journey.purchase_container_id,"quote":quote.snapshot(),"total_minor":quote.total_minor,"at":_clock.world_minutes}
 var committed := _items.commit(prepared.details.change,false)
 if not committed.ok:return committed
 # No await or observer between commit and debit; all preconditions checked above.
 _wallet.try_spend(quote.total_minor)
 _stock=stock
 _receipts[str(request_id)]=receipt
 _next_receipt+=1
 _revision+=1
 _items.changed.emit(_items.revision)
 changed.emit()
 return ActionResult.success({"receipt":receipt.duplicate(true),"cue":"coin"})
func tick(_frame: Dictionary) -> void:
 elapse(0)
func elapse(_world_minutes: float) -> void:
 if _clock.world_minutes<_next_restock_at:return
 for shop_id in _data.shops:
  var unique: Array=[]
  for offer in _data.shops[shop_id].offers.values():
   if offer.has("unique_owned_definition"):
    for part in offer.contents:unique.append(part.definition_id)
  for id in _data.shops[shop_id].stock:
   if not id in unique:_stock[shop_id][id]=_data.shops[shop_id].stock[id]
 _next_restock_at=floorf(_clock.world_minutes/1440)*1440+float(_data.restock_minutes)
 if _next_restock_at<=_clock.world_minutes:_next_restock_at+=1440
 _revision+=1
 changed.emit()
func _referral_source(shop_id: String, offer_id: String, offer: Dictionary, at: float) -> Dictionary:
 if not referral_provider.is_valid():return {}
 return referral_provider.call(shop_id,offer_id,offer,at)
func referral_known(fact: StringName) -> bool:
 var ref: Dictionary=_referrals.get(str(fact),{})
 if ref.is_empty():return false
 return not _referral_source(ref.shop,ref.offer,_data.shops[ref.shop].offers[ref.offer],_clock.world_minutes).is_empty()
func offer_price(shop_id: String, offer_id: String) -> int:
 return int(_data.shops.get(shop_id,{}).get("offers",{}).get(offer_id,{}).get("price_minor",0))
func offer_available(shop_id: String, offer_id: String) -> bool:
 var offer: Dictionary=_data.shops.get(shop_id,{}).get("offers",{}).get(offer_id,{})
 return not offer.is_empty() and _eligible(shop_id,offer_id,offer) and _available(shop_id,offer_id,offer)>0
func _referral_remaining(shop_id: String, offer_id: String, offer: Dictionary) -> int:
 var remaining:=int(offer.referral.max_units)
 for receipt in _receipts.values():
  if receipt.quote.shop_id!=shop_id:continue
  for line in receipt.quote.lines:
   if line.offer_id==offer_id:remaining-=int(line.quantity)
 return maxi(0,remaining)
func _eligible(shop_id: String, offer_id: String, offer: Dictionary) -> bool:
 if offer.has("unique_owned_definition") and not _items.instances(StringName(offer.unique_owned_definition)).is_empty():return false
 if offer.has("required_fact"):
  return not _referral_source(shop_id,offer_id,offer,_clock.world_minutes).is_empty() and _referral_remaining(shop_id,offer_id,offer)>0
 return true
## Run after knowledge, journal and effects are restored.
func validate_referral_receipts() -> ActionResult:
 var totals: Dictionary={}
 for receipt in _receipts.values():
  if not ContentValidation.bounded(receipt.get("at"),0,_clock.world_minutes+0.001):return _fail("invalid_shop_receipt_time")
  var shop_id:=str(receipt.quote.get("shop_id",""))
  if not _data.shops.has(shop_id):return _fail("invalid_shop_receipt_seller")
  for line in receipt.quote.lines:
   var offer_id:=str(line.offer_id)
   var offer: Dictionary=_data.shops[shop_id].offers.get(offer_id,{})
   if offer.is_empty() or int(line.unit_price_minor)!=int(offer.price_minor) or not NarrativePolicyValidation.equivalent(line.contents,offer.contents) or line.get("definition_id")!=offer.contents[0].definition_id:return _fail("invalid_shop_receipt_offer")
   if not offer.has("referral"):
    if line.has("pricing_source"):return _fail("invalid_referral_receipt")
    continue
   var proof:=_referral_source(shop_id,offer_id,offer,float(receipt.at))
   if proof.is_empty() or not NarrativePolicyValidation.equivalent(line.get("pricing_source",{}),proof):return _fail("invalid_referral_receipt")
   var key:=shop_id+"/"+offer_id
   totals[key]=int(totals.get(key,0))+int(line.quantity)
   if totals[key]>int(offer.referral.max_units):return _fail("invalid_referral_limit")
 return ActionResult.success()
func _available(shop_id: String, offer_id: String, offer: Dictionary) -> int:
 var value := 2147483647
 for part in offer.contents:value=mini(value,int(_stock[shop_id][part.definition_id])/int(part.quantity))
 if offer.has("referral"):value=mini(value,_referral_remaining(shop_id,offer_id,offer))
 return value
func _return_purchases(journey_id: StringName, bag_id: StringName, location_id: StringName) -> void:
 if bag_id.is_empty():return
 if _delivered.has(str(journey_id)):return
 var change := _items.candidate()
 var store_id := str(location_id)+"_furniture"
 for item in _items.items_in(bag_id):
  if item.kind in ["equipment","furniture"]:
   change.state.items[item.id].container_id=store_id
   for hosted in change.state.containers.values():
    if hosted.host_id==item.id:hosted.location_id=str(location_id)
 var result := _items.commit(change,false)
 if not result.ok:return
 _delivered[str(journey_id)]=true
 _items.changed.emit(_items.revision)
 changed.emit()
func snapshot() -> Dictionary:
 return {"stock":_stock.duplicate(true),"receipts":_receipts.duplicate(true),"delivered":_delivered.duplicate(true),"revision":_revision,"next_quote":_next_quote,"next_receipt":_next_receipt,"next_restock_at":_next_restock_at}
func restore(data: Dictionary) -> ActionResult:
 if not data.get("stock") is Dictionary or not data.get("receipts") is Dictionary or not data.get("delivered") is Dictionary or not ContentValidation.number(data.get("next_restock_at")):return _fail("invalid_shop_save")
 for key in ["revision","next_quote","next_receipt"]:
  if not ContentValidation.integer(data.get(key)) or data[key]<1:return _fail("invalid_shop_save")
 # Revision 22 additive catalog expansion: only the exact old shop set
 # may receive the three newly authored merchant stocks. Never refill an
 # existing shop or accept an incomplete new-layout snapshot.
 var stock: Dictionary=data.stock.duplicate(true)
 const LEGACY := ["market","appliances","homewares"]
 const ADDED := ["attar","cookware","second_hand"]
 if stock.size()==LEGACY.size() and _data.shops.size()==LEGACY.size()+ADDED.size():
  var legacy_layout := true
  for id in LEGACY:
   if not stock.has(id) or not _data.shops.has(id):legacy_layout=false
  for id in ADDED:
   if not _data.shops.has(id) or stock.has(id):legacy_layout=false
  if legacy_layout:
   for id in ADDED:stock[id]=_data.shops[id].stock.duplicate(true)
 if stock.size()!=_data.shops.size():return _fail("invalid_shop_stock")
 for shop_id in _data.shops:
  if not stock.get(shop_id) is Dictionary or stock[shop_id].size()!=_data.shops[shop_id].stock.size():return _fail("invalid_shop_stock")
  for id in _data.shops[shop_id].stock:
   if not ContentValidation.integer(stock[shop_id].get(id)) or stock[shop_id][id]<0 or stock[shop_id][id]>1000000000:return _fail("invalid_shop_stock")
 for id in data.receipts:
  var receipt: Variant=data.receipts[id]
  if not receipt is Dictionary or receipt.get("request_id")!=id or not receipt.get("quote") is Dictionary or not receipt.get("journey_id") is String or not receipt.get("bag_id") is String or not ContentValidation.integer(receipt.get("total_minor")) or receipt.total_minor<1:return _fail("invalid_shop_receipt")
  if not receipt.get("grants_known") is bool or not receipt.get("granted") is Array:return _fail("invalid_shop_grants")
  if not receipt.grants_known or receipt.granted.is_empty():return _fail("missing_shop_grants")
  var total := 0
  if not receipt.quote.get("lines") is Array:return _fail("invalid_shop_quote")
  var expected: Dictionary={};var seen_offers: Dictionary={}
  for line in receipt.quote.lines:
   if not line is Dictionary or not ContentValidation.integer(line.get("quantity")) or line.quantity<1 or not ContentValidation.integer(line.get("unit_price_minor")) or line.unit_price_minor<1:return _fail("invalid_shop_quote")
   if not line.get("offer_id") is String or seen_offers.has(line.offer_id) or not line.get("contents") is Array or line.contents.is_empty():return _fail("invalid_shop_quote")
   seen_offers[line.offer_id]=true
   expected[line.offer_id]={}
   var allocations := 0;var allocated := 0;var measured := false;var seen_parts := {}
   for part in line.contents:
    if not part is Dictionary or not part.get("definition_id") is String or seen_parts.has(part.definition_id):return _fail("invalid_shop_quote")
    var definition := _items.definition(StringName(part.definition_id))
    var quantity := MaterialQuantity.package_total(part.get("quantity"),line.quantity)
    if definition.is_empty() or quantity==0:return _fail("invalid_shop_quote")
    seen_parts[part.definition_id]=true;measured=measured or definition.has("measurement")
    expected[line.offer_id][part.definition_id]=quantity
    if part.has("cost_minor"):
     if not ContentValidation.integer(part.cost_minor) or part.cost_minor<0:return _fail("invalid_shop_quote")
     allocations+=1;allocated+=int(part.cost_minor)
   if (allocations>0 or (measured and line.contents.size()>1)) and (allocations!=line.contents.size() or allocated!=int(line.unit_price_minor)):return _fail("invalid_shop_quote")
   total+=int(line.quantity)*int(line.unit_price_minor)
  var actual: Dictionary={};var origins: Dictionary={}
  for grant in receipt.granted:
   if not grant is Dictionary or not grant.get("item_id") is String or origins.has(grant.item_id) or not grant.get("definition_id") is String or not MaterialQuantity.valid_amount(grant.get("quantity")):return _fail("invalid_shop_grants")
   if not grant.get("offer_id") is String or not expected.has(grant.offer_id):return _fail("invalid_shop_grants")
   origins[grant.item_id]=true
   if not actual.has(grant.offer_id):actual[grant.offer_id]={}
   actual[grant.offer_id][grant.definition_id]=int(actual[grant.offer_id].get(grant.definition_id,0))+int(grant.quantity)
  if StableJson.stringify(expected)!=StableJson.stringify(actual):return _fail("invalid_shop_grants")
  if total!=receipt.total_minor or receipt.quote.get("total_minor")!=total:return _fail("invalid_shop_receipt_total")
  var suffix := str(receipt.get("id","")).trim_prefix("receipt_")
  if not str(receipt.get("id","")).begins_with("receipt_") or not suffix.is_valid_int() or int(suffix)<1 or int(suffix)>=int(data.next_receipt):return _fail("invalid_receipt_counter")
 for value in data.delivered.values():
  if value!=true:return _fail("invalid_shop_delivery")
 _stock=stock
 _receipts=data.receipts.duplicate(true)
 _delivered=data.delivered.duplicate(true)
 _revision=int(data.revision)
 _next_quote=int(data.next_quote)
 _next_receipt=int(data.next_receipt)
 _next_restock_at=float(data.next_restock_at)
 return ActionResult.success()
func _fail(key: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,StringName(key))
