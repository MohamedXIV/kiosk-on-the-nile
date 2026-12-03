class_name FillingSize
extends RefCounted
## Amounts in standard filling units; physical batch remainder is authoritative.
static func valid_spec(definition: Dictionary) -> bool:
 if not definition.has("filling_sizes"):return true
 var spec: Variant=definition.filling_sizes
 if not RecipeProcesses.supports(definition) or not spec is Dictionary or spec.is_empty():return false
 for format in spec:
  if not format in ["sandwich","sandwich_fino"]:return false
  var amounts: Variant=spec[format]
  if not amounts is Array or amounts.is_empty() or amounts[0]!=1:return false
  var previous:=0
  for amount in amounts:
   if not ContentValidation.integer(amount) or not ContentValidation.bounded(amount,1,12) or int(amount)<=previous:return false
   previous=int(amount)
 return true
static func allowed(definition: Dictionary,format: String,units: Variant) -> bool:
 if not ContentValidation.integer(units):return false
 for amount in definition.get("filling_sizes",{}).get(format,[1]):
  if int(amount)==int(units):return true
 return false
static func next_amount(definition: Dictionary,format: String,current: int,remaining: int) -> int:
 for amount in definition.get("filling_sizes",{}).get(format,[1]):
  if int(amount)>current and int(amount)<=remaining:return int(amount)
 return current
