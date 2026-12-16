class_name PhysicalWorldController
extends RefCounted
var rooms: Dictionary = {}
var motor: ActorMotor
var character: CharacterView
var camera: Camera2D
var residential: ResidentialController
var visitors: VisitorController
var input_provider: Callable
var _session: GameSession
var _avoidance: Dictionary={}
var _player_speed: float=4.5
func configure(session: GameSession, parent: Node2D) -> ActionResult:
 _session = session
 for id in session.config.section("locations"):
  var room := LocationView.new()
  parent.add_child(room)
  room.configure(LocationDefinition.new(StringName(id),session.config.section("locations")[id]),session)
  rooms[id]=room
 var room_id := session.location_id if session.locations.is_physical(session.location_id) else StringName(session.travel.snapshot().journey.origin_pose.location_id)
 var room: LocationView = rooms[str(room_id)]
 motor = ActorMotor.new()
 room.add_child(motor)
 motor.pose = session.player_pose
 var spatial := session.config.section("spatial")
 _player_speed=float(spatial.player_speed)
 for location in rooms:
  var local := NpcAvoidanceWorld.new()
  local.name=str(location)+"Avoidance"
  parent.add_child(local)
  local.configure(rooms[location].navigation,spatial.get("avoidance",{}))
  _avoidance[location]=local
 motor.configure(room.mapping,float(spatial.player_speed),float(spatial.foot_radius))
 if session.locations.is_physical(session.location_id):motor.teleport(session.location_id,session.player_ground)
 character = preload("res://game/presentation/character_view.tscn").instantiate()
 motor.add_child(character)
 character.configure(spatial.character)
 camera = Camera2D.new()
 parent.add_child(camera)
 camera.enabled = true
 camera.position_smoothing_enabled = true
 camera.position_smoothing_speed = float(spatial.camera_smoothing)
 camera.global_position = motor.global_position
 camera.reset_smoothing()
 visitors = VisitorController.new()
 parent.add_child(visitors)
 session.visitors.update_markers(rooms.kiosk.definition.data.markers)
 visitors.configure(session.visitors,rooms.kiosk,_avoidance.kiosk)
 residential=ResidentialController.new()
 parent.add_child(residential)
 residential.session=session;residential.room=rooms.rooftop
 residential.avoidance=_avoidance.rooftop
 rebind_session_adapters()
 return ActionResult.success()
func rebind_session_adapters() -> void:
 if _session==null or not rooms.has("kiosk") or not rooms.has("rooftop"): return
 var session := _session
 session.visitors.update_markers(rooms.kiosk.definition.data.markers)
 session.visitors.observed_actors=func():
  var actors: Dictionary={}
  if session.locations.is_physical(session.location_id):actors["player"]=session.player_pose
  for visit: VisitState in session.visitors.visits.values():actors[str(visit.character_id)]=visit.pose
  return actors
 session.visitors.sight_clear=func(from: Vector2,to: Vector2):return rooms.kiosk.navigation.sight_clear(from,to)
 session.seat_use.reachable=func(from: Vector2,to: Vector2):return rooms.rooftop.navigation.reachable(from,to,0.12)
 session.spaces.set_adapter(_refresh)
func step(delta: float) -> void:
 for local: NpcAvoidanceWorld in _avoidance.values():local.begin_step(delta)
 var direction := Vector2.ZERO
 if input_provider.is_valid(): direction = input_provider.call()
 if not direction.is_zero_approx():_session.seat_use.stand()
 if _session.locations.is_physical(_session.location_id):motor.step_input(direction,delta)
 for location in _avoidance:
  var local: NpcAvoidanceWorld=_avoidance[location]
  if location==str(_session.location_id):local.sync(&"player",_session.player_ground,_session.seat_use.player_seated(),_player_speed,true)
  else:local.remove_actor(&"player")
 visitors.step(delta)
 residential.step(delta)
func set_active_location(id: StringName) -> void:
 _session.seat_use.stand()
 if not _session.locations.is_physical(id):return
 var room: LocationView = rooms[str(id)]
 if motor.get_parent()!=room: motor.reparent(room,false)
 motor.teleport(id,_session.player_ground)
 camera.global_position = motor.global_position
 camera.reset_smoothing()
func _refresh(id: StringName) -> void:
 if not rooms.has(str(id)): return
 var room: LocationView = rooms[str(id)]
 room.refresh_layout()
 if id==&"kiosk":
  _session.visitors.update_markers(room.definition.data.markers)
  visitors.invalidate_paths()
