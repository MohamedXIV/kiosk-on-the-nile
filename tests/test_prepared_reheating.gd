extends RefCounted
const Fryer=preload("res://tests/support/fryer_fixture.gd")
const Oven=preload("res://tests/support/oven_fixture.gd")
func run(check,tree) -> void:
 check.case("prepared_temperature_and_real_oven_reheat")
 var store:=ContentStore.new();var loaded:=store.load_directory("res://content");check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk"
 var fryer:=Fryer.equip(session,"potato_fried");var oven:=Oven.equip(session);check.is_true(fryer.ok and oven.ok)
 if not fryer.ok or not oven.ok:print("REHEAT EQUIP ",fryer.message_key," ",oven.message_key);session.queue_free();store.free();return
 Fryer.approach(session,Fryer.FRYER)
 var started:=session.workflow.start(&"potato_fried",&"kiosk",PackedStringArray([str(Fryer.FRYER)]),false,{},{},1);check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var job_id:=StringName(started.details.job_id)
 var recipe: Dictionary=session.workflow.job(job_id).definition
 session.workflow.tick(session.clock.elapse_minutes(float(recipe.steps[0].duration)));check.is_true(session.workflow.act(job_id,&"prepare_batch").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(recipe.steps[1].duration)));check.is_true(session.workflow.act(job_id,&"serve").ok)
 var food:=session.cooking.held_item();check.is_true(food!=null)
 if food==null:session.queue_free();store.free();return
 var id:=food.id;var origin:=food.prepared_at;var quality:=food.initial_quality
 check.equal(PreparedTemperature.stage(food.snapshot(),session.clock.world_minutes),"hot")
 check.near(PreparedTemperature.warmth(food.snapshot(),session.clock.world_minutes),1)
 Oven.approach(session);check.is_true(not session.inventory.reheat_held(Oven.OVEN,id).ok)
 Fryer.approach(session,&"kiosk_fridge");check.is_true(session.inventory.store_held(&"kiosk_fridge:cold").ok)
 session.workflow.tick(session.clock.elapse_minutes(5))
 var stored: Dictionary=session.items.get_item(id).attributes
 check.near(PreparedTemperature.warmth(stored,session.clock.world_minutes),0.5)
 check.is_true(session.equipment.set_enabled(&"kiosk_fridge",false).ok)
 session.workflow.tick(session.clock.elapse_minutes(3))
 stored=session.items.get_item(id).attributes;check.near(PreparedTemperature.warmth(stored,session.clock.world_minutes),0.4)
 check.is_true(session.equipment.set_enabled(&"kiosk_fridge",true).ok)
 session.workflow.tick(session.clock.elapse_minutes(50))
 check.is_true(session.inventory.pick_up_storage(id).ok)
 var cold: Dictionary=session.items.get_item(id).attributes
 check.near(PreparedTemperature.warmth(cold,session.clock.world_minutes),0)
 var before_age:=FoodFreshness.view(cold,session.clock.world_minutes,session.items.food_definitions)
 check.equal(before_age.texture_stage,"soft");check.is_true(before_age.sellable)
 var forged:=session.items.candidate();forged.state.items[str(id)].attributes.temperature.warmth=1.0;check.is_true(not session.items.commit(forged).ok)
 var snapshot:=session.items.snapshot();check.is_true(not session.inventory.reheat_held(Oven.OVEN,id).ok);check.equal(session.items.snapshot(),snapshot)
 Oven.approach(session)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(Oven.OVEN)
 check.is_true(is_instance_valid(panel._reheat_button) and not panel._reheat_button.disabled)
 if not is_instance_valid(panel._reheat_button):panel.queue_free();session.queue_free();store.free();return
 panel._reheat_button.pressed.emit();panel._refresh()
 check.is_true(session.inventory.held_id().is_empty());check.equal(session.inventory.reheat_at(Oven.OVEN).id,str(id))
 check.is_true(session.equipment.is_busy(Oven.OVEN));check.is_true(not session.equipment.set_enabled(Oven.OVEN,false).ok)
 check.is_true(not session.spaces.store(Oven.OVEN).ok)
 snapshot=session.items.snapshot();check.is_true(not session.inventory.reheat_held(Oven.OVEN,id).ok);check.equal(session.items.snapshot(),snapshot)
 check.is_true(not session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(Oven.OVEN)])).ok)
 check.is_true(not &"potato_fried" in session.workflow.available_foods(&"kiosk"))
 var invalid_move:=session.items.prepare_moves([{"item_id":str(id),"quantity":1,"from_container":PreparedTemperature.slot(str(Oven.OVEN)),"to_container":"player_hand"}]);check.is_true(not invalid_move.ok)
 var revision:=session.items.revision
 session.workflow.tick(session.clock.elapse_minutes(PreparedTemperature.OVEN_MINUTES/2.0));panel._update_progress()
 check.equal(session.items.revision,revision);check.near(PreparedTemperature.warmth(session.items.get_item(id).attributes,session.clock.world_minutes),0.5)
 check.is_true(panel._reheat_label.text.contains(UiText.localized("reheat.heating",{"minutes":"4.0"})))
 check.case("reheat_save_restore_and_early_take")
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
 if not restored.ok:print("REHEAT RESTORE ",restored.message_key,restored.details);panel.queue_free();codec.queue_free();session.queue_free();store.free();return
 panel.queue_free();session.queue_free();session=restored.details.session
 check.is_true(session.equipment.is_busy(Oven.OVEN));check.near(PreparedTemperature.warmth(session.inventory.reheat_at(Oven.OVEN).attributes,session.clock.world_minutes),0.5)
 Oven.approach(session)
 check.is_true(not session.inventory.take_reheated(Oven.OVEN,&"wrong").ok)
 check.is_true(session.inventory.take_reheated(Oven.OVEN,id).ok)
 check.is_true(not session.equipment.is_busy(Oven.OVEN));var early: Dictionary=session.items.get_item(id).attributes
 check.near(PreparedTemperature.warmth(early,session.clock.world_minutes),0.5);check.equal(early.temperature.cycles.size(),1)
 check.is_true(session.inventory.reheat_held(Oven.OVEN,id).ok)
 session.workflow.tick(session.clock.elapse_minutes(PreparedTemperature.OVEN_MINUTES))
 panel=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(Oven.OVEN)
 check.is_true(panel._reheat_label.text.contains(UiText.localized("reheat.finished")))
 panel._reheat_button.pressed.emit();panel._refresh()
 var reheated: Dictionary=session.items.get_item(id).attributes
 check.near(PreparedTemperature.warmth(reheated,session.clock.world_minutes),1)
 check.equal(reheated.temperature.cycles.size(),2);check.near(float(reheated.prepared_at),origin);check.near(float(reheated.initial_quality),quality)
 var after_age:=FoodFreshness.view(reheated,session.clock.world_minutes,session.items.food_definitions)
 check.near(float(after_age.age),float(before_age.age)+PreparedTemperature.OVEN_MINUTES*1.5);check.equal(after_age.texture_stage,"soft");check.is_true(after_age.present_quality<=before_age.present_quality)
 check.is_true(not session.inventory.reheat_held(Oven.OVEN,id).ok)
 check.is_true(ItemText.freshness(session,reheated).contains(UiText.localized("pan.temperature.hot")))
 decoded=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 restored=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
 if restored.ok:
  check.near(PreparedTemperature.warmth(restored.details.session.cooking.held_item().snapshot(),restored.details.session.clock.world_minutes),1.0);restored.details.session.queue_free()
 else:print("REHEAT FINISH RESTORE ",restored.message_key,restored.details)
 var bad: Dictionary=decoded.details.data.duplicate(true);bad.state.items.items[str(id)].attributes.temperature.cycles.clear();bad.erase("checksum");bad["checksum"]=StableJson.stringify(bad).sha256_text()
 var rejected:=await codec.create_candidate(bad,config,tree.root);check.is_true(not rejected.ok)
 if rejected.ok:rejected.details.session.queue_free()
 # Fixed heating cycle stops by itself; leaving the plate in the oven is not hot holding.
 session.workflow.tick(session.clock.elapse_minutes(30))
 check.is_true(session.inventory.reheat_held(Oven.OVEN,id).ok)
 session.workflow.tick(session.clock.elapse_minutes(PreparedTemperature.OVEN_MINUTES+30))
 check.near(PreparedTemperature.warmth(session.inventory.reheat_at(Oven.OVEN).attributes,session.clock.world_minutes),0)
 check.is_true(session.inventory.take_reheated(Oven.OVEN,id).ok)
 session.workflow.tick(session.clock.elapse_minutes(800));check.is_true(not session.inventory.reheat_held(Oven.OVEN,id).ok)
 check.is_true(session.inventory.discard_held().ok)
 check.is_true(not PreparedTemperature.eligible({"serving_format":"cup","consumption_mode":"here","food_id":"tea","temperature":PreparedTemperature.begin(0)},session.items.food_definitions))
 panel.queue_free();codec.queue_free();session.queue_free();await tree.process_frame
 await _damaged_range(check,tree,store,config)
 store.free()

