extends RefCounted

func run(check,tree) -> void:
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 for scenario in ["kebda","sausage","sausage_early"]:
  var early: bool=scenario=="sausage_early"
  var recipe_id: String="sausage" if early else scenario
  check.case("live_additions_"+scenario)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  _approach(session)
  var recipe: Dictionary=store.section("recipe_workflows")[recipe_id]
  var grants: Dictionary={}
  for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)
  var plan:=session.menu.plan(StringName(recipe_id));check.is_true(plan.ok)
  if not plan.ok:session.queue_free();continue
  for input in plan.details.plan.inputs:grants[input.definition_id]=int(input.quantity)*int(recipe.portions)
  check.is_true(session.inventory.restock_legacy(grants,"starter").ok)
  check.is_true(session.workflow.mount_cookware(&"kebda",&"starter_frying_pan",&"kiosk").ok)
  var started:=session.workflow.start(StringName(recipe_id),&"kiosk",PackedStringArray(["kebda"]))
  check.is_true(started.ok)
  if not started.ok:session.queue_free();continue
  var id:=StringName(started.details.job_id)
  var before:=session.items.snapshot()
  var late: Dictionary=recipe.pan_workspace.late_additions
  for material in recipe.chopping:
   for _n in range(int(recipe.chopping[material])):check.is_true(session.workflow.act(id,&"chop",{"material":material}).ok)
  var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(&"kebda")
  var pan:=panel._progress[0].get("pan_workspace") as PanWorkspace
  check.is_true(pan!=null)
  if pan==null:panel.queue_free();session.queue_free();continue
  for input in recipe.inputs:
   if not late.has(input.definition_id):pan._buttons[input.definition_id].pressed.emit()
  check.equal(session.items.snapshot(),before)
  _advance(session,float(recipe.steps[0].duration));panel._update_progress()
  check.is_true(not pan._start.disabled);pan._start.pressed.emit();panel._refresh()
  check.equal(session.workflow.progress_view(id).kind,"passive_heat")
  check.is_true(not session.workflow.job(id).inputs_consumed)
  for input in recipe.inputs:
   var material: String=input.definition_id
   check.equal(_quantity(before,material)-_quantity(session.items.snapshot(),material),0 if late.has(material) else int(input.quantity))
  check.is_true(IngredientLots.validate_session(session).ok)
  check.is_true(not session.workflow.act(id,&"serve").ok)
  var base:=float(recipe.steps[1].duration)
  if early:
   _advance(session,base*0.5);panel._update_progress()
   pan=panel._progress[0].get("pan_workspace") as PanWorkspace
   check.is_true(pan._art.ambient_heat)
   pan._buttons.green_pepper.pressed.emit()
   check.equal(session.workflow.progress_view(id).heat,"medium")
   check.is_true(session.workflow.job(id).inputs_consumed)
   check.near(float(session.workflow.progress_view(id).duration),base)
   check.near(float(session.workflow.job(id).pan_additions.green_pepper.elapsed),base*0.5)
   check.equal(_quantity(before,"green_pepper")-_quantity(session.items.snapshot(),"green_pepper"),int(recipe.batch_sizes[str(int(recipe.default_batch_size))].green_pepper))
   _advance(session,base*0.5);check.equal(session.workflow.progress_view(id).kind,"batch_hold")
   check.is_true(session.workflow.act(id,&"serve").ok);check.is_true(IngredientLots.validate_session(session).ok)
   panel.queue_free();session.queue_free();continue
  panel.hide();session.player_ground=Vector2(100,100)
  _advance(session,base+10)
  var waiting:=session.workflow.progress_view(id)
  check.equal(waiting.kind,"passive_heat");check.near(float(waiting.elapsed),base);check.equal(waiting.heat,"off");check.is_true(waiting.pan_waiting)
  check.is_true(not session.workflow.act(id,&"pan_add",{"material":"green_pepper"}).ok)
  _approach(session);panel.present(&"kebda")
  check.is_true(not session.workflow.act(id,&"heat:medium").ok)
  check.is_true(session.workflow.station_status(&"kebda").pan_waiting)
  check.is_true(StationController.new(session.cooking).status_label(&"kebda",true).contains(UiText.localized("pan.waiting_short",{},"Waiting for ingredients")))
  var codec:=SaveCodec.new();tree.root.add_child(codec)
  var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  var restored:=await codec.create_candidate(decoded.details.data,config,tree.root) if decoded.ok else ActionResult.failure(ActionResult.Code.INVALID_CONTENT,&"invalid_save")
  check.is_true(restored.ok)
  if not restored.ok:print("LIVE RESTORE ",restored.message_key," ",restored.details);codec.queue_free();panel.queue_free();session.queue_free();continue
  panel.queue_free();session.queue_free();session=restored.details.session
  panel=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(&"kebda")
  pan=panel._progress[0].get("pan_workspace") as PanWorkspace
  check.is_true(pan!=null and pan._buttons.has("green_pepper"))
  if pan==null:codec.queue_free();panel.queue_free();session.queue_free();continue
  check.is_true(pan._heat_buttons.medium.disabled)
  # Exercise real drag/drop handler and press fallback on actual workbench.
  var payload: Dictionary=pan._buttons.green_pepper.payload
  var drop_point:=pan._art.size*0.5
  if pan._art.size.x<=0 or pan._art.size.y<=0:pan._art.size=Vector2(360,176);drop_point=pan._art.size*0.5
  check.is_true(pan._art._can_drop_data(drop_point,payload))
  pan._art._drop_data(drop_point,payload)
  check.is_true("green_pepper" in session.workflow.progress_view(id).pan_loaded)
  check.equal(pan._art.feedback_subject,"green_pepper")
  var after:=session.items.snapshot()
  check.is_true(not session.workflow.act(id,&"pan_add",{"material":"green_pepper"}).ok);check.equal(session.items.snapshot(),after)
  var forged:=session.workflow.snapshot();forged.jobs[str(id)].pan_additions.green_pepper.elapsed=base+1
  check.is_true(not session.workflow.restore(forged).ok)
  check.is_true(IngredientLots.validate_session(session).ok)
  if recipe_id=="kebda":
   # Cancellation releases the unadded seasoning only, never refunds the pan.
   var checkpoint:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)))
   var copy:=await codec.create_candidate(checkpoint.details.data,config,tree.root)
   check.is_true(copy.ok)
   if copy.ok:
    var cancelled: GameSession=copy.details.session
    check.is_true(cancelled.workflow.act(id,&"cancel").ok)
    check.equal(_quantity(cancelled.items.snapshot(),"green_pepper"),_quantity(after,"green_pepper"))
    check.equal(_quantity(cancelled.items.snapshot(),"liver_seasoning"),_quantity(before,"liver_seasoning"))
    check.is_true(IngredientLots.validate_session(cancelled).ok)
    var cancelled_save:=SaveCodec.decode_text(StableJson.stringify(codec.encode(cancelled)))
    var cancelled_copy:=await codec.create_candidate(cancelled_save.details.data,config,tree.root)
    check.is_true(cancelled_copy.ok)
    if cancelled_copy.ok:cancelled_copy.details.session.queue_free()
    else:print("CANCEL RESTORE ",cancelled_copy.message_key," ",cancelled_copy.details)
    cancelled.queue_free()
   panel._refresh();pan=panel._progress[0].get("pan_workspace") as PanWorkspace
   pan._buttons.liver_seasoning.pressed.emit()
  check.is_true(session.workflow.job(id).inputs_consumed)
  for input in recipe.inputs:check.equal(_quantity(before,input.definition_id)-_quantity(session.items.snapshot(),input.definition_id),int(input.quantity))
  var target:=base*1.25
  check.near(float(session.workflow.progress_view(id).duration),target)
  check.near(float(session.workflow.station_status(&"kebda").step.duration),target)
  check.is_true(StationController.new(session.cooking).status_label(&"kebda",true).contains(UiText.localized("pan.paused_short",{},"Cooking paused")))
  check.is_true(session.workflow.act(id,&"heat:medium").ok)
  _advance(session,base*0.25-0.1);check.equal(session.workflow.progress_view(id).kind,"passive_heat")
  _advance(session,0.1);check.equal(session.workflow.progress_view(id).kind,"batch_hold")
  check.is_true(session.workflow.act(id,&"serve").ok)
  check.is_true(IngredientLots.validate_session(session).ok)
  var finish:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)))
  var finished:=await codec.create_candidate(finish.details.data,config,tree.root)
  check.is_true(finished.ok)
  if finished.ok:finished.details.session.queue_free()
  else:print("FINISH RESTORE ",finished.message_key," ",finished.details)
  codec.queue_free();panel.queue_free();session.queue_free()
 store.free();await tree.process_frame

func _quantity(state: Dictionary,material: String) -> int:
 var amount:=0
 for item in state.items.values():
  if item.definition_id==material:amount+=int(item.quantity)
 return amount
func _approach(session: GameSession) -> void:
 var ground:=session.spaces.ground(&"kebda")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
func _advance(session: GameSession,minutes: float) -> void:
 session.workflow.tick(session.clock.elapse_minutes(minutes))
