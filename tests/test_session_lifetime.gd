extends RefCounted

# Replacing a loaded game must release the old service graph, not just its Node.
const SERVICES := ["items", "inventory", "equipment", "spaces", "clock", "cooking", "workflow", "hygiene", "customer_experience", "finance", "contact"]

func run(check, tree) -> void:
 check.case("session_services_released_on_save_replacement")
 var store := ContentStore.new()
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session := GameSession.new()
 tree.root.add_child(session)
 var configured := session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new()
 var codec := SaveCodec.new()
 tree.root.add_child(codec)
 var refs := _service_refs(session)
 var decoded := SaveCodec.decode_text(StableJson.stringify(codec.encode(session)))
 check.is_true(decoded.ok)
 if not decoded.ok:session.queue_free();codec.queue_free();store.free();return
 var restored := await codec.create_candidate(decoded.details.data,config,tree.root)
 check.is_true(restored.ok)
 if not restored.ok:session.queue_free();codec.queue_free();store.free();return
 var replacement: GameSession = restored.details.session
 session.queue_free()
 for frame in range(2):await tree.process_frame
 _assert_released(check,refs)
 check.is_true(is_instance_valid(replacement))
 check.equal(replacement.items.snapshot(),decoded.details.data.state.items)
 refs=_service_refs(replacement)
 replacement.queue_free()
 codec.queue_free()
 for frame in range(2):await tree.process_frame
 _assert_released(check,refs)
 store.free()

func _service_refs(session: GameSession) -> Dictionary:
 var refs := {}
 for name in SERVICES:refs[name]=weakref(session.get(name))
 return refs

func _assert_released(check,refs: Dictionary) -> void:
 for name in refs:
  if refs[name].get_ref()!=null:print("SESSION_SERVICE_RETAINED ",name)
  check.equal(refs[name].get_ref(),null)
