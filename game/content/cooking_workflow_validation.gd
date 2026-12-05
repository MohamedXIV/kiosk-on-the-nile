class_name CookingWorkflowValidation
extends RefCounted
static func validate_equipment(data: Dictionary, items: Dictionary) -> ActionResult:
 for id in data:
  var value: Variant=data[id]
  if not items.has(id) or not value is Dictionary or not value.get("capabilities") is Array or not value.get("resource_group") is String or not ContentValidation.integer(value.get("capacity")) or value.capacity<1 or not value.get("enabled_by_default") is bool:return ContentValidation.fail("equipment."+id)
  if not value.get("retired_capabilities",[]) is Array:return ContentValidation.fail("equipment.retired_capabilities")
  if ("fry" in value.capabilities or "bake" in value.capabilities) and not ContentValidation.bounded(items[id].get("batch_capacity"),1,12):return ContentValidation.fail("equipment.batch_capacity")
  if value.has("energy_source") and not value.energy_source in ["gas","electric","solid_fuel"]:return ContentValidation.fail("equipment.energy_source")
  for slot in items[id].get("cooking_slots",{}).values():
   if not slot in value.capabilities:return ContentValidation.fail("equipment.slot_capability")
  for capability in value.capabilities+value.get("retired_capabilities",[]):
   if not capability in ["heat_water","burner","griddle","fry","bake","reheat","roast_rotisserie","cold_storage","prep_surface"]:return ContentValidation.fail("equipment.capability")
 return ActionResult.success()
