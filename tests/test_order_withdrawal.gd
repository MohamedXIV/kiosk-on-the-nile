extends RefCounted
func run(check,tree) -> void:
 check.case("withdrawal_from_empty_handed_review_keeps_independent_visit_and_finances")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
 session.running=false
 var ground:=session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var text:=UiText.new(store.section("ui"));var panel:=PaymentPanel.new();tree.root.add_child(panel);panel.configure(text,session)
 var visit:=_visit(session,&"farid");check.is_true(visit!=null)
 var order:=_order(session,visit);check.is_true(order!=null)
 if order==null:panel.queue_free();session.queue_free();store.free();return
 var money:=session.wallet.balance;var items:=session.items.snapshot();var social:=session.relationships.snapshot();var original:=session.service.snapshot()
 check.is_true(session.cooking.held_item()==null)
 check.is_true(session.narrative.manual_topics_for(visit.id).any(func(t):return t.key=="order_review"))
 var opened:=await session.personal.open_for(visit.id);check.is_true(opened.ok)
 var review:=await session.personal.select_topic("order_review");check.is_true(review.ok);check.equal(review.details.get("show_payment"),str(order.id));check.is_true(not session.personal.active())
 panel.present(order.id);check.is_true(panel.visible);check.equal(panel._choices.get_child_count(),2)
 for language in ["en","ar_EG"]:
  locale.set_locale(language);check.equal(panel._choices.get_child(0).text,text.text("payment_withdraw"))
  panel._choices.get_child(0).pressed.emit();check.is_true(panel._confirm_withdraw);check.equal(panel._choices.get_child_count(),2)
  check.equal(panel._choices.get_child(0).text,text.text("payment_withdraw_yes"));check.equal(session.service.snapshot(),original)
  panel._choices.get_child(1).pressed.emit();check.is_true(not panel._confirm_withdraw);check.equal(session.service.snapshot(),original)
 var pos:=session.player_ground;session.player_ground+=Vector2(100,100)
 check.is_true(not session.withdraw_order(order.id).ok);session.player_ground=pos
 session.clock.elapse_minutes(2);visit.elapsed=2;var elapsed:=visit.elapsed;var stay:=visit.stay_seconds;var deadline:=visit.maximum_wait
 panel._choices.get_child(0).pressed.emit();panel._choices.get_child(0).pressed.emit()
 check.is_true(not panel.visible);check.equal(order.status,&"cancelled");check.equal(order.settlement,&"pending");check.equal(order.payment,-1)
 check.equal(session.service.decision_visit(),&"");check.equal(visit.phase,&"staying");check.equal(visit.shopping_state,&"declined");check.equal(visit.order_id,order.id);check.equal(visit.food_id,&"")
 check.equal(visit.elapsed,elapsed);check.equal(visit.stay_seconds,stay);check.equal(visit.maximum_wait,deadline)
 check.equal(session.wallet.balance,money);check.equal(session.items.snapshot(),items);check.equal(session.relationships.snapshot(),social)
 check.is_true(not session.withdraw_order(order.id).ok);check.is_true(not session.complete_service(order.id,&"paid").ok)
 check.is_true(not session.narrative.manual_topics_for(visit.id).any(func(t):return t.key in ["order_review","order_recall"]))
 check.is_true(session.customer_experience.expected(&"farid").is_empty())
 check.case("active_withdrawal_and_later_departure_keep_separate_timestamps_in_save")
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var active:=await codec.create_candidate(codec.encode(session),config,tree.root)
 if not active.ok:print("WITHDRAW_ACTIVE_SAVE_REJECTED ",active.message_key," ",active.details)
 check.is_true(active.ok)
 if active.ok:
  var candidate: GameSession=active.details.session
  check.equal(candidate.service.snapshot(),session.service.snapshot());check.equal(candidate.visitors.visits[str(visit.id)].shopping_state,&"declined");candidate.queue_free()
 var active_envelope:=codec.encode(session)
 var bad_time:=active_envelope.duplicate(true);bad_time.state.service.orders[str(order.id)].closed_at=session.clock.world_minutes+100
 bad_time.erase("checksum");bad_time.checksum=StableJson.stringify(bad_time).sha256_text()
 check.is_true(not (await codec.create_candidate(bad_time,config,tree.root)).ok)
 var missing_link:=active_envelope.duplicate(true);missing_link.state.visitors.visits[str(visit.id)].order_id=""
 missing_link.erase("checksum");missing_link.checksum=StableJson.stringify(missing_link).sha256_text()
 check.is_true(not (await codec.create_candidate(missing_link,config,tree.root)).ok)
 session.clock.elapse_minutes(5);session.visitors._cooldown=999;session.visitors.tick(0,0)
 check.equal(visit.phase,&"staying");check.equal(session.visitors.history.snapshot().services.size(),0)
 session.visitors.clear_visits()
 var summary: Dictionary=session.customer_experience.snapshot().customers.farid.last_visit
 check.near(summary.wait.closed_at,order.closed_at);check.near(summary.ended_at,session.clock.world_minutes);check.is_true(summary.ended_at>summary.wait.closed_at)
 check.is_true(session.customer_experience.expected(&"farid").has("tea"));check.equal(session.customer_experience.taste_sources(&"farid").size(),0)
 var envelope:=codec.encode(session);var restored:=await codec.create_candidate(envelope,config,tree.root)
 if not restored.ok:print("WITHDRAW_CLOSED_SAVE_REJECTED ",restored.message_key," ",restored.details)
 check.is_true(restored.ok)
 if restored.ok:restored.details.session.queue_free()
 var forged:=envelope.duplicate(true);forged.state.customer_experience.customers.farid.last_visit.wait.closed_at=summary.ended_at
 forged.erase("checksum");forged.checksum=StableJson.stringify(forged).sha256_text()
 check.is_true(not (await codec.create_candidate(forged,config,tree.root)).ok)
 check.case("promised_hospitality_and_served_bills_cannot_be_withdrawn")
 var guest:=_visit(session,&"amgad");check.is_true(guest!=null)
 check.is_true(session.relationships.adjust(&"player",guest.character_id,&"familiarity",100).ok)
 var gift:=_order(session,guest,true);check.is_true(gift!=null)
 if gift!=null:
  var before:=session.service.snapshot();check.is_true(not session.withdraw_order(gift.id).ok);check.is_true(not session.service.withdraw(gift.id).ok);check.equal(session.service.snapshot(),before)
  panel.present(gift.id);check.equal(panel._choices.get_child_count(),1);check.is_true(not session.narrative.manual_topics_for(guest.id).any(func(t):return t.key=="order_review"));panel.hide()
  var started:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8});check.is_true(started.ok)
  if started.ok:
   var recipe: Dictionary=store.section("recipe_workflows").tea;var job:=StringName(started.details.job_id)
   for index in range(2):
    var seconds:=float(recipe.steps[index].duration)/float(recipe.presentation_minutes_per_second)
    session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds));check.is_true(session.workflow.act(job,&"add_tea" if index==0 else &"pour").ok)
   check.is_true(session.service.deliver(gift.id).ok);check.is_true(not session.withdraw_order(gift.id).ok);check.is_true(not session.service.withdraw(gift.id).ok)
   check.is_true(session.service.settle(gift.id,&"gift").ok);check.equal(gift.payment,0);check.equal(session.wallet.balance,money)
 check.case("withdrawal_preserves_real_held_food_and_cannot_cancel_an_ordinary_delivered_bill")
 var next:=_visit(session,&"nadia");check.is_true(next!=null)
 var ordinary:=_order(session,next);check.is_true(ordinary!=null)
 var started:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8});check.is_true(started.ok)
 if started.ok and ordinary!=null:
  var recipe: Dictionary=store.section("recipe_workflows").tea;var job:=StringName(started.details.job_id)
  for index in range(2):
   var seconds:=float(recipe.steps[index].duration)/float(recipe.presentation_minutes_per_second)
   session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds));check.is_true(session.workflow.act(job,&"add_tea" if index==0 else &"pour").ok)
  var held:=session.cooking.held_item();check.is_true(held!=null)
  var held_items:=session.items.snapshot();var held_money:=session.wallet.balance
  panel.present(ordinary.id)
  for button in panel._choices.get_children():
   if button.text==text.text("payment_withdraw"):button.pressed.emit();break
  check.is_true(panel._confirm_withdraw);panel._choices.get_child(0).pressed.emit()
  check.equal(ordinary.status,&"cancelled");check.equal(session.items.snapshot(),held_items);check.equal(session.wallet.balance,held_money)
  check.equal(session.cooking.held_item().id,held.id)
  var another:=_visit(session,&"farid");check.is_true(another!=null)
  var bill:=_order(session,another);check.is_true(bill!=null)
  if bill!=null:
   check.is_true(session.service.deliver(bill.id).ok);check.is_true(not session.withdraw_order(bill.id).ok)
   panel.present(bill.id);check.is_true(not panel._choices.get_children().any(func(b):return b.text==text.text("payment_withdraw")))
   check.is_true(session.service.settle(bill.id,&"paid").ok);check.equal(session.wallet.balance,held_money+bill.base_price)
 panel.queue_free();codec.queue_free();session.queue_free();store.free();await tree.process_frame
func _visit(session: GameSession,actor: StringName) -> VisitState:
 var visit:=session.visitors.spawn(actor)
 if visit!=null:visit.phase=&"staying";visit.pose.ground=session.player_ground;visit.destination=visit.pose.ground
 return visit
func _order(session: GameSession,visit: VisitState,gift: bool=false) -> OrderState:
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"tea/cup/here")
 var order:=session.service.place_order(visit.id,&"tea",gift)
 if order!=null:
  visit.order_id=order.id;visit.food_id=&"tea";visit.shopping_state=&"pending";session._sync_experience(visit.id,order.id)
 return order
