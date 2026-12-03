class_name CommerceContentValidation
extends RefCounted
static func validate(bundle: Dictionary) -> ActionResult:
 if not bundle.get("shops") is Dictionary or not bundle.shops.get("shops") is Dictionary or not ContentValidation.bounded(bundle.shops.get("restock_minutes"),0,1439):return ContentValidation.fail("shops")
 for shop_id in bundle.shops.shops:
  var shop: Variant=bundle.shops.shops[shop_id]
  if not shop is Dictionary or not shop.get("label") is String or not shop.get("stock") is Dictionary or not shop.get("offers") is Dictionary:return ContentValidation.fail("shops."+shop_id)
  for id in shop.stock:
   if not bundle.items.has(id) or not MaterialQuantity.valid_amount(shop.stock[id]):return ContentValidation.fail("shops.stock")
  for offer_id in shop.offers:
   var offer: Variant=shop.offers[offer_id]
   if not offer is Dictionary or not offer.get("label") is String or not offer.get("description") is String or not MaterialQuantity.valid_amount(offer.get("price_minor")) or not offer.get("contents") is Array or offer.contents.is_empty():return ContentValidation.fail("shops.offer")
   var allocated := 0;var allocation_count := 0;var measured := false;var seen_parts := {}
   for part in offer.contents:
    if not part is Dictionary or not shop.stock.has(str(part.get("definition_id",""))) or not ContentValidation.integer(part.get("quantity")) or part.quantity<1:return ContentValidation.fail("shops.contents")
    if seen_parts.has(part.definition_id) or not MaterialQuantity.valid_amount(part.quantity):return ContentValidation.fail("shops.contents")
    seen_parts[part.definition_id]=true
    measured=measured or bundle.items[part.definition_id].has("measurement")
    if part.has("cost_minor"):
     if not ContentValidation.integer(part.cost_minor) or part.cost_minor<0:return ContentValidation.fail("shops.cost_allocation")
     allocation_count+=1;allocated+=int(part.cost_minor)
   if (allocation_count>0 or (measured and offer.contents.size()>1)) and (allocation_count!=offer.contents.size() or allocated!=int(offer.price_minor)):return ContentValidation.fail("shops.cost_allocation")
   if offer.has("required_fact") and not offer.required_fact in bundle.social.facts:return ContentValidation.fail("shops.fact")
   if offer.has("unique_owned_definition") and not bundle.items.has(offer.unique_owned_definition):return ContentValidation.fail("shops.unique")
 # A market route may grant access to several actual catalogs; a typo in
 # authored data must never grant an arbitrary store or open an empty route.
 for route in bundle.get("travel",{}).get("routes",{}).values():
  if not route is Dictionary or route.get("kind")!="shop":continue
  var ids: Variant=route.get("shop_ids",[route.get("shop_id","")])
  if not ids is Array or ids.is_empty() or not route.get("shop_id","") in ids:return ContentValidation.fail("travel.shop_ids")
  var seen := {}
  for id in ids:
   if not id is String or not bundle.shops.shops.has(id) or seen.has(id):return ContentValidation.fail("travel.shop_ids")
   seen[id]=true
 return ActionResult.success()
