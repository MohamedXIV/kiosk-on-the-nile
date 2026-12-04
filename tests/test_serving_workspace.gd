extends RefCounted
func run(check,tree) -> void:
 check.case("assembly_commits_only_a_real_serving_and_matches_the_quote_independently_of_quality")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"kebda")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 # Cheese deliberately absent: test that an unavailable staged addition cannot commit.
 var grants: Dictionary={"bread":3,"paper_plate":2,"takeaway_wrap":2,"chili_sauce":30}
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
 # Use a real service and accepted quote; isolate visitor availability only.
 session.service._available=func(_visit):return true
 session.service.recipient_for=func(_visit):return &"test_customer"
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"kebda/sandwich/takeaway",PackedStringArray(["chili"]))
 var order:=session.service.place_order(&"assembly_visit",&"kebda")
 check.is_true(order!=null)
 if order==null:session.queue_free();store.free();return
 check.equal(session.service.pending_orders(&"kebda").size(),1)
 check.equal(session.service.pending_orders(&"tea").size(),0)
 var copied:=session.service.pending_orders(&"kebda");copied[0].quote.additions.clear();check.equal(order.quote.additions,["chili"])
 var state: Dictionary={"draft":{},"result":null,"commits":0}
 var make:=func(draft: Dictionary):
  var workspace:=ServingWorkspace.new();tree.root.add_child(workspace)
  workspace.configure(session,session.workflow.job(id),draft,func(d):state.draft=d,func(options):state.commits+=1;state.result=session.workflow.act(id,&"serve",options))
  return workspace
 var workspace: ServingWorkspace=make.call({})
 var before:=session.items.snapshot()
 workspace.size=Vector2(800,600)
 await tree.process_frame
 var origin:=workspace._art.surface_position(ServingWorkspaceArt.PAN_CENTER)
 var target:=workspace._art.surface_position(ServingWorkspaceArt.CENTER)
 check.is_true(workspace._art._scoop_payload_at(origin).is_empty())
 check.is_true(workspace._serve.disabled)
 check.is_true(workspace._buttons["scoop"].disabled)
 workspace._buttons["format:sandwich"].pressed.emit();check.is_true(not workspace._buttons["scoop"].disabled)
 check.is_true(not workspace._accepts({"kind":"assembly","job":"different_job","portion":0,"action":"scoop"}))
 var stale: Dictionary=workspace._buttons["scoop"].payload.duplicate(true);stale.portion=99;check.is_true(not workspace._accepts(stale))
 var scoop:=workspace._art._scoop_payload_at(origin)
 check.equal(scoop,workspace._buttons["scoop"].payload)
 check.is_true(workspace._art._scoop_payload_at(target).is_empty())
 check.is_true(not workspace._art._can_drop_data(origin,scoop))
 workspace._art._drop_data(origin,scoop);check.is_true(not workspace._draft.scooped)
 workspace.hide();check.is_true(workspace._art._scoop_payload_at(origin).is_empty())
 workspace._art._drop_data(target,scoop);check.is_true(not workspace._draft.scooped)
 workspace.show()
 check.is_true(workspace._art._can_drop_data(target,scoop))
 workspace._art._drop_data(target,scoop);check.is_true(workspace._draft.scooped)
 check.is_true(workspace._buttons["scoop"].disabled)
 check.is_true(not workspace._art._can_drop_data(target,scoop))
 workspace._art._drop_data(target,scoop);check.equal(workspace._draft.filling_units,1)
 workspace._buttons["addition:cheese"].pressed.emit();check.equal(state.draft.additions,["cheese"])
 check.equal(session.items.snapshot(),before);check.equal(session.workflow.progress_view(id).portions,3)
 # Rebuilding after an unrelated UI refresh must not lose or commit the draft.
 var refreshed: ServingWorkspace=make.call(state.draft);workspace.free();workspace=refreshed
 check.equal(workspace._draft.additions,["cheese"]);check.is_true(workspace._serve.disabled)
 workspace._finish();check.equal(state.commits,0);check.equal(session.items.snapshot(),before)
 workspace._reset();check.equal(session.items.snapshot(),before);check.is_true(workspace._serve.disabled)
 workspace._buttons["format:plate"].pressed.emit();workspace._buttons["scoop"].pressed.emit()
 workspace._finish();check.is_true(state.result.ok);check.equal(state.commits,1)
 var wrong:=session.cooking.held_item();check.is_true(wrong!=null)
 if wrong==null:workspace.free();session.queue_free();store.free();return
 check.equal(wrong.serving_format,&"plate");check.equal(session.service._check_handover(order).code,ActionResult.Code.WRONG_ORDER)
 check.equal(session.workflow.progress_view(id).portions,2)
 check.is_true(session.cooking.take_held(wrong.id)!=null)
 check.is_true(workspace._art._scoop_payload_at(workspace._art.surface_position(ServingWorkspaceArt.PAN_CENTER)).is_empty())
 check.is_true(not workspace._accepts(scoop))
 workspace._finish();check.equal(state.commits,1);workspace.free()
 # An old draft cannot be reused for the next portion.
 workspace=make.call(state.draft);check.is_true(workspace._draft.format.is_empty())
 workspace._buttons["format:sandwich"].pressed.emit();workspace._buttons["scoop"].pressed.emit();workspace._buttons["addition:chili"].pressed.emit();workspace._buttons["wrap"].pressed.emit()
 check.is_true(workspace._buttons["addition:cheese"].disabled)
 var plan:=session.menu.plan(&"kebda",workspace._options());check.is_true(plan.ok)
 var counts: Dictionary={}
 for input in plan.details.plan.inputs:counts[input.definition_id]=session.inventory.stock_count(&"kiosk",StringName(input.definition_id))
 workspace._finish();check.is_true(state.result.ok);check.equal(state.commits,2)
 var correct:=session.cooking.held_item();check.is_true(correct!=null)
 if correct!=null:
  check.equal(correct.variant_id,&"kebda/sandwich/takeaway");check.equal(Array(correct.additions),["chili"])
  check.equal(correct.initial_quality,wrong.initial_quality);check.is_true(session.service._check_handover(order).ok)
  for input in plan.details.plan.inputs:check.equal(session.inventory.stock_count(&"kiosk",StringName(input.definition_id)),int(counts[input.definition_id])-int(input.quantity))
  check.equal(session.workflow.progress_view(id).portions,1)
  check.is_true(session.cooking.take_held(correct.id)!=null)
 workspace.free()
 # Fino is a distinct requested variant, not an extra or a cosmetic label.
 var fino_quote:=session.menu.quote(&"kebda/sandwich_fino/takeaway",PackedStringArray(["pickles","tahini"]))
 check.is_true(fino_quote.ok);check.is_true(session.menu.valid_quote(fino_quote.details.quote))
 check.is_true(not session.menu.matches(correct,fino_quote.details.quote))
 var same_extras_fino:=session.menu.quote(&"kebda/sandwich_fino/takeaway",PackedStringArray(["chili"]))
 check.is_true(same_extras_fino.ok);check.is_true(not session.menu.matches(correct,same_extras_fino.details.quote))
 check.is_true(not session.menu.plan(&"tea",{"variant_id":"tea/sandwich_fino/here"}).ok)
 check.is_true(session.inventory.restock_legacy({"bread_fino":2,"tahini":30,"pickles":40},"starter").ok)
 workspace=make.call({});check.is_true(workspace._buttons.has("format:sandwich_fino"))
 workspace._buttons["format:sandwich_fino"].pressed.emit();workspace._buttons["scoop"].pressed.emit()
 workspace._buttons["addition:tahini"].pressed.emit();workspace._buttons["addition:pickles"].pressed.emit();workspace._buttons["wrap"].pressed.emit()
 var fino_plan:=session.menu.plan(&"kebda",workspace._options());check.is_true(fino_plan.ok)
 var old_baladi:=session.inventory.stock_count(&"kiosk",&"bread")
 check.is_true(session.inventory.debit_legacy(&"tahini",30).ok)
 workspace.update_active(session.workflow.progress_view(id));check.is_true(workspace._serve.disabled)
 var is_fino_with_tahini:=func(offer):return offer.variant_id=="kebda/sandwich_fino/takeaway" and "tahini" in offer.additions
 check.is_true(not session.menu.offers(PackedStringArray(["kebda"]),PackedStringArray(["kebda"])).any(is_fino_with_tahini))
 workspace._finish();check.equal(state.commits,2);check.equal(session.workflow.progress_view(id).portions,1)
 check.is_true(session.inventory.restock_legacy({"tahini":30},"starter").ok)
 check.is_true(session.menu.offers(PackedStringArray(["kebda"]),PackedStringArray(["kebda"])).any(is_fino_with_tahini))
 var prior: Dictionary={}
 for input in fino_plan.details.plan.inputs:prior[input.definition_id]=session.inventory.stock_count(&"kiosk",StringName(input.definition_id))
 workspace._finish();check.equal(state.commits,3);check.is_true(state.result.ok)
 var fino:=session.cooking.held_item();check.is_true(fino!=null)
 if fino!=null:
  check.equal(fino.variant_id,&"kebda/sandwich_fino/takeaway");check.equal(Array(fino.additions),["pickles","tahini"])
  check.is_true(session.menu.matches(fino,fino_quote.details.quote));check.is_true(not session.menu.matches(fino,order.quote))
  check.is_true(session.menu.offers(PackedStringArray(["kebda"])).any(is_fino_with_tahini))
  check.equal(fino.initial_quality,correct.initial_quality)
  check.equal(session.inventory.stock_count(&"kiosk",&"bread"),old_baladi)
  for input in fino_plan.details.plan.inputs:check.equal(session.inventory.stock_count(&"kiosk",StringName(input.definition_id)),int(prior[input.definition_id])-int(input.quantity))
 workspace.free();session.queue_free();store.free();await tree.process_frame
