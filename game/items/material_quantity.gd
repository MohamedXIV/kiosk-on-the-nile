class_name MaterialQuantity
extends RefCounted
## Canonical integer amounts: grams, milliliters, or count. Legacy unit
## quantities are not physical amounts until the complete content cutover.
const MASS := "mass"
const VOLUME := "volume"
const COUNT := "count"
const MAX_AMOUNT := 1000000000
const SCALE := 1000

static func valid_dimension(dimension: String) -> bool:
 return dimension in [MASS,VOLUME,COUNT]

static func valid_amount(amount: Variant) -> bool:
 # Godot JSON parses numbers as floats; accept exact bounded integers only.
 if not (amount is int or amount is float):return false
 return amount >= 1 and amount <= MAX_AMOUNT and amount == floorf(float(amount))

static func package_total(net_amount: Variant, packages: Variant) -> int:
 if not valid_amount(net_amount) or not valid_amount(packages):return 0
 @warning_ignore("integer_division")
 if int(packages)>MAX_AMOUNT/int(net_amount):return 0
 return int(net_amount)*int(packages)

static func display_parts(dimension: String, amount: Variant) -> Dictionary:
 # Return numeric text and a unit token; locale-specific text belongs to UI.
 if not valid_dimension(dimension) or not (amount is int or amount is float):return {}
 if amount!=0 and not valid_amount(amount):return {}
 var n := int(amount)
 if dimension==COUNT:return {"number":str(n),"unit":"count"}
 var small := "g" if dimension==MASS else "ml"
 if n<SCALE:return {"number":str(n),"unit":small}
 @warning_ignore("integer_division")
 var whole := n/SCALE
 var fraction := ("%03d" % (n%SCALE)).rstrip("0")
 return {"number":str(whole)+( "."+fraction if not fraction.is_empty() else ""),"unit":"kg" if dimension==MASS else "l"}

static func valid_measurement(value: Variant) -> bool:
 return value is Dictionary and value.size()==2 and value.get("dimension") is String and valid_dimension(value.dimension) and valid_amount(value.get("storage_amount"))

static func storage_load(definition: Dictionary, amount: Variant) -> int:
 # Capacity is an abstract physical space budget, not a sum of g, ml, and count.
 # Distinct lots are accounted for separately; a partial lot still takes space.
 if not valid_amount(amount):return -1
 if not definition.has("measurement"):return int(amount)
 var spec: Variant=definition.measurement
 if not valid_measurement(spec) or definition.get("kind")!="ingredient":return -1
 @warning_ignore("integer_division")
 return (int(amount)+int(spec.storage_amount)-1)/int(spec.storage_amount)

static func fit_amount(definition: Dictionary, amount: Variant, free_slots: int) -> int:
 if free_slots<=0 or storage_load(definition,amount)<0:return 0
 if not definition.has("measurement"):return mini(int(amount),free_slots)
 var per_slot := int(definition.measurement.storage_amount)
 # Compare the rounded load first; multiplication is then bounded by amount.
 if storage_load(definition,amount)<=free_slots:return int(amount)
 return free_slots*per_slot
