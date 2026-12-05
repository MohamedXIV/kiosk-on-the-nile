extends RefCounted
const Fixture=preload("res://tests/support/fryer_fixture.gd")
const FRIDGE:=&"kiosk_fridge"
const COLD:=&"kiosk_fridge:cold"
func run(check,tree) -> void:
 var store:=ContentStore.new()
 check.case("raw_liver_cold_and_ambient_exposure")
 var loaded:=store.load_directory("res://content");check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var bundle:=store.bundle();var config:=SessionConfig.new(bundle,store.fingerprint,store.source_root)
 var invalid:=bundle.duplicate(true);invalid.items.kebda_portion_good.raw_expiry_minutes=0
 check.is_true(not ContentValidation.validate(invalid).ok)
 var session:=GameSession.new();tree.root.add_child(session);var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk";Fixture.approach(session,FRIDGE)
 var starter:=session.items.instances(&"kebda_portion")[0];var id:=StringName(starter.id)
 var expiry:=float(bundle.items.kebda_portion.raw_expiry_minutes)
 check.equal(starter.attributes.raw_freshness.context,"cold");check.is_true(session.items.raw_usable(starter))
 check.near(session.items.next_raw_expiry(&"kiosk"),session.clock.world_minutes+expiry*4)
 check.is_true(not session.inventory.discard_expired_raw(id).ok)
 session.clock.elapse_minutes(120);check.equal(_age(session,id),30.0)
 check.is_true(session.equipment.set_enabled(FRIDGE,false).ok)
 session.clock.elapse_minutes(60);check.equal(_age(session,id),90.0)
 check.is_true(session.equipment.set_enabled(FRIDGE,true).ok)
 check.equal(_age(session,id),90.0)
 check.near(session.items.next_raw_expiry(&"kiosk"),session.clock.world_minutes+(expiry-90)*4)
 check.is_true(session.inventory.pack(id).ok)
 session.clock.elapse_minutes(30);check.equal(_age(session,id),120.0)
 check.is_true(session.inventory.unpack_purchase_bag(&"player_bag",&"kiosk").ok)
 check.equal(_age(session,id),120.0);check.equal(session.items.get_item(id).container_id,str(COLD))
 var original:=session.items.snapshot();var candidate:=session.items.candidate()
 candidate.state.items[str(id)].attributes.raw_freshness=FoodFreshness.begin(session.clock.world_minutes,"cold")
 check.is_true(not session.items.commit(candidate).ok);check.equal(session.items.snapshot(),original)
 var forged:=original.duplicate(true);forged.items[str(id)].attributes.raw_freshness.context="ambient"
 check.is_true(not session.items.restore(forged).ok)
 forged=original.duplicate(true);forged.items[str(id)].attributes.erase("raw_freshness")
 check.is_true(not session.items.restore(forged).ok)
 check.case("expired_reserved_liver_cannot_coat_or_disappear")
 check.is_true(Fixture.equip(session,"kebda_pane").ok);Fixture.approach(session,Fixture.COUNTER)
 var devices:=PackedStringArray([str(Fixture.COUNTER),str(Fixture.FRYER)])
 var started:=session.workflow.start(&"kebda_pane",&"kiosk",devices,false,{},{},1);check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var job_id:=StringName(started.details.job_id)
 id=StringName(session.workflow.job(job_id).input_evidence[0].id)
 # Leave the reservation in place while the lot ages past its limit.
 session.clock.elapse_minutes((expiry+1)*4)
 Fixture.advance(session,float(bundle.recipe_workflows.kebda_pane.steps[0].duration))
 check.is_true(not session.items.raw_usable(session.items.get_item(id)))
 check.equal(session.inventory.stock_count(&"kiosk",&"kebda_portion"),0)
 check.equal(session.items.next_raw_expiry(&"kiosk"),INF)
 original=session.items.snapshot()
 var blocked:=session.workflow.act(job_id,&"coat");check.is_true(not blocked.ok);check.equal(blocked.message_key,&"raw_ingredient_expired");check.equal(session.items.snapshot(),original)
 check.is_true(not session.inventory.discard_expired_raw(id).ok)
 check.is_true(not session.inventory.debit_legacy(&"kebda",1).ok)
 check.is_true(session.workflow.act(job_id,&"cancel").ok)
 check.is_true(not session.workflow.start(&"kebda_pane",&"kiosk",devices,false,{},{},1).ok)
 var expired:=session.items.get_item(id);check.is_true(session.inventory.discard_expired_raw(id).ok)
 check.is_true(session.items.get_item(id).is_empty());check.equal(session.items.snapshot().discarded[str(id)].item,expired)
 check.is_true(not session.inventory.discard_expired_raw(id).ok)
 check.case("raw_expiry_restore_and_fresh_replacement")
 check.is_true(session.inventory.restock_legacy({"kebda":100},"starter").ok)
 started=session.workflow.start(&"kebda_pane",&"kiosk",devices,false,{},{},1);check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 job_id=StringName(started.details.job_id)
 Fixture.advance(session,float(bundle.recipe_workflows.kebda_pane.steps[0].duration))
 check.is_true(session.workflow.act(job_id,&"coat").ok)
 var proof: Dictionary=session.workflow.job(job_id).input_evidence[0]
 check.is_true(proof.has("raw_consumed_at"));check.is_true(proof.has("raw_consumed_freshness"))
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 if decoded.ok:
  var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
  if restored.ok:
   check.equal(restored.details.session.items.snapshot().discarded[str(id)].item.quantity,expired.quantity)
   restored.details.session.queue_free()
  else:print("RAW RESTORE ",restored.message_key,restored.details)
  var bad: Dictionary=decoded.details.data.duplicate(true);bad.state.workflow.jobs[str(job_id)].input_evidence[0].erase("raw_consumed_freshness")
  bad.erase("checksum");bad["checksum"]=StableJson.stringify(bad).sha256_text()
  var rejected:=await codec.create_candidate(bad,config,tree.root);check.is_true(not rejected.ok)
  if rejected.ok:rejected.details.session.queue_free()
 codec.queue_free();session.queue_free();await tree.process_frame
 check.case("purchased_raw_lot_split_preserves_age_and_discard_provenance")
 var split_bundle:=bundle.duplicate(true);split_bundle.items.fridge.container.capacity=2
 var split_config:=SessionConfig.new(split_bundle,"raw-split-fixture",store.source_root)
 session=GameSession.new();tree.root.add_child(session);configured=session.configure(split_config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk"
 check.is_true(session.travel.depart(&"market").ok);_finish_leg(session)
 var quote:=session.shops.quote(&"market",[{"offer_id":"kebda_portion_good","quantity":2}]);check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var purchased:=session.shops.purchase(quote.details.quote,&"raw_split");check.is_true(purchased.ok)
 if not purchased.ok:session.queue_free();store.free();return
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 check.is_true(session.travel.begin_return(&"kiosk").ok);_finish_leg(session)
 var packed:=session.items.items_in(bag)[0];var packed_id:=StringName(packed.id)
 var before_age:=_age(session,packed_id);check.is_true(before_age>0)
 var unpack:=session.inventory.unpack_purchase_bag(bag,&"kiosk");check.is_true(unpack.ok)
 if not unpack.ok:session.queue_free();store.free();return
 check.equal(unpack.details.moved[0].quantity,500);check.equal(unpack.details.remaining[0].quantity,500)
 var chilled: Dictionary={}
 for item in session.items.instances(&"kebda_portion_good"):
  if item.container_id==str(COLD):chilled=item
 check.is_true(not chilled.is_empty())
 if chilled.is_empty():session.queue_free();store.free();return
 var chilled_id:=StringName(chilled.id);check.equal(chilled.attributes.lot,packed.attributes.lot)
 check.near(_age(session,chilled_id),before_age);check.near(_age(session,packed_id),before_age)
 session.clock.elapse_minutes(expiry-before_age+1)
 check.is_true(not session.items.raw_usable(session.items.get_item(packed_id)));check.is_true(session.items.raw_usable(session.items.get_item(chilled_id)))
 check.is_true(session.inventory.discard_expired_raw(packed_id).ok);check.is_true(IngredientLots.validate_session(session).ok)
 check.equal(session.items.snapshot().discarded[str(packed_id)].item.quantity,500)
 codec=SaveCodec.new();tree.root.add_child(codec)
 var roundtrip:=await codec.create_candidate(codec.encode(session),split_config,tree.root);check.is_true(roundtrip.ok)
 if roundtrip.ok:roundtrip.details.session.queue_free()
 else:print("SPLIT RESTORE ",roundtrip.message_key,roundtrip.details)
 var bad_quantity:=session.items.snapshot();bad_quantity.discarded[str(packed_id)].item.quantity=501
 check.is_true(session.items.restore(bad_quantity).ok);check.is_true(not IngredientLots.validate_session(session).ok)
 codec.queue_free();session.queue_free();store.free();await tree.process_frame
func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(maxf(0.0,float(session.travel.journey.data.due_at)-session.clock.world_minutes));session.travel.tick({})
func _age(session: GameSession,id: StringName) -> float:
 return FoodFreshness.exposure(session.items.get_item(id).attributes.raw_freshness,session.clock.world_minutes)
