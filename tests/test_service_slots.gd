extends RefCounted
func run(check, tree) -> void:
 check.case("derived_service_slots_and_explicit_fallback")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var invalid:=store.bundle().duplicate(true)
 invalid.spaces.locations.kiosk.marker_bindings.table_a.fallback_marker="table_b"
 check.is_true(not SpaceContentValidation.validate(invalid).ok)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)).ok)
 session.start_new();session.running=false
 var source: Dictionary=store.section("locations").kiosk
 var adapted:=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items)
 var table: Dictionary=adapted.standing_slots.table_a
 var window: Dictionary=adapted.standing_slots.counter_1
 check.equal(table.id,"table_1:table_a")
 check.equal(window.kind,"fixed")
 check.equal(window.id,"kiosk:counter_1")
 var moved:=session.spaces.placement(&"table_1");moved.rotation=1
 check.is_true(session.spaces.place(PlacementRequest.from_dict(moved)).ok)
 adapted=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items)
 check.equal(adapted.standing_slots.table_a.id,table.id)
 check.equal(adapted.standing_slots.table_a.access,session.spaces.ground(&"table_1")+Vector2(0,-1.2))
 check.equal(adapted.standing_slots.counter_1,window)
 check.is_true(session.spaces.store(&"table_1").ok)
 adapted=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items)
 check.is_true(not adapted.standing_slots.table_a.available)
 check.equal(adapted.standing_slots.table_a.fallback_id,window.id)
 check.equal(adapted.markers.table_a,adapted.markers.counter_1)
 check.equal(adapted.markers.table_b,adapted.markers.counter_2)
 check.case("mounted_device_follows_real_host_transaction")
 var before:=session.spaces.placement(&"tea")
 var host:=session.spaces.placement(&"counter_1")
 var old_center:=session.spaces.ground(&"counter_1")
 var old_offset:=session.spaces.ground(&"tea")-old_center
 host.rotation=posmod(int(host.rotation)+2,4)
 check.is_true(session.spaces.place(PlacementRequest.from_dict(host)).ok)
 var after:=session.spaces.placement(&"tea")
 check.equal(after.host_id,before.host_id)
 check.equal(after.slot_id,before.slot_id)
 check.equal(after.rotation,posmod(int(before.rotation)+2,4))
 check.equal(session.spaces.ground(&"tea"),session.spaces.ground(&"counter_1")-old_offset)
 adapted=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items)
 var found:=false
 for prop: Dictionary in adapted.props:
  if prop.get("instance_id")!="counter_1":continue
  for child: Dictionary in prop.get("children",[]):
   if child.get("instance_id")!="tea":continue
   found=true
   check.equal(Vector2(child.ground[0],child.ground[1]),session.spaces.ground(&"tea"))
   check.near(float(child.height_offset),0.96,0.0001)
 check.is_true(found)
 check.equal(adapted.standing_slots.counter_1,window)
 check.case("live_visitor_motor_repaths_to_moved_chair")
 var world:=Node2D.new();tree.root.add_child(world)
 var physical:=PhysicalWorldController.new();check.is_true(physical.configure(session,world).ok)
 var visit:=session.visitors.spawn(&"mahmoud")
 visit.phase=&"staying";visit.pose.ground=Vector2(-7,2.8)
 var seating:=session.visitors.seating
 var claims: Dictionary={str(visit.id):{"seat":"chair_1:seat","seated":false,"decided":true,"willing":true,"tries":1,"remaining":0.0}}
 check.is_true(seating.restore(claims,session.visitors.visits).ok)
 var initial_slot:=session.visitors.seat_catalog.lookup("chair_1:seat")
 visit.destination=initial_slot.access
 var start:=visit.pose.ground
 for i in range(8):
  await tree.physics_frame
  physical.step(1.0/60.0)
 check.is_true(visit.pose.ground.distance_to(start)>0.1)
 check.is_true(not seating.seated(visit.id))
 var chair:=session.spaces.placement(&"chair_1");chair.cell=[-24,1];chair.rotation=1
 check.is_true(session.spaces.place(PlacementRequest.from_dict(chair)).ok)
 var next_slot:=session.visitors.seat_catalog.lookup("chair_1:seat")
 check.equal(visit.destination,next_slot.access)
 check.equal(seating.owner("chair_1:seat"),visit.id)
 for i in range(360):
  await tree.physics_frame
  physical.step(1.0/60.0)
  seating.step(0,session.visitors.visits,session.visitors.meetings,func(_id):return true,session.service.pending_for,session.visitors.route_reachable,func(_p,_id):return true,session.visitors.sight_clear)
  if seating.seated(visit.id):break
 check.is_true(seating.seated(visit.id))
 check.near(visit.pose.ground.distance_to(next_slot.access),0.0,float(store.section("visitors").seating.arrival_radius))
 physical.step(1.0/60.0)
 check.equal(visit.pose.facing,next_slot.facing)
 check.is_true(not session.spaces.store(&"chair_1").ok)
 world.queue_free();session.queue_free();store.free();await tree.process_frame