func _damaged_range(check,tree,store: ContentStore,config: SessionConfig) -> void:
 check.case("damaged_cold_portion_reheat_on_independent_range_slot")
 var session:=GameSession.new();tree.root.add_child(session);var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();return
 session.start_new();session.location_id=&"kiosk"
 var equipped:=Oven.equip(session,"gas_range");check.is_true(equipped.ok)
 if not equipped.ok:print("RANGE EQUIP ",equipped.message_key,equipped.details);session.queue_free();return
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var grants: Dictionary={"paper_plate":1}
 for material in recipe.batch_sizes["1"]:grants[material]=recipe.batch_sizes["1"][material]
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
 Fryer.approach(session,&"kebda");check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
 var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]),false,{},{},1);check.is_true(started.ok)
 if not started.ok:session.queue_free();return
 var job_id:=StringName(started.details.job_id);var selected: Dictionary=session.workflow.job(job_id).definition
 for material in selected.chopping:
  for _n in range(int(selected.chopping[material])):check.is_true(session.workflow.act(job_id,&"chop",{"material":material}).ok)
 for input in selected.inputs:check.is_true(session.workflow.act(job_id,&"pan_add",{"material":input.definition_id}).ok)
 session.workflow.tick(session.clock.elapse_minutes(float(selected.steps[0].duration)));check.is_true(session.workflow.act(job_id,&"prepare_batch").ok)
 for _n in range(int(selected.pan_workspace.stir_target)):check.is_true(session.workflow.act(job_id,&"pan_stir").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(selected.steps[1].duration)))
 check.is_true(session.workflow.act(job_id,&"heat:high").ok);session.workflow.tick(session.clock.elapse_minutes(10))
 check.is_true(session.workflow.act(job_id,&"heat:off").ok);session.workflow.tick(session.clock.elapse_minutes(float(selected.holding_heat.cool_minutes)))
 var progress:=session.workflow.progress_view(job_id);check.near(float(progress.holding.warmth),0);check.is_true(float(progress.holding.damage)>0 and progress.sellable)
 var served:=session.workflow.act(job_id,&"serve",{"variant_id":"kebda/plate/here","additions":[]});check.is_true(served.ok)
 var food:=session.cooking.held_item();check.is_true(food!=null)
 if food==null:session.queue_free();return
 var id:=food.id;var origin: Dictionary=session.items.get_item(id).attributes
 check.near(float(origin.temperature.warmth),0);check.near(float(origin.holding_damage),float(progress.holding.damage))
 Oven.approach(session)
 var oven_slot:=StringName(str(Oven.OVEN)+"@oven");var left:=StringName(str(Oven.OVEN)+"@left")
 check.is_true(not session.inventory.reheat_held(left,id).ok);check.is_true(session.inventory.reheat_held(oven_slot,id).ok)
 check.is_true(session.equipment.is_busy(oven_slot) and session.equipment.is_busy(Oven.OVEN));check.is_true(not session.equipment.is_busy(left))
 var reserve:=session.equipment.prepare_reservations(&"test_other_slot",[{"instance_id":str(left),"capability":"burner","units":1}]);check.is_true(reserve.ok)
 session.workflow.tick(session.clock.elapse_minutes(PreparedTemperature.OVEN_MINUTES));check.is_true(session.inventory.take_reheated(oven_slot,id).ok)
 var hot: Dictionary=session.items.get_item(id).attributes
 check.near(float(hot.temperature.warmth),1);check.near(float(hot.initial_quality),float(origin.initial_quality));check.near(float(hot.holding_damage),float(origin.holding_damage));check.equal(hot.prepared_at,origin.prepared_at)
 var visit:=session.visitors.spawn(&"amgad");check.is_true(visit!=null)
 if visit!=null:
  visit.phase=&"staying";visit.pose.ground=session.player_ground
  session.service.quote_provider=func(_visit,_food):return session.menu.quote(food.variant_id)
  var order:=session.service.place_order(visit.id,food.food_id);check.is_true(order!=null)
  if order!=null:
   visit.order_id=order.id
   var age:=FoodFreshness.view(hot,session.clock.world_minutes,session.items.food_definitions)
   check.is_true(session.service.complete(order.id,&"paid").ok);check.equal(order.served_quality,int(age.grade))
   session.clock.elapse_minutes(float(store.section("customer_experience").taste_delay_minutes))
   var tasted:=session.customer_experience.confirm_taste(order,session.character_life,session.foods,session.menu);check.is_true(tasted.ok and tasted.details.get("tasted",false))
   var codec:=SaveCodec.new();tree.root.add_child(codec)
   var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
   if decoded.ok:
    var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
    if restored.ok:restored.details.session.queue_free()
    else:print("REHEAT RECEIPT RESTORE ",restored.message_key,restored.details)
   codec.queue_free()
 session.queue_free();await tree.process_frame