static func validate_recipes(recipes: Dictionary, items: ItemStore) -> ActionResult:
 if recipes.is_empty():return ContentValidation.fail("recipe_workflows.empty")
 for id in recipes:
  var recipe: Variant=recipes[id]
  if not recipe is Dictionary or not ContentValidation.integer(recipe.get("version")) or recipe.version<1 or not recipe.get("label") is String or not recipe.get("inputs") is Array or not recipe.get("steps") is Array or recipe.steps.is_empty() or not recipe.get("quality_keys") is Array or recipe.quality_keys.size()!=4:return ContentValidation.fail("recipe_workflows."+id)
  if recipe.has("process_version") and (not ContentValidation.integer(recipe.process_version) or not int(recipe.process_version) in [1,2]):return ContentValidation.fail("recipe_workflows.process_version")
  if recipe.has("allowed_locations"):
   if not recipe.allowed_locations is Array:return ContentValidation.fail("recipe_workflows.allowed_locations")
   for location in recipe.allowed_locations:
    if not location is String or location.is_empty():return ContentValidation.fail("recipe_workflows.allowed_location")
  if recipe.has("vessel_definition") and not RecipeProcesses.supports(recipe):
   if items.definition(StringName(str(recipe.vessel_definition))).get("kind")!="batch" or items.definition(StringName(str(recipe.get("filling_definition","")))).get("kind")!="ingredient" or not ContentValidation.integer(recipe.get("portions")) or recipe.portions<1 or not ContentValidation.bounded(recipe.get("slice_minutes"),0.01,1440):return ContentValidation.fail("recipe_workflows.batch")
  if not recipe.get("output") is Dictionary or not recipe.output.get("food_id") is String:return ContentValidation.fail("recipe_workflows.output")
  if recipe.get("quality",{}).get("kind")=="two_sides":
   for field in ["burnt_after","excellent_a_min","excellent_a_max","excellent_b_min","excellent_b_max","good_total_min","good_total_max"]:
    if not ContentValidation.number(recipe.quality.get(field)) or recipe.quality[field]<0:return ContentValidation.fail("recipe_workflows.quality")
  for input in recipe.inputs:
   if not input is Dictionary or items.definition(StringName(str(input.get("definition_id","")))).is_empty() or not MaterialQuantity.valid_amount(input.get("quantity")):return ContentValidation.fail("recipe_workflows.inputs")
  if id=="kebda_pane_marinated" and (LiverPreparation.profile(items._definitions).is_empty() or not recipe.inputs.any(func(i):return i.get("definition_id")==LiverPreparation.FAMILY and i.get("preparation")==LiverPreparation.MODE) or recipe.inputs.any(func(i):return i.get("definition_id")==LiverPreparation.profile(items._definitions).get("seasoning"))):return ContentValidation.fail("recipe_workflows.preparation")
  for input in recipe.inputs:
   if input.has("preparation") and (input.preparation!=LiverPreparation.MODE or id!="kebda_pane_marinated" or input.definition_id!=LiverPreparation.FAMILY):return ContentValidation.fail("recipe_workflows.preparation")
   if input.get("preparation")==LiverPreparation.MODE:
    var p:=LiverPreparation.profile(items._definitions)
    if not ContentValidation.number(input.get("quality_weight")) or not is_equal_approx(float(input.quality_weight),float(p.liver_quality_weight)+float(p.seasoning_quality_weight)):return ContentValidation.fail("recipe_workflows.preparation_weight")
   var definition:=items.definition(StringName(str(input.definition_id)))
   if definition.get("required_storage") in ["dry","cold","hand"] and input.get("required_storage")!=definition.required_storage:return ContentValidation.fail("recipe_workflows.input_storage")
   var measured := definition.has("measurement")
   if measured or input.has("quality_weight"):
    if not ContentValidation.bounded(input.get("quality_weight"),0.001,1000000):return ContentValidation.fail("recipe_workflows.quality_weight")
   if input.has("grade"):
    if not input.grade is String or not items._definitions.values().any(func(d):return d.get("material",{}).get("family")==items.ingredient_family(str(input.definition_id)) and d.get("material",{}).get("grade")==input.grade):return ContentValidation.fail("recipe_workflows.input_grade")
  if recipe.has("measurement_workspace"):
   if id!="tea" or not TeaMeasurement.valid_frozen(recipe):return ContentValidation.fail("recipe_workflows.measurement_workspace")
  elif recipe.has("measured_doses"):return ContentValidation.fail("recipe_workflows.measurement_workspace")
  if recipe.has("sugar_amounts"):
   var amounts: Variant=recipe.sugar_amounts
   var spec: Variant=recipe.get("sugar_input")
   if not amounts is Dictionary or not amounts.has(recipe.get("default_sugar")) or not spec is Dictionary or not spec.get("definition_id") is String or not spec.get("required_storage") in ["dry","cold"] or not ContentValidation.bounded(spec.get("quality_weight"),0.001,1000000):return ContentValidation.fail("recipe_workflows.sugar")
   var sugar_def := items.definition(StringName(spec.definition_id))
   if sugar_def.get("measurement",{}).get("dimension")!=MaterialQuantity.MASS or sugar_def.get("required_storage")!=spec.required_storage:return ContentValidation.fail("recipe_workflows.sugar")
   for amount in amounts.values():
    if amount!=0 and not MaterialQuantity.valid_amount(amount):return ContentValidation.fail("recipe_workflows.sugar")
   var expected := 0
   if recipe.has("selected_sugar"):
    if not amounts.has(recipe.selected_sugar):return ContentValidation.fail("recipe_workflows.sugar")
    expected=int(recipe.measured_doses.sugar) if recipe.has("measured_doses") else int(amounts[recipe.selected_sugar])
   var actual := 0
   for input in recipe.inputs:
    if input.definition_id==spec.definition_id:
     if input.required_storage!=spec.required_storage or input.get("quality_weight")!=spec.quality_weight:return ContentValidation.fail("recipe_workflows.sugar")
     actual+=int(input.quantity)
   if actual!=expected:return ContentValidation.fail("recipe_workflows.sugar")
  var known: Dictionary={}
  for step in recipe.steps:
   if not step is Dictionary or not step.get("id") is String or known.has(step.id) or not step.get("kind") in ["heat","brew","wait","prepare","assemble","pour","flip","season","cold_wait","batch_heat","soak","transfer","passive_heat","batch_hold"] or not step.get("capability") is String or not step.get("action") is String or not step.get("label") is String or not ContentValidation.number(step.get("duration")) or step.duration<0 or not step.get("after",[]) is Array:return ContentValidation.fail("recipe_workflows.step")
   for dependency in step.get("after",[]):
    if not known.has(dependency):return ContentValidation.fail("recipe_workflows.dependency_cycle")
   known[step.id]=true
   for field in ["good_until","okay_until","burnt_after"]:
    if step.has(field) and (not ContentValidation.number(step[field]) or step[field]<step.duration):return ContentValidation.fail("recipe_workflows.window")
  if recipe.has("stovetop_cookware"):
   if id!="tea" or recipe.stovetop_cookware!="stovetop_tea_pot" or not items.definition(&"stovetop_tea_pot").get("cookware",false):return ContentValidation.fail("recipe_workflows.stovetop_cookware")
  if recipe.has("cookware_definition"):
   if not recipe.cookware_definition is String or not items.definition(StringName(recipe.cookware_definition)).get("cookware",false) or (not RecipeProcesses.supports(recipe) and not (id=="tea" and recipe.get("stovetop_cookware")==recipe.cookware_definition and recipe.steps.all(func(step):return step.capability=="burner" and step.kind in ["heat","brew"]))):return ContentValidation.fail("recipe_workflows.cookware")
   # A portable vessel may move from its prep host to its heating host through
   # an explicit soak -> transfer pair. Other changes of host remain unsupported.
   var portable: bool = recipe.steps.map(func(step):return step.kind)==["prepare","soak","transfer","passive_heat","batch_hold"]
   if portable:
    if recipe.steps[0].capability==recipe.steps[2].capability or recipe.steps[0].capability!=recipe.steps[1].capability or recipe.steps[2].capability!=recipe.steps[3].capability or recipe.steps[3].capability!=recipe.steps[4].capability or recipe.steps[0].get("vessel_after")!="device":return ContentValidation.fail("recipe_workflows.cookware_station")
   else:
    for step in recipe.steps:
     if step.capability!=recipe.steps[0].capability or step.kind in ["soak","transfer"] or (step.kind=="prepare" and step.get("vessel_after")!="device"):return ContentValidation.fail("recipe_workflows.cookware_station")
  if not BatchPreparation.valid_rotisserie(recipe):return ContentValidation.fail("recipe_workflows.rotisserie")
  if not BatchSizing.valid(recipe):return ContentValidation.fail("recipe_workflows.batch_sizes")
  var process := RecipeProcesses.validate(recipe,items)
  if not process.ok:return process
 return ActionResult.success()
