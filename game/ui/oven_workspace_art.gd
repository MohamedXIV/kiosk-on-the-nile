extends CookingFeedbackSurface
## Tactile pixel-art oven with animated glow and real Drag-and-Drop tray loading.
const SURFACE:=Vector2(360,140)
const OVEN_TARGET:=Rect2(112,24,136,100)
var accepts: Callable
var transfer: Callable
var _state: Dictionary={}
func _init() -> void:
 custom_minimum_size.y=150;mouse_filter=Control.MOUSE_FILTER_STOP
func update_state(value: Dictionary) -> void:
 if _state==value:return
 _state=value.duplicate(true)
 var h := str(_state.get("heat","off"))
 set_ambient_heat(h!="off" and str(_state.get("kind",""))=="passive_heat")
 queue_redraw()
func _factor() -> float:return minf(size.x/SURFACE.x,size.y/SURFACE.y)
func _point(position: Vector2) -> Vector2:return (position-(size-SURFACE*_factor())*0.5)/maxf(0.001,_factor())
func _can_drop_data(position: Vector2,data: Variant) -> bool:
 var ok: bool = str(_state.get("kind","")) in ["prepare","transfer"] and OVEN_TARGET.has_point(_point(position)) and accepts.is_valid() and bool(accepts.call(data))
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():
  pulse("oven_ding")
  transfer.call(data)
func _draw() -> void:
 var factor:=minf(size.x/SURFACE.x,size.y/SURFACE.y)
 draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#d5bd98"))
 for y in [16,48,80,112]:draw_line(Vector2(0,y),Vector2(360,y),Color("#c3a77f"),1)
 var device:=str(_state.get("device",""));var kind:=str(_state.get("kind","prepare"));var heat:=str(_state.get("heat","off"))
 var active:=kind=="passive_heat" and heat!="off"
 var frame:=Color("#8a9592") if device!="baladi_oven" else Color("#a17c58")
 var ready:=kind=="batch_hold"
 var oven:=Rect2(112,12,136,116)
 draw_rect(oven,frame);draw_rect(oven,Color("#4b4f49"),false,2)
 draw_rect(Rect2(121,19,118,18),frame.lightened(0.22))
 for x in [132,153,174]:draw_circle(Vector2(x,28),5,Color("#48514d"))
 draw_circle(Vector2(224,28),4,Color("#e9a24c") if active else Color("#454b44"))
 draw_rect(Rect2(122,43,116,76),Color("#3e3931"))
 draw_rect(Rect2(128,49,104,64),Color("#ad7845") if active else Color("#57564c"))
 for y in [71,97]:draw_line(Vector2(130,y),Vector2(230,y),Color("#77756a"),2)
 if active:
  for x in [140,165,190,215]:draw_arc(Vector2(x,55),6,0,PI,12,Color("#f0b266"),2,true)
 var capacity:=maxf(1,float(_state.get("capacity",_state.get("total",1))))
 var portions:=float(_state.get("portions",0) if ready else _state.get("total",1))
 var count:=clampi(ceili(12.0*portions/capacity),0,12)
 if kind=="prepare":_tray(Vector2(17,82),0.0,count,true)
 elif ready:_tray(Vector2(257,82),1.0,count,bool(_state.get("sellable",true)))
 else:_tray(Vector2(139,79),float(_state.get("ratio",0)),count,true)
 if kind=="passive_heat":
  draw_rect(Rect2(122,43,116,76),Color(0.63,0.72,0.73,0.14));draw_rect(Rect2(122,43,116,76),frame.darkened(0.25),false,3)
  draw_line(Vector2(139,48),Vector2(221,48),frame.lightened(0.3),5,true)
  if active:
   var pulse_a := 0.14 + 0.10 * sin(ambient_phase * PI * 2.0)
   draw_rect(Rect2(128,49,104,64),Color(1.0,0.68,0.24,pulse_a))
   draw_feedback_steam(Vector2(180, 32), 20.0)
 else:
  draw_rect(Rect2(122,119,116,12),frame.darkened(0.25));draw_line(Vector2(137,126),Vector2(223,126),frame.lightened(0.3),3,true)
 draw_drop_highlight(OVEN_TARGET, drop_highlight)
 draw_feedback_ripple(Vector2(180, 74), 52.0, pulse_fraction("oven_ding"))
 draw_mastery_sparkles(Vector2(180, 70))
 draw_stage_border(SURFACE)
func _tray(origin: Vector2,ratio: float,count: int,sellable: bool) -> void:
 draw_rect(Rect2(origin,Vector2(82,34)),Color("#a4ada7"));draw_rect(Rect2(origin+Vector2(4,4),Vector2(74,26)),Color("#795f42"))
 var color:=Color("#f0dfa3").lerp(Color("#c78e43"),clampf(ratio,0,1))
 if not sellable:color=color.darkened(0.4)
 for i in range(count):
  var point:=origin+Vector2(9+(i%6)*11,7+floori(float(i)/6)*12)
  draw_circle(point+Vector2(4,4),4.5,color);draw_arc(point+Vector2(4,4),4.5,0,PI,12,color.darkened(0.23),1,true)
