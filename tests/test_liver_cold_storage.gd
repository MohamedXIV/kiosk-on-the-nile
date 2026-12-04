extends RefCounted
const Fixture=preload("res://tests/support/fryer_fixture.gd")
const FRIDGE:=&"kiosk_fridge"
const COLD:=&"kiosk_fridge:cold"
func run(check,tree) -> void:
 var store:=ContentStore.new()
 check.case("liver_storage_contract_and_atomic_grants")
 var loaded:=store.load_directory("res://content");check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var bundle:=store.bundle();var config:=SessionConfig.new(bundle,store.fingerprint,store.source_root)
 for id in ["kebda_portion","kebda_portion_good"]:check.equal(bundle.items[id].required_storage,"cold")
 for id in ["kebda","kebda_pane"]:check.equal(bundle.recipe_workflows[id].inputs[0].required_storage,"cold")
 var invalid:=bundle.duplicate(true);invalid.recipe_workflows.kebda_pane.inputs[0].required_storage="dry"
 check.is_true(not ContentValidation.validate(invalid).ok)
 var session:=GameSession.new();tree.root.add_child(session);var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk";Fixture.approach(session,FRIDGE)
 var starter:=session.items.instances(&"kebda_portion")[0];check.equal(starter.container_id,str(COLD));check.equal(starter.quantity,500)
 var baseline:=session.items.snapshot()
 var wrong:=session.items.prepare_grants([{"definition_id":"kebda_portion_good","quantity":500,"container_id":"kiosk_dry","attributes":{}}]);check.is_true(not wrong.ok);check.equal(wrong.message_key,&"incompatible_ingredient_storage");check.equal(session.items.snapshot(),baseline)
 var move:=session.items.prepare_moves([{"item_id":starter.id,"quantity":starter.quantity,"from_container":str(COLD),"to_container":"kiosk_dry"}]);check.is_true(not move.ok);check.equal(session.items.snapshot(),baseline)
 var forged:=baseline.duplicate(true);forged.items[starter.id].container_id="kiosk_dry"
 var rejected:=session.items.restore(forged);check.is_true(not rejected.ok);check.equal(rejected.message_key,&"incompatible_ingredient_storage");check.equal(session.items.snapshot(),baseline)
 check.is_true(session.equipment.set_enabled(FRIDGE,false).ok);baseline=session.items.snapshot()
 check.is_true(not session.inventory.restock_legacy({"tea":4,"kebda":100},"starter").ok);check.equal(session.items.snapshot(),baseline)
 check.is_true(session.equipment.set_enabled(FRIDGE,true).ok)
 check.is_true(session.inventory.restock_legacy({"kebda":100},"starter").ok)
 check.equal(session.inventory.stock_count(&"kiosk",&"kebda_portion"),600)
 check.case("market_liver_both_grades_to_real_fridge")
 check.is_true(session.travel.depart(&"market").ok);_finish_leg(session)
 var quote:=session.shops.quote(&"market",[{"offer_id":"kebda_portion","quantity":1},{"offer_id":"kebda_portion_good","quantity":1}]);check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var receipt:=session.shops.purchase(quote.details.quote,&"cold_liver_test");check.is_true(receipt.ok)
 if not receipt.ok:session.queue_free();store.free();return
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 check.is_true(session.travel.begin_return(&"kiosk").ok);_finish_leg(session)
 check.is_true(session.equipment.set_enabled(FRIDGE,false).ok)
 var unpack:=session.inventory.unpack_purchase_bag(bag,&"kiosk");check.is_true(unpack.ok);check.equal(unpack.details.moved.size(),0);check.equal(unpack.details.remaining.size(),2)
 check.is_true(session.equipment.set_enabled(FRIDGE,true).ok)
 unpack=session.inventory.unpack_purchase_bag(bag,&"kiosk");check.is_true(unpack.ok);check.equal(unpack.details.remaining.size(),0);check.equal(unpack.details.moved.size(),2)
 for item in session.items.material_instances(&"kebda_portion"):check.equal(item.container_id,str(COLD))
 var premium:=session.items.instances(&"kebda_portion_good")[0];check.equal(premium.quantity,500);check.equal(premium.attributes.lot.grade,"good");check.equal(premium.attributes.lot.source_ref,"cold_liver_test")
 check.is_true(IngredientLots.validate_session(session).ok)
 var destination:=session.contracts.destination_snapshot(str(COLD));check.is_true(session.contracts.basket_fits([{"definition_id":"kebda_portion_good","quantity":1,"net_amount":500}],destination,true))
 var dry:=session.contracts.destination_snapshot("kiosk_dry");check.is_true(not session.contracts.basket_fits([{"definition_id":"kebda_portion_good","quantity":1,"net_amount":500}],dry,true))
 check.case("reserved_liver_cannot_be_used_from_disabled_fridge")
 check.is_true(Fixture.equip(session,"kebda_pane").ok);Fixture.approach(session,Fixture.COUNTER)
 var devices:=PackedStringArray([str(Fixture.COUNTER),str(Fixture.FRYER)])
 check.is_true(session.equipment.set_enabled(FRIDGE,false).ok);baseline=session.items.snapshot()
 check.is_true(not session.workflow.start(&"kebda_pane",&"kiosk",devices,false,{"kebda_portion":"good"},{},1).ok);check.equal(session.items.snapshot(),baseline)
 check.is_true(session.equipment.set_enabled(FRIDGE,true).ok)
 var started:=session.workflow.start(&"kebda_pane",&"kiosk",devices,false,{"kebda_portion":"good"},{},1);check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var job_id:=StringName(started.details.job_id);check.equal(session.workflow.job(job_id).input_evidence[0].attributes.lot.grade,"good")
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var active_save:=codec.encode(session)
 active_save.state.items.reservations[str(job_id)][0].requirement_index=999
 active_save.erase("checksum");active_save["checksum"]=StableJson.stringify(active_save).sha256_text()
 var bad_reservation:=await codec.create_candidate(active_save,config,tree.root);check.is_true(not bad_reservation.ok);check.equal(bad_reservation.message_key,&"invalid_reserved_inputs")
 if bad_reservation.ok:bad_reservation.details.session.queue_free()
 Fixture.advance(session,float(bundle.recipe_workflows.kebda_pane.steps[0].duration))
 check.is_true(session.equipment.set_enabled(FRIDGE,false).ok);baseline=session.items.snapshot()
 var blocked:=session.workflow.act(job_id,&"coat");check.is_true(not blocked.ok);check.equal(blocked.message_key,&"ingredient_storage_unavailable");check.equal(session.items.snapshot(),baseline);check.is_true(not session.workflow.job(job_id).inputs_consumed)
 check.is_true(session.equipment.set_enabled(FRIDGE,true).ok);check.is_true(session.workflow.act(job_id,&"coat").ok);check.equal(session.items.get_item(StringName(premium.id)).quantity,400)
 check.is_true(not session.workflow.act(job_id,&"coat").ok);check.equal(session.items.get_item(StringName(premium.id)).quantity,400)
 Fixture.approach(session,Fixture.FRYER);check.is_true(session.workflow.act(job_id,&"load").ok);Fixture.advance(session,float(bundle.recipe_workflows.kebda_pane.steps[2].duration));check.is_true(session.workflow.act(job_id,&"serve").ok)
 check.is_true(session.cooking.held_item()!=null);check.is_true(IngredientLots.validate_session(session).ok)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 if decoded.ok:
  var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
  if restored.ok:restored.details.session.queue_free()
  else:print("RESTORE ",restored.message_key,restored.details)
  var legacy: Dictionary=decoded.details.data.duplicate(true);legacy.state.workflow.jobs[str(job_id)].definition.inputs[0].required_storage="dry"
  legacy.erase("checksum");legacy["checksum"]=StableJson.stringify(legacy).sha256_text()
  var old:=await codec.create_candidate(legacy,config,tree.root);check.is_true(not old.ok);check.equal(old.message_key,&"incompatible_liver_storage")
  if old.ok:old.details.session.queue_free()
 codec.queue_free();session.queue_free();store.free();await tree.process_frame
func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(maxf(0.0,float(session.travel.journey.data.due_at)-session.clock.world_minutes));session.travel.tick({})
