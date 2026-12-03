extends RefCounted

func run(check, tree) -> void:
 check.case("ful_uses_owned_pot_from_prep_to_burner")
 var store := ContentStore.new()
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session := GameSession.new();tree.root.add_child(session)
 var configured := session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new()
 var pot := &"starter_ful_pot"
 var counter := &"counter_2"
 var burner := &"kebda"
 var recipe: Dictionary=store.section("recipe_workflows").ful
 var grants := {}
 for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)*2
 var serving := session.menu.plan(&"ful")
 check.is_true(serving.ok)
 if not serving.ok:session.queue_free();store.free();return
 for input in serving.details.plan.inputs:grants[input.definition_id]=int(grants.get(input.definition_id,0))+int(input.quantity)*int(recipe.portions)
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
 _approach(session,counter)
 check.equal(session.items.get_item(pot).definition_id,"ful_pot")
 check.equal(session.workflow.start(&"ful",&"kiosk",PackedStringArray([str(counter),str(burner)])).message_key,&"cookware_not_mounted")
 check.is_true(session.workflow.mount_cookware(counter,pot,&"kiosk").ok)
 check.equal(CookwareBinding.mounted(session.items,counter).id,str(pot))
 var start := session.workflow.start(&"ful",&"kiosk",PackedStringArray([str(counter),str(burner)]))
 check.is_true(start.ok)
 if not start.ok:print(start.message_key,start.details);session.queue_free();store.free();return
 var id := StringName(start.details.job_id)
 check.equal(session.workflow.job(id).cookware_id,str(pot))
 _advance(session,float(recipe.steps[0].duration))
 check.is_true(session.workflow.act(id,&"soak").ok)
 var batch_id := StringName(session.workflow.job(id).get("bowl_id",""))
 check.equal(session.items.get_item(batch_id).attributes.get("cookware_id"),str(pot))
 check.equal(session.items.get_item(batch_id).container_id,str(counter)+":batch")
 check.is_true(not session.workflow.unmount_cookware(counter,&"kiosk").ok)
 _advance(session,float(recipe.steps[1].duration))
 _approach(session,burner)
 check.is_true(session.workflow.mount_cookware(burner,&"starter_frying_pan",&"kiosk").ok)
 _approach(session,counter)
 var before := session.items.snapshot()
 check.equal(session.workflow.act(id,&"take_pot").message_key,&"equipment_busy")
 check.equal(session.items.snapshot(),before)
 _approach(session,burner)
 check.is_true(session.workflow.unmount_cookware(burner,&"kiosk").ok)
 _approach(session,counter)
 var take := session.workflow.act(id,&"take_pot")
 check.is_true(take.ok)
 if not take.ok:print(take.message_key,take.details);session.queue_free();store.free();return
 check.equal(session.inventory.held_id(),batch_id)
 check.equal(session.items.get_item(pot).container_id,str(batch_id)+":cookware")
 check.is_true(CookwareBinding.mounted(session.items,counter).is_empty())
 check.is_true(not session.items.prepare_moves([{"item_id":str(batch_id),"quantity":1,"from_container":"player_hand","to_container":str(counter)+":top"}]).ok)
 session.location_id=&"rooftop"
 check.is_true(not session.workflow.act(id,&"load").ok)
 session.location_id=&"kiosk"
 check.equal(session.inventory.held_id(),batch_id)
 # Same-version save while carrying a full, real vessel.
 var codec := SaveCodec.new();tree.root.add_child(codec)
 var restored := await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(restored.ok)
 if not restored.ok:print(restored.message_key,restored.details);session.queue_free();codec.queue_free();store.free();return
 var resumed: GameSession=restored.details.session
 check.equal(resumed.inventory.held_id(),batch_id)
 check.equal(resumed.items.get_item(pot),session.items.get_item(pot))
 # Load on the selected free burner after physically approaching it.
 _approach(resumed,burner)
 check.is_true(resumed.workflow.act(id,&"load").ok)
 check.equal(resumed.inventory.held_id(),&"")
 check.equal(resumed.items.get_item(pot).container_id,str(burner)+":cookware")
 check.equal(resumed.items.get_item(batch_id).container_id,str(burner)+":batch")
 check.is_true(not resumed.workflow.act(id,&"load").ok)
 check.is_true(not resumed.workflow.unmount_cookware(burner,&"kiosk").ok)
 _advance(resumed,float(recipe.steps[3].duration))
 check.equal(resumed.workflow.job(id).step_index,4)
 check.equal(resumed.items.get_item(batch_id).attributes.portions_remaining,recipe.portions)
 for n in range(int(recipe.portions)):
  var result := resumed.workflow.act(id,&"serve")
  check.is_true(result.ok)
  if not result.ok:print(result.message_key,result.details);break
  var food := resumed.cooking.held_item()
  check.is_true(food!=null)
  if food==null:break
  check.equal(food.food_id,&"ful")
  check.equal(food.batch_id,batch_id)
  check.is_true(resumed.cooking.take_held(food.id)!=null)
 check.equal(resumed.workflow.job(id).status,"completed")
 check.is_true(resumed.items.get_item(batch_id).is_empty())
 check.equal(CookwareBinding.mounted(resumed.items,burner).id,str(pot))
 check.is_true(resumed.workflow.unmount_cookware(burner,&"kiosk").ok)
 check.equal(resumed.items.get_item(pot).container_id,"kiosk_furniture")
 check.equal(resumed.items.instances(&"ful_pot").size(),1)
 # Cancel the original carried batch; the same owned pot survives.
 check.case("cancel_full_carried_pot_preserves_ownership")
 check.is_true(session.workflow.act(id,&"cancel").ok)
 check.is_true(session.items.get_item(batch_id).is_empty())
 check.equal(session.items.get_item(pot).container_id,"kiosk_furniture")
 check.is_true(session.items.get_container(StringName(str(batch_id)+":cookware")).is_empty())
 check.equal(session.items.instances(&"ful_pot").size(),1)
 resumed.queue_free();session.queue_free();codec.queue_free();store.free()
 await tree.process_frame

func _advance(session: GameSession, seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))

func _approach(session: GameSession, station: StringName) -> void:
 session.location_id=&"kiosk"
 var ground := session.spaces.ground(station)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;return
