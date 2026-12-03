extends RefCounted
func run(check,tree) -> void:
 check.case("authored_batch_sizes_reserve_and_yield_exact_quantities")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 check.equal(BatchSizing.sizes(recipe),[1,3,6]);check.is_true(BatchSizing.valid(recipe))
 var bad:=recipe.duplicate(true);bad.batch_sizes["6"].oil=0;check.is_true(not BatchSizing.valid(bad))
 for count in [1,6]:
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  var ground:=session.spaces.ground(&"kebda")
  for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
   var point: Vector2=ground+direction
   if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
  var scaled:=BatchSizing.apply(recipe,count);check.is_true(scaled.ok)
  var definition: Dictionary=scaled.details.definition
  check.equal(definition.portions,count);check.equal(definition.inputs[0].quantity,count*100)
  var supplies: Dictionary={}
  for input in definition.inputs:supplies[input.definition_id]=int(input.quantity)
  var plan:=session.menu.plan(&"kebda");check.is_true(plan.ok)
  if plan.ok:
   for input in plan.details.plan.inputs:supplies[input.definition_id]=int(input.quantity)*count
  check.is_true(session.inventory.restock_legacy(supplies,"starter").ok)
  check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
  if count==1:
   var stock:=session.inventory.stock_count(&"kiosk",&"kebda_portion")
   if stock>=600:check.is_true(session.inventory.debit_legacy(&"kebda_portion",stock-100).ok)
   var before_large:=session.items.snapshot()
   check.is_true(not session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]),false,{}, {}, 6).ok)
   check.equal(session.items.snapshot(),before_large)
  var baseline:=session.items.snapshot()
  check.is_true(not session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]),false,{}, {}, 7).ok)
  check.equal(session.items.snapshot(),baseline)
  var offers:=session.workflow.available_recipes(&"kiosk",&"kebda",{}, {"kebda":count})
  var found:=false
  for offer in offers:
   if offer.id=="kebda":found=true;check.is_true(offer.available);check.equal(offer.definition.portions,count)
  check.is_true(found)
  var started:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]),count==1,{}, {}, count)
  check.is_true(started.ok)
  if not started.ok:session.queue_free();continue
  var id:=StringName(started.details.job_id)
  check.equal(session.workflow.job(id).definition.selected_batch_size,count)
  for input in definition.inputs:
   var before:=0
   for item in baseline.items.values():
    if item.definition_id==input.definition_id:before+=int(item.quantity)
   check.equal(session.inventory.stock_count(&"kiosk",StringName(input.definition_id)),before-int(input.quantity))
   check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
  var saved:=session.workflow.snapshot();check.is_true(session.workflow.restore(saved).ok)
  var forged:=saved.duplicate(true);forged.jobs[str(id)].definition.batch_sizes[str(count)].oil+=1;check.is_true(not session.workflow.restore(forged).ok)
  forged=saved.duplicate(true);forged.jobs[str(id)].definition.selected_batch_size=9;check.is_true(not session.workflow.restore(forged).ok)
  var seconds:=float(definition.steps[0].duration);session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  check.is_true(session.workflow.act(id,&"prepare_batch").ok)
  seconds=float(definition.steps[1].duration);session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  check.equal(session.workflow.progress_view(id).portions,count)
  for n in range(count):
   var served:=session.workflow.act(id,&"serve");check.is_true(served.ok)
   if not served.ok:break
   var held:=session.cooking.held_item();check.is_true(held!=null)
   if held!=null:check.is_true(session.cooking.take_held(held.id)!=null)
   check.equal(session.workflow.job(id).portions_served,n+1)
  check.equal(session.workflow.job(id).status,"completed");check.is_true(not session.workflow.act(id,&"serve").ok)
  check.is_true(session.workflow.restore(session.workflow.snapshot()).ok)
  session.queue_free()
 store.free();await tree.process_frame
