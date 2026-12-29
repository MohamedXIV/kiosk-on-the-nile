extends CookingFeedbackSurface
## Tactile pixel-art ful pot & burner preview derived strictly from job state.
const SURFACE:=Vector2(360,136)
const POT:=Vector2(180,61)
var accepts: Callable
var transfer: Callable
var _state: Dictionary={}
func _init() -> void:
 custom_minimum_size.y=150;mouse_filter=Control.MOUSE_FILTER_STOP
func update_state(value: Dictionary) -> void:
 if _state==value:return
 _state=value.duplicate(true)
 var h := str(_state.get("heat","off"))
 set_ambient_heat(h!="off" and str(_state.get("kind","")) in ["passive_heat","batch_hold"])
 queue_redraw()
func _factor() -> float:return minf(size.x/SURFACE.x,size.y/SURFACE.y)
func _point(position: Vector2) -> Vector2:return (position-(size-SURFACE*_factor())*0.5)/maxf(0.001,_factor())
func _can_drop_data(position: Vector2,data: Variant) -> bool:
 var ok: bool = _state.get("kind")=="transfer" and Rect2(112,35,136,93).has_point(_point(position)) and accepts.is_valid() and bool(accepts.call(data))
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():
  pulse("clink")
  transfer.call(data)
func _draw() -> void:
 var factor:=_factor();draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#d5bd98"))
 for y in [16,48,80,112]:draw_line(Vector2(0,y),Vector2(360,y),Color("#c3a77f"),1)
 var kind:=str(_state.get("kind","prepare"));var heat:=str(_state.get("heat","off"))
 var on_stove:=kind in ["transfer","passive_heat","batch_hold"]
 if on_stove:
  draw_rect(Rect2(112,87,136,40),Color("#51554f"));draw_rect(Rect2(120,91,120,27),Color("#777d71"))
  var ring:=PackedVector2Array()
  for n in range(37):ring.append(Vector2(180,107)+Vector2(cos(n*TAU/36)*35,sin(n*TAU/36)*12))
  draw_polyline(ring,Color("#292f2b"),4,true)
  if kind!="transfer" and heat!="off":
   for n in range(5):
    var p:=Vector2(155+n*12,109);var h:=8.0+float(RecipeProcesses.HEATS.find(heat))*4
    draw_colored_polygon(PackedVector2Array([p+Vector2(-5,0),p+Vector2(0,-h),p+Vector2(5,0)]),Color("#e4a24c"))
 if kind=="transfer":
  # The pot is in the player's hand, not mounted on the displayed burner.
  draw_drop_highlight(Rect2(112,35,136,93), true)
  draw_stage_border(SURFACE)
  return
 draw_line(Vector2(130,56),Vector2(113,55),Color("#595d58"),9,true)
 draw_line(Vector2(230,56),Vector2(247,55),Color("#595d58"),9,true)
 draw_colored_polygon(PackedVector2Array([Vector2(129,58),Vector2(231,58),Vector2(227,92),Vector2(216,101),Vector2(144,101),Vector2(133,92)]),Color("#747d77"))
 draw_colored_polygon(PackedVector2Array([Vector2(136,63),Vector2(148,63),Vector2(151,95),Vector2(144,95),Vector2(140,91)]),Color("#b5b9ae"))
 draw_line(Vector2(144,101),Vector2(216,101),Color("#535e59"),2,true)
 draw_set_transform((size-SURFACE*factor)*0.5+POT*factor,0,Vector2(factor,factor*0.52))
 draw_circle(Vector2.ZERO,51,Color("#b5bbb1"));draw_circle(Vector2.ZERO,45,Color("#535e59"))
 if kind!="prepare":
  var ratio:=float(_state.get("ratio",0));var cooked:=1.0 if kind=="batch_hold" else ratio if kind=="passive_heat" else 0.0
  var remaining:=clampf(float(_state.get("portions",0) if kind=="batch_hold" else _state.get("total",1))/maxf(1,float(_state.get("capacity",_state.get("total",1)))),0,1)
  var broth:=Color("#b9bca0").lerp(Color("#967045"),cooked)
  if bool(_state.get("dry",false)):broth=broth.lerp(Color("#6c4c2d"),0.45)
  if not bool(_state.get("sellable",true)):broth=broth.darkened(0.4)
  draw_circle(Vector2.ZERO,42,broth)
  for n in range(ceili(24*remaining)):
   var p:=Vector2.from_angle(n*2.39996)*sqrt(float(n+1))*7.3
   draw_circle(p,4.5,Color("#ddc59a").lerp(Color("#745135"),cooked));draw_arc(p,4.5,0,PI,12,Color("#4b3f31"),0.9,true)
 draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 if heat!="off" and (kind=="passive_heat" or (kind=="batch_hold" and _state.get("temperature")=="hot")):
  draw_flame(Rect2(142, 86, 76, 30), heat)
  draw_feedback_steam(Vector2(180, 44), 22.0)
 draw_drop_highlight(Rect2(112,35,136,93), drop_highlight or kind=="transfer")
 draw_feedback_ripple(POT, 48.0, pulse_fraction("clink"))
 draw_mastery_sparkles(POT)
 draw_stage_border(SURFACE)
