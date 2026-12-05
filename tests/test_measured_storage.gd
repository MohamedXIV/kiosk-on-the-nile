extends RefCounted

func run(check, tree) -> void:
 var store := ContentStore.new()
 check.case("measured_definitions_and_recipe_weight_validation")
 var loaded := store.load_directory("res://content")
 check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 # Production measured definitions; deliberately constrain storage to one free slot.
 var bundle := store.bundle()
 for id in ["tea_portion","tea_portion_good","tea_portion_premium"]:
  bundle.items[id]["measurement"]={"dimension":"mass","storage_amount":100}
 bundle.recipes.initial_stock.tea=0
 bundle.recipes.recipes.tea.portion_cost=4
 bundle.recipe_workflows.tea.inputs[0].quantity=4
 bundle.recipe_workflows.tea.inputs[0]["quality_weight"]=1
 bundle.shops.shops.market.offers.tea_portion.contents[0].quantity=100
 bundle.shops.shops.market.stock.tea_portion=300
 bundle.containers.kiosk_dry.capacity=5
 check.is_true(ContentValidation.validate(bundle).ok)
 var bad := bundle.duplicate(true)
 bad.items.tea_portion_good.measurement.dimension="volume"
 check.is_true(not ContentValidation.validate(bad).ok)
 bad=bundle.duplicate(true);bad.items.tea_portion_good.erase("measurement")
 check.is_true(not ContentValidation.validate(bad).ok)
 bad=bundle.duplicate(true);bad.items.tea_portion.measurement.storage_amount=0
 check.is_true(not ContentValidation.validate(bad).ok)
 bad=bundle.duplicate(true);bad.recipe_workflows.tea.inputs[0].erase("quality_weight")
 check.is_true(not ContentValidation.validate(bad).ok)
 var config := SessionConfig.new(bundle,"measured-storage-fixture",store.source_root)
 var session := GameSession.new();tree.root.add_child(session)
 var configured := session.configure(config)
 check.is_true(configured.ok)
 if not configured.ok:
  print(configured.message_key,configured.details)
  session.queue_free();store.free();return
 session.start_new()
 check.case("measured_shop_grants_and_partial_unpack_preserve_lot")
 var balance := session.wallet.balance
 check.is_true(session.travel.depart(&"market").ok)
 _finish_leg(session)
 var quote := session.shops.quote(&"market",[{"offer_id":"tea_portion","quantity":2}])
 check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var bought := session.shops.purchase(quote.details.quote,&"measured_tea")
 check.is_true(bought.ok)
 if not bought.ok:session.queue_free();store.free();return
 var bag := str(session.travel.journey.data.purchase_container_id)
 var grant: Dictionary=bought.details.receipt.granted[0]
 check.equal(int(grant.quantity),200)
 check.equal(int(grant.lot.cost_units),100)
 check.equal(session.wallet.balance,balance-quote.details.quote.total_minor)
 check.equal(session.items.container_load(session.items.snapshot().items,bag),2)
 check.equal(int(session.shops.snapshot().stock.market.tea_portion),100)
 check.is_true(session.travel.begin_return(&"kiosk").ok)
 _finish_leg(session)
 var unpack := session.inventory.unpack_purchase_bag(StringName(bag),&"kiosk")
 check.is_true(unpack.ok)
 if not unpack.ok:session.queue_free();store.free();return
 check.equal(int(unpack.details.moved[0].quantity),100)
 check.equal(int(unpack.details.remaining[0].quantity),100)
 var packed: Dictionary=session.items.items_in(StringName(bag))[0]
 check.equal(int(packed.quantity),100)
 var dry: Dictionary={}
 for item in session.items.instances(&"tea_portion"):
  if item.container_id=="kiosk_dry":dry=item
 check.is_true(not dry.is_empty())
 if dry.is_empty():session.queue_free();store.free();return
 check.equal(dry.attributes.lot,packed.attributes.lot)
 check.equal(session.items.container_load(session.items.snapshot().items,"kiosk_dry"),5)
 var destination := session.contracts.destination_snapshot("kiosk_dry")
 check.is_true(session.contracts.basket_fits([{"definition_id":"tea_portion","quantity":1,"net_amount":100}],destination,false))
 check.is_true(not session.contracts.basket_fits([{"definition_id":"tea_portion","quantity":1,"net_amount":100}],destination,true))
 check.case("three_real_recipe_cups_consume_twelve_grams")
 _approach(session,&"tea")
 var tea: Dictionary=bundle.recipe_workflows.tea
 for i in range(3):
  check.is_true(session.cooking.act(&"tea").ok)
  check.equal(session.inventory.stock_count(&"kiosk",&"tea"),100-(i+1)*4)
  _advance(session,float(tea.steps[0].duration)/float(tea.presentation_minutes_per_second))
  check.is_true(session.cooking.act(&"tea").ok)
  check.equal(int(session.items.get_item(StringName(dry.id)).quantity),100-(i+1)*4)
  _advance(session,float(tea.steps[1].duration)/float(tea.presentation_minutes_per_second))
  check.is_true(session.cooking.act(&"tea").ok)
  var cup := session.cooking.held_item()
  check.is_true(cup!=null)
  if cup==null:break
  check.is_true(session.cooking.take_held(cup.id)!=null)
 check.equal(int(session.items.get_item(StringName(dry.id)).quantity),88)
 check.equal(int(session.items.get_item(StringName(packed.id)).quantity),100)
 check.is_true(IngredientLots.validate_session(session).ok)
 var codec := SaveCodec.new();tree.root.add_child(codec)
 var resumed := await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(resumed.ok)
 if not resumed.ok:print(resumed.message_key,resumed.details)
 if resumed.ok:
  var restored: GameSession=resumed.details.session
  check.equal(int(restored.items.get_item(StringName(dry.id)).quantity),88)
  restored.queue_free()
 check.case("quality_weights_do_not_depend_on_measurement_scale")
 var evidence := [{"requirement_index":0,"consumed_quantity":2,"attributes":{"lot":{"quality":100}}},{"requirement_index":0,"consumed_quantity":2,"attributes":{"lot":{"quality":50}}},{"requirement_index":1,"consumed_quantity":100,"attributes":{"lot":{"quality":50}}}]
 var requirements := [{"quantity":4,"quality_weight":2},{"quantity":100,"quality_weight":1}]
 check.near(IngredientLots.quality(evidence,requirements),2.0/3.0)
 evidence[2].consumed_quantity=1000;requirements[1].quantity=1000
 check.near(IngredientLots.quality(evidence,requirements),2.0/3.0)
 session.queue_free();codec.queue_free();store.free()
 await tree.process_frame

func _finish_leg(session: GameSession) -> void:
 session.clock.elapse_minutes(maxf(0.0,float(session.travel.journey.data.due_at)-session.clock.world_minutes))
 session.travel.tick({})

func _approach(session: GameSession, station: StringName) -> void:
 session.location_id=&"kiosk"
 var ground := session.spaces.ground(station)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;return
 session.player_ground=ground+Vector2.DOWN

func _advance(session: GameSession, seconds: float) -> void:
 session.clock.advance(seconds)
 session.workflow.tick(session.clock.frame(seconds))
