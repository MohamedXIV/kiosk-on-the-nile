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
  panel.hide();panel.present(flexible.id)
  check.is_true(panel.visible);check.equal(panel._choices.get_child_count(),2)
  panel._choices.get_child(0).pressed.emit()
  check.is_true(panel._alternative_accepted);check.is_true(panel._description.text.contains(text.text("payment_alternative_accepted",{"name":NotebookView.name("farid",str(session.visitors.character(&"farid").name))})))
  check.equal(session.items.snapshot(),before);check.equal(session.wallet.balance,money)
  if language=="ar_EG":panel.hide()
 var result: Array[ActionResult]=[];panel.completed.connect(func(r):result.append(r))
 panel._choices.get_child(0).pressed.emit()
 check.equal(result.size(),1)
 if result.is_empty():panel.queue_free();session.queue_free();store.free();return
 var done:=result[0]
 panel.queue_free()
 check.is_true(done.ok);check.is_true(done.details.get("accepted_substitution",false));check.equal(flexible.quote,original)
 check.equal(flexible.served_item.variant_id,"kebda/sandwich_fino/here");check.equal(flexible.status,&"delivered")
 check.equal(session.wallet.balance,money+flexible.base_price);check.is_true(session.cooking.held_item()==null)
 check.is_true(session.service.complete(flexible.id,&"paid",true).details.get("duplicate",false));check.equal(session.wallet.balance,money+flexible.base_price)
 var saved:=session.service.snapshot();check.is_true(session.service.restore(saved).ok)
 var forged:=saved.duplicate(true);forged.orders[str(flexible.id)].accepted_substitution=false
 check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(flexible.id)].character_id="nadia"
 check.is_true(not session.service.restore(forged).ok)
 forged=saved.duplicate(true);forged.orders[str(strict.id)].accepted_substitution=true
 check.is_true(not session.service.restore(forged).ok)
 check.equal(session.service.snapshot(),saved)
 var restored_order:=session.service.order(flexible.id)
 session.clock.elapse_minutes(float(authored.taste_delay_minutes))
 var tasted:=session.customer_experience.confirm_taste(restored_order,session.character_life,session.foods,session.menu)
 check.is_true(tasted.ok and tasted.details.get("tasted",false))
 var memories:=session.customer_experience.snapshot()
 check.equal(memories.tastes["taste/"+str(flexible.id)].variant_id,"kebda/sandwich_fino/here")
 check.is_true(session.customer_experience.validate_tastes(session).ok)
 session.queue_free();store.free();await tree.process_frame
