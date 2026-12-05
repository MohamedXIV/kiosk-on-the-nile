class_name CookwareBinding
extends RefCounted
## A physical utensil lives in ItemStore; an appliance slot may be empty of food.
## A carried batch is the host of its real utensil until it is loaded on a device.
static func available(items: ItemStore, required: String, location: String) -> Array[Dictionary]:
 var candidates: Array[Dictionary]=[]
 for item in items.instances(StringName(required)):
  var container := items.get_container(StringName(item.container_id))
  if container.kind=="storage" and container.location_id==location and container.id==location+"_furniture":candidates.append(item)
 candidates.sort_custom(func(a,b):return str(a.id)<str(b.id))
 return candidates

static func mounted(items: ItemStore, device: StringName) -> Dictionary:
 var records := items.items_in(StringName(str(device)+":cookware"))
 return records[0] if records.size()==1 else {}

static func mount(items: ItemStore, device: StringName, utensil: StringName, location: StringName) -> ActionResult:
 var item := items.get_item(utensil)
 var host := items.station_record(device)
 if item.is_empty() or host.is_empty():return _fail("missing_cookware")
 var definition := items.definition(StringName(item.definition_id))
 if not _compatible_host(items._definitions,definition,host,str(device)):return _fail("invalid_cookware_slot")
 if not available(items,str(item.definition_id),str(location)).any(func(candidate):return candidate.id==str(utensil)):return _fail("missing_cookware")
 var slot := str(device)+":cookware"
 var change := items.candidate()
 if change.state.containers.has(slot):return _fail("equipment_busy")
 change.state.containers[slot]={"id":slot,"kind":"cookware","location_id":str(location),"host_id":CookingSlots.parent_id(str(device)),"capacity":1,"allowed_tags":["equipment"],"return_to":item.container_id,"job_id":""}
 change.state.items[str(utensil)].container_id=slot
 return items.commit(change)

static func unmount(items: ItemStore, device: StringName) -> ActionResult:
 var id := str(device)+":cookware"
 var slot := items.get_container(StringName(id))
 var item := mounted(items,device)
 if item.is_empty() or slot.is_empty():return _fail("missing_cookware")
 if not str(slot.job_id).is_empty():return _fail("equipment_busy")
 var change := items.candidate()
 change.state.items[item.id].container_id=slot.return_to
 change.state.containers.erase(id)
 return items.commit(change)

static func attach(items: ItemStore, change: ItemChangeSet, job: Dictionary) -> ActionResult:
 var required := str(job.definition.get("cookware_definition",""))
 if required.is_empty():return ActionResult.success()
 var device := StringName(job.devices[job.definition.steps[0].capability])
 var item := mounted(items,device)
 if item.get("definition_id")!=required:return missing(required)
 var slot: Dictionary=change.state.containers[item.container_id]
 if not str(slot.job_id).is_empty():return _fail("equipment_busy")
 slot.job_id=job.id
 job["cookware_id"]=item.id
 return ActionResult.success()

## Move the actual utensil with its contents in the same candidate as the batch.
## A carried batch occupies the one hand slot; the utensil is its child, not a second held object.
static func transfer(items: ItemStore, change: ItemChangeSet, job: Dictionary, host_id: String) -> ActionResult:
 if not job.has("cookware_id"):return ActionResult.success()
 var item: Dictionary=change.state.items.get(str(job.cookware_id),{})
 var previous: Dictionary=change.state.containers.get(str(item.get("container_id","")),{})
 var host: Dictionary=CookingSlots.resolve(host_id,change.state.items,items._definitions)
 var target := host_id+":cookware"
 if previous.get("job_id")!=job.id or host.is_empty() or change.state.containers.has(target):return _fail("equipment_busy")
 if host_id==job.bowl_id:
  if host.get("container_id")!="player_hand" or host.attributes.get("cookware_id")!=item.id:return _fail("missing_cookware")
 elif not _compatible_host(items._definitions,items.definition(StringName(item.definition_id)),host,host_id):return _fail("invalid_cookware_slot")
 var slot := previous.duplicate(true)
 slot.id=target;slot.host_id=CookingSlots.parent_id(host_id)
 change.state.containers.erase(previous.id)
 change.state.containers[target]=slot
 item.container_id=target
 return ActionResult.success()

