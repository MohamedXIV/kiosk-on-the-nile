class_name MobileControls
extends Control
## Native touch input, separate from gameplay. Captures only touches that start
## on its two control surfaces; other fingers remain available to world/UI.
signal action_requested(action: StringName)
const PAD_SIZE := 128.0
const ACTION_SIZE := Vector2(184,60)
const MARGIN := 12.0
const DEAD_ZONE := 0.18
var _pad: Control
var _actions: Control
var _finger := -1
var _action_fingers: Dictionary = {}
var _direction := Vector2.ZERO
var available: Callable
var _enabled := false
const ACTIONS := [&"interact_primary",&"interact_secondary",&"cancel"]
const LABELS := ["A","B","×"]

func _ready() -> void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 layout_direction=Control.LAYOUT_DIRECTION_LTR
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _pad=Control.new();_actions=Control.new()
 for surface in [_pad,_actions]:
  surface.layout_direction=Control.LAYOUT_DIRECTION_LTR
  surface.mouse_filter=Control.MOUSE_FILTER_STOP
  add_child(surface)
  surface.gui_input.connect(func(_event):surface.accept_event())
 resized.connect(_layout)
 _layout()
 set_available(false)

func _layout() -> void:
 if not is_instance_valid(_pad):return
 reset()
 _pad.size=Vector2.ONE*PAD_SIZE
 _pad.position=Vector2(MARGIN,size.y-PAD_SIZE-MARGIN)
 _actions.size=ACTION_SIZE
 _actions.position=size-ACTION_SIZE-Vector2.ONE*MARGIN
 queue_redraw()

func set_available(value: bool) -> void:
 # Physical control positions must not mirror when the UI locale changes.
 if layout_direction!=Control.LAYOUT_DIRECTION_LTR or _pad.layout_direction!=Control.LAYOUT_DIRECTION_LTR or _actions.layout_direction!=Control.LAYOUT_DIRECTION_LTR:
  layout_direction=Control.LAYOUT_DIRECTION_LTR
  _pad.layout_direction=Control.LAYOUT_DIRECTION_LTR
  _actions.layout_direction=Control.LAYOUT_DIRECTION_LTR
  _layout()
 if _enabled==value and visible==value:return
 _enabled=value
 if not value:reset()
 visible=value

func reset() -> void:
 _finger=-1;_action_fingers.clear();_direction=Vector2.ZERO
 queue_redraw()

func direction() -> Vector2:
 return _direction if _enabled and (not available.is_valid() or available.call()) else Vector2.ZERO

func _action_at(point: Vector2) -> int:
 if not _actions.get_global_rect().has_point(point):return -1
 return clampi(floori((point.x-_actions.get_global_rect().position.x)/(ACTION_SIZE.x/3.0)),0,2)

func _steer(point: Vector2) -> void:
 var delta: Vector2=(point-_pad.get_global_rect().get_center())/(PAD_SIZE*0.5)
 var magnitude:=delta.length()
 _direction=Vector2.ZERO if magnitude<DEAD_ZONE else delta.normalized()*clampf((magnitude-DEAD_ZONE)/(1.0-DEAD_ZONE),0.0,1.0)
 queue_redraw()

func _input(event: InputEvent) -> void:
 if not _enabled:return
 if available.is_valid() and not available.call():
  reset();return
 if event is InputEventScreenTouch:
  if event.pressed:
   if _finger==-1 and _pad.get_global_rect().has_point(event.position):
    _finger=event.index;_steer(event.position)
   else:
    var index:=_action_at(event.position)
    if index<0:return
    _action_fingers[event.index]=index;queue_redraw()
   get_viewport().set_input_as_handled()
  elif event.index==_finger:
   _finger=-1;_direction=Vector2.ZERO;queue_redraw();get_viewport().set_input_as_handled()
  elif _action_fingers.has(event.index):
   var index: int=_action_fingers[event.index]
   _action_fingers.erase(event.index);queue_redraw();get_viewport().set_input_as_handled()
   if not event.canceled and _action_at(event.position)==index:action_requested.emit(ACTIONS[index])
 elif event is InputEventScreenDrag:
  if event.index==_finger:
   _steer(event.position);get_viewport().set_input_as_handled()
  elif _action_fingers.has(event.index):get_viewport().set_input_as_handled()

func _draw() -> void:
 if not is_instance_valid(_pad):return
 var center:=_pad.position+_pad.size*0.5
 var radius:=PAD_SIZE*0.5
 var edge:=Color(0.96,0.92,0.79,0.85)
 draw_circle(center,radius,Color(0.10,0.15,0.17,0.62))
 draw_arc(center,radius-1,0,TAU,48,edge,2,true)
 for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
  var tip: Vector2=center+dir*radius*0.82
  var side: Vector2=dir.orthogonal()*7
  draw_colored_polygon(PackedVector2Array([tip,tip-dir*12+side,tip-dir*12-side]),edge)
 draw_circle(center+_direction*radius*0.54,18,Color(0.92,0.84,0.66,0.9))
 var font:=get_theme_default_font()
 var cell:=ACTION_SIZE.x/3.0
 for i in ACTIONS.size():
  var pos:=_actions.position+Vector2(cell*(i+0.5),ACTION_SIZE.y/2)
  var active:=_action_fingers.values().has(i)
  draw_circle(pos,27,Color(0.45,0.32,0.19,0.92) if active else Color(0.10,0.15,0.17,0.76))
  draw_arc(pos,26,0,TAU,32,edge,2,true)
  var label: String=LABELS[i]
  var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
  draw_string(font,pos+Vector2(-width/2,8),label,HORIZONTAL_ALIGNMENT_LEFT,-1,22,edge)
