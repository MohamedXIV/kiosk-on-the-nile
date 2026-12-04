extends RefCounted
func run(check,tree) -> void:
 check.case("bread_alternative_requires_explicit_customer_agreement_and_preserves_receipt")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"kebda")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var grants: Dictionary={"bread":3,"bread_fino":3,"paper_plate":2,"takeaway_wrap":2,"chili_sauce":30,"cheese":60}
 for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
 check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
 var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
 check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var id:=StringName(started.details.job_id)
 for material in recipe.chopping:
  for n in range(int(recipe.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
 for input in recipe.inputs:check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
 var seconds:=float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second)
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds));check.is_true(session.workflow.act(id,&"prepare_batch").ok)
 for n in range(int(recipe.pan_workspace.stir_target)):check.is_true(session.workflow.act(id,&"pan_stir").ok)
 seconds=float(recipe.steps[1].duration);session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
 check.equal(session.workflow.job(id).step_index,2)
 var authored:=store.section("customer_experience")
 var bad:=authored.duplicate(true);bad.bread_substitution_actors=["unknown"]
 check.is_true(not CustomerExperienceValidation.validate(bad,store.bundle()).ok)
 check.is_true(session.workflow.act(id,&"serve",{"variant_id":"kebda/sandwich_fino/here"}).ok)
 var held:=session.cooking.held_item();check.is_true(held!=null)
 if held==null:session.queue_free();store.free();return
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"kebda/sandwich/here")
 var strict_visit:=session.visitors.spawn(&"nadia");check.is_true(strict_visit!=null)
 if strict_visit==null:session.queue_free();store.free();return
 strict_visit.phase=&"staying";strict_visit.pose.ground=session.player_ground
 var strict:=session.service.place_order(strict_visit.id,&"kebda");check.is_true(strict!=null)
 if strict==null:session.queue_free();store.free();return
 strict_visit.order_id=strict.id
 var before:=session.items.snapshot();var money:=session.wallet.balance
 check.is_true(not session.service.can_substitute(strict,held))
 check.is_true(not session.service.complete(strict.id,&"paid",true).ok)
 check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money);check.equal(strict.status,&"pending")
 var flexible_visit:=session.visitors.spawn(&"farid");check.is_true(flexible_visit!=null)
 if flexible_visit==null:session.queue_free();store.free();return
 flexible_visit.phase=&"staying";flexible_visit.pose.ground=session.player_ground
 var flexible:=session.service.place_order(flexible_visit.id,&"kebda");check.is_true(flexible!=null)
 if flexible==null:session.queue_free();store.free();return
 flexible_visit.order_id=flexible.id
 var original:=flexible.quote.duplicate(true)
 check.is_true(session.menu.bread_alternative(held,original));check.is_true(not session.menu.matches(held,original))
 check.is_true(session.service.can_substitute(flexible,held))
 check.is_true(not session.service.complete(flexible.id,&"paid").ok)
 check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
 var wrong:=PreparedItem.from_dict(held.snapshot());wrong.additions=PackedStringArray(["chili"])
 check.is_true(not session.service.can_substitute(flexible,wrong))
 wrong=PreparedItem.from_dict(held.snapshot());wrong.consumption_mode=&"takeaway"
 check.is_true(not session.service.can_substitute(flexible,wrong))
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var text:=UiText.new(store.section("ui"))
 var panel:=PaymentPanel.new();tree.root.add_child(panel);panel.configure(text,session)
 for language in ["ar_EG","en"]:
  locale.set_locale(language);panel.present(strict.id)
  check.is_true(panel.visible);check.equal(panel._choices.get_child_count(),2)
  panel._choices.get_child(0).pressed.emit()
  check.is_true(panel._feedback.visible);check.is_true(not panel._alternative_accepted)
  check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
  var order_before:=session.service.snapshot();var social_before:=session.relationships.snapshot()
  check.equal(panel._choices.get_child(0).text,text.text("payment_apologize_remake"))
  panel._choices.get_child(0).pressed.emit()
  check.is_true(panel.visible and panel._feedback.visible);check.equal(panel._choices.get_child_count(),1)
  check.equal(panel._choices.get_child(0).text,text.text("payment_remake"))
  check.equal(session.service.snapshot(),order_before);check.equal(session.relationships.snapshot(),social_before)
  check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
  panel._choose(&"paid");check.equal(session.service.snapshot(),order_before)
  panel._choices.get_child(0).pressed.emit();check.is_true(not panel.visible)
  check.equal(session.service.decision_visit(),&"")
  panel.present(flexible.id)
  check.is_true(panel.visible);check.equal(panel._choices.get_child_count(),2)
  panel._choices.get_child(0).pressed.emit()
  check.is_true(panel._alternative_accepted);check.is_true(panel._description.text.contains(text.text("payment_alternative_accepted",{"name":NotebookView.name("farid",str(session.visitors.character(&"farid").name))})))
  check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
  if language=="ar_EG":panel.hide()
 # An entirely different dish reaches the same real interaction route.
 check.case("wrong_dish_recovery_and_stale_actions_leave_authoritative_state_unchanged")
 panel.hide()
 var tea_visit:=session.visitors.spawn(&"amgad");check.is_true(tea_visit!=null)
 if tea_visit==null:panel.queue_free();session.queue_free();store.free();return
 tea_visit.phase=&"staying";tea_visit.pose.ground=session.player_ground
 session.service.quote_provider=func(_visit,food):return session.menu.quote(StringName(session.menu.default_variant(str(food))))
 var tea_order:=session.service.place_order(tea_visit.id,&"tea");check.is_true(tea_order!=null)
 if tea_order==null:panel.queue_free();session.queue_free();store.free();return
 tea_visit.order_id=tea_order.id
 var original_ground:=session.player_ground
 strict_visit.pose.ground+=Vector2(100,100);flexible_visit.pose.ground+=Vector2(100,100)
 var room:=LocationView.new();room.session=session;room.definition=LocationDefinition.new(&"kiosk",{"interactions":[]})
 var router:=InteractionRouter.new(session,room,text)
 var routed:=await router.execute(false);check.is_true(routed.ok);check.equal(routed.details.get("show_payment"),str(tea_order.id))
 check.equal(router.nearest().primary,text.text("payment_review_order",{"name":NotebookView.name("amgad",str(session.visitors.character(&"amgad").name))}))
 room.free()
 var service_before:=session.service.snapshot();var social_before:=session.relationships.snapshot()
 check.is_true(not session.apologize_and_remake(tea_order.id,&"wrong_item").ok)
 session.player_ground+=Vector2(100,100);check.is_true(not session.apologize_and_remake(tea_order.id,held.id).ok);session.player_ground=original_ground
 tea_visit.phase=&"leaving";check.is_true(not session.apologize_and_remake(tea_order.id,held.id).ok);tea_visit.phase=&"staying"
 for language in ["en","ar_EG"]:
  locale.set_locale(language);panel.present(tea_order.id)
  check.equal(panel._choices.get_child_count(),2);check.equal(panel._choices.get_child(0).text,text.text("payment_apologize_remake"))
  check.is_true(panel._description.text.contains(text.text("payment_requested_food",{"food":OutingText.serving(session,tea_order.quote)})))
  panel._choices.get_child(0).pressed.emit();check.equal(panel._choices.get_child_count(),1)
  var name:=NotebookView.name("amgad",str(session.visitors.character(&"amgad").name))
  check.equal(panel._feedback.text,text.text("payment_remake_reply",{"name":name}))
  locale.set_locale("ar_EG" if language=="en" else "en")
  check.equal(panel._feedback.text,text.text("payment_remake_reply",{"name":NotebookView.name("amgad",str(session.visitors.character(&"amgad").name))}))
  panel._choices.get_child(0).pressed.emit();check.is_true(not panel.visible)
 check.equal(session.service.snapshot(),service_before);check.equal(session.relationships.snapshot(),social_before)
 check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
 # Familiarity changes only the line, not social state or service accounting.
 check.is_true(session.relationships.adjust(&"player",&"amgad",&"familiarity",100).ok)
 check.is_true(session.apologize_and_remake(tea_order.id,held.id).details.get("familiar",false));check.is_true(session.relationships.restore(social_before).ok)
 # Simulate a spoiled proposed dish on this isolated fixture and restore clock.
 var time_before:=session.clock.snapshot()
 session.clock.elapse_minutes(float(session.foods.definition(held.food_id).freshness.unservable_after)+1)
 panel.present(tea_order.id);check.equal(session.service.recovery_reason(tea_order,session.cooking.held_item()),&"food_unservable")
 check.equal(panel._choices.get_child(0).text,text.text("payment_apologize_remake"))
 check.is_true(not session.complete_service(tea_order.id,&"paid",held.id).ok)
 panel._choices.get_child(0).pressed.emit();check.equal(panel._remake_reply,"payment_remake_reply_fresh");panel.hide()
 flexible_visit.pose.ground=original_ground
 panel.present(flexible.id);check.equal(panel._choices.get_child(0).text,text.text("payment_apologize_remake"))
 panel._ask_alternative();check.is_true(not panel._alternative_accepted)
 check.is_true(not session.complete_service(flexible.id,&"paid",held.id,true).ok);panel.hide()
 check.is_true(session.clock.restore(time_before).ok)
 check.equal(session.service.snapshot(),service_before);check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
 tea_visit.phase=&"leaving";session.service.cancel_visit(tea_visit.id)
 strict_visit.pose.ground=original_ground;flexible_visit.pose.ground=original_ground
 locale.set_locale("en");panel.present(flexible.id);panel._choices.get_child(0).pressed.emit()
 var result: Array[ActionResult]=[];panel.completed.connect(func(r):result.append(r))
 var discount:=OrderState.voluntary_discount(flexible.base_price)
 check.is_true(discount>0)
 check.equal(panel._choices.get_child(1).text,text.text("payment_discount",{"percent":OrderState.VOLUNTARY_DISCOUNT_PERCENT,"amount":NotebookView.money(flexible.base_price-discount)}))
 # A later menu edit cannot change this accepted quote or discount.
 check.is_true(session.menu.set_price(StringName(original.variant_id),flexible.base_price+999).ok)
 panel._choices.get_child(1).pressed.emit()
 check.equal(result.size(),1)
 if result.is_empty():panel.queue_free();session.queue_free();store.free();return
 var done:=result[0]
 panel.queue_free()
 check.is_true(done.ok);check.is_true(done.details.get("accepted_substitution",false));check.equal(flexible.quote,original)
 check.equal(flexible.served_item.variant_id,"kebda/sandwich_fino/here");check.equal(flexible.status,&"delivered")
 check.equal(session.wallet.balance,money+flexible.base_price-discount);check.is_true(session.cooking.held_item()==null)
 check.is_true(not session.apologize_and_remake(flexible.id,held.id).ok)
 check.equal(flexible.discount_minor,discount);check.equal(done.details.discount_minor,discount)
 check.is_true(not session.service.complete(flexible.id,&"paid",true).ok)
 check.is_true(not session.service.complete(flexible.id,&"gift",true).ok)
 check.is_true(session.service.complete(flexible.id,&"paid",true,true).details.get("duplicate",false));check.equal(session.wallet.balance,money+flexible.base_price-discount)
 var saved:=session.service.snapshot();check.is_true(session.service.restore(saved).ok)
 var forged:=saved.duplicate(true);forged.orders[str(flexible.id)].accepted_substitution=false
 check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(flexible.id)].character_id="nadia"
 check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(strict.id)].accepted_substitution=true
 check.is_true(not session.service.restore(forged).ok)
 for forged_discount in [-1,1,discount+1,flexible.base_price]:
  forged=saved.duplicate(true);forged.orders[str(flexible.id)].discount_minor=forged_discount
  forged.orders[str(flexible.id)].payment=flexible.base_price-forged_discount
  check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(flexible.id)].erase("discount_minor")
 check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(flexible.id)].payment+=1
 check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(strict.id)].discount_minor=discount
 check.is_true(not session.service.restore(forged).ok)
 check.equal(session.service.snapshot(),saved)
 var restored_order:=session.service.order(flexible.id)
 session.clock.elapse_minutes(float(authored.taste_delay_minutes))
 var tasted:=session.customer_experience.confirm_taste(restored_order,session.character_life,session.foods,session.menu)
 check.is_true(tasted.ok and tasted.details.get("tasted",false))
 var memories:=session.customer_experience.snapshot()
 check.equal(memories.tastes["taste/"+str(flexible.id)].variant_id,"kebda/sandwich_fino/here")
 check.equal(memories.tastes["taste/"+str(flexible.id)].payment,flexible.base_price-discount)
 check.is_true(session.customer_experience.validate_tastes(session).ok)
 # Finish the original strict order using a real newly assembled baladi portion.
 check.case("remade_exact_order_uses_normal_receipt_and_cannot_apologize_again")
 var remade:=session.workflow.act(id,&"serve",{"variant_id":"kebda/sandwich/here"})
 check.is_true(remade.ok)
 var correct:=session.cooking.held_item();check.is_true(correct!=null)
 if correct!=null:
  var strict_pending:=session.service.order(strict.id)
  check.equal(session.service.recovery_reason(strict_pending,correct),&"")
  check.is_true(not session.apologize_and_remake(strict.id,correct.id).ok)
  var balance_before:=session.wallet.balance
  check.is_true(session.complete_service(strict.id,&"paid",correct.id).ok)
  check.equal(strict_pending.served_item.variant_id,"kebda/sandwich/here")
  check.equal(session.wallet.balance,balance_before+strict_pending.base_price)
  check.is_true(session.cooking.held_item()==null)
  check.is_true(session.service.complete(strict.id,&"paid").details.get("duplicate",false))
  check.equal(session.wallet.balance,balance_before+strict_pending.base_price)
  check.is_true(session.service.restore(session.service.snapshot()).ok)
 session.queue_free();store.free();await tree.process_frame