static func release(change: ItemChangeSet, job: Dictionary) -> ActionResult:
 if not job.has("cookware_id"):return ActionResult.success()
 var item: Dictionary=change.state.items.get(str(job.cookware_id),{})
 var slot: Dictionary=change.state.containers.get(str(item.get("container_id","")),{})
 if slot.get("kind")!="cookware" or slot.get("job_id")!=job.id:return _fail("missing_cookware")
 # Cancellation while carrying discards contents, but returns the owned utensil.
 if slot.host_id==job.get("bowl_id",""):
  item.container_id=slot.return_to
  change.state.containers.erase(slot.id)
 else:
  slot.job_id=""
 return ActionResult.success()

static func validate_job(job: Dictionary, state: Dictionary) -> ActionResult:
 var required := str(job.definition.get("cookware_definition",""))
 if required.is_empty():return ActionResult.success() if not job.has("cookware_id") else _fail("missing_cookware")
 if not job.get("cookware_id") is String:return _fail("missing_cookware")
 if job.status!="active":return ActionResult.success()
 var step: Dictionary=job.definition.steps[int(job.step_index)]
 var device := str(job.devices[step.capability])
 if step.kind=="transfer":device=str(job.get("bowl_id",""))
 var slot_id := device+":cookware"
 var item: Dictionary=state.items.get(job.cookware_id,{})
 var slot: Dictionary=state.containers.get(slot_id,{})
 if item.get("definition_id")!=required or item.get("container_id")!=slot_id or slot.get("job_id")!=job.id or slot.get("location_id")!=job.location_id:return _fail("missing_cookware")
 if int(job.step_index)>0 and job.definition.has("vessel_definition"):
  var batch: Dictionary=state.items.get(str(job.get("bowl_id","")),{})
  if batch.get("attributes",{}).get("cookware_id")!=job.cookware_id:return _fail("missing_cookware")
  var expected_container := "player_hand" if step.kind=="transfer" else device+":batch"
  if batch.get("container_id")!=expected_container:return _fail("missing_cookware")
 return ActionResult.success()

static func validate_slots(definitions: Dictionary, state: Dictionary, used: Dictionary) -> ActionResult:
 # Keep return capacity reserved while the utensil is mounted, even without a job.
 for slot in state.containers.values():
  if slot.kind!="cookware":continue
  var origin: Dictionary=state.containers.get(str(slot.get("return_to","")),{})
  var station: String=slot.id.trim_suffix(":cookware")
  var host: Dictionary=CookingSlots.resolve(station,state.items,definitions)
  if slot.host_id!=CookingSlots.parent_id(station) or not slot.id.ends_with(":cookware") or slot.capacity!=1 or slot.allowed_tags!=["equipment"] or not slot.get("job_id") is String or origin.get("id")!=slot.location_id+"_furniture" or origin.get("kind")!="storage" or origin.get("location_id")!=slot.location_id or int(used.get(slot.id,0))!=1:return _fail("invalid_cookware_slot")
  for item in state.items.values():
   if item.container_id!=slot.id:continue
   var definition: Dictionary=definitions[item.definition_id]
   if not definition.get("cookware",false):return _fail("invalid_cookware_slot")
   if host.get("kind")=="batch":
    if host.container_id!="player_hand" or slot.job_id=="" or host.attributes.get("source_job_id")!=slot.job_id or host.attributes.get("cookware_id")!=item.id:return _fail("invalid_cookware_slot")
   elif host.get("container_id")!=slot.location_id+"_world" or not _compatible_host(definitions,definition,host,station):return _fail("invalid_cookware_slot")
  used[origin.id]=int(used.get(origin.id,0))+1
  if used[origin.id]>int(origin.capacity):return _fail("container_full")
 return ActionResult.success()

static func _compatible_host(definitions: Dictionary, utensil: Dictionary, host: Dictionary, station: String) -> bool:
 var definition: Dictionary=definitions.get(host.get("definition_id",""),{})
 if not utensil.get("cookware",false) or not host.get("definition_id","") in utensil.get("cookware_hosts",[]):return false
 return not definition.has("cooking_slots") or CookingSlots.capability(station,definition)=="burner"

static func missing(required: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_cookware",{"definition_id":required,"missing":1})

static func _fail(key: String) -> ActionResult:
 return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,StringName(key))
