class_name KioskActors3D
extends Node3D
## Opt-in kiosk only. The GameSession owns every pose, order and seat claim.
var player: ActorMotor3D
var geometry: LocationGeometry3D
var avoidance: NpcAvoidanceWorld
var motors: Dictionary={}
var followers: Dictionary={}
var session: GameSession
var _source: LocationDefinition
var _spatial: Dictionary
var _navigation_settings: Dictionary
var _simulation_input := Vector2.ZERO
var _stuck_state: Dictionary = {} # visit_id -> {pos: Vector2, t: float, stage: int}
func configure(current: GameSession) -> ActionResult:
 if session!=null or current.location_id!=&"kiosk" or current.motion_step.is_valid():return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"invalid_destination")
 session=current
 _source=LocationDefinition.new(&"kiosk",session.config.section("locations").kiosk)
 _spatial=session.config.section("spatial")
 _navigation_settings=_spatial.get("navigation",{}).duplicate(true)
 if not _navigation_settings.has("arrival_radius"):_navigation_settings.arrival_radius=float(session.config.section("visitors").arrival_radius)*0.8
 geometry=LocationGeometry3D.new();add_child(geometry);geometry.refresh(_source,session)
 avoidance=NpcAvoidanceWorld.new();add_child(avoidance);avoidance.configure(geometry.navigation,_spatial.get("avoidance",{}))
 player=_motor(session.player_pose,float(_spatial.player_speed),1|4)
 session.visitors.route_reachable=func(from: Vector2,to: Vector2):return geometry.navigation.reachable(from,to,float(_navigation_settings.arrival_radius))
 session.visitors.sight_clear=geometry.navigation.sight_clear
 session.visitors.observed_actors=func():
  var actors: Dictionary={"player":session.player_pose}
  for visit: VisitState in session.visitors.visits.values():actors[str(visit.character_id)]=visit.pose
  return actors
 session.visitors.update_markers(geometry.definition.data.markers)
 session.spaces.set_adapter(_refresh)
 session.motion_step=_simulation_motion
 return ActionResult.success()
## Normal gameplay uses the existing coordinator: one clock tick and one motion phase.
func advance_simulation(direction: Vector2, delta: float) -> void:
 if session==null or session.location_id!=&"kiosk" or not session.running:return
 _simulation_input=direction.limit_length(1.0)
 session.tick(delta)
 _simulation_input=Vector2.ZERO
func _simulation_motion(delta: float) -> void:
 step(_simulation_input,delta)
func _exit_tree() -> void:
 if not is_instance_valid(session):return
 if session.motion_step==_simulation_motion:
  session.motion_step=Callable()
  session.spaces.set_adapter(Callable())
  session.visitors.route_reachable=Callable()
  session.visitors.sight_clear=Callable()
  session.visitors.observed_actors=Callable()
func _motor(pose: ActorPose,speed: float,mask: int) -> ActorMotor3D:
 var motor:=ActorMotor3D.new();add_child(motor);motor.pose=pose
 # Foot radius converts legacy canvas units to the conservative ground radius.
 var mapping:=SpatialMapping.new(_spatial)
 motor.configure(speed,float(_spatial.foot_radius)/minf(mapping.x_scale,mapping.depth_scale),mask)
 return motor
func step_screen(input: Vector2, camera: Camera3D, delta: float) -> void:
 step(GroundSpace3D.screen_direction(input,camera),delta)
