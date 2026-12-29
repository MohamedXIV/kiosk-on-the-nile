extends CookingFeedbackSurface
## Tactile pixel-art fryer & bubbling oil animation. No simulation state here.
const SURFACE:=Vector2(360,140)
const TARGET:=Rect2(108,30,144,95)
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
 var ok: bool = _state.get("kind")=="transfer" and TARGET.has_point(_point(position)) and accepts.is_valid() and bool(accepts.call(data))
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():
  pulse("fry")
  transfer.call(data)
func _draw() -> void:
 var factor:=_factor();draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#d5bd98"))
 for y in [16,48,80,112]:draw_line(Vector2(0,y),Vector2(360,y),Color("#c3a77f"),1)
 var kind:=str(_state.get("kind","prepare"));var food:=str(_state.get("food","potato_fried"));var heat:=str(_state.get("heat","off"))
 var capacity:=maxf(1,float(_state.get("capacity",_state.get("total",1))))
 var load:=clampf(float(_state.get("portions",0) if kind=="batch_hold" else _state.get("total",1))/capacity,0,1)
 if kind=="prepare" and food=="kebda_pane":
  draw_rect(Rect2(100,31,160,90),Color("#aab0a5"));draw_rect(Rect2(109,39,142,73),Color("#ece1ba"))
  for i in range(ceili(5.0*load)):draw_rect(Rect2(117+i*25,55+(i%2)*13,22,39),Color("#bc9055"))
  draw_stage_border(SURFACE)
  return
 draw_rect(Rect2(96,28,168,103),Color("#697775"));draw_rect(Rect2(103,35,154,88),Color("#bec4b9"));draw_rect(Rect2(114,43,132,66),Color("#a87c39"))
 draw_rect(Rect2(114,43,132,66),Color("#674b2e"),false,3)
 draw_circle(Vector2(248,120),5,Color("#e3a44b") if heat!="off" and kind in ["passive_heat","batch_hold"] else Color("#35423d"))
 if kind=="transfer":
  draw_drop_highlight(TARGET, true)
  draw_stage_border(SURFACE)
  return
 if kind=="prepare":
  draw_stage_border(SURFACE)
  return
 var ready:=kind=="batch_hold";var ratio:=1.0 if ready else float(_state.get("ratio",0))
 var basket_y:=25 if ready else 47
 draw_rect(Rect2(121,basket_y,118,59),Color("#c7cbbf"),false,2)
 for i in range(1,8):draw_line(Vector2(121+i*14,basket_y),Vector2(121+i*14,basket_y+59),Color("#888f84"),1)
 for i in range(1,5):draw_line(Vector2(121,basket_y+i*12),Vector2(239,basket_y+i*12),Color("#888f84"),1)
 draw_line(Vector2(239,basket_y+22),Vector2(281,basket_y+22),Color("#3d4946"),6,true)
 var count:=14 if food=="potato_fried" else 6
 count=ceili(float(count)*load)
 var color:=Color("#e6d5a1").lerp(Color("#c58b39"),ratio) if food=="potato_fried" else Color("#c6a27a").lerp(Color("#a86a35"),ratio)
 # A categorical visual cue, not a continuously animated simulation.
 var texture:=str(_state.get("texture_stage",""))
 if texture in ["softening","soft"]:color=color.lerp(Color("#a99270"),0.30 if texture=="softening" else 0.65)
 if not _state.get("sellable",true):color=color.darkened(0.45)
 for i in range(count):
  var p:=Vector2(129+(i%7)*15,basket_y+8+(i/7)*23) if food=="potato_fried" else Vector2(130+(i%3)*34,basket_y+8+(i/3)*23)
  draw_rect(Rect2(p,Vector2(9,23) if food=="potato_fried" else Vector2(28,20)),color)
 if not ready and heat!="off":
  for i in range(9):
   var phase := fposmod(ambient_phase * 1.4 + float(i) * 0.23, 1.0)
   var b_pos := Vector2(125+(i%5)*23, 55+(i%3)*16 - phase * 6.0)
   draw_arc(b_pos, 2.5 + phase * 3.0, 0, TAU, 12, Color("#fff2b8", 1.0 - phase * 0.7), 1.3, true)
  draw_feedback_steam(Vector2(180, 38), 28.0)
 draw_drop_highlight(TARGET, drop_highlight or kind=="transfer")
 draw_feedback_ripple(Vector2(180, 74), 52.0, pulse_fraction("fry"))
 draw_mastery_sparkles(Vector2(180, 66))
 draw_stage_border(SURFACE)
