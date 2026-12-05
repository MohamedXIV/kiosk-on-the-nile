extends RefCounted
func run(check,tree) -> void:
 check.case("holding_damage_is_lazy_irreversible_and_portion_specific")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"kebda")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var profile: Dictionary=recipe.holding_heat
 var invalid:=recipe.duplicate(true);invalid.holding_heat.high_damage=0
 check.is_true(not HoldingHeat.valid_spec(invalid))
 var grants: Dictionary={"bread":6,"paper_plate":6,"takeaway_wrap":6}
 for material in recipe.batch_sizes["6"]:grants[material]=recipe.batch_sizes["6"][material]
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
 check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
 var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]),false,{},{},6)
 check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var id:=StringName(started.details.job_id)
 recipe=session.workflow.job(id).definition
 for material in recipe.chopping:
  for n in range(int(recipe.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
 for input in recipe.inputs:check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
 var seconds:=float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second)
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds));check.is_true(session.workflow.act(id,&"prepare_batch").ok)
 for n in range(int(recipe.pan_workspace.stir_target)):check.is_true(session.workflow.act(id,&"pan_stir").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(recipe.steps[1].duration)))
 var job:=session.workflow.job(id);check.equal(job.step_index,2);check.equal(job.heat,"low")
 var batch_id:=StringName(job.bowl_id);var initial:=float(job.initial_quality)
 check.equal(session.workflow.progress_view(id).portions,6)
 var rev:=session.items.revision
 session.workflow.tick(session.clock.elapse_minutes(20))
 check.equal(session.items.revision,rev)
 var progress:=session.workflow.progress_view(id)
 check.near(progress.holding.damage,0);check.near(progress.holding.warmth,1)
 check.is_true(session.workflow.act(id,&"serve").ok)
 var first:=session.cooking.held_item();check.near(first.initial_quality,initial)
 check.is_true(session.cooking.take_held(first.id)!=null)
 check.is_true(session.workflow.act(id,&"heat:high").ok)
 session.workflow.tick(session.clock.elapse_minutes(20))
 progress=session.workflow.progress_view(id)
 check.near(progress.holding.damage,20*float(profile.high_damage));check.is_true(progress.holding.dry)
 check.is_true(session.workflow.act(id,&"heat:off").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(profile.cool_minutes)))
 progress=session.workflow.progress_view(id);check.near(progress.holding.warmth,0);check.near(progress.holding.damage,25)
 var forged:=session.items.candidate();forged.state.items[str(batch_id)].attributes.holding.damage=0
 check.is_true(not session.items.commit(forged).ok)
 check.is_true(session.workflow.act(id,&"heat:low").ok)
 session.workflow.tick(session.clock.elapse_minutes(float(profile.reheat_minutes)))
 progress=session.workflow.progress_view(id);check.near(progress.holding.warmth,1);check.near(progress.holding.damage,25)
 check.is_true(session.workflow.act(id,&"serve").ok)
 var second:=session.cooking.held_item();check.near(second.initial_quality,initial-25)
 var proof: Dictionary=session.workflow.job(id).portion_results
 check.near(proof[str(first.id)].initial_quality,initial);check.near(proof[str(second.id)].holding_damage,25)
 var corrupt:=session.workflow.snapshot();corrupt.jobs[str(id)].portion_results[str(second.id)].holding_damage=0
 check.is_true(not session.workflow.restore(corrupt).ok)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var restored:=await codec.create_candidate(codec.encode(session),config,tree.root);check.is_true(restored.ok)
 if restored.ok:session.queue_free();session=restored.details.session
 codec.queue_free()
 check.near(session.workflow.progress_view(id).holding.damage,25);check.near(session.cooking.held_item().initial_quality,initial-25)
 check.is_true(session.cooking.take_held(second.id)!=null)
 check.is_true(session.workflow.act(id,&"heat:medium").ok)
 session.workflow.tick(session.clock.elapse_minutes(20));check.near(session.workflow.progress_view(id).holding.damage,25+20*float(profile.medium_damage))
 check.is_true(session.workflow.act(id,&"heat:high").ok)
 var workspace:=ServingWorkspace.new();tree.root.add_child(workspace)
 var draft: Dictionary={}
 workspace.configure(session,session.workflow.job(id),{},func(d):draft.merge(d,true),func(_options):pass)
 workspace._buttons["format:sandwich"].pressed.emit()
 var scoop:=workspace._scoop_payload();check.is_true(not scoop.is_empty())
 check.is_true(workspace._accepts(scoop))
 session.workflow.tick(session.clock.elapse_minutes(100))
 progress=session.workflow.progress_view(id);check.is_true(progress.holding.burnt);check.is_true(not progress.sellable)
 check.is_true(not &"kebda" in session.workflow.available_foods(&"kiosk"))
 var before:=session.items.snapshot();check.is_true(not session.workflow.act(id,&"serve").ok);check.equal(session.items.snapshot(),before)
 # The drag began while the food was servable; reject it against the current
 # batch before any UI refresh, not just the last rendered button state.
 check.is_true(not workspace._accepts(scoop));check.is_true(workspace._scoop_payload().is_empty())
 workspace._stage("scoop");check.is_true(not workspace._draft.scooped);check.equal(session.items.snapshot(),before)
 workspace.update_active(progress);check.is_true(workspace._buttons["scoop"].disabled);check.is_true(workspace._serve.disabled)
 workspace.free()
 check.is_true(session.workflow.act(id,&"heat:low").ok);check.is_true(not session.workflow.progress_view(id).sellable)
 check.is_true(session.workflow.act(id,&"cancel").ok);check.is_true(session.workflow.restore(session.workflow.snapshot()).ok)
 session.queue_free();store.free();await tree.process_frame
