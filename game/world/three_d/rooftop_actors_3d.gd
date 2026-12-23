class_name RooftopActors3D
extends Node3D
## Opt-in 3D rooftop runtime. GameSession owns every pose, guest visit, and seat claim.

var player: ActorMotor3D
var geometry: LocationGeometry3D
var avoidance: NpcAvoidanceWorld
var motors: Dictionary = {}
var session: GameSession

var _source: LocationDefinition
var _spatial: Dictionary
var _navigation_settings: Dictionary
var _guest_id: StringName = &""
var _guest_follower: NpcNavigation
var _guest_speed: float = 2.0
var _arrival_radius: float = 0.12

func configure(current: GameSession) -> ActionResult:
 if session != null or current.location_id != &"rooftop":
  return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"invalid_destination")
 session = current
 _source = LocationDefinition.new(&"rooftop", session.config.section("locations").rooftop)
 _spatial = session.config.section("spatial")
 _navigation_settings = _spatial.get("navigation", {}).duplicate(true)
 _arrival_radius = float(_navigation_settings.get("arrival_radius", 0.12))
 _guest_speed = float(session.config.section("residential_visits").speed)
 geometry = LocationGeometry3D.new()
 add_child(geometry)
 geometry.refresh(_source, session)
 avoidance = NpcAvoidanceWorld.new()
 add_child(avoidance)
 avoidance.configure(geometry.navigation, _spatial.get("avoidance", {}))
 player = _motor(session.player_pose, float(_spatial.player_speed), 1 | 4)
 session.seat_use.reachable = func(from: Vector2, to: Vector2): return geometry.navigation.reachable(from, to, _arrival_radius)
 session.spaces.set_adapter(_refresh)
 return ActionResult.success()

func _exit_tree() -> void:
 if not is_instance_valid(session): return
 session.spaces.set_adapter(Callable())

func _motor(pose: ActorPose, speed: float, mask: int) -> ActorMotor3D:
 var motor := ActorMotor3D.new()
 add_child(motor)
 motor.pose = pose
 var mapping := SpatialMapping.new(_spatial)
 motor.configure(speed, float(_spatial.foot_radius) / minf(mapping.x_scale, mapping.depth_scale), mask)
 return motor

func step_screen(input: Vector2, camera: Camera3D, delta: float) -> void:
 step(GroundSpace3D.screen_direction(input, camera), delta)

func step(direction: Vector2, delta: float) -> void:
 if session == null or session.location_id != &"rooftop": return
 avoidance.begin_step(delta)
 if not direction.is_zero_approx(): session.seat_use.stand()
 player.step_input(direction, delta)
 avoidance.sync(&"player", session.player_ground, session.seat_use.player_seated(), float(_spatial.player_speed), true)

 # Step optional residential guest visit on the rooftop.
 var record := session.residential.current
 if record == null or record.id != _guest_id:
  if _guest_id != &"":
   avoidance.remove_actor(_guest_id)
   if motors.has(str(_guest_id)):
    motors[str(_guest_id)].queue_free()
    motors.erase(str(_guest_id))
   _guest_follower = null
   _guest_id = &""
 if record != null:
  if _guest_id == &"":
   _guest_id = record.id
   var gm := _motor(record.pose, _guest_speed, 1)
   motors[str(_guest_id)] = gm
   _guest_follower = NpcNavigation.new()
   _guest_follower.configure(geometry.navigation, _navigation_settings)
   avoidance.tune_motor(gm, record.id)
  var gm: ActorMotor3D = motors[str(_guest_id)]
  var sitting := session.seat_use.guest_seated(record.id)
  var paused := sitting or (record.phase == &"staying" and (session.narrative.speech_active(record.id) or session.personal.holds_visit(record.id)))
  var dest: Vector2 = record.destination
  avoidance.sync(record.id, record.pose.ground, paused or record.pose.ground.distance_to(dest) <= _arrival_radius, _guest_speed, false, dest, paused or sitting)
  avoidance.prepare_passages(delta)
  var target := avoidance.movement_target(record.id, dest)
  var path := avoidance.movement_path(record.id)
  paused = paused or avoidance.passage_waiting(record.id)
  _guest_follower.step(gm, target, delta, paused, path)
  if _guest_follower.take_failure() and not avoidance.passage_active(record.id):
   if not session.seat_use.guest_slot().is_empty(): session.seat_use.abandon_guest()
   elif _guest_follower.claim_fallback(): session.residential.navigation_alternative(geometry.navigation)
  if sitting: gm.pose.facing = session.seat_use.guest_slot().facing
  record.pose = gm.pose

func _refresh(id: StringName) -> void:
 if id != &"rooftop": return
 geometry.refresh(_source, session)
 if _guest_follower != null: _guest_follower.invalidate()
