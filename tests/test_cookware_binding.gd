extends RefCounted

func run(check, tree) -> void:
 var store := ContentStore.new()
 check.case("owned_pan_is_not_a_consumable_batch")
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session := GameSession.new();tree.root.add_child(session)
 var configured := session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new()
 _approach(session,&"kebda")
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var pan := &"starter_frying_pan"
 var slot := &"kebda:cookware"
 var grants := {}
 for input in recipe.inputs:
  var missing := maxi(0,int(input.quantity)-session.inventory.stock_count(&"kiosk",StringName(input.definition_id)))
  if missing>0:grants[input.definition_id]=missing
 var serving := session.menu.plan(&"kebda")
 check.is_true(serving.ok)
 if not serving.ok:session.queue_free();store.free();return
 for input in serving.details.plan.inputs:
  var missing := maxi(0,int(input.quantity)*int(recipe.portions)-session.inventory.stock_count(&"kiosk",StringName(input.definition_id)))
  if missing>0:grants[input.definition_id]=int(grants.get(input.definition_id,0))+missing
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
 var owned := session.items.get_item(pan)
 check.equal(owned.definition_id,"frying_pan")
 check.equal(owned.container_id,"kiosk_furniture")
 check.is_true(session.inventory.pack(pan).ok)
 var before := session.items.snapshot()
 var denied := session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
 check.is_true(not denied.ok)
 check.equal(denied.message_key,&"missing_cookware")
 check.equal(session.items.snapshot(),before)
 check.is_true(session.inventory.unpack_purchase_bag(&"player_furniture_bag",&"kiosk").ok)
 check.equal(session.items.get_item(pan),owned)
 # The pan is not selected automatically from storage.
 check.equal(session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"])).message_key,&"cookware_not_mounted")
 check.equal(session.items.get_item(pan),owned)
 _approach(session,&"tea")
 var wrong_host := session.workflow.mount_cookware(&"tea",pan,&"kiosk")
 check.equal(wrong_host.message_key,&"invalid_cookware_slot")
 session.location_id=&"rooftop"
 before=session.items.snapshot()
 check.equal(session.workflow.mount_cookware(&"kebda",pan,&"kiosk").message_key,&"equipment_out_of_reach")
 check.equal(session.items.snapshot(),before)
 _approach(session,&"kebda")
 check.is_true(session.workflow.mount_cookware(&"kebda",pan,&"kiosk").ok)
 check.equal(session.items.get_container(slot).job_id,"")
 check.equal(session.items.get_item(pan).container_id,str(slot))
 check.is_true(not session.workflow.mount_cookware(&"kebda",pan,&"kiosk").ok)
 check.is_true(not session.spaces.store(&"kebda").ok)
 var started := session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
 check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var id := StringName(started.details.job_id)
 check.equal(session.workflow.job(id).cookware_id,str(pan))
 check.equal(session.items.get_item(pan).container_id,str(slot))
 check.equal(session.items.get_container(slot).job_id,str(id))
 check.is_true(not session.inventory.pack(pan).ok)
 check.is_true(not session.workflow.unmount_cookware(&"kebda",&"kiosk").ok)
 var forged := session.items.candidate()
 forged.state.containers[str(slot)].return_to="rooftop_furniture"
 check.is_true(not session.items.validate_change(forged).ok)
 var second := session.items.prepare_grants([{"id":"test_second_burner","definition_id":"electric_hotplate","quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
 check.is_true(second.ok)
 if second.ok:
  check.is_true(session.items.commit(second.details.change).ok)
  var host := session.spaces.placement(&"counter_2")
  # Counter 2 is available in the starter layout; the other appliance must not reuse this pan.
  var request := PlacementRequest.from_dict({"instance_id":"test_second_burner","location_id":"kiosk","cell":host.cell,"rotation":0,"host_id":"counter_2","slot_id":"top"})
  check.is_true(session.spaces.place(request).ok)
  _approach(session,&"test_second_burner")
  var blocked := session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["test_second_burner"]))
  check.is_true(not blocked.ok)
  check.equal(blocked.message_key,&"missing_cookware")
  check.is_true(not session.workflow.mount_cookware(&"test_second_burner",pan,&"kiosk").ok)
  _approach(session,&"kebda")
 var move := session.items.prepare_moves([{"item_id":str(pan),"quantity":1,"from_container":str(slot),"to_container":"kiosk_furniture"}])
 check.is_true(not move.ok)
 before=session.items.snapshot()
 check.is_true(not session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"])).ok)
 check.equal(session.items.snapshot(),before)
 check.is_true(session.workflow.act(id,&"cancel").ok)
 check.equal(session.items.get_item(pan).container_id,str(slot))
 check.equal(session.items.get_container(slot).job_id,"")
 check.equal(session.workflow.job(id).status,"cancelled")
 check.is_true(session.workflow.unmount_cookware(&"kebda",&"kiosk").ok)
 check.equal(session.items.get_item(pan),owned)
 check.is_true(session.items.get_container(slot).is_empty())
 _approach(session,&"test_second_burner")
 if second.ok:
  check.is_true(session.workflow.mount_cookware(&"test_second_burner",pan,&"kiosk").ok)
  check.is_true(session.workflow.unmount_cookware(&"test_second_burner",&"kiosk").ok)
 _approach(session,&"kebda")
 check.is_true(session.workflow.mount_cookware(&"kebda",pan,&"kiosk").ok)
 var idle_codec := SaveCodec.new();tree.root.add_child(idle_codec)
 var idle_restored := await idle_codec.create_candidate(idle_codec.encode(session),config,tree.root)
 check.is_true(idle_restored.ok)
 if idle_restored.ok:
  var idle_session: GameSession=idle_restored.details.session
  check.equal(idle_session.items.get_container(slot).job_id,"")
  check.equal(idle_session.items.get_item(pan).container_id,str(slot))
  check.is_true(idle_session.workflow.unmount_cookware(&"kebda",&"kiosk").ok)
  idle_session.queue_free()
 idle_codec.queue_free()
 check.case("pan_and_contents_restore_and_empty_without_duplication")
 started=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
 check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 id=StringName(started.details.job_id)
 _advance(session,float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second))
 for input in recipe.inputs:check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
 check.is_true(session.workflow.act(id,&"prepare_batch").ok)
 var batch_id := StringName(session.workflow.job(id).bowl_id)
 check.is_true(batch_id!=pan)
 check.equal(session.items.get_item(batch_id).attributes.cookware_id,str(pan))
 _advance(session,float(recipe.steps[1].duration))
 check.equal(session.workflow.job(id).step_index,2)
 var codec := SaveCodec.new();tree.root.add_child(codec)
 var restored := await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(restored.ok)
 if not restored.ok:print(restored.message_key,restored.details)
 if restored.ok:
  var resumed: GameSession=restored.details.session
  check.equal(resumed.items.snapshot(),session.items.snapshot())
  check.equal(resumed.workflow.snapshot(),session.workflow.snapshot())
  var corrupt := resumed.workflow.snapshot();corrupt.jobs[str(id)].cookware_id="invented_pan"
  check.is_true(not resumed.workflow.restore(corrupt).ok)
  for index in range(int(recipe.portions)):
   check.is_true(resumed.workflow.act(id,&"serve").ok)
   var food := resumed.cooking.held_item()
   check.is_true(food!=null)
   if food==null:break
   check.equal(food.batch_id,batch_id)
   check.is_true(resumed.cooking.take_held(food.id)!=null)
  check.equal(resumed.workflow.job(id).status,"completed")
  check.equal(resumed.items.get_item(pan).container_id,str(slot))
  check.equal(resumed.items.get_container(slot).job_id,"")
  check.is_true(resumed.items.get_item(batch_id).is_empty())
  check.is_true(resumed.workflow.unmount_cookware(&"kebda",&"kiosk").ok)
  check.equal(resumed.items.get_item(pan),owned)
  check.is_true(resumed.items.get_container(slot).is_empty())
  check.equal(resumed.items.instances(&"frying_pan").size(),1)
  check.is_true(not resumed.workflow.act(id,&"serve").ok)
  resumed.queue_free()
 check.case("purchase_a_second_pan_through_the_real_market")
 check.is_true(session.travel.depart(&"market").ok)
 _finish_leg(session)
 var quote := session.shops.quote(&"cookware",[{"offer_id":"frying_pan","quantity":1}])
 check.is_true(quote.ok)
 if quote.ok:
  var balance := session.wallet.balance
  var bought := session.shops.purchase(quote.details.quote,&"cookware_test_purchase")
  check.is_true(bought.ok)
  if bought.ok:
   var receipt: Dictionary=bought.details.receipt
   var purchased_id := StringName(receipt.granted[0].item_id)
   check.equal(session.wallet.balance,balance-int(receipt.total_minor))
   check.is_true(session.travel.begin_return(&"kiosk").ok)
   _finish_leg(session)
   check.equal(session.items.get_item(purchased_id).container_id,"kiosk_furniture")
   check.equal(session.items.get_item(purchased_id).definition_id,"frying_pan")
   check.equal(session.items.instances(&"frying_pan").size(),2)
 session.queue_free();codec.queue_free();store.free()
 await tree.process_frame

func _advance(session: GameSession, seconds: float) -> void:
 session.clock.advance(seconds)
 session.workflow.tick(session.clock.frame(seconds))

func _approach(session: GameSession, station: StringName) -> void:
 session.location_id=&"kiosk"
 var ground := session.spaces.ground(station)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;return

func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(float(session.travel.journey.data.due_at)-session.clock.world_minutes)
 session.travel.tick({})
