class_name ChoppingBoard
extends CookingFeedbackSurface
## The board depicts reserved ingredients and actual job-owned cut counts.
var materials: Array=[]
var targets: Dictionary={}
var counts: Dictionary={}
var cut: Callable
var _gesture:=StraightCutGesture.new()
var _material:=""
const BOARD:=Vector2(360,144)
func _init() -> void:
 mouse_filter=Control.MOUSE_FILTER_STOP
 custom_minimum_size.y=190
func configure(spec: Dictionary,action: Callable) -> void:
 targets=spec.duplicate(true);materials=targets.keys();cut=action
 queue_redraw()
func update_counts(value: Dictionary) -> void:
 if counts==value:return
 counts=value.duplicate(true);queue_redraw()
func _factor() -> float:return minf(size.x/BOARD.x,size.y/BOARD.y)
func _local_point(point: Vector2) -> Vector2:
 return (point-(size-BOARD*_factor())*0.5)/maxf(0.001,_factor())
func _lane(index: int) -> Rect2:
 var width:=BOARD.x/maxi(1,materials.size())
 var visual_index:=materials.size()-1-index if is_layout_rtl() else index
 return Rect2(visual_index*width+12,12,width-24,120)
func cut_lane(index: int) -> Rect2:
 var lane:=_lane(index);var key: String=materials[index]
 var x:=lane.position.x+7+(lane.size.x-14)*(int(counts.get(key,0))+1)/float(int(targets[key])+1)
 return Rect2(x-10,lane.position.y,20,lane.size.y)
func _gui_input(event: InputEvent) -> void:
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   var point:=_local_point(event.position)
   for index in range(materials.size()):
    var key: String=materials[index]
    if int(counts.get(key,0))<int(targets[key]) and _gesture.begin(point,cut_lane(index)):
     _material=key;accept_event();queue_redraw();break
  else:
   _gesture.reset();queue_redraw()
 elif event is InputEventMouseMotion and _gesture.active:
  if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:_gesture.reset();return
  if _gesture.feed(_local_point(event.position)) and cut.is_valid():cut.call(_material)
  accept_event();queue_redraw()
func _draw() -> void:
 var factor:=_factor()
 draw_set_transform((size-BOARD*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,BOARD),Color("#d1b28b"))
 for y in [16,48,80,112]:draw_line(Vector2(0,y),Vector2(360,y),Color("#c2a17b"),1)
 for index in range(materials.size()):
  var key: String=materials[index];var lane:=_lane(index);var center:=lane.get_center()
  var color:=Color("#874533") if key=="kebda_portion" else Color("#b66b48") if key=="sausage" else Color("#e7dfc9") if key=="onion" else Color("#659447")
  var amount:=int(counts.get(key,0));var goal:=int(targets[key]);var length:=lane.size.x-14
  var width:=length/(goal+1)
  for n in range(amount+1):
   var piece_width:=width if n<amount else length-amount*width
   var rect:=Rect2(center.x-length*0.5+n*width+1,center.y-23,piece_width-2,46)
   var x:=rect.position.x;var y:=rect.position.y;var w:=rect.size.x;var h:=rect.size.y
   var outline:=PackedVector2Array([Vector2(x,y+h*0.14),Vector2(x+w*0.20,y),Vector2(x+w*0.85,y+h*0.04),Vector2(x+w,y+h*0.18),Vector2(x+w,y+h*0.86),Vector2(x+w*0.76,y+h),Vector2(x+w*0.18,y+h*0.95),Vector2(x,y+h*0.78)])
   if key=="sausage":
    draw_line(Vector2(x+h*0.12,y+h*0.5),Vector2(x+w-h*0.12,y+h*0.5),color.darkened(0.35),h*0.68,true)
    draw_line(Vector2(x+h*0.12,y+h*0.5),Vector2(x+w-h*0.12,y+h*0.5),color,h*0.57,true)
   else:
    draw_colored_polygon(outline,color);outline.append(outline[0]);draw_polyline(outline,color.darkened(0.35),1,true)
   if key=="onion":
    for fraction in [0.35,0.65]:draw_line(Vector2(x+1,y+h*fraction),Vector2(x+w-1,y+h*fraction),Color("#c9bcae"),1,true)
   elif key=="green_pepper":
    draw_line(Vector2(x+2,y+h*0.25),Vector2(x+w-2,y+h*0.25),Color("#9eb66a"),2,true)
   else:draw_line(Vector2(x+2,y+h*0.3),Vector2(x+w-2,y+h*0.35),Color("#ac6851"),2,true)
  if amount<goal:
   var x:=cut_lane(index).get_center().x
   draw_dashed_line(Vector2(x,lane.position.y+4),Vector2(x,lane.end.y-4),Color("#ffe28a"),2.5,5)
   draw_circle(Vector2(x,lane.position.y+10),3.5,Color("#e5b94e"))
   draw_circle(Vector2(x,lane.end.y-10),3.5,Color("#e5b94e"))
  for n in range(goal):draw_circle(Vector2(center.x+(n-(goal-1)*0.5)*12,120),4,Color("#52794e") if n<amount else Color("#8b7661"))

  if feedback_subject==key and pulse_fraction("cut")>0.0:
   var strength:=pulse_fraction("cut")
   var x:=center.x-length*0.5+amount*width
   var tip:=Vector2(x,center.y-10-24.0*(1.0-strength))
   draw_line(Vector2(x,center.y-22),Vector2(x,center.y+22),Color(1.0,0.91,0.72,strength),2,true)
   draw_line(tip,tip+Vector2(22,-13),Color("#c9d0ca"),9,true)
   draw_line(tip+Vector2(22,-13),tip+Vector2(36,-21),Color("#5a4637"),7,true)
 draw_mastery_sparkles(BOARD * 0.5)
 draw_stage_border(BOARD)