func step(direction: Vector2, delta: float) -> void:
 if session==null or session.location_id!=&"kiosk":return
 avoidance.begin_step(delta)
 if not direction.is_zero_approx():session.seat_use.stand()
 player.step_input(direction,delta)
 avoidance.sync(&"player",session.player_ground,session.seat_use.player_seated(),float(_spatial.player_speed),true)
 var service:=session.visitors
 for id in motors.keys():
  if not service.visits.has(id):
   avoidance.remove_actor(StringName(id));motors[id].queue_free();motors.erase(id);followers.erase(id);_stuck_state.erase(id)
 for id in service.visits:
  var visit: VisitState=service.visits[id]
  if not motors.has(id):
   # Layer 1 only (world solids), NOT layer 4 (player-only camera bounds) so NPCs spawn & exit cleanly off-screen!
   var motor:=_motor(visit.pose,float(_spatial.npc_speed),1)
   motors[id]=motor
   var follower:=NpcNavigation.new();follower.configure(geometry.navigation,_navigation_settings);followers[id]=follower
   avoidance.tune_motor(motor,visit.id)
  var sitting:=service.seating.seated(visit.id)
  var stationary:=sitting or service.peers.paused(visit.id) or (visit.phase!=&"leaving" and service.busy_in_conversation(visit.id)) or visit.pose.ground.distance_to(service.effective_goal(visit))<=float(_navigation_settings.arrival_radius)
  var point: Vector2=service.seating.slot_for(visit.id).anchor if sitting else visit.pose.ground
  var protected:=sitting or service.peers.active(visit.id) or service.meetings.active(visit.id) or service.busy_in_conversation(visit.id)
  avoidance.sync(visit.id,point,stationary,float(_spatial.npc_speed),false,service.effective_goal(visit),protected)
 avoidance.prepare_passages(delta)
 for id in service.visits:
  var visit: VisitState=service.visits[id]
  var motor: ActorMotor3D=motors[id]
  var follower: NpcNavigation=followers[id]
  var sitting:=service.seating.seated(visit.id)
  var near_exit:=visit.phase==&"leaving" and visit.pose.ground.distance_to(visit.destination)<=1.85
  var paused:=sitting or service.peers.paused(visit.id) or (visit.phase!=&"leaving" and service.busy_in_conversation(visit.id)) or (not near_exit and avoidance.passage_waiting(visit.id))
  var goal_pt:=visit.destination if near_exit else avoidance.movement_target(visit.id,service.effective_goal(visit))
  var goal_path:=PackedVector2Array([visit.destination]) if near_exit else avoidance.movement_path(visit.id)
  follower.step(motor,goal_pt,delta,paused,goal_path)
  if follower.take_failure() and not avoidance.passage_active(visit.id):
   if service.peers.active(visit.id):service.finish_peer()
   if service.meetings.active(visit.id):service.meetings.finish(visit.id)
   elif service.seating.reserved(visit.id):service.seating.release(visit.id)
   elif follower.claim_fallback() and service.navigation_alternative(visit.id):RuntimePerformance.observe("npc_route_fallback",0)
  if sitting:motor.pose.facing=service.seating.slot_for(visit.id).facing
  _step_stuck_recovery(id, visit, motor, follower, paused or sitting, delta)
  service.commit_pose(visit.id,motor.pose)
func _step_stuck_recovery(id: String, visit: VisitState, motor: ActorMotor3D, follower: NpcNavigation, is_paused: bool, delta: float) -> void:
 var goal := session.visitors.effective_goal(visit)
 if is_paused or motor.pose.ground.distance_to(goal) <= 0.35:
  _stuck_state.erase(id)
  return
 var rec: Dictionary = _stuck_state.get(id, {"pos": motor.pose.ground, "t": 0.0, "stage": 0})
 if motor.pose.ground.distance_to(rec.pos as Vector2) >= 0.12:
  rec["pos"] = motor.pose.ground
  rec["t"] = 0.0
  rec["stage"] = 0
 else:
  rec["t"] = float(rec.t) + delta
  var t := float(rec.t)
  var stage := int(rec.stage)
  if t >= 1.2 and stage < 1:
   rec["stage"] = 1
   follower.invalidate()
  elif t >= 2.8 and stage < 2:
   rec["stage"] = 2
   if not session.visitors.navigation_alternative(visit.id):
    follower.invalidate()
  elif t >= 5.0:
   # Last-resort unstuck: cleanly despawn if leaving, else nudge to nearest walkable point along path
   if visit.phase == &"leaving":
    motor.teleport(&"kiosk", visit.destination)
   else:
    var p := geometry.navigation.path(motor.pose.ground, goal)
    var target_pt := p[mini(2, p.size() - 1)] if p.size() >= 2 else goal
    motor.teleport(&"kiosk", target_pt)
   follower.invalidate()
   rec["pos"] = motor.pose.ground
   rec["t"] = 0.0
   rec["stage"] = 0
 _stuck_state[id] = rec
func _refresh(id: StringName) -> void:
 if id!=&"kiosk":return
 geometry.refresh(_source,session)
 session.visitors.update_markers(geometry.definition.data.markers)
 for follower: NpcNavigation in followers.values():follower.invalidate()
