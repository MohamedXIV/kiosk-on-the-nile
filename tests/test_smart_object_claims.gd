extends RefCounted
func run(check,tree) -> void:
 check.case("reserved_chair_follows_committed_move_and_occupied_chair_is_busy")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.running=false
 var service:=session.visitors
 var seating:=service.seating
 var source: Dictionary=store.section("locations").kiosk
 var nav:=KioskNavigation.new()
 var refresh:=func():nav.configure(LocationDefinition.new(&"kiosk",SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items)),SpatialMapping.new(config.section("spatial")))
 refresh.call()
 service.route_reachable=func(from: Vector2,to: Vector2):return nav.reachable(from,to)
 var visit:=service.spawn(&"mahmoud");var other:=service.spawn(&"samir")
 visit.phase=&"staying";other.phase=&"staying"
 visit.pose.ground=Vector2(-7,2.8);other.pose.ground=Vector2(7,2.8)
 var slot:=service.seat_catalog.lookup("chair_1:seat")
 var claims: Dictionary={str(visit.id):_claim("chair_1:seat"),str(other.id):_claim("")}
 check.is_true(seating.restore(claims,service.visits).ok)
 check.equal(seating.owner("chair_1:seat"),visit.id)
 seating.step(0,service.visits,service.meetings,func(_id):return false,session.service.pending_for,func(_a,b):return b==slot.access,func(_p,_id):return true,func(_a,_b):return true)
 check.equal(seating.owner("chair_1:seat"),visit.id)
 check.is_true(not seating.reserved(other.id))
 var duplicate:=claims.duplicate(true);duplicate[str(other.id)]=_claim("chair_1:seat")
 check.is_true(not seating.restore(duplicate,service.visits).ok)
 var move:=session.spaces.placement(&"chair_1");move.rotation=1;move.cell=[-24,1]
 check.is_true(session.spaces.place(PlacementRequest.from_dict(move)).ok)
 refresh.call()
 service.update_markers(SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items).markers)
 var moved:=service.seat_catalog.lookup("chair_1:seat")
 check.is_true(nav.reachable(visit.pose.ground,moved.access))
 check.equal(seating.owner("chair_1:seat"),visit.id)
 check.equal(visit.destination,moved.access)
 check.is_true(moved.access!=slot.access)
 check.equal(moved.facing,Vector2(-1,0))
 var path:=nav.path(visit.pose.ground,visit.destination)
 check.is_true(not path.is_empty())
 if not path.is_empty():check.equal(path[-1],moved.access)
 # Explicitly stage the arrival, then exercise the real reservation and busy check.
 visit.pose.ground=moved.access
 seating.step(0,service.visits,service.meetings,func(_id):return true,session.service.pending_for,service.route_reachable,func(_p,_id):return true,func(_a,_b):return true)
 check.is_true(seating.seated(visit.id))
 var reject:=move.duplicate(true);reject.rotation=2
 check.is_true(not session.spaces.place(PlacementRequest.from_dict(reject)).ok)
 check.is_true(not session.spaces.store(&"chair_1").ok)
 check.equal(service.seat_catalog.lookup("chair_1:seat"),moved)
 check.case("unreachable_claim_released_once_per_layout_revision")
 visit.pose.ground=Vector2(-7,2.8)
 check.is_true(seating.restore(claims,service.visits).ok)
 var checks: Array[int]=[0]
 var blocked:=func(_a,_b):checks[0]+=1;return false
 seating.refresh_claims(service.visits,blocked)
 check.equal(checks[0],1)
 check.is_true(not seating.reserved(visit.id))
 seating.refresh_claims(service.visits,blocked)
 check.equal(checks[0],1)
 check.case("pending_order_tracks_moved_table_and_survives_removed_seat")
 seating.release(visit.id)
 visit.pose.ground=Vector2(-7,2.8)
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"tea/cup/here")
 var order:=session.service.place_order(visit.id,&"tea",false)
 check.is_true(order!=null)
 if order!=null:
  visit.order_id=order.id;visit.food_id=&"tea";visit.shopping_state=&"pending";session._sync_experience(visit.id,order.id)
  var before:=session.service.snapshot()
  check.is_true(seating.restore(claims,service.visits).ok)
  check.is_true(session.spaces.store(&"chair_1").ok)
  refresh.call()
  service.update_markers(SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items).markers)
  check.is_true(not seating.reserved(visit.id))
  check.equal(seating.owner("chair_1:seat"),&"")
  check.equal(visit.shopping_state,&"pending")
  check.equal(session.service.snapshot(),before)
  var table:=session.spaces.placement(&"table_1");table.rotation=1
  check.is_true(session.spaces.place(PlacementRequest.from_dict(table)).ok)
  refresh.call()
  var markers: Dictionary=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items).markers
  service.update_markers(markers)
  var target:=Vector2(markers.table_a[0],markers.table_a[1])
  check.equal(visit.destination,target if nav.reachable(visit.pose.ground,target) else visit.pose.ground)
  check.equal(session.service.snapshot(),before)
  check.equal(visit.order_id,order.id)
  var codec:=SaveCodec.new();tree.root.add_child(codec)
  var restored:=await codec.create_candidate(codec.encode(session),config,tree.root)
  check.is_true(restored.ok)
  if restored.ok:
   var candidate: GameSession=restored.details.session
   check.equal(candidate.service.snapshot(),before)
   check.is_true(candidate.visitors.seat_catalog.lookup("chair_1:seat").is_empty())
   check.equal(candidate.visitors.visits[str(visit.id)].destination,visit.destination)
   candidate.queue_free()
  check.is_true(session.spaces.store(&"table_1").ok)
  refresh.call()
  var fallback: Dictionary=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items).markers
  service.update_markers(fallback)
  var window:=Vector2(fallback.counter_1[0],fallback.counter_1[1])
  check.equal(visit.destination,window if nav.reachable(visit.pose.ground,window) else visit.pose.ground)
  check.equal(session.service.snapshot(),before)
  codec.queue_free()
 session.queue_free();store.free();await tree.process_frame
func _claim(slot: String) -> Dictionary:
 return {"seat":slot,"seated":false,"decided":true,"willing":true,"tries":1,"remaining":0.0}
