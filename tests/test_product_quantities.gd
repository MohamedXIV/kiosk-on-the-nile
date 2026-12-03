extends RefCounted

func run(check,tree) -> void:
 var store := ContentStore.new()
 check.case("production_quantities_are_valid_and_localized")
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var bundle := store.bundle()
 var config := SessionConfig.new(bundle,store.fingerprint,store.source_root)
 var locale := LocaleService.new()
 check.is_true(locale.configure(bundle).ok)
 for id in bundle.items:
  if bundle.items[id].has("material"):check.is_true(MaterialQuantity.valid_measurement(bundle.items[id].measurement))
 for language in ["en","ar_EG"]:
  locale.set_locale(language)
  check.equal(ItemText.amount(bundle.items.tea_portion,88),"88 g" if language=="en" else "88 جم")
  check.equal(ItemText.amount(bundle.items.oil,1000),"1 L" if language=="en" else "1 لتر")
 check.equal(ItemText.amount(bundle.items.eggs,6),"6")
 var bad := bundle.duplicate(true);bad.suppliers.catalog.tea_portion.erase("net_amount")
 check.is_true(not ContentValidation.validate(bad).ok)
 bad=bundle.duplicate(true);bad.shops.shops.market.offers.supply_pack.contents[0].cost_minor+=1
 check.is_true(not ContentValidation.validate(bad).ok)
 var session := GameSession.new();tree.root.add_child(session)
 var configured := session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new()
 check.case("shared_stock_and_frozen_offer_identity")
 check.is_true(session.travel.depart(&"market").ok)
 session.clock.elapse_minutes(float(session.travel.journey.data.due_at)-session.clock.world_minutes);session.travel.tick({})
 var stock_before := int(session.shops.snapshot().stock.market.tea_portion)
 var balance_before := session.wallet.balance
 var combined := session.shops.quote(&"market",[{"offer_id":"tea_portion","quantity":1},{"offer_id":"tea_250g","quantity":1}])
 check.is_true(combined.ok)
 if combined.ok:
  var purchased := session.shops.purchase(combined.details.quote,&"different_pack_sizes")
  check.is_true(purchased.ok)
  if purchased.ok:
   var receipt: Dictionary=purchased.details.receipt
   var quantities: Dictionary={}
   for grant in receipt.granted:
    quantities[grant.offer_id]=int(grant.quantity)
   check.equal(quantities,{"tea_portion":100,"tea_250g":250})
   check.equal(int(session.shops.snapshot().stock.market.tea_portion),stock_before-350)
   check.equal(session.wallet.balance,balance_before-int(receipt.total_minor))
   var shop_snapshot := session.shops.snapshot()
   check.equal(session.shops.purchase(combined.details.quote,&"different_pack_sizes").details.get("duplicate"),true)
   check.equal(session.shops.snapshot(),shop_snapshot)
   var tampered := shop_snapshot.duplicate(true)
   tampered.receipts.different_pack_sizes.granted[0].offer_id="tea_250g"
   check.is_true(not session.shops.restore(tampered).ok)
   check.equal(session.shops.snapshot(),shop_snapshot)
   check.is_true(IngredientLots.validate_session(session).ok)
 check.is_true(session.travel.begin_return().ok)
 session.clock.elapse_minutes(float(session.travel.journey.data.due_at)-session.clock.world_minutes);session.travel.tick({})
 check.case("supplier_packages_freeze_net_amount_and_credit_is_once_only")
 var point: Dictionary=session.contact.points()[0]
 session.location_id=StringName(point.location_id);session.player_ground=point.ground
 session.contact.host_id=str(point.host_id);session.contact.current=ResidentialRecord.new()
 session.contact.current.pose.location_id=session.location_id;session.contact.current.pose.ground=point.ground
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var position: Vector2=point.ground+direction
  if not FootprintGeometry.blocked(position,session.spaces.solids(session.location_id),0.18):session.player_ground=position;break
 var dest := str(point.location_id)+"_dry"
 var quoted := session.contracts.quote({"basket":{"tea_portion":2,"sugar":1},"weekdays":[0],"minute":420,"destination":dest,"mode":"credit","leave_goods":true,"once":true})
 check.is_true(quoted.ok)
 if not quoted.ok:print(quoted.message_key,quoted.details);session.queue_free();store.free();return
 var q: Dictionary=quoted.details.quote
 check.equal(q.lines.size(),2)
 check.equal(int(q.goods_minor),2*int(bundle.suppliers.catalog.tea_portion.price_minor)+int(bundle.suppliers.catalog.sugar.price_minor))
 var accepted := session.contracts.accept(str(q.id),"product_delivery")
 check.is_true(accepted.ok)
 if not accepted.ok:print(accepted.message_key,accepted.details);session.queue_free();store.free();return
 var v: Dictionary=accepted.details.version
 check.equal(session.contracts.accept(str(q.id),"product_delivery").details.get("duplicate"),true)
 session.contact.close()
 session.clock.elapse_minutes(float(v.first_at)-session.clock.world_minutes)
 check.is_true(session.deliveries.tick({}).ok)
 var occurrences := session.deliveries.occurrences()
 check.equal(occurrences.size(),1)
 if occurrences.is_empty():session.queue_free();store.free();return
 var occurrence: Dictionary=occurrences[0]
 check.equal(occurrence.status,"delivered")
 check.equal(int(occurrence.stock_units.tea_portion),2)
 var grants: Dictionary={}
 for grant in occurrence.grants:
  grants[grant.definition_id]=int(grant.quantity)
  var item := session.items.get_item(StringName(grant.id))
  check.equal(int(item.attributes.lot.cost_units),int(bundle.suppliers.catalog[grant.definition_id].net_amount))
  check.equal(int(item.attributes.lot.cost_minor),int(bundle.suppliers.catalog[grant.definition_id].price_minor))
 check.equal(grants,{"tea_portion":200,"sugar":1000})
 check.equal(SupplierLedger.remaining(session.accounts.state.supplier),int(q.total_minor))
 var snapshot := session.items.snapshot()
 check.is_true(session.supply_transactions.deliver(str(occurrence.id)).ok)
 check.equal(session.items.snapshot(),snapshot)
 check.equal(SupplierLedger.remaining(session.accounts.state.supplier),int(q.total_minor))
 check.is_true(IngredientLots.validate_session(session).ok)
 var codec := SaveCodec.new();tree.root.add_child(codec)
 var envelope := codec.encode(session)
 var restored := await codec.create_candidate(envelope,config,tree.root)
 check.is_true(restored.ok)
 if not restored.ok:print(restored.message_key,restored.details)
 if restored.ok:
  var candidate: GameSession=restored.details.session
  check.equal(candidate.items.snapshot(),snapshot)
  check.equal(candidate.deliveries.snapshot(),session.deliveries.snapshot())
  candidate.queue_free()
 check.case("old_save_revision_cannot_be_reinterpreted_as_grams")
 var old := envelope.duplicate(true);old.schema_revision=22;old.erase("checksum");old["checksum"]=StableJson.stringify(old).sha256_text()
 var incompatible := await codec.create_candidate(old,config,tree.root)
 check.is_true(not incompatible.ok)
 check.equal(incompatible.message_key,&"complete_preview_requires_new_game")
 check.equal(session.items.snapshot(),snapshot)
 check.case("tea_sugar_selection_reserves_and_consumes_its_real_dose")
 session.location_id=&"kiosk"
 var ground := session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var p: Vector2=ground+direction
  if not FootprintGeometry.blocked(p,session.spaces.solids(&"kiosk"),0.18):session.player_ground=p;break
 var sugar_before := session.inventory.stock_count(&"kiosk",&"sugar")
 var tea: Dictionary=bundle.recipe_workflows.tea
 for sugar in ["regular","extra","none"]:
  var dose := int(tea.sugar_amounts[sugar])
  check.is_true(session.cooking.act(&"tea").ok)
  check.equal(session.inventory.stock_count(&"kiosk",&"sugar"),sugar_before-dose)
  session.clock.advance(float(tea.steps[0].duration)/float(tea.presentation_minutes_per_second));session.workflow.tick(session.clock.frame(float(tea.steps[0].duration)/float(tea.presentation_minutes_per_second)))
  check.is_true(session.cooking.act(&"tea").ok)
  sugar_before-=dose
  session.clock.advance(float(tea.steps[1].duration)/float(tea.presentation_minutes_per_second));session.workflow.tick(session.clock.frame(float(tea.steps[1].duration)/float(tea.presentation_minutes_per_second)))
  check.is_true(session.cooking.act(&"tea").ok)
  var cup := session.cooking.held_item()
  check.is_true(cup!=null)
  if cup==null:break
  check.equal(cup.sugar_id,StringName(sugar))
  check.is_true(session.cooking.take_held(cup.id)!=null)
  check.is_true(session.cooking.cycle_sugar(&"tea").ok)
 check.equal(sugar_before,int(bundle.recipes.initial_stock.sugar)-20)
 session.queue_free();codec.queue_free();store.free()
 await tree.process_frame
