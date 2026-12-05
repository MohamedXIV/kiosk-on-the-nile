extends RefCounted
const Fixture=preload("res://tests/support/fryer_fixture.gd")

func run(check,tree) -> void:
 check.case("owned_stovetop_tea_pot_uses_same_measured_cup_and_independent_slot")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 check.is_true(session.travel.depart(&"market").ok);_finish_leg(session)
 var quote:=session.shops.quote(&"cookware",[{"offer_id":"stovetop_tea_pot","quantity":1}]);check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var bought:=session.shops.purchase(quote.details.quote,&"tea_pot_purchase");check.is_true(bought.ok)
 if not bought.ok:session.queue_free();store.free();return
 var pot:=StringName(bought.details.receipt.granted[0].item_id)
 quote=session.shops.quote(&"appliances",[{"offer_id":"gas_range","quantity":1}]);check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 bought=session.shops.purchase(quote.details.quote,&"tea_range_purchase");check.is_true(bought.ok)
 if not bought.ok:session.queue_free();store.free();return
 var range_id:=StringName(bought.details.receipt.granted[0].item_id)
 check.is_true(session.travel.begin_return(&"kiosk").ok);_finish_leg(session)
 check.equal(session.items.get_item(pot).container_id,"kiosk_furniture")
 var placed:=_place_floor(session,range_id);check.is_true(placed)
 if not placed:session.queue_free();store.free();return
 var left:=StringName(str(range_id)+"@left");var right:=StringName(str(range_id)+"@right");var oven:=StringName(str(range_id)+"@oven")
 Fixture.approach(session,range_id)
 var before:=session.items.snapshot()
 check.is_true(not session.workflow.start(&"tea",&"kiosk",PackedStringArray([str(left)]),false,{}, {"tea":6,"sugar":8}).ok)
 check.equal(session.items.snapshot(),before)
 check.is_true(not session.workflow.mount_cookware(oven,pot,&"kiosk").ok)
 check.is_true(session.workflow.mount_cookware(left,pot,&"kiosk").ok)
 check.is_true(not session.workflow.mount_cookware(right,pot,&"kiosk").ok)
 check.is_true(session.workflow.mount_cookware(right,&"starter_frying_pan",&"kiosk").ok)
 check.is_true(not session.workflow.start(&"tea",&"kiosk",PackedStringArray([str(right)])).ok)
 var offers:=session.workflow.available_recipes(&"kiosk",left)
 check.is_true(offers.any(func(entry):return entry.id=="tea" and entry.available and entry.definition.cookware_definition=="stovetop_tea_pot"))
 var start:=session.workflow.start(&"tea",&"kiosk",PackedStringArray([str(left)]),false,{}, {"tea":6,"sugar":8});check.is_true(start.ok)
 if not start.ok:print(start.message_key,start.details);session.queue_free();store.free();return
 var id:=StringName(start.details.job_id);var job:=session.workflow.job(id)
 check.equal(job.cookware_id,str(pot));check.equal(job.devices,{"burner":str(left)})
 check.is_true(session.equipment.is_busy(left));check.is_true(not session.equipment.is_busy(right));check.is_true(not session.equipment.is_busy(oven))
 check.is_true(session.inventory.restock_legacy({"kebda_portion":100,"onion":17,"green_pepper":10,"oil":10,"liver_seasoning":2},"starter").ok)
 var parallel:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray([str(right)]),false,{},{},1)
 check.is_true(parallel.ok)
 if not parallel.ok:print("PARALLEL ",parallel.message_key,parallel.details)
 if parallel.ok:
  check.is_true(session.equipment.is_busy(right));check.equal(session.workflow.active_at(left).id,str(id))
  check.is_true(session.workflow.act(StringName(parallel.details.job_id),&"cancel").ok)
 check.is_true(not session.workflow.unmount_cookware(left,&"kiosk").ok)
 check.is_true(not session.spaces.store(range_id).ok)
 check.is_true(not session.workflow.act(id,&"add_tea").ok)
 var tea_before:=_quantity(session,&"tea_portion");var sugar_before:=_quantity(session,&"sugar")
 Fixture.advance(session,4.0);check.is_true(session.workflow.act(id,&"add_tea").ok)
 check.equal(_quantity(session,&"tea_portion"),tea_before-6);check.equal(_quantity(session,&"sugar"),sugar_before-8)
 check.is_true(session.workflow.act(id,&"stir").ok)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(range_id)
 check.is_true(panel._progress.any(func(entry):return entry.has("tea_workspace")))
 check.equal(panel._instance_id,left)
 panel._choose_slot(1);check.equal(panel._instance_id,right);check.is_true(panel._progress.is_empty())
 panel._choose_slot(0);check.equal(panel._instance_id,left);check.is_true(not panel._progress.is_empty())
 panel.queue_free()
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var forged:=session.workflow.snapshot();forged.jobs[str(id)].definition.cookware_definition="frying_pan"
 check.is_true(not session.workflow.restore(forged).ok)
 forged=session.workflow.snapshot();forged.jobs[str(id)].definition.steps[0].action="pour"
 check.is_true(not session.workflow.restore(forged).ok)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
 if not restored.ok:print(restored.message_key,restored.details);session.queue_free();codec.queue_free();store.free();return
 session.queue_free();session=restored.details.session
 Fixture.approach(session,range_id);check.equal(session.workflow.progress_view(id).stir_turns,1)
 check.equal(CookwareBinding.mounted(session.items,left).id,str(pot))
 check.is_true(session.workflow.act(id,&"stir").ok);Fixture.advance(session,3.0)
 check.is_true(session.workflow.act(id,&"pour").ok)
 var cup:=session.cooking.held_item();check.is_true(cup!=null)
 if cup!=null:
  check.equal(cup.food_id,&"tea");check.equal(cup.recipe_id,&"tea");check.equal(cup.sugar_id,&"regular")
  check.equal(session.items.get_item(cup.id).attributes.technique_grade,3)
  check.is_true(session.cooking.take_held(cup.id)!=null)
 check.is_true(not session.equipment.is_busy(left));check.equal(CookwareBinding.mounted(session.items,left).id,str(pot))
 var cancelled:=session.workflow.start(&"tea",&"kiosk",PackedStringArray([str(left)]),false,{}, {"tea":4,"sugar":0})
 check.is_true(cancelled.ok)
 if cancelled.ok:
  var stock:=session.items.snapshot()
  check.is_true(session.workflow.act(StringName(cancelled.details.job_id),&"cancel").ok)
  check.equal(session.items.snapshot().items,stock.items)
  check.equal(CookwareBinding.mounted(session.items,left).id,str(pot))
 check.is_true(session.workflow.unmount_cookware(left,&"kiosk").ok);check.equal(session.items.get_item(pot).container_id,"kiosk_furniture")
 forged=session.workflow.snapshot();forged.jobs[str(id)].devices.burner=str(oven)
 check.is_true(not session.workflow.restore(forged).ok)
 decoded=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 restored=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
 if restored.ok:restored.details.session.queue_free()
 else:print(restored.message_key,restored.details)
 Fixture.approach(session,&"tea")
 start=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),true,{}, {"tea":4,"sugar":0});check.is_true(start.ok)
 if start.ok:
  id=StringName(start.details.job_id);check.is_true(not session.workflow.job(id).has("cookware_id"));check.is_true(session.workflow.act(id,&"cancel").ok)
 session.queue_free();codec.queue_free();await tree.process_frame;store.free()

func _quantity(session: GameSession,definition: StringName) -> int:
 var total:=0
 for item in session.items.instances(definition):total+=int(item.quantity)
 return total
func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(float(session.travel.journey.data.due_at)-session.clock.world_minutes);session.travel.tick({})
func _place_floor(session: GameSession,id: StringName) -> bool:
 for y in range(-12,12):
  for x in range(-12,12):
   var request:=PlacementRequest.from_dict({"instance_id":str(id),"location_id":"kiosk","cell":[x,y],"rotation":0,"host_id":"","slot_id":""})
   if session.spaces.can_place(request).ok:return session.spaces.place(request).ok
 return false
