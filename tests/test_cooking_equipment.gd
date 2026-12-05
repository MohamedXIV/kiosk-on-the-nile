extends RefCounted

func run(check,tree) -> void:
 var store := ContentStore.new()
 check.case("heat_source_and_direct_surface_have_different_capabilities")
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session := GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(config).ok)
 session.start_new()
 session.location_id=&"kiosk"
 var equipment := store.section("equipment")
 check.equal(session.items.get_item(&"kebda").definition_id,"gas_burner")
 check.equal(equipment.gas_burner.energy_source,"gas")
 check.equal(equipment.electric_hotplate.energy_source,"electric")
 check.equal(equipment.kettle.energy_source,"electric")
 check.equal(equipment.griddle.capabilities,["griddle"])
 check.equal(equipment.gas_burner.capabilities,["burner"])
 check.is_true(session.equipment.is_usable(&"kebda",&"kiosk",&"burner"))
 check.is_true(not session.equipment.is_usable(&"kebda",&"kiosk",&"griddle"))
 for id in ["kebda","ful"]:
  for step in store.section("recipe_workflows")[id].steps:
   check.is_true(step.capability!="griddle")
 var bad := equipment.duplicate(true);bad.gas_burner.energy_source="mystery"
 check.is_true(not CookingWorkflowValidation.validate_equipment(bad,store.section("items")).ok)
 var grant := session.items.prepare_grants([{"id":"direct_griddle","definition_id":"griddle","quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
 check.is_true(grant.ok)
 if grant.ok:
  check.is_true(session.items.commit(grant.details.change).ok)
  var host := session.spaces.placement(&"counter_2")
  var place := PlacementRequest.from_dict({"instance_id":"direct_griddle","location_id":"kiosk","cell":host.cell,"rotation":0,"host_id":"counter_2","slot_id":"top"})
  check.is_true(session.spaces.place(place).ok)
  _approach(session,&"direct_griddle")
  check.is_true(session.equipment.is_usable(&"direct_griddle",&"kiosk",&"griddle"))
  var before := session.items.snapshot()
  check.equal(session.workflow.mount_cookware(&"direct_griddle",&"starter_frying_pan",&"kiosk").message_key,&"invalid_cookware_slot")
  check.equal(session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["direct_griddle"])).message_key,&"recipe_station_mismatch")
  check.equal(session.items.snapshot(),before)
  check.is_true(session.spaces.store(&"direct_griddle").ok)
 check.case("oven_variants_use_the_real_bake_workflow")
 var recipe: Dictionary=store.section("recipe_workflows").potato_baked
 for definition_id in ["oven","gas_oven","baladi_oven"]:
  var fixture := GameSession.new();tree.root.add_child(fixture)
  check.is_true(fixture.configure(config).ok);fixture.start_new();fixture.location_id=&"kiosk"
  var grants := fixture.items.prepare_grants([{"id":"test_oven","definition_id":definition_id,"quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
  check.is_true(grants.ok)
  if not grants.ok:fixture.queue_free();continue
  check.is_true(fixture.items.commit(grants.details.change).ok)
  var placed := _place_floor(fixture,&"test_oven")
  check.is_true(placed)
  if not placed:fixture.queue_free();continue
  _approach(fixture,&"test_oven")
  check.is_true(fixture.equipment.is_usable(&"test_oven",&"kiosk",&"bake"))
  check.is_true(not fixture.equipment.is_usable(&"test_oven",&"kiosk",&"burner"))
  var restock: Dictionary={}
  for input in recipe.inputs:restock[input.definition_id]=input.quantity
  var serving := fixture.menu.plan(&"potato_baked")
  check.is_true(serving.ok)
  if serving.ok:
   for input in serving.details.plan.inputs:restock[input.definition_id]=int(input.quantity)*int(recipe.portions)
  check.is_true(fixture.inventory.restock_legacy(restock,"starter").ok)
  var started := fixture.workflow.start(&"potato_baked",&"kiosk",PackedStringArray(["test_oven"]))
  check.is_true(started.ok)
  if started.ok:
   var id := StringName(started.details.job_id)
   _advance(fixture,float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second))
   check.is_true(fixture.workflow.act(id,&"prepare_batch").ok)
   _advance(fixture,float(recipe.steps[1].duration))
   check.equal(fixture.workflow.job(id).step_index,2)
   check.is_true(fixture.workflow.act(id,&"serve").ok)
   var food := fixture.cooking.held_item()
   check.is_true(food!=null)
   if food!=null:check.equal(food.food_id,&"potato_baked")
  fixture.queue_free()
  await tree.process_frame
 session.queue_free();store.free()
 await tree.process_frame

func _place_floor(session: GameSession,id: StringName) -> bool:
 for y in range(-12,12):
  for x in range(-12,12):
   var request := PlacementRequest.from_dict({"instance_id":str(id),"location_id":"kiosk","cell":[x,y],"rotation":0,"host_id":"","slot_id":""})
   if session.spaces.can_place(request).ok:
    return session.spaces.place(request).ok
 return false

func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))

func _approach(session: GameSession,id: StringName) -> void:
 var ground := session.spaces.ground(id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;return
