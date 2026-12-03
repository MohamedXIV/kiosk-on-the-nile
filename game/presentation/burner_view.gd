class_name BurnerView
extends Node2D
## A heat source is not a cooking vessel. Draw the actual mounted pan, if any.
var _style: Dictionary = {}
var _items: ItemStore
var _host: StringName
var _pan_present := false
var _pot_present := false

func configure(data: Dictionary, _mapping: SpatialMapping) -> void:
 _style=data
 queue_redraw()

func bind(items: ItemStore, host: StringName) -> void:
 _items=items
 _host=host
 _items.changed.connect(_sync)
 _sync(_items.revision)

func _sync(_revision: int) -> void:
 var mounted := CookwareBinding.mounted(_items,_host)
 var present: bool = mounted.get("definition_id")=="frying_pan"
 var pot: bool = mounted.get("definition_id")=="ful_pot"
 if present==_pan_present and pot==_pot_present:return
 _pan_present=present
 _pot_present=pot
 queue_redraw()

func _draw() -> void:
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
 draw_circle(Vector2(18,5),3,ink)
