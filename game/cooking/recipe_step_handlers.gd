class_name RecipeStepHandlers
extends RefCounted
## Finite step operations. These return evidence; they never mutate owners.
static func apply(step: Dictionary, job: Dictionary, action_id: StringName, _evidence: Dictionary) -> ActionResult:
 if str(action_id)!=str(step.action):return ActionResult.failure(ActionResult.Code.INVALID_STAGE,&"invalid_cooking_stage")
 var elapsed := float(job.elapsed)
 if elapsed<float(step.get("duration",0)):return ActionResult.failure(ActionResult.Code.TOO_EARLY,&"too_early")
 var grade := 3
 if step.has("burnt_after") and elapsed>=float(step.burnt_after):grade=0
 elif step.has("okay_until") and elapsed>float(step.okay_until):grade=1
 elif step.has("good_until") and elapsed>float(step.good_until):grade=2
 return ActionResult.success({"advance":true,"grade":grade,"elapsed":elapsed})
static func technique(job: Dictionary) -> int:
 var definition: Dictionary=job.definition
 if definition.get("quality",{}).get("kind")=="two_sides":
  var timing: Dictionary=definition.quality
  var a := float(job.step_results[0].elapsed) if not job.step_results.is_empty() else 0.0
  var b := float(job.elapsed)
  if a+b>float(timing.burnt_after):return 0
  if a>=float(timing.excellent_a_min) and a<=float(timing.excellent_a_max) and b>=float(timing.excellent_b_min) and b<=float(timing.excellent_b_max):return 3
  if a+b>=float(timing.good_total_min) and a+b<=float(timing.good_total_max):return 2
  return 1
 var grade := TeaMeasurement.stir_grade(job)
 for result in job.step_results:
  if result.get("assess",true):grade=mini(grade,int(result.grade))
 return grade

## Completed tea must retain the actual step/stir evidence, not a strength grade.
static func valid_tea_result(job: Dictionary) -> bool:
 var steps: Array=job.definition.steps
 var results: Array=job.step_results
 if results.size()!=steps.size() or not job.inputs_consumed or not job.get("result_snapshot") is Dictionary:return false
 for index in range(steps.size()):
  var step: Dictionary=steps[index]
  var record: Dictionary=results[index]
  var hygiene: Variant=record.get("hygiene_evidence",{})
  if not hygiene is Dictionary or not ContentValidation.integer(hygiene.get("penalty",0)) or not ContentValidation.bounded(hygiene.get("penalty",0),0,1):return false
  var assessed := apply(step,{"elapsed":record.elapsed},StringName(step.action),{})
  if not assessed.ok or record.step_id!=step.id or record.get("assess")!=step.get("assess",true) or record.grade!=assessed.details.grade:return false
 for input in job.input_evidence:
  if not ContentValidation.integer(input.attributes.get("hygiene_penalty",0)) or not ContentValidation.bounded(input.attributes.get("hygiene_penalty",0),0,1):return false
 var proof: Dictionary=job.result_snapshot
 var grade := technique(job)
 var quality := RecipeProcesses.initial_quality(job,grade)
 var score := RecipeProcesses.grade_for(quality)
 return proof.get("technique_grade")==grade and proof.get("step_evidence")==results and proof.get("sugar_id")==job.sugar_id and ContentValidation.number(proof.get("initial_quality")) and is_equal_approx(float(proof.initial_quality),quality) and proof.get("quality_score")==score and proof.get("quality_key")==job.definition.quality_keys[score] and job.get("result_quality")==score
