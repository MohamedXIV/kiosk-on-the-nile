class_name BatchSizing
extends RefCounted
## Authored profiles freeze quantities, timing and technique at job start.
## Capacity is a gameplay portion ceiling on the real utensil or heating device.
static func sizes(recipe: Dictionary) -> Array[int]:
 var result: Array[int]=[]
 for key in recipe.get("batch_sizes",{}):result.append(int(key))
 result.sort()
 return result

static func valid(recipe: Dictionary) -> bool:
 if not recipe.has("batch_sizes"):return not recipe.has("selected_batch_size") and not recipe.has("default_batch_size") and not recipe.has("batch_process")
 var profiles: Variant=recipe.batch_sizes
 if not RecipeProcesses.supports(recipe) or not profiles is Dictionary or profiles.size()<2 or profiles.size()>6:return false
 var base: Variant=recipe.get("default_batch_size")
 if not ContentValidation.integer(base) or not profiles.has(str(int(base))):return false
 var selected: Variant=recipe.get("selected_batch_size",base)
 if not ContentValidation.integer(selected) or not profiles.has(str(int(selected))) or recipe.get("portions")!=selected:return false
 var materials: Dictionary={}
 for input in recipe.inputs:
  if materials.has(input.definition_id):return false
  materials[input.definition_id]=input.quantity
 for key in profiles:
  if not key is String or not key.is_valid_int() or key!=str(int(key)) or not ContentValidation.bounded(int(key),1,12):return false
  var quantities: Variant=profiles[key]
  if not quantities is Dictionary or quantities.size()!=materials.size():return false
  for material in materials:
   if not MaterialQuantity.valid_amount(quantities.get(material)):return false
   if key==str(int(selected)) and quantities[material]!=materials[material]:return false
 return _valid_process(recipe,profiles,str(int(selected)))

static func _valid_process(recipe: Dictionary,profiles: Dictionary,selected: String) -> bool:
 var process: Variant=recipe.get("batch_process")
 if not process is Dictionary or process.size()!=profiles.size():return false
 for key in profiles:
  var spec: Variant=process.get(key)
  if not spec is Dictionary:return false
  var durations: Variant=spec.get("durations")
  if not durations is Dictionary or durations.size()!=recipe.steps.size():return false
  for step in recipe.steps:
   var duration: Variant=durations.get(step.id)
   if not ContentValidation.bounded(duration,0,1440):return false
   if step.kind in ["prepare","passive_heat","soak"]:
    if float(duration)<=0:return false
   elif duration!=step.duration:return false
   if key==selected and duration!=step.duration:return false
  var targets: Dictionary=ChoppingPreparation.targets(recipe)
  if targets.is_empty():
   if spec.has("chopping"):return false
  else:
   var cuts: Variant=spec.get("chopping")
   if not cuts is Dictionary or cuts.size()!=targets.size():return false
   for material in targets:
    if not ContentValidation.integer(cuts.get(material)) or not ContentValidation.bounded(cuts[material],1,12):return false
    if key==selected and cuts[material]!=targets[material]:return false
  var pan:=PanPreparation.spec(recipe)
  if pan.is_empty():
   if spec.has("stir_target"):return false
  elif not ContentValidation.integer(spec.get("stir_target")) or not ContentValidation.bounded(spec.stir_target,1,12) or (key==selected and spec.stir_target!=pan.stir_target):return false
  if spec.size()!=1+int(not targets.is_empty())+int(not pan.is_empty()):return false
 return true

static func apply(recipe: Dictionary, selected: int) -> ActionResult:
 if selected==0:return ActionResult.success({"definition":recipe})
 if not valid(recipe) or not recipe.get("batch_sizes",{}).has(str(selected)):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"invalid_batch_size")
 var frozen:=recipe.duplicate(true)
 frozen.selected_batch_size=selected;frozen.portions=selected
 for input in frozen.inputs:input.quantity=int(frozen.batch_sizes[str(selected)][input.definition_id])
 var process: Dictionary=frozen.batch_process[str(selected)]
 for step in frozen.steps:step.duration=process.durations[step.id]
 if frozen.has("chopping"):frozen.chopping=process.chopping.duplicate(true)
 if frozen.has("pan_workspace"):frozen.pan_workspace.stir_target=process.stir_target
 return ActionResult.success({"definition":frozen})

static func matches_authored(frozen: Dictionary, authored: Dictionary) -> bool:
 if not authored.has("batch_sizes"):return not frozen.has("batch_sizes") and not frozen.has("selected_batch_size") and not frozen.has("batch_process")
 return valid(frozen) and frozen.get("batch_sizes")==authored.batch_sizes and frozen.get("default_batch_size")==authored.default_batch_size and frozen.get("batch_process")==authored.batch_process

## Check the actual mounted utensil, or the actual selected heating endpoint.
## This is not the equipment service's simultaneous-job capacity.
static func capacity_check(recipe: Dictionary,definitions: Dictionary,records: Dictionary,devices: Dictionary,utensil_id: String) -> ActionResult:
 if not RecipeProcesses.supports(recipe):return ActionResult.success()
 var host: Dictionary={}
 if recipe.has("cookware_definition"):
  host=records.get(utensil_id,{})
  if host.get("definition_id")!=recipe.cookware_definition:return CookwareBinding.missing(str(recipe.cookware_definition))
 else:
  for step in recipe.steps:
   if step.kind=="passive_heat":
    host=CookingSlots.resolve(str(devices.get(step.capability,"")),records,definitions);break
 var limit:=int(definitions.get(host.get("definition_id",""),{}).get("batch_capacity",0))
 if int(recipe.portions)>limit:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"batch_capacity_exceeded",{"limit":limit})
 return ActionResult.success()
