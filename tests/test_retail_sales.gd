extends RefCounted
const StockFixture=preload("res://tests/test_retail_stock.gd")

func run(check,tree) -> void:
 check.case("retail_choice_uses_owned_display_stock_and_existing_visitor_decision")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(config).ok);session.start_new()
 var fixture:=StockFixture.new()
 check.is_true(session.travel.depart(&"market").ok);fixture._finish_leg(session)
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 var shelf:=fixture._buy(session,&"homewares",[{"offer_id":"snack_shelf","quantity":1}],&"sale_shelf",check)
 var chips:=fixture._buy(session,&"market",[{"offer_id":"retail_chips","quantity":1}],&"sale_chips",check)
 if shelf.is_empty() or chips.is_empty():session.queue_free();store.free();return
 var shelf_id:=StringName(shelf.granted[0].item_id);var chips_id:=StringName(chips.granted[0].item_id)
 var slot:=StringName(str(shelf_id)+":retail_shelf")
 check.is_true(session.travel.begin_return(&"kiosk").ok);fixture._finish_leg(session)
 check.is_true(fixture._place_floor(session,shelf_id));fixture._approach(session,shelf_id)
 check.is_true(session.service.retail_offers().is_empty())
 check.is_true(session.inventory.restock_display(chips_id,bag,slot,1).ok)
 var offers:=session.service.retail_offers()
 check.equal(offers.size(),1)
 if offers.is_empty():session.queue_free();store.free();return
 check.equal(offers[0].food_id,"retail_chips");check.equal(int(offers[0].price_minor),200)
 var stock:Dictionary=session.items.items_in(slot)[0]
 session.kiosk_open=true
 # Busy provider represents a focused player interaction; actual brewing job
 # below proves independent equipment and stock ownership at settlement.
 session.visitors.service_busy=func():return true
 var passer:=session.visitors.spawn(&"passer")
 check.is_true(passer!=null)
 if passer!=null:
  _stay(session,passer)
  session.visitors._consider_purchase(passer,1000)
  check.equal(passer.retail_product,&"")
  check.is_true(not session.service.sell_retail(passer.id,&"retail_chips").ok)
  session.visitors.visits.erase(str(passer.id))
 var buyer:=_buyer(session,&"youssef",check)
 if buyer==null:session.queue_free();store.free();return
 check.equal(buyer.retail_product,&"retail_chips")
 check.equal(buyer.shopping_state,&"approaching")
 check.equal(buyer.food_id,&"")
 var decision:Dictionary=session.character_life.state(buyer.character_id).decision
 check.equal(decision.food_id,"retail_chips")
 check.equal(decision.price_minor,200)
 var wallet:=session.wallet.balance;var before:=session.items.snapshot()
 check.is_true(not session.service.sell_retail(buyer.id,&"retail_water").ok)
 buyer.pose.ground=buyer.destination+Vector2(8,0)
 check.is_true(not session.service.sell_retail(buyer.id,&"retail_chips").ok)
 check.equal(session.wallet.balance,wallet);check.equal(session.items.snapshot(),before)
 check.case("retail_closed_kiosk_and_active_cooking_atomic_settlement")
 buyer.pose.ground=buyer.destination
 session.kiosk_open=false
 check.is_true(not session.service.sell_retail(buyer.id,&"retail_chips").ok)
 check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,wallet)
 session.kiosk_open=true
 fixture._approach(session,&"tea")
 var cooking:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":0})
 check.is_true(cooking.ok)
 if not cooking.ok:print("retail tea start: ",cooking.message_key,cooking.details);session.queue_free();store.free();return
 var job:=StringName(cooking.details.job_id)
 var cooking_before:=session.workflow.snapshot()
 # Capture an actual save with an approaching customer before completing
 # their visit, then use the production arrival branch to settle.
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var restored:=await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(restored.ok)
 if not restored.ok:print("retail approaching restore: ",restored.message_key,restored.details)
 if restored.ok:
  var active:GameSession=restored.details.session
  check.equal(active.visitors.visits[str(buyer.id)].retail_product,&"retail_chips")
  check.equal(active.wallet.balance,wallet)
  active.queue_free()
 session.visitors._arrived(buyer)
 check.equal(session.wallet.balance,wallet+200)
 check.equal(buyer.shopping_state,&"served");check.is_true(buyer.served)
 check.equal(buyer.retail_product,&"")
 check.equal(session.workflow.snapshot(),cooking_before);check.is_true(session.equipment.is_busy(&"tea"))
 check.equal(session.workflow.job(job).status,&"active")
 check.is_true(session.items.get_item(StringName(stock.id)).is_empty())
 check.equal(int(session.items.get_item(chips_id).quantity),11)
 check.is_true(session.service.retail_offers().is_empty())
 check.is_true(session.service.retail_sales.has(str(buyer.id)))
 if not session.service.retail_sales.has(str(buyer.id)):session.queue_free();codec.queue_free();store.free();return
 var receipt:Dictionary=session.service.retail_sales[str(buyer.id)]
 check.equal(receipt.stock.attributes.lot,chips.granted[0].lot)
 check.equal(receipt.stock.quantity,1);check.equal(receipt.payment,200)
 check.equal(receipt.display_id,str(shelf_id));check.equal(receipt.character_id,"youssef")
 check.is_true(session.service.snapshot().orders.is_empty())
 check.is_true(IngredientLots.validate_session(session).ok)
 check.case("retail_idempotent_receipt_restore_and_no_sale_from_bag")
 before=session.items.snapshot();wallet=session.wallet.balance
 check.is_true(session.service.sell_retail(buyer.id,&"retail_chips").details.get("duplicate",false))
 check.is_true(not session.service.sell_retail(buyer.id,&"retail_water").ok)
 check.is_true(session.service.place_order(buyer.id,&"tea")==null)
 check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,wallet)
 # Another genuine buying decision cannot buy remaining stock in a bag.
 var second:=session.visitors.spawn(&"nadia")
 check.is_true(second!=null)
 if second!=null:
  _stay(session,second)
  session.visitors._consider_purchase(second,1000)
  check.equal(second.retail_product,&"")
  check.is_true(not session.service.sell_retail(second.id,&"retail_chips").ok)
  session.visitors.visits.erase(str(second.id))
 check.equal(session.wallet.balance,wallet)
 var encoded:=codec.encode(session)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(encoded));check.is_true(decoded.ok)
 restored=await codec.create_candidate(decoded.details.data,config,tree.root) if decoded.ok else ActionResult.failure(ActionResult.Code.INVALID_SAVE,&"test_decode_failed")
 check.is_true(restored.ok)
 if not restored.ok:print("retail paid restore: ",restored.message_key,restored.details)
 if restored.ok:
  var active:GameSession=restored.details.session
  check.equal(active.wallet.balance,wallet)
  check.equal(StableJson.stringify(active.service.retail_sales),StableJson.stringify(session.service.retail_sales))
  check.equal(StableJson.stringify(active.items.snapshot()),StableJson.stringify(before))
  check.is_true(active.service.sell_retail(buyer.id,&"retail_chips").details.get("duplicate",false))
  check.equal(active.wallet.balance,wallet)
  check.equal(StableJson.stringify(active.items.snapshot()),StableJson.stringify(before))
  active.queue_free()
 var forged:=session.service.snapshot();forged.retail_sales[str(buyer.id)].payment=200000
 check.is_true(not session.service.restore(forged).ok)
 forged=session.service.snapshot();forged.retail_sales[str(buyer.id)].stock.quantity=2
 check.is_true(not session.service.restore(forged).ok)
 # A forged extra sale with the same acquisition must fail conservation.
 forged=encoded.duplicate(true)
 forged.state.items.items[str(chips_id)].quantity=12
 forged.erase("checksum");forged.checksum=StableJson.stringify(forged).sha256_text()
 restored=await codec.create_candidate(forged,config,tree.root)
 check.is_true(not restored.ok)
 if restored.ok:restored.details.session.queue_free()
 check.case("retail_stock_can_disappear_during_approach_and_multiple_sales_conserve_quantity")
 buyer.pose.ground=buyer.destination
 fixture._approach(session,shelf_id)
 check.is_true(session.inventory.restock_display(chips_id,bag,slot,2).ok)
 var waiting:=_buyer(session,&"salma",check)
 if waiting!=null:
  var displayed:=session.items.items_in(slot)
  check.equal(displayed.size(),1)
  if not displayed.is_empty():
   var displayed_id:=StringName(displayed[0].id)
   check.is_true(session.inventory.pack(displayed_id).ok)
   var emptied:=session.items.snapshot();wallet=session.wallet.balance
   waiting.pose.ground=waiting.destination
   session.visitors._arrived(waiting)
   check.equal(waiting.shopping_state,&"declined")
   check.equal(waiting.retail_product,&"")
   waiting.pose.ground=waiting.destination
   check.is_true(not waiting.served)
   check.equal(session.wallet.balance,wallet);check.equal(session.items.snapshot(),emptied)
   check.is_true(not session.service.retail_sales.has(str(waiting.id)))
   var source:=StringName(session.items.get_item(displayed_id).container_id)
   check.is_true(session.inventory.restock_display(displayed_id,source,slot,2).ok)
   var another:=_buyer(session,&"mahmoud",check)
   if another!=null:
    another.pose.ground=another.destination
    var denied_before:=session.items.snapshot()
    session.service.policy.business_allowed=func():return false
    check.is_true(not session.service.sell_retail(another.id,&"retail_chips").ok)
    check.equal(session.wallet.balance,wallet);check.equal(session.items.snapshot(),denied_before)
    session.service.policy.business_allowed=session.accounts.business_allowed
    session.visitors._arrived(another)
    check.equal(session.wallet.balance,wallet+200)
    check.equal(int(session.items.items_in(slot)[0].quantity),1)
    check.equal(session.service.retail_sales.size(),2)
    check.is_true(IngredientLots.validate_session(session).ok)
    check.equal(session.service.latest_retail_sales()[str(shelf_id)].product_id,"retail_chips")
    var final_save:=await codec.create_candidate(codec.encode(session),config,tree.root)
    check.is_true(final_save.ok)
    if final_save.ok:final_save.details.session.queue_free()
    else:print("retail multiple restore: ",final_save.message_key,final_save.details)
 session.queue_free();codec.queue_free();store.free();await tree.process_frame

func _stay(session:GameSession,visit:VisitState) -> void:
 visit.pose.ground=visit.destination
 session.visitors._arrived(visit)
 visit.decision_remaining=0

func _buyer(session:GameSession,actor:StringName,check) -> VisitState:
 var visit:=session.visitors.spawn(actor)
 check.is_true(visit!=null)
 if visit==null:return null
 _stay(session,visit)
 # Seed the existing RNG; no fabricated choice, stock or payment.
 session.character_life._rng.seed=14
 session.visitors._consider_purchase(visit,1000)
 if visit.retail_product==&"":
  print("retail decision: ",session.character_life.state(actor).decision)
  check.is_true(false);return null
 return visit
