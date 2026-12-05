extends RefCounted
func run(check,tree) -> void:
 check.case("staged_pan_inputs_are_exact_and_stirring_changes_quality")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 var qualities: Array[float]=[]
 for complete in [false,true]:
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
  session.location_id=&"kiosk"
  var ground:=session.spaces.ground(&"kebda")
  for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
   var point: Vector2=ground+direction
   if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
  var grants:={}
  for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)
  var plan:=session.menu.plan(&"kebda")
  check.is_true(plan.ok)
  if plan.ok:
   for input in plan.details.plan.inputs:grants[input.definition_id]=int(input.quantity)*int(recipe.portions)
  check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
  check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
  var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
  check.is_true(started.ok)
  if not started.ok:session.queue_free();continue
  var id:=StringName(started.details.job_id);var before:=session.items.snapshot()
  for material in recipe.chopping:
   for n in range(int(recipe.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
  check.is_true(not session.workflow.act(id,&"pan_stir").ok)
  check.is_true(not session.workflow.act(id,&"pan_add",{"material":"sugar"}).ok)
  check.is_true(session.workflow.act(id,&"pan_add",{"material":"oil"}).ok)
  check.is_true(not session.workflow.act(id,&"pan_add",{"material":"oil"}).ok)
  check.equal(session.workflow.progress_view(id).pan_loaded,["oil"])
  check.equal(session.items.snapshot(),before)
  var seconds:=float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  check.is_true(not session.workflow.act(id,&"prepare_batch").ok)
  check.equal(session.items.snapshot(),before)
  var invalid:=session.workflow.snapshot();invalid.jobs[str(id)].pan_loaded.append("oil")
  check.is_true(not session.workflow.restore(invalid).ok)
  for input in recipe.inputs:
   if input.definition_id!="oil":check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
  check.is_true(session.workflow.act(id,&"prepare_batch").ok)
  check.equal(session.workflow.job(id).step_results[0].pan_loaded,session.workflow.job(id).pan_loaded)
  for input in recipe.inputs:
   var before_qty:=0
   for item in before.items.values():
    if item.definition_id==input.definition_id:before_qty+=int(item.quantity)
   var after_qty:=0
   for item in session.items.instances(StringName(input.definition_id)):after_qty+=int(item.quantity)
   check.equal(before_qty-after_qty,int(input.quantity))
  check.is_true(not session.workflow.act(id,&"pan_add",{"material":"oil"}).ok)
  check.is_true(session.workflow.act(id,&"heat:off").ok)
  check.is_true(not session.workflow.act(id,&"pan_stir").ok)
  check.is_true(session.workflow.act(id,&"heat:medium").ok)
  if complete:
   check.is_true(session.workflow.act(id,&"pan_stir").ok)
   var codec:=SaveCodec.new();tree.root.add_child(codec)
   var restored:=await codec.create_candidate(codec.encode(session),config,tree.root)
   check.is_true(restored.ok)
   if restored.ok:session.queue_free();session=restored.details.session
   codec.queue_free()
   check.equal(session.workflow.progress_view(id).pan_turns,1)
   for n in range(1,int(recipe.pan_workspace.stir_target)):check.is_true(session.workflow.act(id,&"pan_stir").ok)
   check.is_true(not session.workflow.act(id,&"pan_stir").ok)
  seconds=float(recipe.steps[1].duration);session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  var job:=session.workflow.job(id);check.equal(job.step_index,2);qualities.append(float(job.initial_quality))
  check.equal(job.heat,"low")
  check.equal(job.step_results[1].pan_turns,job.pan_turns)
  check.is_true(not session.workflow.act(id,&"pan_stir").ok)
  var forged:=session.workflow.snapshot();forged.jobs[str(id)].pan_turns=99
  check.is_true(not session.workflow.restore(forged).ok)
  check.is_true(session.workflow.act(id,&"serve").ok)
  check.equal(session.workflow.progress_view(id).portions,int(recipe.portions)-1)
  var held:=session.cooking.held_item()
  check.is_true(held!=null)
  if held!=null:check.is_true(session.cooking.take_held(held.id)!=null)
  check.is_true(session.workflow.act(id,&"cancel").ok)
  session.queue_free()
 check.equal(qualities.size(),2)
 if qualities.size()==2:check.near(qualities[1]-qualities[0],float(recipe.pan_workspace.stir_penalty))
 store.free();await tree.process_frame
