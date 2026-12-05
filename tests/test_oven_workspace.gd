extends RefCounted
const Fixture=preload("res://tests/support/oven_fixture.gd")
func run(check,tree) -> void:
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 for definition_id in ["oven","gas_oven","baladi_oven"]:
  check.case("oven_workspace_"+definition_id)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  var equipped:=Fixture.equip(session,definition_id);check.is_true(equipped.ok)
  if not equipped.ok:print("EQUIP ",equipped.message_key,equipped.details);session.queue_free();continue
  var recipe: Dictionary=store.section("recipe_workflows").potato_baked
  Fixture.approach(session)
  var started:=session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(Fixture.OVEN)]));check.is_true(started.ok)
  if not started.ok:print("START ",started.message_key,started.details);session.queue_free();continue
  var id:=StringName(started.details.job_id)
  var before:=session.items.snapshot()
  var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(Fixture.OVEN)
  var workspace:=_workspace(panel);check.is_true(workspace!=null)
  if workspace==null:panel.queue_free();session.queue_free();continue
  check.equal(workspace._art._state.device,definition_id)
  check.equal(workspace._kind,"prepare");check.is_true(workspace._advance.disabled);check.is_true(not panel.get_meta("gameplay_overlay"))
  workspace._advance.pressed.emit();check.equal(session.items.snapshot(),before)
  Fixture.advance(session,float(recipe.steps[0].duration));panel._update_progress();check.is_true(not workspace._advance.disabled)
  var ground:=session.player_ground;session.player_ground+=Vector2(100,100)
  workspace._advance.pressed.emit();check.equal(session.items.snapshot(),before);session.player_ground=ground
  workspace._advance.pressed.emit();panel._refresh()
  var batch:=StringName(session.workflow.job(id).bowl_id)
  for input in recipe.inputs:
   var qty:=0
   for item in before.items.values():
    if item.definition_id==input.definition_id:qty+=int(item.quantity)
   var remaining:=0
   for item in session.items.instances(StringName(input.definition_id)):remaining+=int(item.quantity)
   check.equal(qty-remaining,int(input.quantity))
  workspace=_workspace(panel);check.equal(workspace._kind,"passive_heat");check.equal(session.inventory.held_id(),&"");check.equal(session.items.get_item(batch).container_id,str(Fixture.OVEN)+":batch")
  var job_before:=session.workflow.snapshot();session.player_ground+=Vector2(100,100);workspace._heat_buttons.off.pressed.emit();check.equal(session.workflow.snapshot(),job_before);session.player_ground=ground
  workspace._heat_buttons.off.pressed.emit();panel._refresh();workspace=_workspace(panel)
  var elapsed: float=session.workflow.progress_view(id).elapsed
  Fixture.advance(session,60);panel._update_progress();check.equal(session.workflow.progress_view(id).elapsed,elapsed);check.equal(workspace._status.text,UiText.localized("oven.paused"))
  workspace._heat_buttons.medium.pressed.emit();panel._refresh();Fixture.advance(session,float(recipe.steps[-2].duration));panel._refresh();workspace=_workspace(panel)
  check.equal(workspace._kind,"batch_hold");check.equal(session.workflow.progress_view(id).portions,int(recipe.portions));check.equal(session.workflow.progress_view(id).heat,"off")
  check.is_true(not workspace._serve.disabled);workspace._serve.pressed.emit();panel._refresh();workspace=_workspace(panel)
  check.equal(session.workflow.progress_view(id).portions,int(recipe.portions)-1)
  var food:=session.cooking.held_item();check.is_true(food!=null)
  if food!=null:check.equal(food.food_id,&"potato_baked");check.equal(food.batch_id,batch)
  check.is_true(workspace._serve.disabled)
  var codec:=SaveCodec.new();tree.root.add_child(codec);var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  if decoded.ok:
   var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
   if restored.ok:
    var candidate:GameSession=restored.details.session;check.equal(candidate.workflow.progress_view(id).portions,int(recipe.portions)-1);check.equal(candidate.cooking.held_item().food_id,&"potato_baked")
    check.is_true(candidate.inventory.discard_held().ok);Fixture.approach(candidate);Fixture.advance(candidate,1440)
    panel.queue_free();panel=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),candidate);panel.present(Fixture.OVEN);workspace=_workspace(panel)
    check.is_true(not candidate.workflow.progress_view(id).sellable);check.is_true(workspace._serve.disabled)
    var unchanged:=candidate.items.snapshot();workspace._serve.pressed.emit();check.equal(candidate.items.snapshot(),unchanged);check.equal(candidate.workflow.progress_view(id).portions,int(recipe.portions)-1)
    candidate.queue_free()
   else:print("RESTORE ",restored.message_key,restored.details)
  codec.queue_free();panel.queue_free();session.queue_free();await tree.process_frame
 store.free()
func _workspace(panel: RecipePanel) -> HeatedBatchWorkspace:
 return panel._progress[0].get("oven_workspace") as HeatedBatchWorkspace if not panel._progress.is_empty() else null
