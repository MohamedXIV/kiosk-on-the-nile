class_name BatchPreparation
extends RefCounted
## Candidate-only vessel and portion operations; ItemStore remains their owner.
static func create_vessel(job: Dictionary, change: ItemChangeSet) -> ActionResult:
 for item in change.state.items.values():
  if item.container_id=="player_hand":return ActionResult.failure(ActionResult.Code.HANDS_BUSY,&"hands_busy")
 var id := "item_%d" % int(change.state.next_id)
 change.state.next_id=int(change.state.next_id)+1
 change.state.items[id]={"id":id,"definition_id":job.definition.vessel_definition,"kind":"batch","quantity":1,"container_id":"player_hand","attributes":{"personal_use":bool(job.get("personal_use",false)),"source_job_id":job.id,"portions_total":int(job.definition.portions),"portions_remaining":int(job.definition.portions),"state":"marinating","quality_evidence":job.step_results.duplicate(true)}}
 job["bowl_id"]=id
 return ActionResult.success()
static func load_vessel(job: Dictionary, change: ItemChangeSet, device_id: String) -> ActionResult:
 var id := str(job.get("bowl_id",""))
 if not change.state.items.has(id) or change.state.items[id].container_id!="player_hand":return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"carry_marinated_bowl")
 var slot_id := device_id+":batch"
 change.state.containers[slot_id]={"id":slot_id,"location_id":job.location_id,"kind":"appliance","capacity":1,"allowed_tags":["batch"],"host_id":CookingSlots.parent_id(device_id)}
 change.state.items[id].container_id=slot_id
 change.state.items[id].attributes.state="roasting"
 job["heat_on"]=true
 return ActionResult.success()
static func slice_portion(job: Dictionary, change: ItemChangeSet, technique: int, now: float, foods: Dictionary) -> ActionResult:
 var bowl_id := str(job.get("bowl_id",""))
 if not change.state.items.has(bowl_id):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_batch")
 var batch: Dictionary=change.state.items[bowl_id]
 if int(batch.attributes.portions_remaining)<=0:return ActionResult.failure(ActionResult.Code.OUT_OF_STOCK,&"batch_empty")
 var roast := roast_view(job,now)
 if not roast.ready:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"food_unservable")
 # Preserve exposure since loading; slicing does not rejuvenate the cone.
 var cooked := {"food_id":str(job.definition.get("freshness_food_id","")),"prepared_at":float(job.roast_started_at),"initial_quality":RecipeProcesses.initial_quality(job,technique),"freshness":FoodFreshness.begin(float(job.roast_started_at))}
 if not FoodFreshness.view(cooked,now,foods).sellable:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"food_unservable")
 var id := "item_%d" % int(change.state.next_id)
 change.state.next_id=int(change.state.next_id)+1
 change.state.items[id]={"id":id,"definition_id":job.definition.filling_definition,"kind":"ingredient","quantity":1,"container_id":"player_hand","attributes":{"personal_use":bool(job.get("personal_use",false)),"source_job_id":job.id,"material_quality":IngredientLots.quality(job.input_evidence,job.definition.inputs),"food_id":cooked.food_id,"prepared_at":cooked.prepared_at,"initial_quality":cooked.initial_quality,"freshness":FoodFreshness.transition(cooked.freshness,"ambient",now),"technique_grade":technique,"mood_penalty":job.quality_penalty,"step_evidence":job.step_results.duplicate(true),"heat_elapsed":job.elapsed}}
 batch.attributes.portions_remaining=int(batch.attributes.portions_remaining)-1
 var records: Array=change.state.items[id].attributes.step_evidence
 var step: Dictionary=roast_step(job)
 records.append({"step_id":step.id,"grade":technique,"elapsed":job.elapsed,"hygiene_evidence":job.get("current_hygiene_evidence",{}).duplicate(true)})
 var hygiene_penalty := 0
 for evidence in records:hygiene_penalty=maxi(hygiene_penalty,int(evidence.get("hygiene_evidence",{}).get("penalty",0)))
 change.state.items[id].attributes["hygiene_penalty"]=hygiene_penalty
 var attributes: Dictionary=change.state.items[id].attributes
 attributes.merge({"roast_layer":job.slice_results.size()+1,"layer_started_at":job.layer_started_at,"layer_ready_at":float(job.layer_started_at)+float(step.duration),"sliced_at":now})
 job.slice_results.append({"item_id":id,"attributes":attributes.duplicate(true)})
 var empty: bool = batch.attributes.portions_remaining==0
 if empty:change.state.items.erase(bowl_id)
 return ActionResult.success({"item_id":id,"empty":empty})

