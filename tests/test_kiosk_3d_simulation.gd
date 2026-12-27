extends RefCounted
const Candidate=preload("res://tests/qualification/compact_runtime_layout.gd")
func run(check,tree) -> void:
 check.case("3d_coordinator_ticks_once_and_spawns_real_visitors")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(Candidate.bundle(store.bundle()),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk";session.player_ground=Vector2(-0.5,-0.5)
 var runtime:=KioskActors3D.new();tree.root.add_child(runtime);check.is_true(runtime.configure(session).ok)
 var second:=KioskActors3D.new();tree.root.add_child(second);check.is_true(not second.configure(session).ok);second.queue_free()
 var tick:=session.clock.tick;var initial_time:=session.clock.world_minutes;var initial_ground:=session.player_ground
 for i in range(8):
  await tree.physics_frame
  runtime.advance_simulation(Vector2.RIGHT,1.0/60.0)
 check.equal(session.clock.tick,tick+8)
 check.near(session.clock.world_minutes,initial_time+8.0/60.0)
 var expected_move:=float(config.section("spatial").player_speed)*(8.0/60.0)*0.65
 check.is_true(session.player_ground.x>initial_ground.x+expected_move)
 check.equal(runtime.player.pose,session.player_pose)
 check.is_true(session.last_result.ok)
 session.running=false
 var paused_tick:=session.clock.tick;var paused_ground:=session.player_ground
 runtime.advance_simulation(Vector2.RIGHT,1.0/60.0)
 check.equal(session.clock.tick,paused_tick);check.equal(session.player_ground,paused_ground)
 session.running=true
 # Trigger the real arrival scheduler, not a manually created VisitState.
 session.visitors._cooldown=0.0
 runtime.advance_simulation(Vector2.ZERO,1.0/60.0)
 check.is_true(session.visitors.visits.size()==1)
 if session.visitors.visits.is_empty():
  runtime.queue_free();session.queue_free();store.free();await tree.process_frame;return
 var visit: VisitState=session.visitors.visits.values()[0]
 var before:=visit.pose.ground
 for i in range(20):
  await tree.physics_frame
  runtime.advance_simulation(Vector2.ZERO,1.0/60.0)
 check.is_true(runtime.motors.has(str(visit.id)))
 check.is_true(visit.pose.ground.distance_to(before)>0.1)
 check.equal(runtime.motors[str(visit.id)].pose,visit.pose)
 check.is_true(session.last_result.ok)
 check.case("3d_restore_rebuilds_motion_and_placement_from_authoritative_save")
 check.is_true(session.build.begin(&"kiosk").ok);check.is_true(session.build.select(&"chair_1").ok)
 check.is_true(session.build.preview(Vector2i(-24,4),1).ok);check.is_true(session.build.confirm().ok);session.build.cancel()
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var envelope:=codec.encode(session)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(envelope))
 check.is_true(decoded.ok)
 # Tear down the old presentation before installing a restored session.
 session.running=false;runtime.queue_free();await tree.process_frame
 check.is_true(not session.motion_step.is_valid())
 var restored:=await codec.create_candidate(decoded.details.data if decoded.ok else envelope,config,tree.root)
 check.is_true(restored.ok)
 if restored.ok:
  var candidate: GameSession=restored.details.session
  check.equal(candidate.player_pose.snapshot(),session.player_pose.snapshot())
  check.equal(StableJson.stringify(candidate.spaces.snapshot()),StableJson.stringify(decoded.details.data.state.spaces))
  check.is_true(_same_saved_value(candidate.visitors.snapshot(),decoded.details.data.state.visitors))
  check.equal(candidate.service.snapshot(),session.service.snapshot())
  check.equal(candidate.clock.tick,session.clock.tick)
  var next:=KioskActors3D.new();tree.root.add_child(next);check.is_true(next.configure(candidate).ok)
  check.equal(next.player.pose,candidate.player_pose)
  check.equal(GroundSpace3D.ground(next.player.position),candidate.player_ground)
  check.equal(candidate.visitors.seat_catalog.lookup("chair_1:seat"),session.visitors.seat_catalog.lookup("chair_1:seat"))
  candidate.start_new()
  var saved_visit: VisitState=candidate.visitors.visits[str(visit.id)]
  var saved_ground:=saved_visit.pose.ground
  for i in range(12):
   await tree.physics_frame
   next.advance_simulation(Vector2.ZERO,1.0/60.0)
  check.equal(next.motors[str(visit.id)].pose,saved_visit.pose)
  check.is_true(saved_visit.pose.ground.distance_to(saved_ground)>0.01)
  check.equal(candidate.clock.tick,session.clock.tick+12)
  check.is_true(candidate.last_result.ok)
  # Remove the visit through its normal departure path; motor and avoidance record vanish on following motion phase.
  saved_visit.phase=&"leaving";saved_visit.destination=saved_visit.pose.ground
  for i in range(3):
   await tree.physics_frame
   next.advance_simulation(Vector2.ZERO,1.0/60.0)
  check.is_true(not candidate.visitors.visits.has(str(visit.id)))
  check.is_true(not next.motors.has(str(visit.id)))
  check.is_true(not next.followers.has(str(visit.id)))
  next.queue_free();await tree.process_frame
  check.is_true(not candidate.motion_step.is_valid())
  candidate.queue_free()
 session.queue_free();codec.queue_free();store.free();await tree.process_frame
# JSON float parsing and Vector2 conversion can round numeric values. Preserve
# every key/string/boolean and allow only the existing small numeric tolerance.
func _same_saved_value(a: Variant,b: Variant)->bool:
 if a is Dictionary and b is Dictionary:
  if a.size()!=b.size():return false
  for key in a:
   if not b.has(key) or not _same_saved_value(a[key],b[key]):return false
  return true
 if a is Array and b is Array:
  if a.size()!=b.size():return false
  for i in range(a.size()):
   if not _same_saved_value(a[i],b[i]):return false
  return true
 if (a is int or a is float) and (b is int or b is float):return absf(float(a)-float(b))<=0.000001
 return a==b
