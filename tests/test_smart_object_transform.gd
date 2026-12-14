extends RefCounted
func run(check, tree) -> void:
 check.case("smart_object_local_transform")
 var center := Vector2(3,4)
 var offset := Vector2(1,2)
 var expected := [Vector2(4,6),Vector2(1,5),Vector2(2,2),Vector2(5,3)]
 for i in range(4):
  check.equal(SmartObjectTransform.point(center,offset,i),expected[i])
  check.equal(SmartObjectTransform.anchor(center,offset,0.45,i),Vector3(expected[i].x,0.45,expected[i].y))
 check.equal(SmartObjectTransform.slot_id("chair_1","seat"),"chair_1:seat")
 check.case("committed_seat_and_bound_marker_transforms")
 var store := ContentStore.new()
 check.is_true(store.load_directory("res://content").ok)
 var session := GameSession.new()
 tree.root.add_child(session)
 check.is_true(session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)).ok)
 session.start_new();session.running=false
 var catalog := session.visitors.seat_catalog
 var before := catalog.lookup("chair_1:seat")
 check.is_true(not before.is_empty())
 var copy := catalog.lookup("chair_1:seat")
 copy.access=Vector2(999,999)
 check.equal(catalog.lookup("chair_1:seat").access,before.access)
 var entries := catalog.entries(&"kiosk")
 for entry in entries:entry.access=Vector2(999,999)
 check.equal(catalog.lookup("chair_1:seat").access,before.access)
 var revision := catalog.revision()
 var move := session.spaces.placement(&"chair_1")
 move.rotation=1
 move.cell=[-24,1]
 var request := PlacementRequest.from_dict(move)
 check.is_true(session.spaces.can_place(request).ok)
 check.equal(catalog.revision(),revision)
 check.equal(catalog.lookup("chair_1:seat"),before)
 check.is_true(session.spaces.place(request).ok)
 var after := catalog.lookup("chair_1:seat")
 check.is_true(catalog.revision()>revision)
 check.equal(after.id,before.id)
 check.equal(after.facing,Vector2(-1,0))
 check.equal(after.access,session.spaces.ground(&"chair_1")+Vector2(-0.6,0))
 check.is_true(after.access!=before.access)
 var source: Dictionary=store.section("locations").kiosk
 var old_markers: Dictionary=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items).markers
 var table := session.spaces.placement(&"table_1")
 table.rotation=1
 check.is_true(session.spaces.place(PlacementRequest.from_dict(table)).ok)
 var markers: Dictionary=SpaceSceneAdapter.location(source,&"kiosk",session.spaces,session.items).markers
 var table_center := session.spaces.ground(&"table_1")
 check.equal(Vector2(markers.table_a[0],markers.table_a[1]),table_center+Vector2(0,-1.2))
 check.equal(Vector2(markers.table_b[0],markers.table_b[1]),table_center+Vector2(0,1.2))
 check.equal(markers.counter_1,old_markers.counter_1)
 check.is_true(session.spaces.store(&"chair_1").ok)
 check.is_true(catalog.lookup("chair_1:seat").is_empty())
 session.queue_free();store.free()
 await tree.process_frame
