class_name EquipmentView
extends Node2D
var instance_id: StringName
var session: GameSession
var _states: Array[Dictionary]=[]
var _stations: PackedStringArray
func configure(id: StringName, source: GameSession) -> void:
 instance_id=id
 session=source
 _stations=session.items.station_ids(instance_id)
func _process(_delta: float) -> void:
 if session==null:return
 var next: Array[Dictionary]=[]
 for station in _stations:next.append(session.workflow.active_at(StringName(station)))
 if next==_states:return
 _states=next
 queue_redraw()
func _draw() -> void:
 for index in range(_states.size()):
  var state: Dictionary=_states[index]
  if state.is_empty():continue
  var offset := Vector2((index-(_states.size()-1)*0.5)*24,0)
  _draw_state(state,offset)
func _draw_state(state: Dictionary,offset: Vector2) -> void:
 var step: Dictionary=state.definition.steps[int(state.step_index)]
 var ready := float(state.elapsed)>=float(step.duration)
 var burnt := step.has("burnt_after") and float(state.elapsed)>=float(step.burnt_after)
 var settings: Dictionary=session.config.section("atmosphere").equipment
 var color := Color(settings.burnt if burnt else settings.ready if ready else settings.working)
 draw_circle(offset,6,color)
 var width := 36.0 if _stations.size()==1 else 18.0
 draw_rect(Rect2(offset+Vector2(-width/2,10),Vector2(width,4)),Color(0.2,0.18,0.15))
 draw_rect(Rect2(offset+Vector2(-width/2,10),Vector2(width*clampf(float(state.elapsed)/maxf(float(step.duration),0.01),0,1),4)),color)
