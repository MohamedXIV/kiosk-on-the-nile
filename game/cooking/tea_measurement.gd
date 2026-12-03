class_name TeaMeasurement
extends RefCounted
## Authored dose rules; the frozen recipe inputs remain the stock authority.
static func valid_spec(spec: Variant, recipe: Dictionary) -> bool:
 if not spec is Dictionary or not spec.get("tea_grades") is Dictionary or not spec.get("sugar_labels") is Dictionary:return false
 if spec.tea_grades.is_empty() or spec.sugar_labels.is_empty() or not recipe.has("sugar_amounts"):return false
 if not ContentValidation.integer(spec.get("stir_turns")) or not ContentValidation.bounded(spec.stir_turns,1,8):return false
 for key in ["tea_step","sugar_step"]:
  if not MaterialQuantity.valid_amount(spec.get(key)):return false
 for key in spec.tea_grades:
  if not str(key).is_valid_int() or str(int(key))!=key or not MaterialQuantity.valid_amount(int(key)) or int(key)%int(spec.tea_step)!=0 or not ContentValidation.integer(spec.tea_grades[key]) or not ContentValidation.bounded(spec.tea_grades[key],1,3):return false
 for key in spec.sugar_labels:
  if not str(key).is_valid_int() or str(int(key))!=key or (int(key)!=0 and not MaterialQuantity.valid_amount(int(key))) or int(key)%int(spec.sugar_step)!=0 or not recipe.sugar_amounts.has(spec.sugar_labels[key]):return false
  if (int(key)==0)!=(spec.sugar_labels[key]=="none"):return false
 for kind in ["tea","sugar"]:
  var values: Dictionary=spec.tea_grades if kind=="tea" else spec.sugar_labels
  var step := int(spec[kind+"_step"])
  if max_dose(values)!=step*(values.size() if kind=="tea" else values.size()-1):return false
 return spec.sugar_labels.get("0")=="none"

static func max_dose(values: Dictionary) -> int:
 var result := 0
 for key in values:result=maxi(result,int(key))
 return result

static func valid_doses(spec: Dictionary,doses: Variant) -> bool:
 return doses is Dictionary and doses.size()==2 and ContentValidation.integer(doses.get("tea")) and ContentValidation.integer(doses.get("sugar")) and spec.tea_grades.has(str(int(doses.tea))) and spec.sugar_labels.has(str(int(doses.sugar)))

static func apply(recipe: Dictionary,doses: Dictionary) -> ActionResult:
 var spec: Dictionary=recipe.get("measurement_workspace",{})
 if not valid_spec(spec,recipe) or not valid_doses(spec,doses):return ActionResult.failure(ActionResult.Code.INVALID_CONTENT,&"invalid_tea_dose")
 var frozen := recipe.duplicate(true)
 var selected: Array=[]
 for input in frozen.inputs:
  if input.definition_id=="tea_portion":
   input.quantity=int(doses.tea);selected.append(input)
  elif input.definition_id!=frozen.sugar_input.definition_id:selected.append(input)
 if int(doses.sugar)>0:
  var sugar: Dictionary=frozen.sugar_input.duplicate(true);sugar.quantity=int(doses.sugar);selected.append(sugar)
 frozen.inputs=selected
 frozen.selected_sugar=spec.sugar_labels[str(int(doses.sugar))]
 frozen.measured_doses={"tea":int(doses.tea),"sugar":int(doses.sugar)}
 return ActionResult.success({"definition":frozen})

static func valid_frozen(recipe: Dictionary) -> bool:
 var spec: Variant=recipe.measurement_workspace
 if not valid_spec(spec,recipe):return false
 var tea:=0
 var count:=0
 for input in recipe.inputs:
  if input.definition_id=="tea_portion":tea+=int(input.quantity);count+=1
 if count!=1:return false
 if not recipe.has("measured_doses"):return spec.tea_grades.has(str(tea))
 var doses: Variant=recipe.measured_doses
 if not valid_doses(spec,doses) or recipe.get("selected_sugar")!=spec.sugar_labels[str(int(doses.sugar))]:return false
 return tea==int(doses.tea)

static func technique(recipe: Dictionary) -> int:
 if not recipe.has("measured_doses"):return 3
 return int(recipe.measurement_workspace.tea_grades[str(int(recipe.measured_doses.tea))])

## Stirring is an optional preparation operation for measured sweet tea only.
static func stir_target(recipe: Dictionary) -> int:
 if int(recipe.get("measured_doses",{}).get("sugar",0))<=0:return 0
 return int(recipe.get("measurement_workspace",{}).get("stir_turns",0))

static func valid_stir_state(job: Dictionary) -> bool:
 var count: Variant=job.get("stir_turns",0)
 if not ContentValidation.integer(count) or count<0 or count>stir_target(job.definition):return false
 if count>0 and (job.recipe_id!="tea" or not job.inputs_consumed or job.definition.steps[int(job.step_index)].kind!="brew"):return false
 if stir_target(job.definition)>0 and job.status=="completed":
  if job.step_results.is_empty() or not job.step_results[-1] is Dictionary or job.step_results[-1].get("stir_turns")!=count:return false
 return true

static func stir_grade(job: Dictionary) -> int:
 var target := stir_target(job.definition)
 return 2 if target>0 and int(job.get("stir_turns",0))<target else 3