## A portion is one exposed layer. Its successor starts only after an atomic cut.
## Derive progress from the existing world clock, never a second timer.
static func valid_rotisserie(definition: Dictionary) -> bool:
 var spec: Variant=definition.get("rotisserie")
 var steps: Array=definition.get("steps",[])
 if not steps.any(func(step):return step.kind=="batch_heat"):return spec==null
 if not spec is Dictionary or RecipeProcesses.supports(definition) or not spec.get("layer_minutes") is Array or not ContentValidation.integer(definition.get("portions")) or spec.layer_minutes.size()!=int(definition.portions) or not ContentValidation.bounded(definition.portions,1,12):return false
 if steps.map(func(step):return step.kind)!=["prepare","cold_wait","batch_heat"]:return false
 var step: Dictionary=steps[-1]
 if step.capability!="roast_rotisserie" or step.action!="slice" or not ContentValidation.bounded(step.get("duration"),1,1440) or not ContentValidation.bounded(step.get("okay_until"),float(step.duration),1440) or not ContentValidation.bounded(step.get("good_until"),float(step.duration),float(step.okay_until)) or not ContentValidation.bounded(step.get("burnt_after"),float(step.okay_until)+1,1440):return false
 var total:=0.0
 for duration in spec.layer_minutes:
  if not ContentValidation.bounded(duration,1,1440):return false
  total+=float(duration)
 return is_equal_approx(float(spec.layer_minutes[0]),float(step.duration)) and ContentValidation.bounded(spec.get("max_roast_minutes"),total+1,1440)

static func begin_roast(job: Dictionary, now: float) -> void:
 job["roast_started_at"]=now;job["layer_started_at"]=now;job["slice_results"]=[]
 job["heat_on"]=true

static func roast_step(job: Dictionary, index: int=-1) -> Dictionary:
 var step: Dictionary=job.definition.steps[-1].duplicate(true)
 if index<0:index=job.slice_results.size()
 index=clampi(index,0,job.definition.rotisserie.layer_minutes.size()-1)
 var difference:=float(job.definition.rotisserie.layer_minutes[index])-float(step.duration)
 for key in ["duration","good_until","okay_until","burnt_after"]:step[key]=float(step[key])+difference
 return step

static func roast_view(job: Dictionary, now: float) -> Dictionary:
 var step:=roast_step(job)
 var deadline:=float(job.roast_started_at)+float(job.definition.rotisserie.max_roast_minutes)
 var burnt_at:=float(job.layer_started_at)+float(step.burnt_after)
 var stop_at:=minf(deadline,burnt_at)
 var elapsed:=maxf(0.0,minf(now,stop_at)-float(job.layer_started_at))
 var terminal: bool=now>=stop_at or job.slice_results.size()>=int(job.definition.portions)
 return {"elapsed":elapsed,"duration":float(step.duration),"ready":not terminal and elapsed>=float(step.duration),"sellable":not terminal,"heat_on":not terminal,"burnt":now>=burnt_at and burnt_at<=deadline,"overdone":clampf((elapsed-float(step.good_until))/maxf(0.001,float(step.burnt_after)-float(step.good_until)),0,1)}

static func sync_roast(job: Dictionary, now: float) -> void:
 var view:=roast_view(job,now)
 job.elapsed=view.elapsed;job.heat_on=view.heat_on;job.last_world_minutes=now

