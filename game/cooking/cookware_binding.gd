class_name CookwareBinding
extends RefCounted
## Candidate-only ownership link. The utensil is an ItemStore item, not the food batch.
## First slice: single-station recipes. No separate inventory or simulation clock.
static func select(items: ItemStore, definition: Dictionary, location: String) -> String:
 var required := str(definition.get("cookware_definition",""))
 if required.is_empty():return ""
 var candidates := items.instances(StringName(required))
 candidates.sort_custom(func(a,b):return str(a.id)<str(b.id))
 for item in candidates:
  var container := items.get_container(StringName(item.container_id))
  if container.kind=="storage" and container.location_id==location and container.id==location+"_furniture":return str(item.id)
 return ""

static func attach(items: ItemStore, change: ItemChangeSet, job: Dictionary) -> ActionResult:
 var required := str(job.definition.get("cookware_definition",""))
 if required.is_empty():return ActionResult.success()
 var id := select(items,job.definition,str(job.location_id))
 if id.is_empty():return missing(required)
 var device := str(job.devices[job.definition.steps[0].capability])
 var slot := device+":cookware"
 if change.state.containers.has(slot):return _fail("equipment_busy")
 var item: Dictionary=change.state.items[id]
 change.state.containers[slot]={"id":slot,"kind":"cookware","location_id":job.location_id,"host_id":device,"capacity":1,"allowed_tags":["equipment"],"return_to":item.container_id,"job_id":job.id}
 item.container_id=slot
 job["cookware_id"]=id
 return ActionResult.success()

static func release(change: ItemChangeSet, job: Dictionary) -> ActionResult:
 if not job.has("cookware_id"):return ActionResult.success()
 var id := str(job.cookware_id)
 var item: Dictionary=change.state.items.get(id,{})
 var slot: Dictionary=change.state.containers.get(str(item.get("container_id","")),{})
 if slot.get("kind")!="cookware" or slot.get("job_id")!=job.id:return _fail("missing_cookware")
 item.container_id=slot.return_to
 change.state.containers.erase(slot.id)
 return ActionResult.success()

static func validate_job(job: Dictionary, state: Dictionary) -> ActionResult:
 var required := str(job.definition.get("cookware_definition",""))
 if required.is_empty():return ActionResult.success() if not job.has("cookware_id") else _fail("missing_cookware")
 if not job.get("cookware_id") is String:return _fail("missing_cookware")
 if job.status!="active":return ActionResult.success()
 var device := str(job.devices[job.definition.steps[0].capability])
 var slot_id := device+":cookware"
 var item: Dictionary=state.items.get(job.cookware_id,{})
 var slot: Dictionary=state.containers.get(slot_id,{})
 if item.get("definition_id")!=required or item.get("container_id")!=slot_id or slot.get("job_id")!=job.id or slot.get("location_id")!=job.location_id:return _fail("missing_cookware")
 if int(job.step_index)>0:
  var batch: Dictionary=state.items.get(str(job.get("bowl_id","")),{})
  if batch.get("attributes",{}).get("cookware_id")!=job.cookware_id:return _fail("missing_cookware")
 return ActionResult.success()

static func validate_slots(definitions: Dictionary, state: Dictionary, used: Dictionary) -> ActionResult:
 # Keep a return slot reserved in the original store while a utensil is on the appliance.
 for slot in state.containers.values():
  if slot.kind!="cookware":continue
  var origin: Dictionary=state.containers.get(str(slot.get("return_to","")),{})
  var host: Dictionary=state.items.get(slot.host_id,{})
  if slot.id!=slot.host_id+":cookware" or slot.capacity!=1 or slot.allowed_tags!=["equipment"] or not slot.get("job_id") is String or slot.job_id.is_empty() or origin.get("id")!=slot.location_id+"_furniture" or origin.get("kind")!="storage" or origin.get("location_id")!=slot.location_id or host.get("kind")!="equipment" or host.get("container_id")!=slot.location_id+"_world" or int(used.get(slot.id,0))!=1:return _fail("invalid_cookware_slot")
  for item in state.items.values():
   if item.container_id==slot.id and not definitions[item.definition_id].get("cookware",false):return _fail("invalid_cookware_slot")
  used[origin.id]=int(used.get(origin.id,0))+1
  if used[origin.id]>int(origin.capacity):return _fail("container_full")
 return ActionResult.success()

static func missing(required: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_cookware",{"definition_id":required,"missing":1})

static func _fail(key: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,StringName(key))
