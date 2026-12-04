class_name ServingWorkspaceArt
extends Control
## A preview of a single staged portion, never an owner of food or stock.
const SURFACE:=Vector2(360,136)
const CENTER:=Vector2(180,68)
var accepts: Callable
var transfer: Callable
var food_id: String=""
var _draft: Dictionary={}
func _init() -> void:
 custom_minimum_size.y=148;mouse_filter=Control.MOUSE_FILTER_STOP
func update_state(draft: Dictionary) -> void:
 if _draft==draft:return
 _draft=draft.duplicate(true);queue_redraw()
func _factor() -> float:return minf(size.x/SURFACE.x,size.y/SURFACE.y)
func _point(position: Vector2) -> Vector2:return (position-(size-SURFACE*_factor())*0.5)/maxf(0.001,_factor())
func _can_drop_data(position: Vector2,data: Variant) -> bool:
 return Rect2(76,10,208,116).has_point(_point(position)) and accepts.is_valid() and accepts.call(data)
func _drop_data(position: Vector2,data: Variant) -> void:
 if _can_drop_data(position,data) and transfer.is_valid():transfer.call(data)
func _oval(center: Vector2,radii: Vector2,color: Color) -> void:
 var points:=PackedVector2Array()
 for i in range(48):points.append(center+Vector2.from_angle(TAU*float(i)/48)*radii)
 draw_colored_polygon(points,color)
func _draw() -> void:
 var factor:=_factor();draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#cbb18a"))
 for y in [17,51,85,119]:draw_line(Vector2(0,y),Vector2(360,y),Color("#b59b75"),1)
 draw_rect(Rect2(76,10,208,116),Color("#e2cdab"));draw_rect(Rect2(76,10,208,116),Color("#8b755a"),false,1.5)
 var format: String=_draft.get("format","")
 if format.is_empty():
  draw_arc(CENTER,40,0,TAU,48,Color("#a68c68"),2,true);draw_line(CENTER-Vector2(10,0),CENTER+Vector2(10,0),Color("#a68c68"),2);draw_line(CENTER-Vector2(0,10),CENTER+Vector2(0,10),Color("#a68c68"),2);return
 if format=="sandwich":
  _oval(CENTER,Vector2(86,39),Color("#92663f"));_oval(CENTER-Vector2(0,3),Vector2(83,36),Color("#d5a15d"));_oval(CENTER-Vector2(0,4),Vector2(74,27),Color("#f3d69e"))
 elif format=="sandwich_fino":
  _oval(CENTER,Vector2(92,29),Color("#98683d"));_oval(CENTER-Vector2(0,3),Vector2(89,26),Color("#d3a05f"));_oval(CENTER-Vector2(0,4),Vector2(80,17),Color("#f2d7a0"))
 else:
  _oval(CENTER,Vector2(72,50),Color("#8a8e87"));_oval(CENTER-Vector2(0,3),Vector2(69,47),Color("#f0eee2"));_oval(CENTER-Vector2(0,3),Vector2(56,36),Color("#c9cbc1"))
 if _draft.get("scooped",false):
  for i in range(24+12*(int(_draft.get("filling_units",1))-1)):
   var p:=CENTER+Vector2.from_angle(i*2.39996)*sqrt(float(i+1))*Vector2(12,5.5)
   draw_set_transform((size-SURFACE*factor)*0.5+p*factor,float(i)*0.71,Vector2.ONE*factor)
   if food_id=="sausage" and i%5!=0:
    draw_line(Vector2(-5,0),Vector2(5,0),Color("#63351f"),9,true)
    draw_line(Vector2(-5,0),Vector2(5,0),Color("#a45c37"),7,true)
   else:
    draw_rect(Rect2(-7,-4,14,8),Color("#738447" if i%5==0 else "#79452c"));draw_rect(Rect2(-7,-4,14,8),Color("#513824"),false,0.7)
  draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
  if "cheese" in _draft.get("additions",[]):
   for x in [-35,-12,12,35]:draw_line(CENTER+Vector2(x,-15),CENTER+Vector2(x+10,13),Color("#f3d58a"),4,true)
  if "chili" in _draft.get("additions",[]):
   for x in [-40,-20,0,20,40]:draw_circle(CENTER+Vector2(x,6*sin(float(x))),3.5,Color("#ae422b"))
  if "tahini" in _draft.get("additions",[]):
   for x in [-42,-21,0,21,42]:draw_line(CENTER+Vector2(x,-10),CENTER+Vector2(x+7,8),Color("#e5d5af"),4,true)
  if "pickles" in _draft.get("additions",[]):
   for x in [-32,-8,16,40]:
    draw_circle(CENTER+Vector2(x,5),7,Color("#667f37"));draw_circle(CENTER+Vector2(x,5),4,Color("#adba69"))
 if _draft.get("takeaway",false):
  draw_colored_polygon(PackedVector2Array([Vector2(94,40),Vector2(150,100),Vector2(242,100),Vector2(266,44),Vector2(266,116),Vector2(94,116)]),Color("#ece4cf"))
  draw_line(Vector2(94,40),Vector2(150,100),Color("#ad9e82"),1.5);draw_line(Vector2(266,44),Vector2(242,100),Color("#ad9e82"),1.5)
