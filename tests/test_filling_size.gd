extends RefCounted
func run(check,tree) -> void:
 check.case("double_filling_conserves_batch_and_single_bread")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"kebda")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var grants: Dictionary={"bread":3,"paper_plate":2,"takeaway_wrap":2,"chili_sauce":30,"cheese":60}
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
 var before:=session.items.snapshot()
 check.is_true(FillingSize.valid_spec(recipe))
 var bad:=recipe.duplicate(true);bad.filling_sizes.sandwich=[1,0];check.is_true(not FillingSize.valid_spec(bad))
 for invalid in [0,3,-1,1.5,"2",true]:
  check.is_true(not session.workflow.act(id,&"serve",{"filling_units":invalid}).ok)
  check.equal(session.items.snapshot(),before)
 check.is_true(not session.workflow.act(id,&"serve",{"variant_id":"kebda/plate/here","filling_units":2}).ok)
 check.equal(session.items.snapshot(),before)
 var state: Dictionary={"draft":{},"result":null,"commits":0}
 var make:=func(draft: Dictionary):
  var workspace:=ServingWorkspace.new();tree.root.add_child(workspace)
  workspace.configure(session,session.workflow.job(id),draft,func(d):state.draft=d,func(options):state.commits+=1;state.result=session.workflow.act(id,&"serve",options))
  return workspace
 var workspace: ServingWorkspace=make.call({})
 check.is_true(workspace._buttons["extra_scoop"].disabled)
 workspace._buttons["format:plate"].pressed.emit();workspace._buttons["scoop"].pressed.emit();check.is_true(workspace._buttons["extra_scoop"].disabled)
 workspace._reset();workspace._buttons["format:sandwich"].pressed.emit();workspace._buttons["scoop"].pressed.emit();check.is_true(not workspace._buttons["extra_scoop"].disabled)
 workspace.size=Vector2(800,600)
 await tree.process_frame
 var origin:=workspace._art.surface_position(ServingWorkspaceArt.PAN_CENTER)
 var target:=workspace._art.surface_position(ServingWorkspaceArt.CENTER)
 var extra:=workspace._art._scoop_payload_at(origin)
 check.equal(extra,workspace._buttons["extra_scoop"].payload)
 check.is_true(workspace._art._can_drop_data(target,extra))
 workspace._art._drop_data(target,extra)
 check.equal(state.draft.filling_units,2);check.is_true(workspace._buttons["extra_scoop"].disabled)
 check.is_true(workspace._art._scoop_payload_at(origin).is_empty())
 workspace._art._drop_data(target,extra);check.equal(state.draft.filling_units,2)
 check.equal(session.items.snapshot(),before)
 var fresh: ServingWorkspace=make.call(state.draft);workspace.free();workspace=fresh
 check.equal(workspace._draft.filling_units,2);check.equal(workspace._options().filling_units,2)
 var bread:=session.inventory.stock_count(&"kiosk",&"bread")
 workspace._finish();check.is_true(state.result.ok);check.equal(state.commits,1);check.equal(session.inventory.stock_count(&"kiosk",&"bread"),bread-1);check.equal(session.workflow.progress_view(id).portions,1)
 var held:=session.cooking.held_item();check.is_true(held!=null)
 if held==null:workspace.free();session.queue_free();store.free();return
 check.equal(held.filling_units,2);check.equal(session.workflow.job(id).portions_served,1)
 var raw: Dictionary=session.items.get_item(held.id).attributes
 var proof: Dictionary=session.workflow.job(id).portion_results[str(held.id)]
 check.is_true(RecipeProcesses.preparation_matches(raw,proof));var forged: Dictionary=raw.duplicate(true);forged.filling_units=1;check.is_true(not RecipeProcesses.preparation_matches(forged,proof))
 var snapshot:=session.workflow.snapshot();var corrupt:=snapshot.duplicate(true);corrupt.jobs[str(id)].portion_results[str(held.id)].filling_units=1
 check.is_true(not session.workflow.restore(corrupt).ok);check.is_true(session.workflow.restore(snapshot).ok)
 workspace.free()
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var restored:=await codec.create_candidate(codec.encode(session),config,tree.root);check.is_true(restored.ok)
 if restored.ok:
  session.queue_free();session=restored.details.session
  check.equal(session.cooking.held_item().filling_units,2);check.equal(session.workflow.progress_view(id).portions,1)
 codec.queue_free()
 check.is_true(session.cooking.take_held(held.id)!=null)
 before=session.items.snapshot()
 check.is_true(not session.workflow.act(id,&"serve",{"filling_units":2}).ok);check.equal(session.items.snapshot(),before)
 workspace=ServingWorkspace.new();tree.root.add_child(workspace);workspace.configure(session,session.workflow.job(id),{},func(d):state.draft=d,func(options):state.commits+=1;state.result=session.workflow.act(id,&"serve",options));workspace._buttons["format:sandwich"].pressed.emit();workspace._buttons["scoop"].pressed.emit();check.is_true(workspace._buttons["extra_scoop"].disabled)
 workspace._finish();check.is_true(state.result.ok);check.equal(session.cooking.held_item().filling_units,1);check.equal(session.workflow.job(id).status,"completed");check.equal(session.workflow.job(id).portions_served,2)
 check.is_true(session.workflow.restore(session.workflow.snapshot()).ok)
 workspace.free();session.queue_free();store.free();await tree.process_frame
