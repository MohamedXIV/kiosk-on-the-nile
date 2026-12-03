class_name BatchSizing
extends RefCounted
## Authored batch profiles freeze physical quantities at job start. No implicit scaling or extra inventory.
static func sizes(recipe: Dictionary) -> Array[int]:
 var result: Array[int]=[]
 for key in recipe.get("batch_sizes",{}):result.append(int(key))
 result.sort()
 return result

static func valid(recipe: Dictionary) -> bool:
 if not recipe.has("batch_sizes"):return not recipe.has("selected_batch_size") and not recipe.has("default_batch_size")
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
 return true

static func apply(recipe: Dictionary, selected: int) -> ActionResult:
 if selected==0:return ActionResult.success({"definition":recipe})
 if not valid(recipe) or not recipe.get("batch_sizes",{}).has(str(selected)):return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"invalid_batch_size")
 var frozen:=recipe.duplicate(true)
 frozen.selected_batch_size=selected;frozen.portions=selected
 for input in frozen.inputs:input.quantity=int(frozen.batch_sizes[str(selected)][input.definition_id])
 return ActionResult.success({"definition":frozen})

static func matches_authored(frozen: Dictionary, authored: Dictionary) -> bool:
 if not authored.has("batch_sizes"):return not frozen.has("batch_sizes") and not frozen.has("selected_batch_size")
 return valid(frozen) and frozen.get("batch_sizes")==authored.batch_sizes and frozen.get("default_batch_size")==authored.default_batch_size
