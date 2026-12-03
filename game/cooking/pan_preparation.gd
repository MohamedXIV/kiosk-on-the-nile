class_name PanPreparation
extends RefCounted
## One authored workbench; the cooking job owns staged ingredients and technique.
static func spec(definition: Dictionary) -> Dictionary:
 return definition.get("pan_workspace",{})
static func valid_spec(definition: Dictionary) -> bool:
 if not definition.has("pan_workspace"):return true
 var value: Variant=definition.pan_workspace
 if not value is Dictionary or not CharacterLifeValidation.keys(value,["stir_target","stir_penalty"]):return false
 if definition.get("process_version")!=2 or definition.get("method")!="saute" or definition.steps[0].kind!="prepare":return false
 if not ContentValidation.integer(value.stir_target) or not ContentValidation.bounded(value.stir_target,1,12) or not ContentValidation.bounded(value.stir_penalty,0,20):return false
 var seen:={}
 for input in definition.inputs:
  if seen.has(input.definition_id):return false
  seen[input.definition_id]=true
 return seen.size()>0 and seen.size()<=8
static func initialise(job: Dictionary) -> void:
 if spec(job.definition).is_empty():return
 job["pan_loaded"]=[];job["pan_turns"]=0
static func all_loaded(job: Dictionary) -> bool:
 return spec(job.definition).is_empty() or job.pan_loaded.size()==job.definition.inputs.size()
static func quality(job: Dictionary,score: float) -> float:
 var data:=spec(job.definition)
 if data.is_empty() or score<=0:return score
 return maxf(25.0,score-float(data.stir_penalty)*(1.0-float(job.pan_turns)/float(data.stir_target)))
static func valid_saved(job: Dictionary) -> bool:
 var data:=spec(job.definition)
 if data.is_empty():return not job.has("pan_loaded") and not job.has("pan_turns")
 if not job.get("pan_loaded") is Array or not ContentValidation.integer(job.get("pan_turns")) or not ContentValidation.bounded(job.pan_turns,0,data.stir_target):return false
 var seen:={}
 for material in job.pan_loaded:
  if not material is String or seen.has(material) or not job.definition.inputs.any(func(input):return input.definition_id==material):return false
  seen[material]=true
 if int(job.step_index)==0:return int(job.pan_turns)==0
 if not all_loaded(job) or job.step_results.is_empty() or job.step_results[0].get("pan_loaded")!=job.pan_loaded:return false
 if job.definition.steps[int(job.step_index)].kind=="batch_hold":
  if job.step_results.size()<2 or job.step_results[1].get("pan_turns")!=job.pan_turns:return false
 return true
