class_name TeaWorkspaceArt
extends CookingFeedbackSurface
## Compact 2D work surface. Illustration derives exclusively from draft/job state.
var _stage := "measure"
var _tea := 0
var _sugar := 0
var _fill := 0.0
var _water_ready := false
var accepts: Callable
var transfer: Callable
var drag_source: CookingDragButton
var stir_action: Callable
var _gesture := CircularCookingGesture.new()
var _stir_turns := 0
var _stir_goal := 0
var _spoon_angle := -PI/3.0
const CUP_CENTER := Vector2(305,77)
const STIR_INNER := 12.0
const STIR_OUTER := 29.0

func set_stir_progress(turns: int, goal: int) -> void:
 if turns==_stir_turns and goal==_stir_goal:return
 _stir_turns=turns;_stir_goal=goal
 if turns>=goal:_gesture.reset()
 queue_redraw()

func _surface_point(position: Vector2) -> Vector2:
 var factor := minf(size.x/360.0,size.y/126.0)
 if factor<=0:return Vector2(-1000,-1000)
 return (position-(size-Vector2(360,126)*factor)*0.5)/factor

func _gui_input(event: InputEvent) -> void:
 if _stage!="brew" or _stir_goal<=0 or _stir_turns>=_stir_goal or not stir_action.is_valid():return
 # Godot's default touch-to-mouse emulation routes a finger through this same path.
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   if _gesture.begin(_surface_point(event.position),CUP_CENTER,STIR_INNER,STIR_OUTER):accept_event()
  elif _gesture.active:
   _gesture.reset();accept_event();queue_redraw()
 elif event is InputEventMouseMotion and _gesture.active:
  if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:
   _gesture.reset();return
  var point := _surface_point(event.position)
  _spoon_angle=(point-CUP_CENTER).angle()
  if _gesture.feed(point):stir_action.call()
  accept_event();queue_redraw()

func _init() -> void:
 mouse_filter=Control.MOUSE_FILTER_STOP
func set_state(stage: String,tea: int,sugar: int,fill: float,ready: bool) -> void:
 if [_stage,_tea,_sugar,_fill,_water_ready]==[stage,tea,sugar,fill,ready]:return
 _stage=stage;_tea=tea;_sugar=sugar;_fill=fill;_water_ready=ready;queue_redraw()
