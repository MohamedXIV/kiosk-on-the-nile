extends RefCounted
const Candidate=preload("res://tests/qualification/compact_runtime_layout.gd")
func run(check,tree) -> void:
 check.case("compact_3d_authoritative_player_pose_and_collision")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(SessionConfig.new(Candidate.bundle(store.bundle()),store.fingerprint,store.source_root)).ok)
 session.start_new();session.running=false
 session.location_id=&"kiosk";session.player_ground=Vector2(-0.5,-0.5)
 var runtime:=KioskActors3D.new();tree.root.add_child(runtime)
 check.is_true(runtime.configure(session).ok)
 check.is_true(runtime.player.pose==session.player_pose)
 check.is_true(not runtime.configure(session).ok)
 var start:=session.player_ground
 for i in range(12):
  await tree.physics_frame
  runtime.step(Vector2.RIGHT,1.0/60.0)
 var expected_move:=float(store.section("spatial").player_speed)*(12.0/60.0)*0.65
 check.is_true(session.player_ground.x>start.x+expected_move)
 check.equal(GroundSpace3D.ground(runtime.player.position),session.player_ground)
 for i in range(60):
  await tree.physics_frame
  runtime.step(Vector2.DOWN,1.0/60.0)
 check.is_true(session.player_ground.y<0.125)
 check.is_true(session.player_ground.y>start.y)
 check.case("3d_visitor_repaths_with_existing_claim_and_real_build_command")
 var service:=session.visitors
 var visit:=service.spawn(&"mahmoud")
 visit.phase=&"staying";visit.pose.ground=Vector2(-7,2.8)
 var seating:=service.seating
 var claims: Dictionary={str(visit.id):{"seat":"chair_1:seat","seated":false,"decided":true,"willing":true,"tries":1,"remaining":0.0}}
 check.is_true(seating.restore(claims,service.visits).ok)
 var old:=service.seat_catalog.lookup("chair_1:seat")
 visit.destination=old.access
 var before:=visit.pose.ground
 for i in range(8):
  await tree.physics_frame
  runtime.step(Vector2.ZERO,1.0/60.0)
 check.is_true(visit.pose.ground.distance_to(before)>0.1)
 check.is_true(runtime.motors[str(visit.id)].pose==visit.pose)
 var nav_revision:=runtime.geometry.navigation.revision
 check.is_true(session.build.begin(&"kiosk").ok)
 check.is_true(session.build.select(&"chair_1").ok)
 check.is_true(session.build.preview(Vector2i(-24,4),1).ok)
 check.equal(runtime.geometry.navigation.revision,nav_revision)
 check.is_true(session.build.confirm().ok);session.build.cancel()
 var moved:=service.seat_catalog.lookup("chair_1:seat")
 check.equal(moved.id,old.id)
 check.is_true(runtime.geometry.navigation.revision>nav_revision)
 check.equal(visit.destination,moved.access)
 check.equal(seating.owner(moved.id),visit.id)
 for i in range(240):
  await tree.physics_frame
  runtime.step(Vector2.ZERO,1.0/60.0)
  seating.step(0,service.visits,service.meetings,func(_id):return true,session.service.pending_for,service.route_reachable,func(_p,_id):return true,service.sight_clear)
  if seating.seated(visit.id):break
 check.is_true(seating.seated(visit.id))
 check.near(visit.pose.ground.distance_to(moved.access),0.0,float(store.section("visitors").seating.arrival_radius))
 runtime.step(Vector2.ZERO,1.0/60.0)
 check.equal(visit.pose.facing,moved.facing)
 check.is_true(not session.spaces.store(&"chair_1").ok)
 check.is_true(runtime.avoidance.status().agents>=2)
 runtime.queue_free();session.queue_free();store.free();await tree.process_frame
