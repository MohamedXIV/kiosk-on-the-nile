extends RefCounted
const Oven=preload("res://tests/support/oven_fixture.gd")
const Fryer=preload("res://tests/support/fryer_fixture.gd")
func run(check,tree) -> void:
 check.case("authored_batch_sizes_reserve_and_yield_exact_quantities")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var recipe: Dictionary=store.section("recipe_workflows").kebda
 check.equal(BatchSizing.sizes(recipe),[1,3,6]);check.is_true(BatchSizing.valid(recipe))
 var bad:=recipe.duplicate(true);bad.batch_sizes["6"].oil=0;check.is_true(not BatchSizing.valid(bad))
 for recipe_id in ["kebda","sausage","ful","potato_baked","potato_fried","kebda_pane","kebda_pane_marinated"]:
  var authored: Dictionary=store.section("recipe_workflows")[recipe_id]
  var sizes:=BatchSizing.sizes(authored)
  check.is_true(sizes.size()>1)
  var previous:=0.0
  for size in sizes:
   var chosen:=BatchSizing.apply(authored,size);check.is_true(chosen.ok)
   if not chosen.ok:continue
   var selected: Dictionary=chosen.details.definition
   check.is_true(BatchSizing.valid(selected));check.is_true(BatchSizing.matches_authored(selected,authored))
   var duration: float=0.0
   for step in selected.steps:
    if step.kind=="passive_heat":duration=float(step.duration)
   check.is_true(duration>previous);previous=duration
  var invalid:=authored.duplicate(true);invalid.batch_process[str(sizes[0])].durations.clear();check.is_true(not BatchSizing.valid(invalid))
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
  check.equal(session.workflow.progress_view(id).duration,definition.steps[0].duration)
  check.equal(session.workflow.progress_view(id).pan_target,definition.pan_workspace.stir_target)
  for material in definition.chopping:
   for _cut in range(int(definition.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
   check.is_true(not session.workflow.act(id,&"chop",{"material":material}).ok)
  for input in definition.inputs:
   var before:=0
   for item in baseline.items.values():
    if item.definition_id==input.definition_id:before+=int(item.quantity)
   check.equal(session.inventory.stock_count(&"kiosk",StringName(input.definition_id)),before-int(input.quantity))
   check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
  var saved:=session.workflow.snapshot();check.is_true(session.workflow.restore(saved).ok)
  var forged:=saved.duplicate(true);forged.jobs[str(id)].definition.batch_sizes[str(count)].oil+=1;check.is_true(not session.workflow.restore(forged).ok)
  forged=saved.duplicate(true);forged.jobs[str(id)].definition.selected_batch_size=9;check.is_true(not session.workflow.restore(forged).ok)
  forged=saved.duplicate(true);forged.jobs[str(id)].definition.steps[1].duration=1;check.is_true(not session.workflow.restore(forged).ok)
  forged=saved.duplicate(true);forged.jobs[str(id)].definition.batch_process[str(count)].durations.cook=1;forged.jobs[str(id)].definition.steps[1].duration=1;check.is_true(not session.workflow.restore(forged).ok)
  forged=saved.duplicate(true);forged.jobs[str(id)].definition.erase("batch_process");check.equal(session.workflow.restore(forged).message_key,&"incompatible_batch_process")
  check.equal(session.workflow.snapshot(),saved)
  session.workflow.tick(session.clock.elapse_minutes(float(definition.steps[0].duration)-0.25))
  check.is_true(not session.workflow.act(id,&"prepare_batch").ok)
  session.workflow.tick(session.clock.elapse_minutes(0.25))
  check.is_true(session.workflow.act(id,&"prepare_batch").ok)
  for _turn in range(int(definition.pan_workspace.stir_target)):check.is_true(session.workflow.act(id,&"pan_stir").ok)
  check.is_true(not session.workflow.act(id,&"pan_stir").ok)
  session.workflow.tick(session.clock.elapse_minutes(float(definition.steps[1].duration)-0.25))
  check.equal(session.workflow.progress_view(id).kind,"passive_heat")
  check.is_true(not session.workflow.act(id,&"serve").ok)
  session.workflow.tick(session.clock.elapse_minutes(0.25))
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
 await _oven_capacity(check,tree,config,store)
 await _smaller_batches(check,tree,config,store)
 await _pan_capacity(check,tree,store)
 store.free();await tree.process_frame

func _oven_capacity(check,tree,config: SessionConfig,store: ContentStore) -> void:
 for definition_id in ["oven","baladi_oven"]:
  check.case("actual_oven_batch_capacity_"+definition_id)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  var equipped:=Oven.equip(session,definition_id);check.is_true(equipped.ok)
  if not equipped.ok:session.queue_free();continue
  var recipe: Dictionary=store.section("recipe_workflows").potato_baked
  var selected: Dictionary=BatchSizing.apply(recipe,4).details.definition
  var grants: Dictionary={"paper_plate":4}
  for input in selected.inputs:grants[input.definition_id]=input.quantity
  check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
  Oven.approach(session)
  var before:=session.items.snapshot();var jobs:=session.workflow.snapshot()
  var offers:=session.workflow.available_recipes(&"kiosk",Oven.OVEN,{}, {"potato_baked":4})
  var found: Dictionary={}
  for offer in offers:
   if offer.id=="potato_baked":found=offer;break
  check.is_true(not found.is_empty())
  if found.is_empty():session.queue_free();continue
  var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(Oven.OVEN)
  var picker: OptionButton=null
  for control in panel.find_children("*","OptionButton",true,false):
   if control.get_meta("recipe_focus","")=="potato_baked:batch_size":picker=control;break
  check.is_true(picker!=null)
  if picker==null:panel.queue_free();session.queue_free();continue
  check.equal(picker.item_count,3);picker.select(2);picker.item_selected.emit(2);panel._refresh()
  var button: Button=null
  for control in panel.find_children("*","Button",true,false):
   if control.get_meta("recipe_focus","")=="potato_baked:start":button=control;break
  check.is_true(button!=null)
  if button==null:panel.queue_free();session.queue_free();continue
  if definition_id=="oven":
   check.is_true(not found.available);check.equal(found.missing,&"batch_capacity_exceeded");check.equal(found.details.limit,2);check.is_true(button.disabled)
   var rejected:=session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(Oven.OVEN)]),false,{},{},4)
   check.equal(rejected.message_key,&"batch_capacity_exceeded");check.equal(session.items.snapshot(),before);check.equal(session.workflow.snapshot(),jobs)
  else:
   check.is_true(found.available);check.is_true(not button.disabled);button.pressed.emit();panel._refresh()
   var job:=session.workflow.active_at(Oven.OVEN);check.is_true(not job.is_empty())
   if not job.is_empty():
    var id:=StringName(job.id);check.equal(job.definition.portions,4);check.equal(job.definition.steps[1].duration,selected.steps[1].duration)
    var frozen:=session.workflow.snapshot();session.items._definitions.baladi_oven.batch_capacity=2
    check.equal(session.workflow.restore(frozen).message_key,&"batch_capacity_exceeded")
    session.items._definitions.baladi_oven.batch_capacity=4;check.is_true(session.workflow.restore(frozen).ok)
    session.workflow.tick(session.clock.elapse_minutes(float(selected.steps[0].duration)));check.is_true(session.workflow.act(id,&"prepare_batch").ok)
    session.workflow.tick(session.clock.elapse_minutes(float(selected.steps[1].duration)-0.25));check.equal(session.workflow.progress_view(id).kind,"passive_heat")
    session.workflow.tick(session.clock.elapse_minutes(0.25));check.equal(session.workflow.progress_view(id).portions,4)
    for n in range(4):
     check.is_true(session.workflow.act(id,&"serve").ok);check.is_true(session.inventory.discard_held().ok)
     check.equal(session.workflow.job(id).portions_served,n+1)
    check.equal(session.workflow.job(id).status,"completed");check.is_true(session.workflow.restore(session.workflow.snapshot()).ok)
  panel.queue_free();session.queue_free();await tree.process_frame