func _draw() -> void:
 var scale_factor := minf(size.x/360.0,size.y/126.0)
 draw_set_transform((size-Vector2(360,126)*scale_factor)*0.5,0,Vector2.ONE*scale_factor)
 var ink:=Color("#4d4d43");var surface:=Color("#d8c4a1");var metal:=Color("#aeb8b0")
 draw_rect(Rect2(0,0,360,126),surface)
 for y in [17,48,79,110]:draw_line(Vector2(0,y),Vector2(360,y),Color("#c9b38d"),1)
 # Measured tea and sugar in shallow saucers, not inventory replicas.
 for x in [55,116]:
  if _stage=="brew":continue
  draw_circle(Vector2(x,73),25,Color("#eee6d8"));draw_arc(Vector2(x,73),25,0,TAU,40,ink,1.5,true)
 var amounts := [_tea,_sugar]
 for index in range(2):
  if _stage=="brew":continue
  var x:=55+index*61
  if feedback_subject==("tea" if index==0 else "sugar"):
   draw_feedback_ripple(Vector2(x,73),31.0,pulse_fraction("measure"))
  for n in range(mini(32,amounts[index]*3)):
   var offset := Vector2.from_angle(n*2.39996)*sqrt(float(n))*2.8
   draw_circle(Vector2(x,73)+offset,2.0,Color("#674535") if index==0 else Color("#ffffff"))
 # Kettle (top down), water or brewed tea visibly changes state.
 draw_arc(Vector2(232,64),42,-PI/2,PI/2,24,ink,8,true)
 draw_colored_polygon(PackedVector2Array([Vector2(197,48),Vector2(164,36),Vector2(169,57),Vector2(197,72)]),metal)
 draw_circle(Vector2(216,66),40,ink);draw_circle(Vector2(216,66),36,metal)
 draw_circle(Vector2(216,66),29,Color("#98bbc0"))
 if _stage=="heat":
  for n in range(5 if _water_ready else int(_fill*5)):
   draw_arc(Vector2(201+(n%3)*13,53+floori(n/3.0)*18),4+n%2,0,TAU,12,Color("#f4e8d3"),1.4,true)
 draw_feedback_steam(Vector2(216,39),12.0)
 # Empty serving cup. Actual food is granted only on accepted pour.
 var cup_radius := 33.0 if _stage=="brew" else 24.0
 draw_arc(CUP_CENTER+Vector2(cup_radius*0.65,0),cup_radius*0.75,-PI/2,PI/2,16,ink,5,true)
 draw_circle(CUP_CENTER,cup_radius,Color("#f8f2e3"));draw_arc(CUP_CENTER,cup_radius,0,TAU,36,ink,1.5,true)
 draw_circle(CUP_CENTER,cup_radius-7,Color("#b87c46").lerp(Color("#744021"),_fill) if _stage=="brew" else Color("#d2c5ad"))
 if _stage=="brew":
  if _stir_goal>0:
   if _stir_turns<_stir_goal or pulse_fraction("stir")>0.0:
    draw_arc(CUP_CENTER,24,0,TAU,36,Color("#f3d7a4"),1.7,true)
    if _gesture.active:draw_arc(CUP_CENTER,17,_spoon_angle-1.8,_spoon_angle-0.2,18,Color("#e3ac6c"),2,true)
    var angle:=_spoon_angle if _gesture.active else _spoon_angle+TAU*(1.0-pulse_fraction("stir"))
    var spoon_tip := CUP_CENTER+Vector2.from_angle(angle)*20
    var handle := spoon_tip+Vector2.from_angle(angle)*22
    draw_line(spoon_tip,handle,metal,4,true)
    draw_circle(spoon_tip,4,metal)
   else:
    draw_arc(CUP_CENTER,27,0,TAU,36,Color("#72996e"),2,true)
  draw_feedback_ripple(CUP_CENTER,25.0,pulse_fraction("stir"))
  # Serving tray, revealed once the water has been poured into the cup.
  draw_rect(Rect2(28,48,98,53),Color("#908678"))
  draw_rect(Rect2(34,54,86,41),Color("#d7c9ac"))
  for x in [40,114]:draw_line(Vector2(x,62),Vector2(x,88),ink,3,true)
 if drop_highlight:
  var tgt := Vector2(305,77) if _stage=="heat" else Vector2(77,74) if _stage=="brew" else Vector2(85,73)
  draw_arc(tgt,36.0,0,TAU,32,CozyTheme.AMBER,2.5,true)
 draw_mastery_sparkles(CUP_CENTER)
 draw_stage_border(Vector2(360,126))

func _can_drop_data(position: Vector2,data: Variant) -> bool:
 if not accepts.is_valid() or not accepts.call(data):
  set_drop_highlight(false)
  return false
 var scale_factor := minf(size.x/360.0,size.y/126.0)
 if scale_factor<=0:return false
 var point := (position-(size-Vector2(360,126)*scale_factor)*0.5)/scale_factor
 var target := Vector2(55 if data.get("material")=="tea" else 116,73) if _stage=="measure" else Vector2(305,77) if _stage=="heat" else Vector2(77,74)
 var ok := point.distance_to(target)<=(32.0 if _stage!="brew" else 48.0)
 set_drop_highlight(ok)
 return ok
func _drop_data(position: Vector2,data: Variant) -> void:
 set_drop_highlight(false)
 if _can_drop_data(position,data) and transfer.is_valid():transfer.call(data)

func _get_drag_data(position: Vector2) -> Variant:
 if not is_instance_valid(drag_source) or drag_source.disabled:return null
 var scale_factor := minf(size.x/360.0,size.y/126.0)
 if scale_factor<=0:return null
 var point := (position-(size-Vector2(360,126)*scale_factor)*0.5)/scale_factor
 var center := Vector2(216,66) if _stage=="heat" else Vector2(305,77)
 if point.distance_to(center)>42:return null
 if _stage=="brew" and _stir_turns<_stir_goal and point.distance_to(CUP_CENTER)>=STIR_INNER and point.distance_to(CUP_CENTER)<=STIR_OUTER:return null
 var preview := ItemGlyph.new();preview.configure(drag_source.preview_definition,str(drag_source.payload.definition_id));preview.size=Vector2(64,64)
 set_drag_preview(preview)
 return drag_source.payload.duplicate(true)
