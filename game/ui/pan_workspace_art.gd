class_name PanWorkspaceArt
extends CookingFeedbackSurface
## Visualizes only staged or cooked ingredients; the job owns all state.
const SURFACE:=Vector2(360,136)
const CENTER:=Vector2(180,68)
const INNER:=20.0
const OUTER:=53.0
var accepts: Callable
var transfer: Callable
var stir: Callable
var _gesture:=CircularCookingGesture.new()
var _state: Dictionary={}
var _materials: Array=[]
var _angle:=-PI/3.0
func _init() -> void:
 custom_minimum_size.y=176;mouse_filter=Control.MOUSE_FILTER_STOP
func update_state(value: Dictionary,materials: Array) -> void:
 if _state==value and _materials==materials:return
 _state=value.duplicate(true);_materials=materials.duplicate();queue_redraw()
func _factor() -> float:return minf(size.x/SURFACE.x,size.y/SURFACE.y)
func _point(position: Vector2) -> Vector2:return (position-(size-SURFACE*_factor())*0.5)/maxf(0.001,_factor())
func _can_drop_data(position: Vector2,data: Variant) -> bool:
 var ok: bool = accepts.is_valid() and bool(accepts.call(data)) and _point(position).distance_to(CENTER)<58
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():
  pulse("sizzle")
  transfer.call(data)
func _gui_input(event: InputEvent) -> void:
 if _state.get("kind")!="passive_heat" or _state.get("heat")=="off" or int(_state.get("pan_turns",0))>=int(_state.get("pan_target",0)) or not stir.is_valid():
  _gesture.reset();return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   if _gesture.begin(_point(event.position),CENTER,INNER,OUTER):accept_event()
  else:_gesture.reset();queue_redraw()
 elif event is InputEventMouseMotion and _gesture.active:
  if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:_gesture.reset();return
  var point:=_point(event.position);_angle=(point-CENTER).angle()
  if _gesture.feed(point):stir.call()
  accept_event();queue_redraw()
func _draw() -> void:
 var factor:=_factor();draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 draw_rect(Rect2(Vector2.ZERO,SURFACE),Color("#d5bd98"))
 for y in [16,48,80,112]:draw_line(Vector2(0,y),Vector2(360,y),Color("#c3a77f"),1)
 draw_line(CENTER+Vector2(45,6),CENTER+Vector2(112,22),Color("#444842"),12,true)
 draw_circle(CENTER,59,Color("#3e4540"));draw_circle(CENTER,53,Color("#72796e"));draw_circle(CENTER,49,Color("#454d46"))
 var loaded: Array=_state.get("pan_loaded",[])
 var kind: String=_state.get("kind","")
 var progress:=clampf(float(_state.get("elapsed",0))/maxf(0.001,float(_state.get("pan_base_duration",_state.get("duration",1)))),0,1) if kind=="passive_heat" else 1.0 if kind=="batch_hold" else 0.0
 if "oil" in loaded:draw_circle(CENTER,46,Color("#a28443"))
 var total:=int(_state.get("portions",0))
 var remaining:=clampf(float(total)/maxf(1,float(_state.get("pan_portions_total",total))),0,1) if kind=="batch_hold" else 1.0
 var fill_ratio:=float(_state.get("pan_portions_total",1))/maxf(1,float(_state.get("pan_portions_reference",1)))
 for index in range(_materials.size()):
  var material: String=_materials[index]
  if not material in loaded or material=="oil":continue
  var material_progress:=progress
  if kind=="passive_heat" and _state.get("pan_additions",{}).has(material):
   var proof: Dictionary=_state.pan_additions[material]
   material_progress=clampf((float(_state.get("elapsed",0))-float(proof.elapsed))/maxf(0.001,float(_state.pan_base_duration)*float(_state.late_additions[material])),0,1)
  var color:=Color("#9e4942").lerp(Color("#74472c"),material_progress) if material=="kebda_portion" else Color("#bd7555").lerp(Color("#8f4a2d"),material_progress) if material=="sausage" else Color("#eee0c8").lerp(Color("#d2b387"),material_progress) if material=="onion" else Color("#70a24d").lerp(Color("#58763d"),material_progress) if material=="green_pepper" else Color("#9a6133")
  if kind=="batch_hold":color=color.lerp(Color("#382b24"),clampf(float(_state.get("holding",{}).get("damage",0))/100.0,0,1))
  for n in range(ceili((12 if material in ["kebda_portion","sausage"] else 7)*remaining*fill_ratio)):
   var offset:=Vector2.from_angle((n*2.39996+index*1.7)+float(_state.get("pan_turns",0))*0.43)*sqrt(float(n+1))*11
   var point:=CENTER+offset.limit_length(40)
   draw_set_transform((size-SURFACE*factor)*0.5+point*factor,float(n+index)*0.69,Vector2.ONE*factor)
   if material=="sausage":
    draw_line(Vector2(-5,0),Vector2(5,0),color.darkened(0.35),8,true)
    draw_line(Vector2(-5,0),Vector2(5,0),color,6,true)
    draw_line(Vector2(-2,-2),Vector2(2,2),color.darkened(0.25),1,true)
   else:
    draw_rect(Rect2(-6,-3,12,6),color);draw_rect(Rect2(-6,-3,12,6),color.darkened(0.3),false,0.7)
 draw_set_transform((size-SURFACE*factor)*0.5,0,Vector2.ONE*factor)
 if kind=="passive_heat" and _state.get("heat")!="off" and (int(_state.get("pan_turns",0))<int(_state.get("pan_target",0)) or pulse_fraction("stir")>0.0):
  draw_arc(CENTER,36,0,TAU,48,Color("#e6ce9d"),1.5,true)
  var angle:=_angle if _gesture.active else _angle+TAU*(1.0-pulse_fraction("stir"))
  var tip:=CENTER+Vector2.from_angle(angle)*32
  draw_line(tip,tip+Vector2.from_angle(angle)*38,Color("#c9c9ba"),5,true);draw_circle(tip,5,Color("#c9c9ba"))

 draw_feedback_ripple(CENTER,48.0,pulse_fraction("add"))
 draw_feedback_ripple(CENTER,52.0,pulse_fraction("sizzle"))
 if drop_highlight:
  draw_arc(CENTER,57.0,0,TAU,36,CozyTheme.AMBER,3.0,true)
 if ambient_heat:
  var h := str(_state.get("heat","low"))
  draw_flame(Rect2(CENTER + Vector2(-34, 24), Vector2(68, 28)), h)
  for n in range(4):
   var phase:=fposmod(ambient_phase/2.0+float(n)/4.0,1.0)
   var center:=CENTER+Vector2.from_angle(n*2.4)*26.0
   draw_arc(center,2.0+phase*4.0,0,TAU,16,Color(1.0,0.87,0.60,(1.0-phase)*0.55),1.2,true)
  draw_feedback_ripple(CENTER,46.0,pulse_fraction("stir"))
  draw_feedback_steam(CENTER-Vector2(0,23),17.0)
 draw_mastery_sparkles(CENTER)
 draw_stage_border(SURFACE)
