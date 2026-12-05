class_name LiverPreparation
extends RefCounted
## Measured transformation of a raw lot; its acquisition and exposure never reset.
const FAMILY := "kebda_portion"
const MODE := "marinated"
static func profile(definitions: Dictionary) -> Dictionary:
 return definitions.get(FAMILY,{}).get("marination_profile",{})
static func valid_profile(definitions: Dictionary) -> bool:
 var p: Variant=definitions.get(FAMILY,{}).get("marination_profile",{})
 if not p is Dictionary:return false
 if p.is_empty():return true
 if not ContentValidation.bounded(p.get("liver_quality_weight"),0.001,1000) or not ContentValidation.bounded(p.get("seasoning_quality_weight"),0.001,1000):return false
 if not p.get("seasoning") is String or not p.get("amounts") is Dictionary or p.amounts.is_empty() or not ContentValidation.bounded(p.get("cold_minutes"),1,1440):return false
 var seasoning: Dictionary=definitions.get(p.get("seasoning",""),{})
 if seasoning.get("kind")!="ingredient" or seasoning.get("required_storage")!="dry" or seasoning.get("measurement",{}).get("dimension")!="mass":return false
 for amount in p.amounts:
  if not amount is String or not amount.is_valid_int() or amount!=str(int(amount)) or not MaterialQuantity.valid_amount(int(amount)) or not MaterialQuantity.valid_amount(p.amounts[amount]):return false
 return definitions[FAMILY].has("raw_expiry_minutes")
static func marker(item: Dictionary) -> Dictionary:
 var value: Variant=item.get("attributes",{}).get("marination",{})
 return value if value is Dictionary else {}
static func matches(item: Dictionary, requirement: Dictionary) -> bool:
 return requirement.get("preparation","")== (MODE if not marker(item).is_empty() else "")
static func cold_minutes(item: Dictionary, now: float) -> float:
 var prep:=marker(item)
 if prep.is_empty():return 0
 var age: Dictionary=item.attributes.raw_freshness
 var elapsed:=maxf(0,now-float(prep.at))
 var extra:=FoodFreshness.exposure(age,now)-float(prep.exposure)
 return clampf((elapsed-extra)/(1.0-float(FoodFreshness.RATES.cold)),0,elapsed)
static func ready(item: Dictionary, now: float, definitions: Dictionary) -> bool:
 if marker(item).is_empty():return true
 return cold_minutes(item,now)+0.0001>=float(profile(definitions).get("cold_minutes",INF))
static func combined_quality(source: Dictionary, seasoning: Array, definitions: Dictionary) -> float:
 var p:=profile(definitions)
 var liver_weight:=float(p.liver_quality_weight)
 var seasoning_weight:=float(p.seasoning_quality_weight)
 return (float(source.attributes.lot.quality)*liver_weight+IngredientLots.quality(seasoning)*100.0*seasoning_weight)/(liver_weight+seasoning_weight)
static func validate_marker(item: Dictionary, definitions: Dictionary, now: float) -> bool:
 var attrs: Dictionary=item.get("attributes",{})
 if not attrs.has("marination"):return true
 var p:=profile(definitions)
 var m:=marker(item)
 if p.is_empty() or definitions.get(item.get("definition_id",""),{}).get("material",{}).get("family")!=FAMILY or m.size()!=4 or not m.get("id") is String or not m.id.begins_with("prep_") or not attrs.has("raw_freshness") or not attrs.has("lot"):return false
 if not ContentValidation.bounded(m.get("quality"),0,100):return false
 if not ContentValidation.bounded(m.get("at"),float(attrs.lot.acquired_at),now) or not ContentValidation.bounded(m.get("exposure"),0,float(m.at)-float(attrs.lot.acquired_at)+0.001):return false
 var elapsed:=now-float(m.at)
 var delta:=FoodFreshness.exposure(attrs.raw_freshness,now)-float(m.exposure)
 return delta+0.001>=elapsed*float(FoodFreshness.RATES.cold) and delta<=elapsed+0.001
static func validate_receipts(state: Dictionary, definitions: Dictionary, now: float) -> ActionResult:
 var receipts: Variant=state.get("marinations",{})
 if not receipts is Dictionary:return _fail()
 var p:=profile(definitions)
 for id in receipts:
  var r: Variant=receipts[id]
  var suffix:=str(id).trim_prefix("prep_")
  if not str(id).begins_with("prep_") or not suffix.is_valid_int() or int(suffix)<1 or int(suffix)>=int(state.next_id) or not r is Dictionary or not r.get("source") is Dictionary or not r.get("seasoning") is Array or r.get("profile")!=p or not ContentValidation.bounded(r.get("at"),0,now):return _fail()
  var source: Dictionary=r.source
  if not source.get("attributes") is Dictionary or not source.get("kind")=="ingredient" or not MaterialQuantity.valid_amount(source.get("quantity")) or not p.get("amounts",{}).has(str(int(source.quantity))) or not marker(source).is_empty() or not source.get("attributes",{}).has("raw_freshness") or definitions.get(source.get("definition_id",""),{}).get("material",{}).get("family")!=FAMILY:return _fail()
  if not IngredientLots.validate(source,definitions,float(r.at)).ok or not IngredientLots.raw_usable(source,definitions[source.definition_id],float(r.at)) or source.attributes.raw_freshness.context!="cold" or not is_equal_approx(float(source.attributes.raw_freshness.at),float(r.at)):return _fail()
  var sum:=0
  for input in r.seasoning:
   if not input is Dictionary or not input.get("attributes") is Dictionary or input.get("kind")!="ingredient" or not MaterialQuantity.valid_amount(input.get("quantity")) or not IngredientLots.matches(definitions,str(input.get("definition_id","")),str(p.seasoning)) or not IngredientLots.validate(input,definitions,float(r.at)).ok:return _fail()
   sum+=int(input.quantity)
  if sum!=int(p.amounts[str(int(source.quantity))]):return _fail()
 var totals:=live_totals(state)
 for id in totals:
  if not receipts.has(id) or int(totals[id])>int(receipts[id].source.quantity):return _fail()
 for item in state.items.values():
  if not linked(item,receipts,now,definitions):return _fail()
 for record in state.get("discarded",{}).values():
  if record is Dictionary and not linked(record.get("item",{}),receipts,float(record.get("at",now)),definitions):return _fail()
 return ActionResult.success()
