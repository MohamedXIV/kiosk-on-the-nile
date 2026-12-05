extends RefCounted
const Fryer=preload("res://tests/support/fryer_fixture.gd")

func run(check,tree) -> void:
 check.case("purchased_microwave_reheats_real_portion_and_restores_cycle")
 var store:=ContentStore.new();var loaded:=store.load_directory("res://content");check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk"
 check.is_true(session.travel.depart(&"market").ok);_finish_leg(session)
 var quote:=session.shops.quote(&"appliances",[{"offer_id":"microwave","quantity":1}]);check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var balance:=session.wallet.balance;var bought:=session.shops.purchase(quote.details.quote,&"microwave_purchase");check.is_true(bought.ok)
 if not bought.ok:session.queue_free();store.free();return
 var receipt: Dictionary=bought.details.receipt
 var device:=StringName(receipt.granted[0].item_id)
 check.equal(session.wallet.balance,balance-int(receipt.total_minor))
 check.is_true(session.travel.begin_return(&"kiosk").ok);_finish_leg(session)
 check.equal(session.items.get_item(device).container_id,"kiosk_furniture")
 var host:=session.spaces.placement(&"counter_2")
 var placed:=session.spaces.place(PlacementRequest.from_dict({"instance_id":str(device),"location_id":"kiosk","cell":host.cell,"rotation":0,"host_id":"counter_2","slot_id":"top"}));check.is_true(placed.ok)
 if not placed.ok:print("MICROWAVE PLACE ",placed.message_key,placed.details);session.queue_free();store.free();return
 Fryer.approach(session,device)
 check.is_true(session.equipment.is_usable(device,&"kiosk",&"reheat"));check.is_true(not session.equipment.is_usable(device,&"kiosk",&"bake"))
 check.equal(session.inventory.reheat_mode(device),"microwave");check.equal(PreparedTemperature.duration("microwave"),3.0);check.equal(PreparedTemperature.duration("oven"),8.0)
 check.is_true(session.workflow.available_recipes(&"kiosk",device).is_empty())
 check.is_true(not session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(device)])).ok)
 check.is_true(not session.inventory.reheat_held(device,&"wrong").ok)
 var empty_panel:=RecipePanel.new();tree.root.add_child(empty_panel);empty_panel.configure(UiText.new(store.section("ui")),session);empty_panel.present(device)
 check.equal(empty_panel._tabs.current_tab,2);check.is_true(not is_instance_valid(empty_panel._reheat_button));empty_panel.queue_free()
 var equipped:=Fryer.equip(session,"potato_fried");check.is_true(equipped.ok)
 if not equipped.ok:session.queue_free();store.free();return
 Fryer.approach(session,Fryer.FRYER)
 var started:=session.workflow.start(&"potato_fried",&"kiosk",PackedStringArray([str(Fryer.FRYER)]),false,{},{},1);check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var job:=StringName(started.details.job_id);var recipe: Dictionary=session.workflow.job(job).definition
 session.workflow.tick(session.clock.elapse_minutes(float(recipe.steps[0].duration)));check.is_true(session.workflow.act(job,&"prepare_batch").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(recipe.steps[1].duration)));check.is_true(session.workflow.act(job,&"serve").ok)
 var id:=session.inventory.held_id();check.is_true(not id.is_empty())
 if id.is_empty():session.queue_free();store.free();return
 Fryer.approach(session,device);check.is_true(not session.inventory.reheat_held(device,id).ok)
 Fryer.approach(session,&"kiosk_fridge");check.is_true(session.inventory.store_held(&"kiosk_fridge:cold").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(store.section("foods").potato_fried.fried_texture.soft_minutes)+1));check.is_true(session.inventory.pick_up_storage(id).ok)
 var cold: Dictionary=session.items.get_item(id).attributes
 var cold_view:=FoodFreshness.view(cold,session.clock.world_minutes,session.items.food_definitions)
 check.near(PreparedTemperature.warmth(cold,session.clock.world_minutes),0);check.equal(cold_view.texture_stage,"soft")
 Fryer.approach(session,device)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(device)
 check.is_true(is_instance_valid(panel._reheat_button) and not panel._reheat_button.disabled)
 if not is_instance_valid(panel._reheat_button):panel.queue_free();session.queue_free();store.free();return
 check.is_true(panel._reheat_label.text.contains(UiText.localized("reheat.hint",{"minutes":3})))
 panel._reheat_button.pressed.emit();panel._refresh()
 check.equal(session.inventory.reheat_at(device).id,str(id));check.is_true(session.inventory.held_id().is_empty())
 check.is_true(session.equipment.is_busy(device));check.is_true(not session.equipment.set_enabled(device,false).ok);check.is_true(not session.spaces.store(device).ok)
 check.near(panel._reheat_meter.max_value,3.0)
 var revision:=session.items.revision
 session.workflow.tick(session.clock.elapse_minutes(1.5));panel._update_progress()
 check.equal(session.items.revision,revision)
 check.near(PreparedTemperature.warmth(session.items.get_item(id).attributes,session.clock.world_minutes),0.5)
 check.is_true(panel._reheat_label.text.contains(UiText.localized("reheat.heating",{"minutes":"1.5"})))
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 var forged: Dictionary=decoded.details.data.duplicate(true);forged.state.items.items[str(id)].attributes.temperature.erase("mode");forged.erase("checksum");forged.checksum=StableJson.stringify(forged).sha256_text()
 var rejected:=await codec.create_candidate(forged,config,tree.root);check.is_true(not rejected.ok)
 if rejected.ok:rejected.details.session.queue_free()
 var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
 if not restored.ok:print("MICROWAVE RESTORE ",restored.message_key,restored.details);panel.queue_free();codec.queue_free();session.queue_free();store.free();return
 panel.queue_free();session.queue_free();session=restored.details.session
 check.is_true(session.equipment.is_busy(device));check.near(PreparedTemperature.warmth(session.inventory.reheat_at(device).attributes,session.clock.world_minutes),0.5)
 Fryer.approach(session,device)
 session.workflow.tick(session.clock.elapse_minutes(1.5))
 check.is_true(session.equipment.is_busy(device));check.is_true(session.inventory.take_reheated(device,id).ok)
 var hot: Dictionary=session.items.get_item(id).attributes
 check.near(PreparedTemperature.warmth(hot,session.clock.world_minutes),1);check.equal(hot.temperature.cycles[0].mode,"microwave")
 check.near(float(hot.prepared_at),float(cold.prepared_at));check.near(float(hot.initial_quality),float(cold.initial_quality))
 var hot_view:=FoodFreshness.view(hot,session.clock.world_minutes,session.items.food_definitions)
 check.equal(hot_view.texture_stage,"soft");check.near(float(hot_view.age),float(cold_view.age)+3);check.is_true(hot_view.present_quality<=cold_view.present_quality)
 check.is_true(not session.equipment.is_busy(device));check.is_true(not session.inventory.reheat_held(device,id).ok)
 decoded=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 restored=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
 if restored.ok:restored.details.session.queue_free()
 else:print("MICROWAVE FINISH RESTORE ",restored.message_key,restored.details)
 forged=decoded.details.data.duplicate(true);forged.state.items.items[str(id)].attributes.temperature.cycles[0].erase("mode");forged.erase("checksum");forged.checksum=StableJson.stringify(forged).sha256_text()
 rejected=await codec.create_candidate(forged,config,tree.root);check.is_true(not rejected.ok)
 if rejected.ok:rejected.details.session.queue_free()
 codec.queue_free();session.queue_free();await tree.process_frame;store.free()

func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(float(session.travel.journey.data.due_at)-session.clock.world_minutes)
 session.travel.tick({})
