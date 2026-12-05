class_name BurnerView
extends Node2D
## A heat source is not a cooking vessel. Draw the actual mounted pan, if any.
var _style: Dictionary = {}
var _items: ItemStore
var _host: StringName
var _pan_present := false
var _pot_present := false
var _tea_pot_present := false
var _range_utensils: Dictionary={}

func configure(data: Dictionary, _mapping: SpatialMapping) -> void:
 _style=data
 queue_redraw()

func bind(items: ItemStore, host: StringName) -> void:
 _items=items
 _host=host
 _items.changed.connect(_sync)
 _sync(_items.revision)

func _sync(_revision: int) -> void:
 var stations := _items.station_ids(_host)
 if stations.size()>1:
  var next: Dictionary={}
  for station in stations:
   next[CookingSlots.slot_id(station)]=CookwareBinding.mounted(_items,StringName(station)).get("definition_id","")
  if next!=_range_utensils:_range_utensils=next;queue_redraw()
  return
 var mounted := CookwareBinding.mounted(_items,_host)
 var present: bool = mounted.get("definition_id")=="frying_pan"
 var pot: bool = mounted.get("definition_id")=="ful_pot"
 var tea_pot: bool = mounted.get("definition_id")=="stovetop_tea_pot"
 if present==_pan_present and pot==_pot_present and tea_pot==_tea_pot_present:return
 _tea_pot_present=tea_pot
 _pan_present=present
 _pot_present=pot
 queue_redraw()

func _draw() -> void:
 if not _range_utensils.is_empty():
  _draw_range()
  return
 var body := Color(_style.get("body","#acb0ae"))
 var ink := Color("#3d4141")
 draw_rect(Rect2(-26,-17,52,25),body)
 draw_rect(Rect2(-26,1,52,9),body.darkened(0.22))
 draw_rect(Rect2(-26,-17,52,27),ink,false,1)
 draw_set_transform(Vector2(0,-8),0,Vector2(1,0.57))
 draw_circle(Vector2.ZERO,15,ink)
 draw_circle(Vector2.ZERO,10,Color("#787b76"))
 if _style.get("energy_source")=="gas":
  for angle in [0.0,PI*0.5,PI,PI*1.5]:
   draw_line(Vector2.from_angle(angle)*9,Vector2.from_angle(angle)*19,ink,3,true)
 else:
  draw_arc(Vector2.ZERO,13,0,TAU,24,Color("#a49b88"),2,true)
 if _pan_present:
  draw_line(Vector2(12,0),Vector2(31,4),ink,6,true)
  draw_circle(Vector2.ZERO,17,Color("#303536"))
  draw_circle(Vector2.ZERO,14,Color("#777c77"))
 if _pot_present:
  draw_circle(Vector2.ZERO,18,Color("#856f59"))
  draw_circle(Vector2.ZERO,15,Color("#c1a27d"))
 draw_set_transform(Vector2.ZERO)
 if _pot_present:
  draw_rect(Rect2(-15,-24,30,16),Color("#b29b7e"))
  draw_line(Vector2(-19,-17),Vector2(-14,-17),ink,3,true)
  draw_line(Vector2(14,-17),Vector2(19,-17),ink,3,true)
  draw_set_transform(Vector2(0,-24),0,Vector2(1,0.45))
  draw_circle(Vector2.ZERO,15,Color("#d7b68c"))
  draw_set_transform(Vector2.ZERO)
  draw_circle(Vector2(0,-25),3,ink)
 if _tea_pot_present:_draw_tea_pot(Vector2(0,-8))
 draw_circle(Vector2(18,5),3,ink)

func _draw_range() -> void:
 var body := Color(_style.get("body","#acb0ae"))
 var ink := Color("#3d4141")
 draw_rect(Rect2(-49,-39,98,49),body.darkened(0.15))
 draw_rect(Rect2(-49,-48,98,20),body)
 draw_rect(Rect2(-49,-48,98,58),ink,false,1)
 draw_rect(Rect2(-37,-19,74,23),ink)
 draw_rect(Rect2(-32,-16,64,17),Color("#69706b"))
 draw_line(Vector2(-28,-21),Vector2(28,-21),Color("#d4d5cf"),3,true)
 for x in [-24,0,24]:draw_circle(Vector2(x,-28),3,ink)
 _draw_range_burner(Vector2(-25,-41),str(_range_utensils.get("left","")))
 _draw_range_burner(Vector2(25,-41),str(_range_utensils.get("right","")))

func _draw_range_burner(center: Vector2, utensil: String) -> void:
 var ink := Color("#3d4141")
 draw_set_transform(center,0,Vector2(1,0.48))
 draw_circle(Vector2.ZERO,16,ink)
 draw_circle(Vector2.ZERO,10,Color("#787b76"))
 for angle in [0.0,PI*0.5,PI,PI*1.5]:draw_line(Vector2.from_angle(angle)*9,Vector2.from_angle(angle)*18,ink,3,true)
 if utensil=="frying_pan":
  draw_line(Vector2(12,0),Vector2(23,8),ink,5,true)
  draw_circle(Vector2.ZERO,17,ink)
  draw_circle(Vector2.ZERO,14,Color("#777c77"))
 draw_set_transform(Vector2.ZERO)
 if utensil=="ful_pot":
  draw_rect(Rect2(center-Vector2(14,18),Vector2(28,18)),Color("#b29b7e"))
  draw_line(center+Vector2(-18,-11),center+Vector2(-13,-11),ink,3,true)
  draw_line(center+Vector2(13,-11),center+Vector2(18,-11),ink,3,true)
  draw_set_transform(center-Vector2(0,18),0,Vector2(1,0.45))
  draw_circle(Vector2.ZERO,15,Color("#d7b68c"))
  draw_set_transform(Vector2.ZERO)
  draw_circle(center-Vector2(0,19),3,ink)

 if utensil=="stovetop_tea_pot":_draw_tea_pot(center)

func _draw_tea_pot(center: Vector2) -> void:
 var ink := Color("#3d4141")
 draw_arc(center+Vector2(12,-10),8,-PI/2,PI/2,20,ink,3,true)
 draw_colored_polygon(PackedVector2Array([center+Vector2(-9,-4),center+Vector2(-23,-18),center+Vector2(-18,-20),center+Vector2(-7,-13)]),Color("#b8bcb8"))
 draw_circle(center-Vector2(0,9),14,ink)
 draw_circle(center-Vector2(0,9),12,Color("#b8bcb8"))
 draw_line(center+Vector2(-9,-22),center+Vector2(9,-22),ink,2,true)
 draw_circle(center-Vector2(0,24),3,ink)
