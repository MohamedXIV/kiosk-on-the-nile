extends RefCounted
const Fixture=preload("res://tests/test_retail_stock.gd")
const FACT=&"KNOWN_CHEAP_FAN"
const OFFER="amgad_fan"

func run(check,tree) -> void:
 var store:=ContentStore.new()
 check.case("merchant_referral_requires_heard_source")
 check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var invalid:=store.bundle();invalid.shops.shops.appliances.offers.amgad_fan.referral.price_parameter="wrong_parameter"
 check.is_true(not ContentValidation.validate(invalid).ok)
 invalid=store.bundle();invalid.shops.shops.appliances.offers.amgad_fan.referral.speaker="unknown_actor"
 check.is_true(not ContentValidation.validate(invalid).ok)
 invalid=store.bundle();invalid.social.initial_facts.append(str(FACT))
 check.is_true(not ContentValidation.validate(invalid).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(config).ok);session.start_new()
 var fixture:=Fixture.new()
 var lines:Array[Dictionary]=[{"offer_id":OFFER,"quantity":1}]
 check.is_true(not session.shops.referral_known(FACT))
 check.is_true(not session.supplies.buy_fan().ok)
 check.is_true(session.travel.depart(&"market").ok);fixture._finish_leg(session)
 check.is_true(not session.shops.quote(&"appliances",lines).ok)
 var pristine:=session.knowledge.snapshot()
 check.is_true(session.knowledge.learn(FACT,"wrong source","unrelated_test_source"))
 check.is_true(not session.shops.referral_known(FACT))
 check.is_true(not session.shops.quote(&"appliances",lines).ok)
 check.is_true(session.knowledge.restore(pristine).ok)
 check.is_true(session.knowledge.learn(FACT,"not heard","conversation_1/1/0"))
 check.is_true(not session.shops.quote(&"appliances",lines).ok)
 check.is_true(session.knowledge.restore(pristine).ok)
 check.is_true(session.travel.begin_return(&"kiosk").ok);fixture._finish_leg(session)
 session.clock.elapse_minutes(1440)
 check.case("actual_ink_hearing_unlocks_only_authored_offer")
 var guest:=session.visitors.spawn(&"amgad")
 check.is_true(guest!=null)
 if guest==null:session.queue_free();store.free();return
 guest.pose.ground=guest.destination;session.visitors._arrived(guest);session.player_ground=guest.pose.ground
 var opened:=await session.narrative.start(&"amgad",PackedStringArray([str(guest.id)]),{"requested_topic":"fan_referral","mode":0})
 check.is_true(opened.ok)
 check.is_true(session.shops.referral_known(FACT));check.is_true(session.shops.offer_available("appliances",OFFER))
 if not opened.ok or not session.shops.referral_known(FACT):
  print("referral open ",opened.message_key," fact ",session.knowledge.record(FACT)," journal ",session.journal.snapshot());session.queue_free();store.free();return
 var fact:=session.knowledge.record(FACT)
 var parts:=str(fact.source).split("/")
 var speech_id:=parts[0]+"/"+parts[1]+"/speech"
 var speech:=session.journal.event(speech_id)
 check.equal(speech.actor,"amgad");check.equal(speech.text_ref,"story.amgad.line_017")
 check.is_true(session.effects.applied(fact.source))
 for language in ["en","ar_EG"]:
  check.is_true(locale.set_locale(language).ok)
  var line:=locale.text(speech.text_ref,speech.parameters)
  check.is_true("35" in line)
  check.is_true(("head to his shop" in line) if language=="en" else ("تروح للمحل" in line))
  var notebook_rows:=NotebookView.notes(session)
  var note:=locale.text("notebook.note.KNOWN_CHEAP_FAN")
  check.is_true(("head to his shop" in note) if language=="en" else ("أروح للمحل" in note))
  check.is_true(notebook_rows.any(func(row):return row.text==note and row.chapter==parts[0]))
 session.narrative.cancel_all()
 var phone_rule:Dictionary={}
 for interaction in config.section("locations").kiosk.interactions:
  if interaction.get("secondary_action")=="buy_fan":phone_rule=interaction.secondary_requires
 check.is_true(session.conditions.permits(phone_rule))
 check.is_true(session.supplies.buy_fan().ok);fixture._finish_leg(session)
 check.equal(session.shops.offer_price("appliances",OFFER),3500)
 check.is_true(not session.shops.quote(&"appliances",[{"offer_id":OFFER,"quantity":2}]).ok)
 var quote_result:=session.shops.quote(&"appliances",lines)
 check.is_true(quote_result.ok)
 if not quote_result.ok:print("referral quote ",quote_result.message_key);session.queue_free();store.free();return
 var quote:ShopQuote=quote_result.details.quote
 check.equal(quote.total_minor,3500)
 var proof:Dictionary=quote.lines[0].pricing_source.duplicate(true)
 check.equal(proof.shop_id,"appliances");check.equal(proof.offer_id,OFFER);check.equal(proof.speech_id,speech_id);check.equal(proof.effect_id,fact.source)
 check.case("stale_source_and_price_do_not_debit_or_grant")
 var before:=session.wallet.balance;var items_before:=session.items.snapshot()
 var journal:=session.journal.snapshot();var wrong:=journal.duplicate(true)
 for event in wrong.events:
  if event.id==speech_id:event.actor="youssef"
 check.is_true(session.journal.restore(wrong).ok)
 check.is_true(not session.shops.purchase(quote,&"wrong_source").ok)
 check.equal(session.wallet.balance,before);check.equal(session.items.snapshot(),items_before)
 check.is_true(session.journal.restore(journal).ok)
 wrong=journal.duplicate(true)
 for event in wrong.events:
  if event.id==speech_id:event.parameters.fan_price_label="34.0"
 check.is_true(session.journal.restore(wrong).ok)
 check.is_true(not session.shops.purchase(quote,&"wrong_heard_price").ok)
 check.equal(session.wallet.balance,before)
 check.is_true(session.journal.restore(journal).ok)
 quote.lines[0].pricing_source.shop_id="market"
 check.is_true(not session.shops.purchase(quote,&"wrong_seller").ok)
 check.equal(session.wallet.balance,before)
 quote.lines[0].pricing_source=proof.duplicate(true);quote.lines[0].pricing_source.shop_id="appliances"
 var paid:=session.shops.purchase(quote,&"referral_fan")
 check.is_true(paid.ok)
 if not paid.ok:print("referral paid ",paid.message_key);session.queue_free();store.free();return
 check.equal(session.wallet.balance,before-3500)
 check.equal(paid.details.receipt.quote.lines[0].pricing_source,quote.lines[0].pricing_source)
 check.is_true(session.shops.purchase(quote,&"referral_fan").details.get("duplicate",false))
 check.equal(session.wallet.balance,before-3500)
 check.is_true(not session.shops.quote(&"appliances",lines).ok)
 check.is_true(not session.conditions.permits(phone_rule))
 check.is_true(session.travel.begin_return(&"kiosk").ok);fixture._finish_leg(session)
 check.case("referral_receipt_restore_checks_actual_journal_and_cap")
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var saved:=codec.encode(session)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(saved))
 check.is_true(decoded.ok)
 var restored:=await codec.create_candidate(decoded.details.data if decoded.ok else saved,config,tree.root)
 check.is_true(restored.ok)
 if restored.ok:
  var active:GameSession=restored.details.session
  check.equal(active.wallet.balance,before-3500)
  check.is_true(NarrativePolicyValidation.equivalent(active.shops.snapshot().receipts,saved.state.shops.receipts))
  check.is_true(active.shops.referral_known(FACT))
  check.is_true(not active.shops.offer_available("appliances",OFFER))
  active.queue_free()
 else:print("referral restore ",restored.message_key,restored.details)
 for change in ["missing_proof","wrong_actor","unapplied","future_hearing","wrong_price","wrong_offer","wrong_seller"]:
  var bad:=saved.duplicate(true)
  match change:
   "missing_proof":bad.state.shops.receipts.referral_fan.quote.lines[0].erase("pricing_source")
   "wrong_actor":
    for event in bad.state.journal.events:
     if event.id==speech_id:event.actor="youssef"
   "unapplied":bad.state.effects.applied.erase(str(fact.source))
   "future_hearing":bad.state.shops.receipts.referral_fan.at=0
   "wrong_offer":
    bad.state.shops.receipts.referral_fan.quote.lines[0].erase("pricing_source")
    bad.state.shops.receipts.referral_fan.quote.lines[0].offer_id="made_up_offer"
    bad.state.shops.receipts.referral_fan.granted[0].offer_id="made_up_offer"
   "wrong_seller":
    bad.state.shops.receipts.referral_fan.quote.shop_id="homewares"
    bad.state.shops.receipts.referral_fan.quote.lines[0].offer_id="fan"
    bad.state.shops.receipts.referral_fan.quote.lines[0].erase("pricing_source")
    bad.state.shops.receipts.referral_fan.granted[0].offer_id="fan"
   "wrong_price":
    bad.state.shops.receipts.referral_fan.quote.lines[0].unit_price_minor=1
    bad.state.shops.receipts.referral_fan.quote.total_minor=1
    bad.state.shops.receipts.referral_fan.total_minor=1
  bad.erase("checksum");bad["checksum"]=StableJson.stringify(bad).sha256_text()
  var rejected:=await codec.create_candidate(bad,config,tree.root)
  check.is_true(not rejected.ok)
  if rejected.ok:print("unexpected accepted ",change);rejected.details.session.queue_free()
 session.queue_free();codec.queue_free();store.free();await tree.process_frame
