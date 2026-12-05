class_name ItemContentValidation
extends RefCounted
static func validate(definitions: Dictionary, containers: Dictionary) -> ActionResult:
 if definitions.is_empty() or containers.is_empty(): return ContentValidation.fail("items.empty")
 for id in definitions:
  var value: Variant = definitions[id]
  if not value is Dictionary or not value.get("kind") in ["ingredient","prepared","furniture","equipment","batch"] or not value.get("label") is String: return ContentValidation.fail("items."+str(id))
  if value.has("batch_capacity") and (value.kind!="equipment" or not ContentValidation.integer(value.batch_capacity) or not ContentValidation.bounded(value.batch_capacity,1,12)):return ContentValidation.fail("items.batch_capacity")
  if value.has("cookware") and (value.kind!="equipment" or not value.cookware is bool or not value.cookware):return ContentValidation.fail("items.cookware")
  if value.get("cookware",false):
   if not value.has("batch_capacity"):return ContentValidation.fail("items.batch_capacity")
   var hosts: Variant=value.get("cookware_hosts")
   if not hosts is Array or hosts.is_empty():return ContentValidation.fail("items.cookware_hosts")
   for host in hosts:
    if not host is String or not (definitions.get(host,{}).get("kind")=="equipment" or definitions.get(host,{}).get("surface",false)) or definitions.get(host,{}).get("cookware",false):return ContentValidation.fail("items.cookware_hosts")
  elif value.has("cookware_hosts"):return ContentValidation.fail("items.cookware_hosts")
  if value.has("cooking_slots"):
   if value.kind!="equipment" or value.get("cookware",false) or not value.cooking_slots is Dictionary or value.cooking_slots.is_empty():return ContentValidation.fail("items.cooking_slots")
   for slot in value.cooking_slots:
    if not slot is String or not slot.is_valid_identifier() or not value.cooking_slots[slot] in ["burner","bake"]:return ContentValidation.fail("items.cooking_slot")
  if value.has("brand") and (not value.has("material") or not value.brand is String or value.brand.is_empty()):return ContentValidation.fail("items.brand")
  if value.has("measurement") and (value.kind!="ingredient" or not value.has("material") or not MaterialQuantity.valid_measurement(value.measurement)):return ContentValidation.fail("items.measurement")
  if value.kind in ["furniture","equipment"]:
   var policy: Variant=value.get("placement")
   if not policy is Dictionary or not policy.get("environment") in ["interior","exterior","either"] or not policy.get("allowed_locations") is Array:return ContentValidation.fail("items.placement")
   for location in policy.allowed_locations:
    if not location is String or location=="":return ContentValidation.fail("items.placement_location")
  if value.has("retail_display"):
   if not ContentValidation.integer(value.get("retail_price_minor")) or not ContentValidation.bounded(value.retail_price_minor,1,1000000):return ContentValidation.fail("items.retail_price")
   if value.kind!="ingredient" or not value.retail_display in ["retail_shelf","retail_cooler"] or value.get("required_storage")!="dry" or not value.has("material") or value.has("raw_expiry_minutes") or (value.get("measurement",{}).get("dimension")!="count" or value.get("measurement",{}).get("storage_amount")!=1):return ContentValidation.fail("items.retail_display")
  if value.has("container"):
   var spec: Variant=value.container
   if not spec is Dictionary or not spec.get("kind") in ["cold","dry","retail_shelf","retail_cooler"] or not ContentValidation.integer(spec.get("capacity")) or spec.capacity<1 or not spec.get("allowed_tags") is Array:return ContentValidation.fail("items.container")
   if spec.kind in ["retail_shelf","retail_cooler"] and (not value.kind in ["furniture","equipment"] or spec.allowed_tags!=["ingredient"] or value.get("placement",{}).get("allowed_locations")!=["kiosk"]):return ContentValidation.fail("items.retail_container")
 var lots := IngredientLots.validate_definitions(definitions)
 if not lots.ok:return lots
 for id in containers:
  var value: Variant = containers[id]
  if not value is Dictionary or value.get("id")!=id or not value.get("location_id") is String or not value.get("kind") is String or not value.get("host_id") is String or not ContentValidation.integer(value.get("capacity")) or value.capacity<1 or not value.get("allowed_tags") is Array or value.allowed_tags.is_empty(): return ContentValidation.fail("containers."+str(id))
 return ActionResult.success()
