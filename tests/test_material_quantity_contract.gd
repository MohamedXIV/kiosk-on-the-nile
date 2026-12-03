extends SceneTree
const Quantity = preload("res://game/items/material_quantity.gd")
var assertions := 0
var failures := 0

func _init() -> void:
 check(Quantity.valid_dimension("mass"),"mass")
 check(Quantity.valid_dimension("volume"),"volume")
 check(Quantity.valid_dimension("count"),"count")
 check(not Quantity.valid_dimension("portion"),"legacy portions rejected")
 for value in [null,true,"100",0,-1,1.5,INF,NAN,1000000001]:
  check(not Quantity.valid_amount(value),"invalid amount: %s" % str(value))
 check(Quantity.valid_amount(100.0),"exact JSON number")
 check(Quantity.valid_amount(1000000000),"upper limit")
 check(Quantity.package_total(100,3)==300,"three 100g packs")
 check(Quantity.package_total(500,2)==1000,"two 500ml packs")
 check(Quantity.package_total(6,2)==12,"two six-piece packs")
 check(Quantity.package_total(1000000000,2)==0,"overflow rejected")
 check(Quantity.package_total(100,-1)==0,"negative pack count rejected")
 check(Quantity.package_total(4,0)==0,"zero pack count rejected")
 check(Quantity.display_parts("mass",100-3*4)=={"number":"88","unit":"g"},"illustrative tea remainder")
 check(Quantity.display_parts("mass",1000)=={"number":"1","unit":"kg"},"exact kg")
 check(Quantity.display_parts("mass",1250)=={"number":"1.25","unit":"kg"},"fractional kg")
 check(Quantity.display_parts("volume",1001)=={"number":"1.001","unit":"l"},"no display rounding")
 check(Quantity.display_parts("volume",500)=={"number":"500","unit":"ml"},"ml")
 check(Quantity.display_parts("count",6)=={"number":"6","unit":"count"},"count display")
 check(Quantity.display_parts("mass",0)=={"number":"0","unit":"g"},"empty remainder")
 check(Quantity.display_parts("mass",-1).is_empty(),"negative remainder rejected")
 check(Quantity.display_parts("mass",1.2).is_empty(),"fractional canonical amount rejected")
 check(Quantity.display_parts("portion",10).is_empty(),"legacy quantity not relabelled")
 print("Material quantity contract: %d assertions, %d failures" % [assertions,failures])
 quit(1 if failures else 0)

func check(condition: bool, message: String) -> void:
 assertions+=1
 if not condition:
  failures+=1
  printerr("FAIL: ",message)
