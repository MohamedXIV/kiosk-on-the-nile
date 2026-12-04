extends RefCounted
func run(check,tree) -> void:
 check.case("voluntary_discount_and_delayed_collection_are_atomic_and_saveable")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var visit:=session.visitors.spawn(&"amgad");check.is_true(visit!=null)
 if visit==null:session.queue_free();store.free();return
 visit.pose.ground=session.player_ground;visit.destination=visit.pose.ground;session.visitors._arrived(visit)
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"tea/cup/here")
 var order:=session.service.place_order(visit.id,&"tea");check.is_true(order!=null)
 if order==null:session.queue_free();store.free();return
 visit.order_id=order.id;visit.food_id=&"tea";visit.shopping_state=&"pending"
 var held:=_tea(check,session,store)
 if held==null:session.queue_free();store.free();return
 var balance:=session.wallet.balance;var before:=session.service.snapshot();var items:=session.items.snapshot()
 check.is_true(not session.complete_service(order.id,&"gift",held.id,false,true).ok)
 check.is_true(not session.complete_service(order.id,&"paid",&"stale",false,true).ok)
 check.equal(session.wallet.balance,balance);check.equal(session.items.snapshot(),items);check.equal(session.service.snapshot(),before)
 check.is_true(session.service.deliver(order.id).ok)
 check.equal(order.payment,-1);check.equal(order.discount_minor,0);check.equal(session.wallet.balance,balance)
 check.is_true(session.cooking.held_item()==null)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var text:=UiText.new(store.section("ui"));var panel:=PaymentPanel.new();tree.root.add_child(panel);panel.configure(text,session)
 var discount:=OrderState.voluntary_discount(order.base_price);check.equal(discount,240)
 for lang in ["ar_EG","en"]:
  locale.set_locale(lang);panel.present(order.id)
  check.equal(panel._choices.get_child(1).text,text.text("payment_discount_settle",{"percent":OrderState.VOLUNTARY_DISCOUNT_PERCENT,"amount":NotebookView.money(order.base_price-discount)}))
  check.equal(order.discount_minor,0);check.equal(session.wallet.balance,balance)
 panel._choices.get_child(1).pressed.emit()
 check.is_true(not panel.visible);check.equal(order.discount_minor,discount);check.equal(order.payment,order.base_price-discount)
 check.equal(session.wallet.balance,balance+order.payment)
 check.is_true(session.service.settle(order.id,&"paid",true).details.get("duplicate",false))
 check.is_true(not session.service.settle(order.id,&"paid").ok)
 check.equal(session.wallet.balance,balance+order.payment)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var envelope:=codec.encode(session)
 var restored:=await codec.create_candidate(envelope,config,tree.root)
 if not restored.ok:print("DISCOUNT_SAVE_REJECTED ",restored.message_key," ",restored.details)
 check.is_true(restored.ok)
 if restored.ok:
  var candidate: GameSession=restored.details.session
  check.equal(candidate.wallet.balance,session.wallet.balance);check.equal(candidate.service.snapshot(),session.service.snapshot())
  check.equal(candidate.visitors.history.snapshot(),session.visitors.history.snapshot())
  check.is_true(candidate.service.settle(order.id,&"paid",true).details.get("duplicate",false));check.equal(candidate.wallet.balance,session.wallet.balance)
  candidate.queue_free()
 var older:=envelope.duplicate(true);older.schema_revision=23;older.erase("checksum");older.checksum=StableJson.stringify(older).sha256_text()
 var old_result:=await codec.create_candidate(older,config,tree.root);check.is_true(not old_result.ok);check.equal(old_result.message_key,&"complete_preview_requires_new_game")
 var tampered:=envelope.duplicate(true);tampered.state.service.orders[str(order.id)].discount_minor=discount+1;tampered.state.service.orders[str(order.id)].payment-=1
 tampered.erase("checksum");tampered.checksum=StableJson.stringify(tampered).sha256_text()
 var rejected:=await codec.create_candidate(tampered,config,tree.root);check.is_true(not rejected.ok);check.equal(rejected.message_key,&"invalid_service_receipt")
 check.case("promised_hospitality_is_not_discounted_and_tiny_quotes_have_no_discount")
 check.equal(OrderState.voluntary_discount(4),0);check.equal(OrderState.voluntary_discount(9),1);check.equal(OrderState.voluntary_discount(MenuService.LIMIT),200000000)
 var guest:=session.visitors.spawn(&"farid");check.is_true(guest!=null)
 if guest!=null:
  guest.pose.ground=session.player_ground;guest.destination=guest.pose.ground;session.visitors._arrived(guest)
  check.is_true(session.relationships.adjust(&"player",guest.character_id,&"familiarity",100).ok)
  var gift:=session.service.place_order(guest.id,&"tea",true);check.is_true(gift!=null)
  if gift!=null:
   guest.order_id=gift.id;guest.food_id=&"tea";guest.shopping_state=&"pending"
   var drink:=_tea(check,session,store)
   if drink!=null:
    var gift_before:=session.service.snapshot();var gift_items:=session.items.snapshot();var gift_balance:=session.wallet.balance
    panel.present(gift.id);check.equal(panel._choices.get_child_count(),2)
    check.is_true(not session.complete_service(gift.id,&"paid",drink.id,false,true).ok)
    check.is_true(not session.complete_service(gift.id,&"gift",drink.id,false,true).ok)
    check.equal(session.service.snapshot(),gift_before);check.equal(session.items.snapshot(),gift_items)
    panel._choices.get_child(0).pressed.emit();check.equal(gift.settlement,&"gift");check.equal(gift.discount_minor,0);check.equal(gift.payment,0);check.equal(session.wallet.balance,gift_balance)
    check.is_true(session.service.restore(session.service.snapshot()).ok)
 panel.queue_free();codec.queue_free();session.queue_free();store.free();await tree.process_frame
func _tea(check,session: GameSession,store: ContentStore) -> PreparedItem:
 var started:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8})
 check.is_true(started.ok)
 if not started.ok:return null
 var recipe: Dictionary=store.section("recipe_workflows").tea
 var id:=StringName(started.details.job_id)
 for index in range(2):
  var seconds:=float(recipe.steps[index].duration)/float(recipe.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  check.is_true(session.workflow.act(id,&"add_tea" if index==0 else &"pour").ok)
 var held:=session.cooking.held_item();check.is_true(held!=null);return held
