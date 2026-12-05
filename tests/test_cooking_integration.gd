extends RefCounted

# Exercise the actual shared simulation, not independent workflow clocks.
func run(check,tree) -> void:
 check.case("cook_ahead_while_serving_tea_and_restore_remaining_batch")
 var store:=ContentStore.new()
 var loaded:=store.load_directory("res://content");check.is_true(loaded.ok)
 if not loaded.ok:store.free();return
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session)
 var configured:=session.configure(config);check.is_true(configured.ok)
 if not configured.ok:session.queue_free();store.free();return
 session.start_new();session.location_id=&"kiosk";session.kiosk_open=false
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var grant: Dictionary={}
 for input in recipe.inputs:grant[input.definition_id]=int(input.quantity)
 var plan:=session.menu.plan(&"kebda");check.is_true(plan.ok)
 if not plan.ok:session.queue_free();store.free();return
 for input in plan.details.plan.inputs:grant[input.definition_id]=int(input.quantity)*int(recipe.portions)
 check.is_true(session.inventory.restock_legacy(grant,"starter").ok)
 _approach(session,&"kebda")
 check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
 var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
 check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var pan:=StringName(started.details.job_id)
 for material in recipe.chopping:
  for n in range(int(recipe.chopping[material])):check.is_true(session.workflow.act(pan,&"chop",{"material":material}).ok)
 for input in recipe.inputs:check.is_true(session.workflow.act(pan,&"pan_add",{"material":input.definition_id}).ok)
 _advance(check,session,float(recipe.steps[0].duration))
 check.is_true(session.workflow.act(pan,&"prepare_batch").ok)
 for n in range(int(recipe.pan_workspace.stir_target)):check.is_true(session.workflow.act(pan,&"pan_stir").ok)
 var batch:=StringName(session.workflow.job(pan).bowl_id)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(&"kebda")
 panel.hide()
 var before:=session.workflow.progress_view(pan)
 _approach(session,&"tea")
 var tea_recipe: Dictionary=store.section("recipe_workflows").tea
 started=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":0})
 check.is_true(started.ok)
 if not started.ok:panel.queue_free();session.queue_free();store.free();return
 var tea:=StringName(started.details.job_id)
 panel.present(&"tea")
 _advance(check,session,float(tea_recipe.steps[0].duration)/float(tea_recipe.presentation_minutes_per_second))
 check.is_true(session.workflow.act(tea,&"add_tea").ok)
 _advance(check,session,float(tea_recipe.steps[1].duration)/float(tea_recipe.presentation_minutes_per_second))
 check.is_true(session.workflow.act(tea,&"pour").ok)
 var item:=session.cooking.held_item();check.is_true(item!=null and item.food_id==&"tea")
 check.is_true(float(session.workflow.progress_view(pan).elapsed)>float(before.elapsed))
 check.equal(session.workflow.progress_view(pan).kind,"passive_heat")
 if item==null:panel.queue_free();session.queue_free();store.free();return
 # Seed one deterministic visitor; the quote, delivery, money and history are real.
 var visit:=session.visitors.spawn(&"amgad")
 check.is_true(visit!=null)
 if visit==null:panel.queue_free();session.queue_free();store.free();return
 visit.phase=&"staying";visit.pose.ground=session.player_ground
 session.kiosk_open=true
 var order:=session.service.place_order(visit.id,&"tea")
 check.is_true(order!=null)
 if order==null:panel.queue_free();session.queue_free();store.free();return
 visit.order_id=order.id
 var wallet_before:=session.wallet.balance
 var paid:=session.complete_service(order.id,&"paid",item.id)
 check.is_true(paid.ok);check.equal(session.wallet.balance,wallet_before+order.payment)
 check.is_true(session.inventory.held_id().is_empty())
 check.is_true(session.complete_service(order.id,&"paid",item.id).details.get("duplicate",false))
 check.equal(session.wallet.balance,wallet_before+order.payment)
 _approach(session,&"kebda")
 _advance(check,session,float(recipe.steps[1].duration))
 panel.present(&"kebda")
 check.equal(session.workflow.progress_view(pan).kind,"batch_hold")
 check.equal(session.workflow.progress_view(pan).portions,int(recipe.portions))
 check.is_true(session.workflow.act(pan,&"serve").ok)
 check.is_true(session.life.consume_held().ok)
 check.equal(session.workflow.progress_view(pan).portions,int(recipe.portions)-1)
 check.equal(session.wallet.balance,wallet_before+order.payment)
 check.is_true(session.items.get_item(batch).attributes.portions_remaining==int(recipe.portions)-1)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)))
 check.is_true(decoded.ok)
 if decoded.ok:
  var restored:=await codec.create_candidate(decoded.details.data,config,tree.root)
  check.is_true(restored.ok)
  if restored.ok:
   var resumed: GameSession=restored.details.session
   check.equal(StableJson.stringify(resumed.items.get_item(batch)),StableJson.stringify(session.items.get_item(batch)))
   check.equal(resumed.workflow.progress_view(pan).portions,int(recipe.portions)-1)
   check.equal(StableJson.stringify(resumed.service.order(order.id).snapshot()),StableJson.stringify(order.snapshot()))
   check.equal(resumed.wallet.balance,session.wallet.balance)
   check.equal(CookwareBinding.mounted(resumed.items,&"kebda").id,"starter_frying_pan")
   resumed.queue_free()
  else:print("INTEGRATION_RESTORE ",restored.message_key,restored.details)
 codec.queue_free();panel.queue_free();session.queue_free();store.free();await tree.process_frame

func _advance(check,session: GameSession,minutes: float) -> void:
 var remaining:=minutes
 while remaining>0:
  var step:=minf(1.0,remaining)
  session.tick(step)
  if not session.last_result.ok:print("INTEGRATION_TICK ",session.last_result.message_key,session.last_result.details)
  check.is_true(session.last_result.ok)
  remaining-=step

func _approach(session: GameSession,id: StringName) -> void:
 var ground:=session.spaces.ground(id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
