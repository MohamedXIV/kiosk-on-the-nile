extends RefCounted

func run(check,tree) -> void:
 var store := ContentStore.new()
 var loaded := store.load_directory("res://content")
 check.case("retail_stock_uses_authored_count_and_display_contract")
 check.is_true(loaded.ok)
 if not loaded.ok:
  print(loaded.message_key,loaded.details)
  store.free();return
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var definitions := store.section("items")
 for id in ["retail_chips","retail_cake","retail_biscuits","retail_water","retail_soda"]:
  check.equal(definitions[id].measurement.dimension,"count")
  check.equal(int(definitions[id].measurement.storage_amount),1)
 var bad := store.bundle()
 bad.items.retail_chips.retail_display="cold"
 check.is_true(not ContentValidation.validate(bad).ok)
 bad=store.bundle();bad.items.snack_shelf.container.allowed_tags.append("prepared")
 check.is_true(not ContentValidation.validate(bad).ok)
 var session:=GameSession.new();tree.root.add_child(session)
 var configured:=session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:
  print(configured.message_key,configured.details)
  session.queue_free();store.free();return
 session.start_new()
 var original_balance:=session.wallet.balance
 check.case("buy_displays_and_wholesale_stock_on_actual_market_route")
 check.is_true(session.travel.depart(&"market").ok);_finish_leg(session)
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 var shelf:=_buy(session,&"homewares",[{"offer_id":"snack_shelf","quantity":1}],&"retail_shelf_purchase",check)
 var cooler:=_buy(session,&"appliances",[{"offer_id":"display_cooler","quantity":1}],&"retail_cooler_purchase",check)
 var goods:=_buy(session,&"market",[{"offer_id":"retail_chips","quantity":2},{"offer_id":"retail_water","quantity":1}],&"retail_wholesale",check)
 if shelf.is_empty() or cooler.is_empty() or goods.is_empty():
  session.queue_free();store.free();return
 var shelf_id:=StringName(shelf.granted[0].item_id);var cooler_id:=StringName(cooler.granted[0].item_id)
 var chips_id:=StringName(goods.granted[0].item_id);var water_id:=StringName(goods.granted[1].item_id)
 var chip_lot:Dictionary=goods.granted[0].lot;var water_lot:Dictionary=goods.granted[1].lot
 check.equal(int(chip_lot.cost_units),12);check.equal(int(chip_lot.cost_minor),1200)
 check.equal(int(water_lot.cost_units),6);check.equal(int(water_lot.cost_minor),900)
 check.equal(session.wallet.balance,original_balance-15800)
 check.equal(int(session.shops.snapshot().stock.market.retail_chips),72)
 check.is_true(session.travel.begin_return(&"kiosk").ok);_finish_leg(session)
 check.equal(session.location_id,&"kiosk")
 check.equal(session.items.get_item(shelf_id).container_id,"kiosk_furniture")
 check.equal(session.items.get_item(cooler_id).container_id,"kiosk_furniture")
 var shelf_slot:=StringName(str(shelf_id)+":retail_shelf");var cooler_slot:=StringName(str(cooler_id)+":retail_cooler")
 check.equal(int(session.items.get_container(shelf_slot).capacity),24)
 check.is_true(not session.inventory.restock_display(chips_id,bag,shelf_slot,1).ok)
 check.is_true(_place_floor(session,shelf_id));check.is_true(_place_floor(session,cooler_id))
 check.case("partial_display_restock_conserves_lot_and_rejects_wrong_target")
 _approach(session,shelf_id)
 var before:=session.items.snapshot()
 check.is_true(not session.inventory.restock_display(water_id,bag,shelf_slot,1).ok)
 check.is_true(not session.inventory.restock_display(chips_id,bag,shelf_slot,25).ok)
 check.equal(session.items.snapshot(),before)
 check.is_true(session.inventory.restock_display(chips_id,bag,shelf_slot,7).ok)
 var stocked:=session.items.items_in(shelf_slot)
 check.equal(stocked.size(),1)
 if stocked.is_empty():session.queue_free();store.free();return
 check.equal(int(stocked[0].quantity),7);check.equal(stocked[0].attributes.lot,chip_lot)
 check.equal(int(session.items.get_item(chips_id).quantity),17)
 check.equal(session.items.get_item(chips_id).attributes.lot,chip_lot)
 check.is_true(session.inventory.restock_display(chips_id,bag,shelf_slot,17).ok)
 check.equal(session.items.container_load(session.items.snapshot().items,str(shelf_slot)),24)
 before=session.items.snapshot()
 check.is_true(not session.inventory.restock_display(chips_id,bag,shelf_slot,17).ok)
 check.is_true(not session.spaces.store(shelf_id).ok)
 check.equal(session.items.snapshot(),before)
 _approach(session,cooler_id)
 check.is_true(session.inventory.restock_display(water_id,bag,cooler_slot,6).ok)
 check.equal(session.items.get_item(water_id).attributes.lot,water_lot)
 check.equal(session.items.get_item(water_id).container_id,str(cooler_slot))
 check.equal(session.wallet.balance,original_balance-15800)
 check.is_true(IngredientLots.validate_session(session).ok)
 check.case("display_save_rejects_forged_capacity_and_owner")
 before=session.items.snapshot()
 var forged:=before.duplicate(true);forged.containers[str(shelf_slot)].capacity=1000
 check.is_true(not session.items.restore(forged).ok)
 forged=before.duplicate(true);forged.containers[str(shelf_slot)].kind="dry"
 check.is_true(not session.items.restore(forged).ok)
 forged=before.duplicate(true);forged.items[str(shelf_id)].container_id="kiosk_furniture"
 check.is_true(not session.items.restore(forged).ok)
 forged=before.duplicate(true);forged.items[str(water_id)].container_id=str(shelf_slot)
 check.is_true(not session.items.restore(forged).ok)
 check.equal(session.items.snapshot(),before)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var resumed:=await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(resumed.ok)
 if not resumed.ok:print("retail restore: ",resumed.message_key,resumed.details)
 if resumed.ok:
  var active:GameSession=resumed.details.session
  check.equal(active.items.snapshot(),before)
  check.equal(active.spaces.snapshot(),session.spaces.snapshot())
  check.equal(active.wallet.balance,session.wallet.balance)
  check.equal(active.shops.snapshot(),session.shops.snapshot())
  _approach(active,cooler_id)
  check.is_true(active.inventory.pack(water_id).ok)
  check.equal(active.items.get_item(water_id).attributes.lot,water_lot)
  check.is_true(active.spaces.store(cooler_id).ok)
  active.queue_free()
 session.queue_free();codec.queue_free();store.free()
 await tree.process_frame

