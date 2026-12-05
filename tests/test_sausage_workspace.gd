extends RefCounted
func run(check,tree) -> void:
 check.case("sausage_market_to_pan_to_serving_uses_real_stock_and_receipts")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var recipe: Dictionary=store.section("recipe_workflows").sausage
 check.is_true(session.travel.depart(&"market").ok)
 for tick in range(60):
  if session.travel.can_shop(&"market"):break
  session.tick(0.5)
 var quote:=session.shops.quote(&"market",[{"offer_id":"sausage","quantity":1}]);check.is_true(quote.ok)
 if not quote.ok:session.queue_free();store.free();return
 var balance:=session.wallet.balance
 var bought:=session.shops.purchase(quote.details.quote,&"sausage_test_purchase");check.is_true(bought.ok)
 if not bought.ok:session.queue_free();store.free();return
 check.equal(session.wallet.balance,balance-int(quote.details.quote.total_minor))
 check.equal(int(session.shops.snapshot().stock.market.sausage),4500)
 var bag:=StringName(session.travel.journey.data.purchase_container_id)
 check.is_true(session.travel.begin_return(&"kiosk").ok)
 for tick in range(60):
  if session.location_id==&"kiosk":break
  session.tick(0.5)
 check.equal(session.location_id,&"kiosk")
 check.is_true(session.inventory.unpack_purchase_bag(bag,&"kiosk").ok)
 check.equal(session.inventory.stock_count(&"kiosk",&"sausage"),500)
 for item in session.items.instances(&"sausage"):check.equal(session.items.get_container(StringName(item.container_id)).kind,"cold")
 var grants: Dictionary={"bread_fino":3,"takeaway_wrap":3,"tahini":60}
 for input in recipe.inputs:
  if input.definition_id!="sausage":grants[input.definition_id]=int(input.quantity)
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
 var ground:=session.spaces.ground(&"kebda")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
 var started:=session.workflow.start(&"sausage",&"kiosk",PackedStringArray(["kebda"]));check.is_true(started.ok)
 if not started.ok:print(started.message_key,started.details);session.queue_free();store.free();return
 var id:=StringName(started.details.job_id)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(&"kebda")
 var chop:=panel._progress[0].get("chopping_workspace") as ChoppingWorkspace
 var pan:=panel._progress[0].get("pan_workspace") as PanWorkspace
 check.is_true(chop!=null and pan!=null)
 if chop==null or pan==null:panel.queue_free();session.queue_free();store.free();return
 var before:=session.items.snapshot()
 for material in recipe.chopping:
  for n in range(int(recipe.chopping[material])):chop._buttons[material].pressed.emit()
  check.equal(chop._board.feedback_subject,material)
  chop._board._process(0.1);var fraction:=chop._board.pulse_fraction("cut")
  chop._cut(material);chop.update_active(session.workflow.progress_view(id))
  check.near(chop._board.pulse_fraction("cut"),fraction)
 for input in recipe.inputs:
  pan._buttons[input.definition_id].pressed.emit()
  check.equal(pan._art.feedback_subject,input.definition_id)
  pan._art._process(0.1);var fraction:=pan._art.pulse_fraction("add")
  pan._add(input.definition_id);pan.update_active(session.workflow.progress_view(id))
  check.near(pan._art.pulse_fraction("add"),fraction)
 check.equal(session.items.snapshot(),before)
 check.equal(session.workflow.progress_view(id).pan_loaded.size(),recipe.inputs.size())
 _advance(session,float(recipe.steps[0].duration));panel._update_progress()
 check.is_true(not pan._start.disabled);pan._start.pressed.emit();panel._refresh()
 check.equal(session.inventory.stock_count(&"kiosk",&"sausage"),200)
 pan=panel._progress[0].get("pan_workspace") as PanWorkspace
 check.is_true(pan!=null)
 if pan==null:panel.queue_free();session.queue_free();store.free();return
 pan._heat_buttons.off.pressed.emit();panel._refresh();pan=panel._progress[0].get("pan_workspace") as PanWorkspace
 check.is_true(not pan._art.ambient_heat);check.is_true(not pan._art.is_processing())
 check.is_true(pan._stir.disabled);_advance(session,10);check.equal(session.workflow.progress_view(id).elapsed,0.0)
 pan._heat_buttons.medium.pressed.emit();panel._refresh();pan=panel._progress[0].get("pan_workspace") as PanWorkspace
 check.is_true(pan._art.ambient_heat)
 for n in range(int(recipe.pan_workspace.stir_target)):pan._stir.pressed.emit()
 check.near(pan._art.pulse_fraction("stir"),1.0)
 pan._art._process(0.1);var stir_fraction:=pan._art.pulse_fraction("stir")
 pan._turn();pan.update_active(session.workflow.progress_view(id))
 check.near(pan._art.pulse_fraction("stir"),stir_fraction)
 check.equal(session.workflow.progress_view(id).pan_turns,4)
 _advance(session,float(recipe.steps[1].duration));panel._refresh()
 check.equal(session.workflow.progress_view(id).portions,3)
 var assembly:=panel._progress[0].get("serving_workspace") as ServingWorkspace
 check.is_true(assembly!=null)
 if assembly==null:panel.queue_free();session.queue_free();store.free();return
 check.equal(assembly._food,"sausage");check.equal(assembly._art.food_id,"sausage")
 check.is_true(not assembly._buttons.has("extra_scoop"))
 var stock_before:=session.items.snapshot()
 for action in ["format:sandwich_fino","scoop","addition:tahini","wrap"]:assembly._buttons[action].pressed.emit()
 check.equal(session.items.snapshot(),stock_before);check.is_true(not assembly._serve.disabled)
 assembly._serve.pressed.emit();panel._refresh()
 var held:=session.cooking.held_item();check.is_true(held!=null)
 if held!=null:
  check.equal(held.food_id,&"sausage");check.equal(held.variant_id,&"sausage/sandwich_fino/takeaway");check.equal(Array(held.additions),["tahini"])
  var meal_quote:=session.menu.quote(&"sausage/sandwich_fino/takeaway",PackedStringArray(["tahini"]))
  check.is_true(meal_quote.ok and session.menu.matches(held,meal_quote.details.quote))
  check.equal(session.workflow.progress_view(id).portions,2)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
 var envelope: Dictionary=decoded.details.data if decoded.ok else {}
 var restored:=await codec.create_candidate(envelope,config,tree.root);check.is_true(restored.ok)
 if not restored.ok:print("RESTORE: ",restored.message_key," ",restored.details)
 if restored.ok:
  var candidate: GameSession=restored.details.session
  check.equal(candidate.cooking.held_item().food_id,&"sausage");check.equal(candidate.workflow.progress_view(id).portions,2);check.equal(candidate.inventory.stock_count(&"kiosk",&"sausage"),200)
  var guest:=candidate.visitors.spawn(&"farid");check.is_true(guest!=null)
  if guest!=null:
   guest.pose.ground=candidate.player_ground;guest.destination=guest.pose.ground;candidate.visitors._arrived(guest)
   candidate.service.quote_provider=func(_visit,_food):return candidate.menu.quote(&"sausage/sandwich_fino/takeaway",PackedStringArray(["tahini"]))
   var order:=candidate.service.place_order(guest.id,&"sausage");check.is_true(order!=null)
   if order!=null:
    guest.order_id=order.id;guest.food_id=&"sausage";guest.shopping_state=&"pending"
    var funds:=candidate.wallet.balance
    var served:=candidate.complete_service(order.id,&"paid",candidate.cooking.held_item().id);check.is_true(served.ok)
    check.equal(candidate.wallet.balance,funds+order.payment);check.equal(order.served_item.food_id,"sausage");check.is_true(candidate.cooking.held_item()==null)
    check.is_true(candidate.service.complete(order.id,&"paid").details.get("duplicate",false));check.equal(candidate.wallet.balance,funds+order.payment)
    var settled_save:=await codec.create_candidate(codec.encode(candidate),config,tree.root);check.is_true(settled_save.ok)
    if settled_save.ok:
     var resumed: GameSession=settled_save.details.session
     check.equal(resumed.service.order(order.id).served_item.food_id,"sausage");check.equal(resumed.wallet.balance,candidate.wallet.balance);resumed.queue_free()
  candidate.queue_free()
 var old:=envelope.duplicate(true);old.schema_revision=25;old.erase("checksum");old.checksum=StableJson.stringify(old).sha256_text()
 check.is_true(not (await codec.create_candidate(old,config,tree.root)).ok)
 codec.queue_free();panel.queue_free();session.queue_free();store.free();await tree.process_frame
func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
