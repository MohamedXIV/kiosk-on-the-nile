class_name ChoppingPreparation
extends RefCounted
## Counts are authored per ingredient for this batch, not inventory units.
static func targets(definition: Dictionary) -> Dictionary:
 return definition.get("chopping",{})

static func valid_spec(definition: Dictionary) -> bool:
 if not definition.has("chopping"):return true
 var spec: Variant=definition.chopping
 if not spec is Dictionary or spec.is_empty() or spec.size()>4:return false
 if definition.get("process_version")!=2 or definition.steps[0].kind!="prepare":return false
 for key in spec:
  if not key is String or not ContentValidation.integer(spec[key]) or not ContentValidation.bounded(spec[key],1,12):return false
  if not definition.inputs.any(func(input):return input.definition_id==key):return false
 return true

static func initialise(job: Dictionary) -> void:
 if targets(job.definition).is_empty():return
 job["chop_counts"]={}
 for key in targets(job.definition):job.chop_counts[key]=0

static func valid_counts(counts: Variant,spec: Dictionary) -> bool:
 if not counts is Dictionary or counts.size()!=spec.size():return false
 for key in spec:
  if not ContentValidation.integer(counts.get(key)) or not ContentValidation.bounded(counts[key],0,spec[key]):return false
 return true

static func grade(job: Dictionary) -> int:
 var spec:=targets(job.definition)
 for key in spec:
  if int(job.get("chop_counts",{}).get(key,0))<int(spec[key]):return 2
 return 3

static func valid_saved(job: Dictionary) -> bool:
 var spec:=targets(job.definition)
 if spec.is_empty():return not job.has("chop_counts")
 if not valid_counts(job.get("chop_counts"),spec):return false
 if int(job.step_index)>0:
  if job.step_results.is_empty():return false
  var evidence: Variant=job.step_results[0]
  if not evidence is Dictionary or evidence.get("chop_counts")!=job.chop_counts or int(evidence.get("grade",-1))>grade(job):return false
 return true
