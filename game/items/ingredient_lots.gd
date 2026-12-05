class_name IngredientLots
extends RefCounted
## Immutable acquisition evidence; ItemStore remains the stock and reservation owner.
static func matches(definitions: Dictionary, actual: String, required: String) -> bool:
 if actual==required:return definitions.has(actual)
 var a: Dictionary=definitions.get(actual,{}).get("material",{})
 var r: Dictionary=definitions.get(required,{}).get("material",{})
 return not a.is_empty() and not r.is_empty() and a.get("family")==r.get("family")
static func stamp(definition: Dictionary, source_id: String, at: float, cost_minor: int) -> Dictionary:
 var material: Dictionary=definition.material
 return {"origin":source_id,"acquired_at":at,"grade":material.grade,"quality":int(material.quality),"cost_minor":cost_minor,"cost_units":1,"cost_known":false,"source_kind":"grant","source_ref":source_id}
static func validate_definitions(definitions: Dictionary) -> ActionResult:
 if not LiverPreparation.valid_profile(definitions):return _fail("marination_profile")
 for id in definitions:
  var d: Dictionary=definitions[id]
  if d.has("raw_expiry_minutes") and (not d.has("material") or d.get("required_storage")!="cold" or not ContentValidation.bounded(d.raw_expiry_minutes,1,5760)):return _fail("raw_expiry_profile")
  if not d.has("material"):continue
  var m: Variant=d.material
  if d.get("kind")!="ingredient" or not m is Dictionary or not CharacterLifeValidation.keys(m,["family","grade","quality"]) or not m.family is String or not definitions.has(m.family) or not m.grade is String or m.grade.is_empty() or not ContentValidation.integer(m.quality) or not ContentValidation.bounded(m.quality,0,100):return _fail("definition")
  var base: Variant=definitions[m.family].get("material")
  if not base is Dictionary or base.get("family")!=m.family or definitions[m.family].get("required_storage")!=d.get("required_storage"):return _fail("family")
  if definitions[m.family].get("raw_expiry_minutes",0)!=d.get("raw_expiry_minutes",0):return _fail("family_raw_expiry")
  var base_measurement: Dictionary=definitions[m.family].get("measurement",{})
  var measurement: Dictionary=d.get("measurement",{})
  if base_measurement.get("dimension","")!=measurement.get("dimension",""):return _fail("family_dimension")
 return ActionResult.success()
static func validate(item: Dictionary, definitions: Dictionary, now: float) -> ActionResult:
 var definition: Dictionary=definitions.get(str(item.get("definition_id","")),{})
 var attributes: Dictionary=item.get("attributes",{})
 if not definition.has("material"):return _fail("unexpected") if attributes.has("lot") or attributes.has("raw_freshness") or attributes.has("marination") else ActionResult.success()
 var lot: Variant=attributes.get("lot")
 if not lot is Dictionary or not CharacterLifeValidation.keys(lot,["origin","acquired_at","grade","quality","cost_minor","cost_units","cost_known","source_kind","source_ref"]):return _fail("shape")
 if not lot.origin is String or lot.origin.is_empty() or not lot.source_ref is String or lot.source_ref.is_empty() or not lot.source_kind in ["starter","grant","shop","supplier"] or not ContentValidation.bounded(lot.acquired_at,0,now):return _fail("source")
 if lot.grade!=definition.material.grade or lot.quality!=definition.material.quality or not ContentValidation.integer(lot.quality) or not ContentValidation.integer(lot.cost_minor) or not ContentValidation.bounded(lot.cost_minor,0,1000000000) or not ContentValidation.integer(lot.cost_units) or not MaterialQuantity.valid_amount(lot.cost_units) or not lot.cost_known is bool:return _fail("grade_or_cost")
 if definition.has("raw_expiry_minutes"):
  var age: Variant=attributes.get("raw_freshness")
  if not FoodFreshness.valid(age,float(lot.acquired_at),now) or not age.context in ["ambient","cold"] or float(age.exposure)+0.001<(float(age.at)-float(lot.acquired_at))*float(FoodFreshness.RATES.cold):return _fail("raw_freshness")
 elif attributes.has("raw_freshness"):return _fail("unexpected_raw_freshness")
 if not LiverPreparation.validate_marker(item,definitions,now):return _fail("marination")
 return ActionResult.success()
## Raw lots share the world-clock exposure accumulator, not cooked food quality.
static func raw_usable(item: Dictionary, definition: Dictionary, now: float) -> bool:
 if not definition.has("raw_expiry_minutes"):return true
 var attrs: Dictionary=item.get("attributes",{})
 var age: Variant=attrs.get("raw_freshness")
 return FoodFreshness.valid(age,float(attrs.get("lot",{}).get("acquired_at",-1)),now) and age.context in ["ambient","cold"] and FoodFreshness.exposure(age,now)<float(definition.raw_expiry_minutes)
static func quality(evidence: Array, requirements: Array=[]) -> float:
 var total := 0.0;var units := 0.0
 for item in evidence:
  if not item is Dictionary:continue
  var lot: Dictionary=item.get("attributes",{}).get("lot",{})
  var derived: Variant=item.get("attributes",{}).get("material_quality")
  if lot.is_empty() and not ContentValidation.bounded(derived,0,1):continue
  var quantity := int(item.get("consumed_quantity",item.get("quantity",0)))
  var weight := float(quantity)
  var index := int(item.get("requirement_index",-1))
  if index>=0 and index<requirements.size() and requirements[index].has("quality_weight"):
   var requirement: Dictionary=requirements[index]
   weight*=float(requirement.quality_weight)/float(requirement.quantity)
  total+=(float(LiverPreparation.marker(item).get("quality",lot.quality)) if not lot.is_empty() else float(derived)*100.0)*weight;units+=weight
 return total/(100.0*units) if units>0 else 0.6