func _buy(session:GameSession,shop:StringName,lines:Array[Dictionary],request:StringName,check) -> Dictionary:
 var quote:=session.shops.quote(shop,lines)
 check.is_true(quote.ok)
 if not quote.ok:return {}
 var result:=session.shops.purchase(quote.details.quote,request)
 check.is_true(result.ok)
 if not result.ok:
  print("purchase: ",result.message_key,result.details)
  return {}
 var original:=session.wallet.balance
 var duplicate:=session.shops.purchase(quote.details.quote,request)
 check.is_true(duplicate.ok and duplicate.details.get("duplicate",false))
 check.equal(session.wallet.balance,original)
 return result.details.receipt

func _finish_leg(session:GameSession) -> void:
 session.clock.elapse_minutes(maxf(0.0,float(session.travel.journey.data.due_at)-session.clock.world_minutes))
 session.travel.tick({})
func _place_floor(session:GameSession,id:StringName) -> bool:
 for y in range(-12,12):
  for x in range(-12,12):
   var request:=PlacementRequest.from_dict({"instance_id":str(id),"location_id":"kiosk","cell":[x,y],"rotation":0,"host_id":"","slot_id":""})
   if session.spaces.can_place(request).ok:return session.spaces.place(request).ok
 return false
func _approach(session:GameSession,id:StringName) -> void:
 var ground:=session.spaces.ground(id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point:Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;return
