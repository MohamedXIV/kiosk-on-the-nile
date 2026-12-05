extends RefCounted
const Fixture=preload("res://tests/support/fryer_fixture.gd")
const RECIPE:=&"kebda_pane_marinated"
func run(check,tree) -> void:
 check.case("measured_preparation_inherits_age_and_seasoning")
 var store:=ContentStore.new();var loaded:=store.load_directory("res://content");check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk"
 check.is_true(Fixture.equip(session,"kebda_pane").ok)
 Fixture.approach(session,Fixture.COUNTER)
 var raw:Dictionary={}
 for item in session.items.instances(&"kebda_portion"):
  if int(item.quantity)>=200:raw=item;break
 check.is_true(not raw.is_empty())
 if raw.is_empty():session.queue_free();store.free();return
 var id:=StringName(raw.id)
 var p:=LiverPreparation.profile(session.items._definitions)
 var seasoning_before:=session.inventory.stock_count(&"kiosk",&"liver_seasoning")
 var raw_before:=session.inventory.stock_count(&"kiosk",&"kebda_portion")
 session.clock.elapse_minutes(60)
 var original_age:=FoodFreshness.exposure(raw.attributes.raw_freshness,session.clock.world_minutes)
 var before:=session.items.snapshot()
 check.is_true(not session.inventory.marinate_liver(Fixture.COUNTER,id,101).ok);check.equal(session.items.snapshot(),before)
 var ground:=session.player_ground;session.player_ground+=Vector2(100,100)
 check.is_true(not session.inventory.marinate_liver(Fixture.COUNTER,id,200).ok);check.equal(session.items.snapshot(),before);session.player_ground=ground
 # Exercise the real station's press path.
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(Fixture.COUNTER)
 var button:Button
 for control in panel.find_children("*","Button",true,false):
  if control.get_meta("recipe_focus","")=="marinate:"+str(id)+":200":button=control;break
 check.is_true(button!=null and not button.disabled)
 if button==null:panel.queue_free();session.queue_free();store.free();return
 button.pressed.emit();panel._refresh()
 var prepared:Dictionary={}
 for item in session.items.instances(&"kebda_portion"):
  if not LiverPreparation.marker(item).is_empty():prepared=item;break
 check.is_true(not prepared.is_empty())
 if prepared.is_empty():panel.queue_free();session.queue_free();store.free();return
 var prepared_id:=StringName(prepared.id)
 check.equal(prepared.quantity,200);check.equal(prepared.attributes.lot,raw.attributes.lot)
 check.near(FoodFreshness.exposure(prepared.attributes.raw_freshness,session.clock.world_minutes),original_age)
 check.equal(session.inventory.stock_count(&"kiosk",&"liver_seasoning"),seasoning_before-int(p.amounts["200"]))
 check.equal(session.inventory.stock_count(&"kiosk",&"kebda_portion"),raw_before-200)
 check.is_true(IngredientLots.validate_session(session).ok)
 var prep_id:=str(prepared.attributes.marination.id)
 var receipt:Dictionary=session.items.snapshot().marinations[prep_id]
 check.equal(receipt.seasoning[0].quantity,5)
 check.near(float(prepared.attributes.marination.quality),LiverPreparation.combined_quality(receipt.source,receipt.seasoning,session.items._definitions))
 var raw_available:=session.inventory.available(&"kiosk",[{"definition_id":"kebda_portion","quantity":100,"required_storage":"cold"}]);check.is_true(raw_available.ok)
 if raw_available.ok:check.is_true(raw_available.details.sources[0].item_id!=str(prepared_id))
 var forged_change:=session.items.candidate();forged_change.state.items[str(prepared_id)].attributes.marination.quality=100
 check.is_true(not session.items.commit(forged_change).ok)
 check.near(session.items.next_raw_expiry(&"kiosk"),session.clock.world_minutes+float(p.cold_minutes))
 check.is_true(not LiverPreparation.ready(prepared,session.clock.world_minutes,session.items._definitions))
 before=session.items.snapshot();check.is_true(not session.inventory.marinate_liver(Fixture.COUNTER,prepared_id,100).ok);check.equal(session.items.snapshot(),before)
 var devices:=PackedStringArray([str(Fixture.COUNTER),str(Fixture.FRYER)])
 check.is_true(not session.workflow.start(RECIPE,&"kiosk",devices,false,{},{},1).ok)
 check.case("cold_only_marination_and_measured_withdrawal")
 session.clock.elapse_minutes(5);check.is_true(session.equipment.set_enabled(&"kiosk_fridge",false).ok)
 session.clock.elapse_minutes(60);prepared=session.items.get_item(prepared_id)
 check.near(LiverPreparation.cold_minutes(prepared,session.clock.world_minutes),5.0)
 check.is_true(not LiverPreparation.ready(prepared,session.clock.world_minutes,session.items._definitions))
 var waiting_codec:=SaveCodec.new();tree.root.add_child(waiting_codec)
 var waiting_restore:=await waiting_codec.create_candidate(waiting_codec.encode(session),config,tree.root);check.is_true(waiting_restore.ok)
 if waiting_restore.ok:
  var restored_waiting:GameSession=waiting_restore.details.session
  check.near(LiverPreparation.cold_minutes(restored_waiting.items.get_item(prepared_id),restored_waiting.clock.world_minutes),5.0);restored_waiting.queue_free()
 waiting_codec.queue_free()
 check.is_true(session.equipment.set_enabled(&"kiosk_fridge",true).ok)
 session.clock.elapse_minutes(float(p.cold_minutes)-5.0)
 prepared=session.items.get_item(prepared_id);check.is_true(LiverPreparation.ready(prepared,session.clock.world_minutes,session.items._definitions))
 check.near(FoodFreshness.exposure(prepared.attributes.raw_freshness,session.clock.world_minutes),original_age+60.0+float(p.cold_minutes)*0.25)
 var started:=session.workflow.start(RECIPE,&"kiosk",devices,false,{},{},1);check.is_true(started.ok)
 if not started.ok:print("PREP START ",started.message_key,started.details);panel.queue_free();session.queue_free();store.free();return
 var job_id:=StringName(started.details.job_id)
 var job:=session.workflow.job(job_id);check.equal(job.input_evidence[0].id,str(prepared_id));check.equal(job.input_evidence[0].consumed_quantity,100)
 check.is_true(not job.definition.inputs.any(func(input):return input.definition_id=="liver_seasoning"))
 Fixture.advance(session,float(job.definition.steps[0].duration));check.is_true(session.workflow.act(job_id,&"coat").ok)
 check.equal(session.items.get_item(prepared_id).quantity,100)
 check.equal(session.inventory.stock_count(&"kiosk",&"liver_seasoning"),seasoning_before-int(p.amounts["200"]))
 check.is_true(IngredientLots.validate_session(session).ok)
 Fixture.approach(session,Fixture.FRYER);check.is_true(session.workflow.act(job_id,&"load").ok)
 Fixture.advance(session,float(job.definition.steps[2].duration));check.is_true(session.workflow.act(job_id,&"serve").ok)
 var food:=session.cooking.held_item();check.is_true(food!=null)
 if food!=null:check.equal(food.food_id,&"kebda_pane")
 check.case("marinated_lot_save_roundtrip_and_conservation")
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var encoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(encoded.ok)
 if encoded.ok:
  var restored:=await codec.create_candidate(encoded.details.data,config,tree.root);check.is_true(restored.ok)
  if restored.ok:
   check.equal(restored.details.session.items.get_item(prepared_id).quantity,100);restored.details.session.queue_free()
  else:print("PREP RESTORE ",restored.message_key,restored.details)
  var bad:Dictionary=encoded.details.data.duplicate(true);bad.state.items.items[str(prepared_id)].quantity=101;bad.erase("checksum");bad["checksum"]=StableJson.stringify(bad).sha256_text()
  var rejected:=await codec.create_candidate(bad,config,tree.root);check.is_true(not rejected.ok)
  if rejected.ok:rejected.details.session.queue_free()
  bad=encoded.details.data.duplicate(true);bad.state.items.marinations.clear();bad.erase("checksum");bad["checksum"]=StableJson.stringify(bad).sha256_text()
  rejected=await codec.create_candidate(bad,config,tree.root);check.is_true(not rejected.ok)
  if rejected.ok:rejected.details.session.queue_free()
 check.case("purchased_premium_preparation_and_discard")
 panel.queue_free();session.queue_free();codec.queue_free();await tree.process_frame
 session=GameSession.new();tree.root.add_child(session);configured=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk"
 check.is_true(session.travel.depart(&"market").ok);_finish_leg(session)
 var quoted:=session.shops.quote(&"market",[{"offer_id":"kebda_portion_good","quantity":1},{"offer_id":"liver_seasoning","quantity":1}]);check.is_true(quoted.ok)
 if not quoted.ok:session.queue_free();store.free();return
 var bought:=session.shops.purchase(quoted.details.quote,&"marination_market");check.is_true(bought.ok)
 if not bought.ok:session.queue_free();store.free();return
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 check.is_true(session.travel.begin_return(&"kiosk").ok);_finish_leg(session)
 check.is_true(session.inventory.unpack_purchase_bag(bag,&"kiosk").ok)
 var premium:=session.items.instances(&"kebda_portion_good");check.equal(premium.size(),1)
 if premium.is_empty():session.queue_free();store.free();return
 raw=premium[0];id=StringName(raw.id);Fixture.approach(session,Fixture.COUNTER)
 var prep:=session.inventory.marinate_liver(Fixture.COUNTER,id,200);check.is_true(prep.ok)
 if not prep.ok:print("PREMIUM PREP ",prep.message_key,prep.details);session.queue_free();store.free();return
 prepared_id=StringName(prep.details.item_id);prepared=session.items.get_item(prepared_id)
 check.equal(prepared.attributes.lot,raw.attributes.lot);check.equal(prepared.attributes.lot.source_kind,"shop");check.equal(session.items.get_item(id).quantity,300)
 check.is_true(float(prepared.attributes.marination.quality)>60.0);check.is_true(IngredientLots.validate_session(session).ok)
 # Packing and thawed time pause readiness, and eventual expiry stays irreversible.
 check.is_true(session.inventory.pack(prepared_id).ok);session.clock.elapse_minutes(20)
 prepared=session.items.get_item(prepared_id);check.near(LiverPreparation.cold_minutes(prepared,session.clock.world_minutes),0.0)
 check.is_true(session.inventory.unpack_purchase_bag(&"player_bag",&"kiosk").ok)
 session.clock.elapse_minutes(float(p.cold_minutes))
 prepared=session.items.get_item(prepared_id);check.is_true(LiverPreparation.ready(prepared,session.clock.world_minutes,session.items._definitions))
 var candidates:=session.inventory.available(&"kiosk",[{"definition_id":"kebda_portion","quantity":200,"required_storage":"cold","preparation":"marinated","grade":str(raw.attributes.lot.grade)}]);check.is_true(candidates.ok)
 if candidates.ok:check.equal(candidates.details.sources[0].item_id,str(prepared_id))
 session.clock.elapse_minutes(float(session.items.definition(&"kebda_portion").raw_expiry_minutes)*4.0+1.0)
 check.is_true(not session.items.raw_usable(session.items.get_item(prepared_id)))
 check.is_true(session.inventory.discard_expired_raw(prepared_id).ok);check.is_true(IngredientLots.validate_session(session).ok)
 codec=SaveCodec.new();tree.root.add_child(codec)
 var saved:=await codec.create_candidate(codec.encode(session),config,tree.root);check.is_true(saved.ok)
 if saved.ok:saved.details.session.queue_free()
 else:print("PREMIUM RESTORE ",saved.message_key,saved.details)
 codec.queue_free();session.queue_free();store.free();await tree.process_frame
func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(maxf(0.0,float(session.travel.journey.data.due_at)-session.clock.world_minutes));session.travel.tick({})
