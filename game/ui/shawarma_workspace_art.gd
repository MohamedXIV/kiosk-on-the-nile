extends CookingFeedbackSurface
## Tactile pixel-art shawarma spit, marinating fridge & animated slicing preview.
const SURFACE:=Vector2(360,140)
var accepts: Callable
var transfer: Callable
var _state: Dictionary={}
func _init() -> void:
 custom_minimum_size.y=150;mouse_filter=Control.MOUSE_FILTER_STOP
func update_state(value: Dictionary) -> void:
 if _state==value:return
 _state=value.duplicate(true)
 set_ambient_heat(bool(_state.get("heat_on",false)) and str(_state.get("kind",""))=="batch_heat")
 queue_redraw()
func _factor() -> float:return minf(size.x/SURFACE.x,size.y/SURFACE.y)
func _can_drop_data(position: Vector2,data: Variant) -> bool:
 var point: Vector2=(position-(size-SURFACE*_factor())*0.5)/maxf(0.001,_factor())
 var ok: bool = _state.get("transfer") in ["store","load"] and Rect2(115,8,130,124).has_point(point) and accepts.is_valid() and bool(accepts.call(data))
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():
  pulse("sizzle")
  transfer.call(data)
func _draw() -> void:
 var factor:=_factor();draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#cdb38e"))
 for y in [18,53,88,123]:draw_line(Vector2(0,y),Vector2(360,y),Color("#b49a74"))
 var kind:=str(_state.get("kind","prepare"));var target:=str(_state.get("transfer",""));var ratio:=float(_state.get("ratio",0))
 if kind=="cold_wait" and target!="load":
  draw_rect(Rect2(115,8,130,124),Color("#7a9696"));draw_rect(Rect2(125,18,110,104),Color("#dbe8e5"));draw_line(Vector2(125,92),Vector2(235,92),Color("#829d9c"),3)
  if target=="store" or not _state.get("present",true):
   draw_drop_highlight(Rect2(115,8,130,124), drop_highlight or target=="store")
   draw_stage_border(SURFACE)
   return
 if kind=="batch_heat" or target=="load":
  draw_rect(Rect2(115,8,130,124),Color("#575c58"));draw_rect(Rect2(123,15,114,105),Color("#a5aaa2"));draw_line(Vector2(180,16),Vector2(180,112),Color("#5a615c"),4)
  if target=="load":
   draw_drop_highlight(Rect2(115,8,130,124), true)
   draw_stage_border(SURFACE)
   return
  if _state.get("heat_on",false):
   for y in [30,54,78,102]:draw_rect(Rect2(129,y,5,15),Color("#ee9c55"))
   draw_feedback_steam(Vector2(180, 26), 18.0)
  var meat:=Color("#e0aa91").lerp(Color("#a66838"),ratio)
  meat=meat.darkened(float(_state.get("overdone",0))*0.35)
  if not _state.get("sellable",true):meat=meat.darkened(0.45)
  var width:=38.0*float(_state.get("portions",0))/maxf(1.0,float(_state.get("total",1)))
  for n in range(9):
   var half:=maxf(7,width-float(n)*2)
   draw_line(Vector2(180-half,30+n*9),Vector2(180+half,30+n*9),meat.darkened(float(n%3)*0.07),10,true)
  if _state.get("slicing",false):draw_line(Vector2(224,42),Vector2(201,95),Color("#e9eee9"),5,true)
  draw_drop_highlight(Rect2(115,8,130,124), drop_highlight)
  draw_feedback_ripple(Vector2(180, 68), 48.0, pulse_fraction("sizzle"))
  draw_mastery_sparkles(Vector2(180, 66))
  draw_stage_border(SURFACE)
  return
 if kind=="assemble":
  draw_circle(Vector2(180,70),51,Color("#e8d0a2"));draw_circle(Vector2(180,70),44,Color("#d2a168"))
  for n in range(14):
   var p:=Vector2(180,70)+Vector2.from_angle(n*2.4)*sqrt(float(n+1))*9
   draw_line(p-Vector2(7,3),p+Vector2(6,4),Color("#9f633a"),6,true)
  draw_stage_border(SURFACE)
  return
 draw_circle(Vector2(180,68),49,Color("#747c77"));draw_circle(Vector2(180,68),43,Color("#c3b18d"))
 for n in range(12):
  var p:=Vector2(180,68)+Vector2.from_angle(n*2.4)*sqrt(float(n+1))*10
  draw_line(p-Vector2(7,3),p+Vector2(7,4),Color("#dca184").lerp(Color("#c48e57"),ratio),9,true)
 draw_stage_border(SURFACE)
