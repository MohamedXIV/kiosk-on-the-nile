extends RefCounted

func run(check,tree) -> void:
 check.case("one_range_three_independent_cooking_stations")
 var store := ContentStore.new()
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:print(loaded.message_key,loaded.details);store.free();return
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session := GameSession.new();tree.root.add_child(session)
 var configured := session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:print(configured.message_key,configured.details);session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk"
 check.is_true(session.travel.depart(&"market").ok)
 _finish_leg(session)
 var quote := session.shops.quote(&"appliances",[{"offer_id":"gas_range","quantity":1}])
 check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var balance := session.wallet.balance
 var purchased := session.shops.purchase(quote.details.quote,&"range_purchase")
 check.is_true(purchased.ok)
 if not purchased.ok:session.queue_free();store.free();return
 var receipt: Dictionary=purchased.details.receipt
 check.equal(session.wallet.balance,balance-int(receipt.total_minor))
 check.equal(receipt.granted.size(),1)
 var range_id := StringName(receipt.granted[0].item_id)
 check.is_true(session.travel.begin_return(&"kiosk").ok)
 _finish_leg(session)
 check.equal(session.items.get_item(range_id).container_id,"kiosk_furniture")
 check.equal(session.items.instances(&"gas_range").size(),1)
 var left := StringName(str(range_id)+"@left")
 var right := StringName(str(range_id)+"@right")
 var oven := StringName(str(range_id)+"@oven")
 var grants := session.items.prepare_grants([{"id":"second_pan","definition_id":"frying_pan","quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
 check.is_true(grants.ok)
 if not grants.ok:session.queue_free();store.free();return
 check.is_true(session.items.commit(grants.details.change).ok)
 check.equal(session.items.station_ids(range_id),PackedStringArray([str(left),str(right),str(oven)]))
 check.is_true(session.items.get_item(left).is_empty())
 check.equal(session.items.station_record(left).id,str(range_id))
 check.is_true(session.items.station_record(StringName(str(range_id)+"@invented")).is_empty())
 check.is_true(session.items.station_record(StringName(str(range_id)+"@left@extra")).is_empty())
 check.is_true(not session.equipment.is_usable(left,&"kiosk",&"burner"))
 var placed := _place_floor(session,range_id)
 check.is_true(placed)
 if not placed:session.queue_free();store.free();return
 _approach(session,range_id)
 check.is_true(session.equipment.is_usable(left,&"kiosk",&"burner"))
 check.is_true(session.equipment.is_usable(right,&"kiosk",&"burner"))
 check.is_true(session.equipment.is_usable(oven,&"kiosk",&"bake"))
 check.is_true(not session.equipment.is_usable(oven,&"kiosk",&"burner"))
 check.is_true(not session.equipment.is_usable(left,&"kiosk",&"bake"))
 check.is_true(not session.equipment.is_usable(range_id,&"kiosk",&"burner"))
 check.is_true(left in session.equipment.candidates(&"kiosk",&"burner"))
 check.is_true(oven in session.equipment.candidates(&"kiosk",&"bake"))
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var bake: Dictionary=store.section("recipe_workflows").potato_baked
 var restock := {}
 for input in recipe.inputs:restock[input.definition_id]=int(input.quantity)*2
 for input in bake.inputs:restock[input.definition_id]=int(restock.get(input.definition_id,0))+int(input.quantity)
 for food in ["kebda","potato_baked"]:
  var plan := session.menu.plan(StringName(food))
  check.is_true(plan.ok)
  if plan.ok:
   for input in plan.details.plan.inputs:restock[input.definition_id]=int(restock.get(input.definition_id,0))+int(input.quantity)*3
 check.is_true(session.inventory.restock_legacy(restock,"starter").ok)
 check.equal(session.workflow.mount_cookware(oven,&"starter_frying_pan",&"kiosk").message_key,&"invalid_cookware_slot")
 check.equal(session.workflow.mount_cookware(range_id,&"starter_frying_pan",&"kiosk").message_key,&"invalid_cookware_slot")
 check.is_true(session.workflow.mount_cookware(left,&"starter_frying_pan",&"kiosk").ok)
 check.is_true(not session.workflow.mount_cookware(right,&"starter_frying_pan",&"kiosk").ok)
 check.is_true(session.workflow.mount_cookware(right,&"second_pan",&"kiosk").ok)
 check.equal(CookwareBinding.mounted(session.items,left).id,"starter_frying_pan")
 check.equal(CookwareBinding.mounted(session.items,right).id,"second_pan")
 var started := session.workflow.start(&"kebda",&"kiosk",PackedStringArray([str(left)]))
 check.is_true(started.ok)
 if not started.ok:print(started.message_key,started.details);session.queue_free();store.free();return
 var first := StringName(started.details.job_id)
 check.is_true(session.equipment.is_busy(range_id))
 check.is_true(session.equipment.is_busy(left))
 check.is_true(not session.equipment.is_busy(right))
 check.is_true(not session.equipment.is_busy(oven))
 check.is_true(not session.spaces.store(range_id).ok)
 check.is_true(not session.equipment.set_enabled(range_id,false).ok)
 check.is_true(not session.workflow.start(&"kebda",&"kiosk",PackedStringArray([str(left)])).ok)
 var started_right := session.workflow.start(&"kebda",&"kiosk",PackedStringArray([str(right)]))
 var started_oven := session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(oven)]))
 check.is_true(started_right.ok);check.is_true(started_oven.ok)
 if not started_right.ok or not started_oven.ok:print(started_right.message_key,started_oven.message_key);session.queue_free();store.free();return
 var second := StringName(started_right.details.job_id)
 var baked := StringName(started_oven.details.job_id)
 check.equal(session.workflow.active_at(left).id,str(first))
 check.equal(session.workflow.active_at(right).id,str(second))
 check.equal(session.workflow.active_at(oven).id,str(baked))
 _advance(session,maxf(float(recipe.steps[0].duration),float(bake.steps[0].duration)))
 for id in [first,second]:
  for input in recipe.inputs:check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
 for id in [first,second,baked]:check.is_true(session.workflow.act(id,&"prepare_batch").ok)
 check.is_true(session.workflow.act(first,&"heat:off").ok)
 check.equal(session.workflow.job(first).heat,"off")
 check.equal(session.workflow.job(second).heat,"medium")
 check.equal(session.items.get_item(StringName(session.workflow.job(first).bowl_id)).container_id,str(left)+":batch")
 check.equal(session.items.get_item(StringName(session.workflow.job(second).bowl_id)).container_id,str(right)+":batch")
 check.equal(session.items.get_item(StringName(session.workflow.job(baked).bowl_id)).container_id,str(oven)+":batch")
 # Malformed logical endpoints and cross-slot resource duplication cannot be restored.
 var equipment_before := session.equipment.snapshot()
 var invalid := equipment_before.duplicate(true)
 invalid.reservations[str(first)][0].instance_id=str(range_id)+"@invented"
 check.is_true(not session.equipment.restore(invalid).ok)
 invalid=equipment_before.duplicate(true)
 invalid.reservations[str(second)][0].instance_id=str(left)
 check.is_true(not session.equipment.restore(invalid).ok)
 check.equal(session.equipment.snapshot(),equipment_before)
 var invalid_items := session.items.candidate()
 invalid_items.state.containers[str(left)+":cookware"].host_id="kebda"
 check.is_true(not session.items.validate_change(invalid_items).ok)
 check.case("three_active_slots_restore_and_cancel_independently")
 var codec := SaveCodec.new();tree.root.add_child(codec)
 var restored := await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(restored.ok)
 if restored.ok:
  var resumed: GameSession=restored.details.session
  check.equal(resumed.workflow.snapshot(),session.workflow.snapshot())
  check.equal(resumed.equipment.snapshot(),session.equipment.snapshot())
  check.equal(resumed.items.snapshot(),session.items.snapshot())
  check.is_true(resumed.workflow.act(first,&"cancel").ok)
  check.is_true(resumed.workflow.unmount_cookware(left,&"kiosk").ok)
  check.is_true(not resumed.equipment.is_busy(left))
  check.is_true(resumed.equipment.is_busy(right))
  check.is_true(resumed.equipment.is_busy(oven))
  check.is_true(not resumed.spaces.store(range_id).ok)
  _advance(resumed,maxf(float(recipe.steps[1].duration),float(bake.steps[1].duration)))
  check.equal(resumed.workflow.job(second).step_index,2)
  check.equal(resumed.workflow.job(baked).step_index,2)
  check.is_true(resumed.workflow.act(second,&"serve").ok)
  var food := resumed.cooking.held_item()
  check.is_true(food!=null and food.food_id==&"kebda")
  if food!=null:check.is_true(resumed.cooking.take_held(food.id)!=null)
  check.is_true(resumed.workflow.act(baked,&"serve").ok)
  food=resumed.cooking.held_item()
  check.is_true(food!=null and food.food_id==&"potato_baked")
  resumed.queue_free()
 else:print(restored.message_key,restored.details)
 session.queue_free();codec.queue_free();store.free()
 await tree.process_frame

func _place_floor(session: GameSession,id: StringName) -> bool:
 for y in range(-12,12):
  for x in range(-12,12):
   var request := PlacementRequest.from_dict({"instance_id":str(id),"location_id":"kiosk","cell":[x,y],"rotation":0,"host_id":"","slot_id":""})
   if session.spaces.can_place(request).ok:return session.spaces.place(request).ok
 return false

func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))

func _approach(session: GameSession,id: StringName) -> void:
 var ground := session.spaces.ground(id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return

func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(float(session.travel.journey.data.due_at)-session.clock.world_minutes)
 session.travel.tick({})