static func linked(item: Dictionary, receipts: Dictionary, now: float, definitions: Dictionary) -> bool:
 var m:=marker(item)
 if m.is_empty():return true
 var r: Dictionary=receipts.get(m.id,{})
 if r.is_empty():return false
 var source: Dictionary=r.source
 return is_equal_approx(float(m.quality),combined_quality(source,r.seasoning,definitions)) and float(m.at)==float(r.at) and is_equal_approx(float(m.exposure),float(source.attributes.raw_freshness.exposure)) and item.definition_id==source.definition_id and IngredientLots._same_lot(item.attributes.lot,source.attributes.lot) and float(m.at)<=now and int(item.quantity)<=int(source.quantity) and item.attributes.get("personal_use",false)==(source.attributes.get("personal_use",false) or r.seasoning.any(func(i):return i.attributes.get("personal_use",false)))
static func audit(records: Dictionary, receipts: Dictionary, now: float, definitions: Dictionary) -> ActionResult:
 var counts: Dictionary={}
 for item in records.values():
  var m:=marker(item)
  if m.is_empty():continue
  if not linked(item,receipts,now,definitions):return _fail()
  counts[m.id]=int(counts.get(m.id,0))+int(item.quantity)
 for id in receipts:
  if int(counts.get(id,0))!=int(receipts[id].source.quantity):return _fail()
 return ActionResult.success()
## Only stock transformations may create a new preparation receipt. Ordinary
## splits, transfers, consumption and discards cannot increase its remaining mass.
static func live_totals(state: Dictionary) -> Dictionary:
 var counts: Dictionary={}
 for item in state.items.values():
  var m:=marker(item)
  if not m.is_empty():counts[m.id]=int(counts.get(m.id,0))+int(item.quantity)
 for record in state.get("discarded",{}).values():
  var m:=marker(record.item)
  if not m.is_empty():counts[m.id]=int(counts.get(m.id,0))+int(record.item.quantity)
 return counts
static func validate_transition(before: Dictionary, after: Dictionary, now: float) -> ActionResult:
 var old: Dictionary=before.get("marinations",{})
 var receipts: Dictionary=after.get("marinations",{})
 var old_totals:=live_totals(before)
 var new_totals:=live_totals(after)
 for id in old:
  if receipts.get(id)!=old[id] or int(new_totals.get(id,0))>int(old_totals.get(id,0)):return _fail()
 var created:=0
 for id in receipts:
  if old.has(id):continue
  created+=1
  if created>1:return _fail()
  var r: Dictionary=receipts[id]
  var source: Dictionary=r.source
  var previous: Dictionary=before.items.get(source.get("id",""),{})
  if previous.is_empty() or not marker(previous).is_empty() or not previous.attributes.has("raw_freshness") or previous.attributes.raw_freshness.context!="cold" or not is_equal_approx(float(r.at),now):return _fail()
  var expected:=previous.duplicate(true)
  expected.quantity=source.quantity
  expected.attributes.raw_freshness=FoodFreshness.transition(expected.attributes.raw_freshness,"cold",now)
  if source!=expected or not _decremented(before,after,source):return _fail()
  var used: Dictionary={}
  for proof in r.seasoning:
   if used.has(proof.get("id","")) or not _decremented(before,after,proof):return _fail()
   used[proof.id]=true
   var old_seasoning: Dictionary=before.items[proof.id].duplicate(true)
   old_seasoning.quantity=proof.quantity
   if old_seasoning!=proof:return _fail()
  var output: Dictionary=after.items.get("item_"+str(id).trim_prefix("prep_"),{})
  if output.is_empty() or before.items.has(output.id) or output.container_id!=source.container_id or output.quantity!=source.quantity or marker(output).get("id")!=id or int(new_totals.get(id,0))!=int(source.quantity):return _fail()
 return ActionResult.success()
static func _decremented(before: Dictionary, after: Dictionary, source: Dictionary) -> bool:
 var id:=str(source.get("id",""))
 var previous: Dictionary=before.items.get(id,{})
 if previous.is_empty():return false
 var remaining:=int(previous.quantity)-int(source.quantity)
 if remaining<0:return false
 var reserved:=0
 for lines in before.reservations.values():
  for line in lines:
   if line.item_id==id:reserved+=int(line.quantity)
 if remaining<reserved:return false
 var next: Dictionary=after.items.get(id,{})
 if remaining==0:return next.is_empty()
 var expected:=previous.duplicate(true);expected.quantity=remaining
 return expected==next
static func _fail() -> ActionResult:
 return ActionResult.failure(ActionResult.Code.INVALID_CONTENT,&"invalid_liver_preparation")
