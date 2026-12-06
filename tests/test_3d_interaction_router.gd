extends RefCounted
const Candidate=preload("res://tests/qualification/compact_runtime_layout.gd")
func run(check,tree) -> void:
 check.case("shared_3d_router_labels_and_real_door_dispatch")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(SessionConfig.new(Candidate.bundle(store.bundle()),store.fingerprint,store.source_root)).ok)
 session.start_new();session.running=false;session.location_id=&"kiosk"
 # Setup pose outside the swing/collider, within reach of the actual side door.
 session.player_ground=Vector2(-3.1,-0.5)
 var runtime:=KioskActors3D.new();tree.root.add_child(runtime);check.is_true(runtime.configure(session).ok)
 var room:=LocationView.new();tree.root.add_child(room);room.configure(LocationDefinition.new(&"kiosk",session.config.section("locations").kiosk),session)
 var first:=room.interaction_targets(false);var second:=runtime.geometry.interaction_targets(session,false)
 check.equal(first.size(),second.size())
 for i in range(mini(first.size(),second.size())):
  check.equal(first[i].id,second[i].id)
  check.equal(first[i].ground,second[i].ground)
  check.equal(first[i].primary,second[i].primary)
  check.equal(first[i].secondary,second[i].secondary)
 var router:=InteractionRouter.new(session,runtime.geometry,UiText.new(store.section("ui")),func(nearby: bool):return runtime.geometry.interaction_targets(session,nearby))
 var target:=router.nearest()
 check.is_true(target!=null)
 if target!=null:
  check.equal(target.id,&"kiosk_door")
  var doors: Dictionary=session.spaces.snapshot().door_states
  var original: bool=doors.get("kiosk_door",true)
  var rev:=session.spaces.revision
  var result:=await router.execute(false)
  check.is_true(result.ok)
  check.equal(session.spaces.snapshot().door_states.get("kiosk_door"),not original)
  check.is_true(session.spaces.revision>rev)
  check.is_true((await router.execute(false)).ok)
  check.equal(session.spaces.snapshot().door_states.get("kiosk_door"),original)
 room.queue_free();runtime.queue_free();session.queue_free();store.free();await tree.process_frame
