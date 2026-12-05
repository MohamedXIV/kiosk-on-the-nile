extends RefCounted
func run(check,tree) -> void:
 check.case("straight_cut_requires_a_complete_stroke_in_one_lane")
 var gesture:=StraightCutGesture.new();var lane:=Rect2(0,0,20,100)
 check.is_true(not gesture.begin(Vector2(10,50),lane))
 check.is_true(gesture.begin(Vector2(10,5),lane))
 for y in [20,40,20,40]:check.is_true(not gesture.feed(Vector2(10,y)))
 check.is_true(not gesture.feed(Vector2(50,80)))
 check.is_true(not gesture.feed(Vector2(10,95)))
 for pair in [[5,95],[95,5]]:
  check.is_true(gesture.begin(Vector2(10,pair[0]),lane))
  check.is_true(gesture.feed(Vector2(10,pair[1])))
  check.is_true(not gesture.feed(Vector2(10,pair[1])))
 check.case("chopping_is_job_owned_and_changes_real_batch_quality")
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
  check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
  check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
  var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]))
  check.is_true(started.ok)
  if not started.ok:session.queue_free();continue
  var id:=StringName(started.details.job_id);var before:=session.items.snapshot()
  check.is_true(not session.workflow.act(id,&"chop",{"material":"oil"}).ok)
  check.is_true(not session.workflow.act(id,&"chop",{"material":"onion","count":99}).ok)
  check.is_true(session.workflow.act(id,&"chop",{"material":"onion"}).ok)
  check.equal(session.workflow.progress_view(id).chop_counts.onion,1)
  var forged:=session.workflow.snapshot();forged.jobs[str(id)].chop_counts.onion=99
  check.is_true(not session.workflow.restore(forged).ok)
  check.equal(session.workflow.progress_view(id).chop_counts.onion,1)
  if complete:
   var codec:=SaveCodec.new();tree.root.add_child(codec)
   var restored:=await codec.create_candidate(codec.encode(session),config,tree.root)
   check.is_true(restored.ok)
   if restored.ok:session.queue_free();session=restored.details.session
   codec.queue_free()
   check.equal(session.workflow.progress_view(id).chop_counts.onion,1)
   for material in recipe.chopping:
    for n in range(int(session.workflow.progress_view(id).chop_counts[material]),int(recipe.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
   check.is_true(not session.workflow.act(id,&"chop",{"material":"onion"}).ok)
  check.equal(session.items.snapshot(),before)
  var seconds:=float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  for input in recipe.inputs:check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
  check.is_true(session.workflow.act(id,&"prepare_batch").ok)
  var job:=session.workflow.job(id)
  check.equal(job.step_results[0].chop_counts,job.chop_counts)
  check.equal(job.step_results[0].grade,3 if complete else 2)
  check.is_true(not session.workflow.act(id,&"chop",{"material":"onion"}).ok)
  for input in recipe.inputs:
   var before_qty:=0
   for item in before.items.values():
    if item.definition_id==input.definition_id:before_qty+=int(item.quantity)
   var after_qty:=0
   for item in session.items.instances(StringName(input.definition_id)):after_qty+=int(item.quantity)
   check.equal(before_qty-after_qty,int(input.quantity))
  seconds=float(recipe.steps[1].duration);session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  job=session.workflow.job(id);check.equal(job.step_index,2);qualities.append(float(job.initial_quality))
  check.is_true(session.workflow.act(id,&"cancel").ok)
  session.queue_free()
 check.equal(qualities.size(),2)
 if qualities.size()==2:check.is_true(qualities[1]>qualities[0])
 store.free();await tree.process_frame
