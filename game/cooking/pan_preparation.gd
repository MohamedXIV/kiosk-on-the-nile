class_name PanPreparation
extends RefCounted
## One authored workbench; the cooking job owns staged ingredients and technique.
static func spec(definition: Dictionary) -> Dictionary:
 return definition.get("pan_workspace",{})
static func valid_spec(definition: Dictionary) -> bool:
 if not definition.has("pan_workspace"):return true
 var value: Variant=definition.pan_workspace
 if not value is Dictionary or not CharacterLifeValidation.keys(value,["stir_target","stir_penalty","late_additions"]):return false
 if definition.get("process_version")!=2 or definition.get("method")!="saute" or definition.steps.size()!=3:return false
 if definition.steps[0].kind!="prepare" or definition.steps[1].kind!="passive_heat" or definition.steps[2].kind!="batch_hold":return false
 if not definition.steps.all(func(step):return step.capability==definition.steps[0].capability):return false
 if not definition.steps[0].get("consume_inputs",true):return false
 if not ContentValidation.integer(value.stir_target) or not ContentValidation.bounded(value.stir_target,1,12) or not ContentValidation.bounded(value.stir_penalty,0,20):return false
 var seen:={}
 for input in definition.inputs:
  if seen.has(input.definition_id):return false
  seen[input.definition_id]=true
 var late: Variant=value.late_additions
 if not late is Dictionary or late.is_empty() or late.size()>=seen.size():return false
 for material in late:
  if not seen.has(material) or not ContentValidation.bounded(late[material],0.01,0.5):return false
  # Only authored non-protein finish ingredients may be deferred.
  if not material in ["green_pepper","liver_seasoning"]:return false
 return seen.size()>0 and seen.size()<=8
static func initialise(job: Dictionary) -> void:
 if spec(job.definition).is_empty():return
 job["pan_loaded"]=[];job["pan_turns"]=0;job["pan_additions"]={}
static func all_loaded(job: Dictionary) -> bool:
 return spec(job.definition).is_empty() or job.pan_loaded.size()==job.definition.inputs.size()
static func quality(job: Dictionary,score: float) -> float:
 var data:=spec(job.definition)
 if data.is_empty() or score<=0:return score
 return maxf(25.0,score-float(data.stir_penalty)*(1.0-float(job.pan_turns)/float(data.stir_target)))
## The preparation list is a reversible draft until the first heat step.
static func can_start(job: Dictionary) -> bool:
 var data:=spec(job.definition)
 if data.is_empty():return true
 for input in job.definition.inputs:
  if not data.late_additions.has(input.definition_id) and not input.definition_id in job.pan_loaded:return false
 return true
static func input_consumed(job: Dictionary,input: Dictionary) -> bool:
 if job.inputs_consumed:return true
 if spec(job.definition).is_empty() or int(job.step_index)==0:return false
 return job.get("pan_loaded") is Array and str(job.definition.inputs[int(input.requirement_index)].definition_id) in job.pan_loaded
static func duration(job: Dictionary,base: float) -> float:
 var result:=base
 for material in job.get("pan_additions",{}):
  result=maxf(result,float(job.pan_additions[material].elapsed)+base*float(spec(job.definition).late_additions[material]))
 return result
static func valid_saved(job: Dictionary) -> bool:
 var data:=spec(job.definition)
 if data.is_empty():return not job.has("pan_loaded") and not job.has("pan_turns") and not job.has("pan_additions")
 if not job.get("pan_loaded") is Array or not job.get("pan_additions") is Dictionary or not ContentValidation.integer(job.get("pan_turns")) or not ContentValidation.bounded(job.pan_turns,0,data.stir_target):return false
 var seen:={}
 for material in job.pan_loaded:
  if not material is String or seen.has(material) or not job.definition.inputs.any(func(input):return input.definition_id==material):return false
  seen[material]=true
 if int(job.step_index)==0:return int(job.pan_turns)==0 and job.pan_additions.is_empty() and not job.inputs_consumed
 if not can_start(job) or job.step_results.is_empty() or not job.step_results[0].get("pan_loaded") is Array or job.inputs_consumed!=all_loaded(job):return false
 var initial: Array=job.step_results[0].pan_loaded
 if initial.size()>job.pan_loaded.size() or initial!=job.pan_loaded.slice(0,initial.size()):return false
 var deferred: Array=job.pan_loaded.slice(initial.size())
 if deferred.size()!=job.pan_additions.size():return false
 var base:=float(job.definition.steps[1].duration)
 var previous:=0.0;var previous_at:=float(job.started_at)
 for material in deferred:
  if not data.late_additions.has(material):return false
  var proof: Variant=job.pan_additions.get(material)
  if not proof is Dictionary or not CharacterLifeValidation.keys(proof,["elapsed","at"]):return false
  if not ContentValidation.bounded(proof.elapsed,previous,base) or not ContentValidation.bounded(proof.at,previous_at,float(job.last_world_minutes)):return false
  previous=float(proof.elapsed);previous_at=float(proof.at)
 if job.definition.steps[int(job.step_index)].kind=="passive_heat":
  if float(job.elapsed)+0.001<previous or float(job.elapsed)>duration(job,base)+0.001:return false
  if not all_loaded(job) and (float(job.elapsed)>base or (float(job.elapsed)>=base and job.heat!="off")):return false
 if job.definition.steps[int(job.step_index)].kind=="batch_hold":
  if not all_loaded(job) or job.step_results.size()<2 or job.step_results[1].get("pan_turns")!=job.pan_turns or job.step_results[1].get("pan_additions")!=job.pan_additions:return false
  if not is_equal_approx(float(job.step_results[1].elapsed),duration(job,base)) or previous_at>float(job.ready_at):return false
 return true