static func sources(items: Dictionary, shops: Dictionary, deliveries: Dictionary, versions: Dictionary, _catalog: Dictionary) -> ActionResult:
 var totals := {}
 for item in items.values():
  var lot: Dictionary=item.attributes.get("lot",{})
  if lot.is_empty():continue
  if lot.source_kind=="shop":
   var receipt: Dictionary=shops.get(lot.source_ref,{})
   if receipt.is_empty() or not is_equal_approx(float(receipt.at),float(lot.acquired_at)):return _fail("shop_receipt")
   var found := false
   for grant in receipt.get("granted",[]):
    if grant.item_id==lot.origin and grant.definition_id==item.definition_id:
     var expected: Dictionary=grant.get("lot",{})
     var cost_found := false
     for line in receipt.quote.lines:
      if line.offer_id!=grant.get("offer_id"):continue
      var offer := {"contents":line.get("contents",[])}
      var cost_units := 0;var contains := false;var cost_minor := int(line.unit_price_minor)
      for part in offer.get("contents",[]):cost_units+=int(part.quantity)
      for part in offer.get("contents",[]):
       if part.definition_id!=item.definition_id:continue
       contains=true
       if part.has("cost_minor"):cost_units=int(part.quantity);cost_minor=int(part.cost_minor)
      if contains and lot.cost_known and int(lot.cost_minor)==cost_minor and int(lot.cost_units)==cost_units:cost_found=true
     if not cost_found:return _fail("shop_cost")
     var key := "shop/"+str(lot.source_ref)+"/"+str(lot.origin)
     totals[key]=int(totals.get(key,0))+int(item.quantity)
     if int(totals[key])>int(grant.quantity):return _fail("shop_conservation")
     if not _same_lot(lot,expected) or int(item.quantity)>int(grant.quantity):return _fail("shop_lot")
     found=true;break
   if not found:return _fail("shop_grant")
  elif lot.source_kind=="supplier":
   var occurrence: Dictionary=deliveries.get(lot.source_ref,{})
   var terms: Dictionary=versions.get(str(occurrence.get("version_id","")),{})
   if occurrence.get("status")!="delivered" or not is_equal_approx(float(occurrence.get("evaluated_at",-1)),float(lot.acquired_at)) or item.attributes.get("supply_occurrence")!=lot.source_ref or item.attributes.get("supply_grant_id",item.id)!=lot.origin:return _fail("supplier_receipt")
   var expected := false
   for line in terms.get("lines",[]):
    if line.definition_id==item.definition_id and int(line.unit_minor)==int(lot.cost_minor) and int(lot.cost_units)==int(line.net_amount) and lot.cost_known:expected=true
   if not expected:return _fail("supplier_cost")
   var bound := 0
   for grant in occurrence.get("grants",[]):
    if grant.id==lot.origin and grant.definition_id==item.definition_id:bound=int(grant.quantity)
   var key := "supplier/"+str(lot.source_ref)+"/"+str(lot.origin)
   totals[key]=int(totals.get(key,0))+int(item.quantity)
   if int(totals[key])>bound:return _fail("supplier_conservation")
 return ActionResult.success()
static func validate_session(session: GameSession) -> ActionResult:
 var state: Dictionary=session.items.snapshot()
 var records: Dictionary=state.items
 for removed_id in state.discarded:
  var receipt: Dictionary=state.discarded[removed_id]
  if receipt.get("reason")=="raw_expired":records["discarded/"+str(removed_id)]=receipt.item
 var jobs: Dictionary=session.workflow.snapshot().jobs
 for id in jobs:
  var job := session.workflow.job(StringName(id))
  for index in range(job.input_evidence.size()):
   var input: Dictionary=job.input_evidence[index]
   if not PanPreparation.input_consumed(job,input) or not input.attributes.has("lot"):continue
   var copy := input.duplicate(true)
   copy.quantity=int(input.consumed_quantity)
   records["consumed/"+id+"/"+str(index)]=copy
  var outputs: Dictionary=job.get("portion_results",{}).duplicate(true)
  if job.has("result_snapshot"):outputs[str(job.result_item_id)]=job.result_snapshot
  for output_id in outputs:
   var output: Dictionary=outputs[output_id]
   var serving: Array=output.get("serving_evidence",[])
   for index in range(serving.size()):
    var input: Dictionary=serving[index]
    if not input.attributes.has("lot"):continue
    var copy := input.duplicate(true);copy.quantity=int(input.consumed_quantity)
    records["serving/"+str(output_id)+"/"+str(index)]=copy
 for receipt in session.service.retail_sales.values():records[receipt.id]=receipt.stock.duplicate(true)
 var preparations: Dictionary=state.get("marinations",{})
 var audit:=LiverPreparation.audit(records,preparations,session.clock.world_minutes,session.items._definitions)
 if not audit.ok:return audit
 for prep_id in preparations:
  var receipt: Dictionary=preparations[prep_id]
  for index in range(receipt.seasoning.size()):records["seasoning/"+prep_id+"/"+str(index)]=receipt.seasoning[index]
 return sources(records,session.shops.snapshot().receipts,session.deliveries.snapshot().occurrences,session.contracts.snapshot().versions,session.config.section("shops").shops)
static func _same_lot(a: Dictionary, b: Dictionary) -> bool:
 if a.size()!=b.size():return false
 for key in a:
  if key=="acquired_at":
   if not ContentValidation.number(b.get(key)) or not is_equal_approx(float(a[key]),float(b[key])):return false
  elif not b.has(key) or a[key]!=b[key]:return false
 return true
static func _fail(reason: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.INVALID_CONTENT,StringName("invalid_ingredient_lot_"+reason))