static func validate_roast(job: Dictionary, items: Dictionary) -> bool:
 if not job.has("roast_started_at"):
  if job.status=="completed" or int(job.step_index)>=job.definition.steps.size()-1 or job.has("slice_results") or job.has("pending_slice") or job.has("layer_started_at"):return false
  if job.status=="active" and int(job.step_index)>0:
   var batch: Dictionary=items.get(str(job.get("bowl_id","")),{})
   return batch.get("attributes",{}).get("portions_remaining")==int(job.definition.portions) and batch.attributes.get("portions_total")==int(job.definition.portions)
  return true
 if int(job.step_index)!=job.definition.steps.size()-1 or job.has("ready_at") or job.has("freshness") or not job.get("slice_results") is Array or not job.get("heat_on") is bool:return false
 if job.step_results.size()!=job.definition.steps.size()-1 or not job.inputs_consumed:return false
 for index in range(job.step_results.size()):
  var step: Dictionary=job.definition.steps[index]
  var record: Dictionary=job.step_results[index]
  var hygiene: Variant=record.get("hygiene_evidence",{})
  if not hygiene is Dictionary or not ContentValidation.integer(hygiene.get("penalty",0)) or not ContentValidation.bounded(hygiene.get("penalty",0),0,1):return false
  var assessed:=RecipeStepHandlers.apply(step,{"elapsed":record.elapsed},StringName(step.action),{})
  if not assessed.ok or record.step_id!=step.id or record.grade!=assessed.details.grade:return false
 var current_hygiene: Variant=job.get("current_hygiene_evidence",{})
 if not current_hygiene is Dictionary or not ContentValidation.integer(current_hygiene.get("penalty",0)) or not ContentValidation.bounded(current_hygiene.get("penalty",0),0,1):return false
 var now:=float(job.last_world_minutes)
 if not ContentValidation.bounded(job.roast_started_at,float(job.started_at),now) or not ContentValidation.bounded(job.get("layer_started_at"),float(job.roast_started_at),now) or job.slice_results.size()>int(job.definition.portions):return false
 var layer_start:=float(job.roast_started_at)
 var seen: Dictionary={}
 for index in range(job.slice_results.size()):
  var proof: Variant=job.slice_results[index]
  if not proof is Dictionary or not proof.get("item_id") is String or seen.has(proof.item_id) or not proof.get("attributes") is Dictionary:return false
  seen[proof.item_id]=true
  var raw: Dictionary=proof.attributes
  var step:=roast_step(job,index)
  if not ContentValidation.bounded(raw.get("sliced_at"),layer_start+float(step.duration),now) or float(raw.sliced_at)>=minf(layer_start+float(step.burnt_after),float(job.roast_started_at)+float(job.definition.rotisserie.max_roast_minutes)):return false
  var elapsed:=float(raw.sliced_at)-layer_start
  var assessed:=RecipeStepHandlers.apply(step,{"elapsed":elapsed},&"slice",{})
  if not assessed.ok:return false
  var grade:=int(assessed.details.grade)
  for result in job.step_results:
   if result.get("assess",true):grade=mini(grade,int(result.grade))
  if raw.get("source_job_id")!=job.id or raw.get("food_id")!=job.definition.freshness_food_id or raw.get("roast_layer")!=index+1 or raw.get("layer_started_at")!=layer_start or not ContentValidation.number(raw.get("layer_ready_at")) or not is_equal_approx(float(raw.layer_ready_at),layer_start+float(step.duration)) or not ContentValidation.number(raw.get("heat_elapsed")) or not is_equal_approx(float(raw.heat_elapsed),elapsed) or raw.get("prepared_at")!=job.roast_started_at or raw.get("technique_grade")!=grade or not ContentValidation.number(raw.get("initial_quality")) or not is_equal_approx(float(raw.initial_quality),RecipeProcesses.initial_quality(job,grade)):return false
  if raw.get("freshness")!=FoodFreshness.transition(FoodFreshness.begin(float(job.roast_started_at)),"ambient",float(raw.sliced_at)):return false
  if not ContentValidation.number(raw.get("material_quality")) or not is_equal_approx(float(raw.material_quality),IngredientLots.quality(job.input_evidence,job.definition.inputs)) or raw.get("personal_use")!=job.personal_use or raw.get("mood_penalty")!=job.quality_penalty:return false
  var evidence: Variant=raw.get("step_evidence")
  if not evidence is Array or evidence.size()!=job.step_results.size()+1 or evidence.slice(0,evidence.size()-1)!=job.step_results:return false
  var cut: Variant=evidence[-1]
  if not cut is Dictionary or cut.get("step_id")!=step.id or cut.get("grade")!=grade or not ContentValidation.number(cut.get("elapsed")) or not is_equal_approx(float(cut.elapsed),elapsed) or cut.get("hygiene_evidence")!=job.get("current_hygiene_evidence",{}):return false
  var hygiene:=0
  for result in evidence:hygiene=maxi(hygiene,int(result.get("hygiene_evidence",{}).get("penalty",0)))
  if raw.get("hygiene_penalty")!=hygiene:return false
  layer_start=float(raw.sliced_at)
 var count: int=job.slice_results.size()
 if job.status=="completed":return count==int(job.definition.portions) and not job.has("pending_slice") and not job.heat_on and not items.has(str(job.get("bowl_id",""))) and is_zero_approx(float(job.elapsed)) and is_equal_approx(float(job.layer_started_at),layer_start)
 if count>=int(job.definition.portions) or not is_equal_approx(float(job.layer_started_at),layer_start):return false
 if job.status=="cancelled":return not job.has("pending_slice") and not job.heat_on and not items.has(str(job.get("bowl_id","")))
 if job.status=="active":
  var batch: Dictionary=items.get(str(job.get("bowl_id","")),{})
  if batch.get("attributes",{}).get("portions_remaining")!=int(job.definition.portions)-count or batch.attributes.get("portions_total")!=int(job.definition.portions):return false
  var view:=roast_view(job,now)
  if not is_equal_approx(float(job.elapsed),float(view.elapsed)) or job.heat_on!=view.heat_on:return false
  if job.has("pending_slice") and (not job.pending_slice is Dictionary or not view.ready or not ContentValidation.bounded(job.pending_slice.get("elapsed"),0,float(job.definition.slice_minutes))):return false
 return true

static func filling_matches(raw: Dictionary, proof: Dictionary, now: float) -> bool:
 if proof.is_empty():return false
 for key in proof:
  if key!="freshness" and raw.get(key)!=proof[key]:return false
 if not FoodFreshness.valid(raw.get("freshness"),float(proof.prepared_at),now):return false
 var at:=float(raw.freshness.at)
 if at<float(proof.freshness.at):return false
 var delta:=at-float(proof.freshness.at)
 return ContentValidation.bounded(raw.freshness.exposure,float(proof.freshness.exposure)+delta*0.25-0.001,float(proof.freshness.exposure)+delta+0.001)
