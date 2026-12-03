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
