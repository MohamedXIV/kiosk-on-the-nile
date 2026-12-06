extends RefCounted
func run(check, tree) -> void:
 check.case("3d_projection_and_inverse")
 for point in [Vector2.ZERO,Vector2(3,-2),Vector2(-14.5,3.6)]:
  check.equal(GroundSpace3D.ground(GroundSpace3D.world(point,2.0)),point)
 var viewport := SubViewport.new()
 viewport.size=Vector2i(640,360)
 viewport.own_world_3d=true
 tree.root.add_child(viewport)
 var camera := Camera3D.new()
 viewport.add_child(camera)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=12.0
 camera.far=40.0
 camera.position=GroundSpace3D.camera_direction()*18.0
 camera.look_at(Vector3.ZERO)
 camera.current=true
 await tree.process_frame
 for point in [Vector2.ZERO,Vector2(2,1),Vector2(-3,2)]:
  var pick: Vector2=GroundSpace3D.pick_ground(camera,camera.unproject_position(GroundSpace3D.world(point)))
  check.near(pick.distance_to(point),0.0,0.0001)
 var origin := camera.unproject_position(Vector3.ZERO)
 var axis := camera.unproject_position(Vector3.RIGHT)-origin
 check.near(absf(axis.y/axis.x),0.5,0.0001)
 check.near(GroundSpace3D.screen_direction(Vector2(1,1),camera).length(),1.0)
 check.case("actual_session_footprints_and_navigation")
 var store := ContentStore.new()
 check.is_true(store.load_directory("res://content").ok)
 var session := GameSession.new()
 tree.root.add_child(session)
 check.is_true(session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)).ok)
 session.start_new();session.running=false
 var source: Dictionary=store.section("locations").kiosk
 var adapted := SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items)
 var definition := LocationDefinition.new(&"kiosk",adapted)
 var geometry := LocationGeometry3D.new()
 viewport.add_child(geometry)
 var original := LocationDefinition.new(&"kiosk",source)
 geometry.refresh(original,session)
 var nav := geometry.navigation
 check.equal(geometry.definition.data.solids,adapted.solids)
 check.equal(geometry.definition.data.interactions,adapted.interactions)
 var view := LocationView.new()
 tree.root.add_child(view);view.configure(original,session)
 var existing := view.interaction_targets()
 var candidate := geometry.interaction_targets(session)
 check.equal(candidate.size(),existing.size())
 for i in range(mini(candidate.size(),existing.size())):
  check.equal(candidate[i].id,existing[i].id)
  check.equal(candidate[i].ground,existing[i].ground)
  check.equal(candidate[i].radius,existing[i].radius)
 view.queue_free()
 var start := definition.marker(&"spawn_west")
 var goal := definition.marker(&"counter_1")
 var route := nav.path(start,goal)
 check.is_true(route.size()>1)
 check.equal(route,view.navigation.path(start,goal))
 for point in route: check.is_true(not nav.blocked(point))
 var motor := ActorMotor3D.new()
 viewport.add_child(motor)
 motor.configure(4.5,0.15,1)
 motor.teleport(&"kiosk",start)
 await tree.physics_frame
 check.case("3d_motor_follows_existing_route")
 for frame in range(600):
  motor.step_path(route,1.0/60.0,0.04,nav.walkable_segment)
  if motor.pose.ground.distance_to(goal)<0.12: break
 check.near(motor.pose.ground.distance_to(goal),0.0,0.12)
 check.equal(motor.pose.ground,GroundSpace3D.ground(motor.position))
 check.case("3d_physics_rejects_direct_obstacle_motion")
 var wall := Footprints3D.body({"kind":"rect","rect":[-2.0,9.0,2.0,9.25]})
 viewport.add_child(wall)
 motor.teleport(&"kiosk",Vector2(0,8))
 await tree.physics_frame
 for frame in range(120): motor.step_input(Vector2.DOWN,1.0/60.0)
 check.is_true(motor.pose.ground.y<9.0)
 check.near(motor.position.y,0.0,0.0001)
 check.case("door_refresh_uses_authoritative_layout")
 var door := Vector2(-2.5,-0.75)
 motor.teleport(&"kiosk",Vector2(-3.5,-0.75))
 check.is_true(not nav.blocked(door))
 var revision := nav.revision
 check.is_true(session.spaces.set_door_open(&"kiosk_door",false).ok)
 geometry.refresh(original,session)
 check.is_true(nav.revision>revision)
 check.is_true(nav.blocked(door))
 await tree.physics_frame
 for frame in range(60): motor.step_input(Vector2.RIGHT,1.0/60.0)
 check.is_true(motor.pose.ground.x < -2.5)
 check.is_true(session.spaces.set_door_open(&"kiosk_door",true).ok)
 geometry.refresh(original,session)
 check.is_true(not nav.blocked(door))
 viewport.queue_free();session.queue_free();store.free()
 await tree.process_frame