func _smaller_batches(check,tree,config: SessionConfig,store: ContentStore) -> void:
 for recipe_id in ["sausage","ful"]:
  check.case("scaled_owned_"+recipe_id)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  var portable: bool=recipe_id=="ful"
  var count:=2 if portable else 1
  var station:=&"counter_2" if portable else &"kebda"
  var utensil:=&"starter_ful_pot" if portable else &"starter_frying_pan"
  var recipe: Dictionary=store.section("recipe_workflows")[recipe_id]
  var chosen: Dictionary=BatchSizing.apply(recipe,count).details.definition
  var supplies: Dictionary={"paper_plate":count}
  for input in chosen.inputs:supplies[input.definition_id]=int(input.quantity)
  check.is_true(session.inventory.restock_legacy(supplies,"starter").ok)
  Fryer.approach(session,station)
  check.is_true(session.workflow.mount_cookware(station,utensil,&"kiosk").ok)
  var devices:=PackedStringArray([str(station),"kebda"] if portable else [str(station)])
  var started:=session.workflow.start(StringName(recipe_id),&"kiosk",devices,false,{},{},count);check.is_true(started.ok)
  if not started.ok:session.queue_free();continue
  var id:=StringName(started.details.job_id)
  var frozen: Dictionary=session.workflow.job(id).definition
  check.equal(frozen.portions,count);check.equal(frozen.steps[0].duration,chosen.steps[0].duration)
  var before:=session.items.snapshot()
  if not portable:
   for material in chosen.chopping:
    for _cut in range(int(chosen.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
   for input in chosen.inputs:check.is_true(session.workflow.act(id,&"pan_add",{"material":input.definition_id}).ok)
  session.workflow.tick(session.clock.elapse_minutes(float(chosen.steps[0].duration)))
  check.is_true(session.workflow.act(id,StringName(chosen.steps[0].action)).ok)
  for input in chosen.inputs:
   var initial:=0;var remaining:=0
   for item in before.items.values():
    if item.definition_id==input.definition_id:initial+=int(item.quantity)
   for item in session.items.instances(StringName(input.definition_id)):remaining+=int(item.quantity)
   check.equal(initial-remaining,int(input.quantity))
  if portable:
   session.workflow.tick(session.clock.elapse_minutes(float(chosen.steps[1].duration)));check.is_true(session.workflow.act(id,&"take_pot").ok)
   Fryer.approach(session,&"kebda");check.is_true(session.workflow.act(id,&"load").ok)
  else:
   for _turn in range(int(chosen.pan_workspace.stir_target)):check.is_true(session.workflow.act(id,&"pan_stir").ok)
  var minutes:=float(chosen.steps[-2].duration)
  session.workflow.tick(session.clock.elapse_minutes(minutes-0.25));check.equal(session.workflow.progress_view(id).kind,"passive_heat")
  var codec:=SaveCodec.new();tree.root.add_child(codec)
  var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  if decoded.ok:
   var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
   if restored.ok:
    var resumed: GameSession=restored.details.session
    check.near(float(resumed.workflow.progress_view(id).elapsed),minutes-0.25);check.equal(resumed.workflow.progress_view(id).duration,minutes);resumed.queue_free()
  codec.queue_free()
  session.workflow.tick(session.clock.elapse_minutes(0.25));check.equal(session.workflow.progress_view(id).portions,count)
  for n in range(count):
   check.is_true(session.workflow.act(id,&"serve",{"variant_id":recipe_id+"/plate/here","additions":[]}).ok);check.is_true(session.inventory.discard_held().ok)
   check.equal(session.workflow.job(id).portions_served,n+1)
  check.equal(session.workflow.job(id).status,"completed");check.equal(session.items.get_item(utensil).container_id,"kebda:cookware")
  session.queue_free();await tree.process_frame

func _pan_capacity(check,tree,store: ContentStore) -> void:
 check.case("mounted_pan_capacity_blocks_before_reservation")
 var fixture:=store.bundle();fixture.items.frying_pan.batch_capacity=3
 var config:=SessionConfig.new(fixture,store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
 Fryer.approach(session,&"kebda");check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
 var before:=session.items.snapshot();var jobs:=session.workflow.snapshot()
 var rejected:=session.workflow.start(&"kebda",&"kiosk",PackedStringArray(["kebda"]),false,{},{},6)
 check.equal(rejected.message_key,&"batch_capacity_exceeded");check.equal(rejected.details.limit,3)
 check.equal(session.items.snapshot(),before);check.equal(session.workflow.snapshot(),jobs);check.is_true(not session.equipment.is_busy(&"kebda"))
 session.queue_free();await tree.process_frame
