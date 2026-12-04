extends RefCounted
const Fixture=preload("res://tests/support/fryer_fixture.gd")
func run(check,tree) -> void:
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 for scenario in ["potato_fried","kebda_pane_drag","kebda_pane_press"]:
  var recipe_id: String="potato_fried" if scenario=="potato_fried" else "kebda_pane"
  check.case("fryer_workspace_"+scenario)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  var equipped:=Fixture.equip(session,recipe_id);check.is_true(equipped.ok)
  if not equipped.ok:print("EQUIP ",equipped.message_key,equipped.details);session.queue_free();continue
  var recipe: Dictionary=store.section("recipe_workflows")[recipe_id]
  var portable: bool=recipe_id=="kebda_pane"
  var station: StringName=Fixture.COUNTER if portable else Fixture.FRYER
  Fixture.approach(session,station)
  var devices:=PackedStringArray([str(Fixture.COUNTER),str(Fixture.FRYER)] if portable else [str(Fixture.FRYER)])
  var started:=session.workflow.start(StringName(recipe_id),&"kiosk",devices);check.is_true(started.ok)
  if not started.ok:print("START ",started.message_key,started.details);session.queue_free();continue
  var id:=StringName(started.details.job_id)
  var before:=session.items.snapshot()
  var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(station)
  var workspace:=_workspace(panel);check.is_true(workspace!=null)
  if workspace==null:panel.queue_free();session.queue_free();continue
  check.equal(workspace._kind,"prepare");check.is_true(workspace._advance.disabled);check.is_true(not panel.get_meta("gameplay_overlay"))
  workspace._advance.pressed.emit();check.equal(session.items.snapshot(),before)
  Fixture.advance(session,float(recipe.steps[0].duration));panel._update_progress();check.is_true(not workspace._advance.disabled)
  workspace._advance.pressed.emit();panel._refresh()
  var batch:=StringName(session.workflow.job(id).bowl_id)
  for input in recipe.inputs:
   var qty:=0
   for item in before.items.values():
    if item.definition_id==input.definition_id:qty+=int(item.quantity)
   var remaining:=0
   for item in session.items.instances(StringName(input.definition_id)):remaining+=int(item.quantity)
   check.equal(qty-remaining,int(input.quantity))
  if portable:
   check.equal(session.inventory.held_id(),batch);Fixture.approach(session,Fixture.FRYER);panel.present(Fixture.FRYER);workspace=_workspace(panel)
   check.equal(workspace._kind,"transfer");check.is_true(not workspace._advance.disabled)
   var payload:=workspace._source.payload.duplicate(true);var stale:=payload.duplicate(true);stale.item_id="wrong"
   workspace._art.size=Vector2(360,140)
   check.is_true(workspace._art._can_drop_data(Vector2(180,70),payload));check.is_true(not workspace._art._can_drop_data(Vector2(10,10),payload));check.is_true(not workspace._accepts(stale))
   var ground:=session.player_ground;session.player_ground+=Vector2(100,100);check.is_true(not workspace._accepts(payload))
   var before_load:=session.items.snapshot();workspace._advance.pressed.emit();check.equal(session.items.snapshot(),before_load);session.player_ground=ground
   check.equal(workspace._advance.pressed.get_connections().size(),1)
   if scenario=="kebda_pane_drag":workspace._art._drop_data(Vector2(180,70),payload)
   else:workspace._advance.pressed.emit()
   panel._refresh()
   check.is_true(not workspace._accepts(payload))
  workspace=_workspace(panel);check.equal(workspace._kind,"passive_heat");check.equal(session.inventory.held_id(),&"");check.equal(session.items.get_item(batch).container_id,str(Fixture.FRYER)+":batch")
  workspace._heat_buttons.off.pressed.emit();panel._refresh();workspace=_workspace(panel)
  var elapsed: float=session.workflow.progress_view(id).elapsed
  Fixture.advance(session,60);panel._update_progress();check.equal(session.workflow.progress_view(id).elapsed,elapsed);check.equal(workspace._status.text,UiText.localized("fryer.paused"))
  workspace._heat_buttons.medium.pressed.emit();panel._refresh();Fixture.advance(session,float(recipe.steps[-2].duration));panel._refresh();workspace=_workspace(panel)
  check.equal(workspace._kind,"batch_hold");check.equal(session.workflow.progress_view(id).portions,int(recipe.portions));check.equal(session.workflow.progress_view(id).heat,"off")
  check.is_true(not workspace._serve.disabled);workspace._serve.pressed.emit();panel._refresh();workspace=_workspace(panel)
  check.equal(session.workflow.progress_view(id).portions,int(recipe.portions)-1)
  var food:=session.cooking.held_item();check.is_true(food!=null)
  if food!=null:check.equal(food.food_id,StringName(recipe_id));check.equal(food.batch_id,batch)
  check.is_true(workspace._serve.disabled)
  var codec:=SaveCodec.new();tree.root.add_child(codec);var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  if decoded.ok:
   var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
   if restored.ok:
    var candidate:GameSession=restored.details.session;check.equal(candidate.workflow.progress_view(id).portions,int(recipe.portions)-1);check.equal(candidate.cooking.held_item().food_id,StringName(recipe_id))
    check.is_true(candidate.inventory.discard_held().ok);Fixture.approach(candidate,Fixture.FRYER);Fixture.advance(candidate,1440)
    panel.queue_free();panel=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),candidate);panel.present(Fixture.FRYER);workspace=_workspace(panel)
    check.is_true(not candidate.workflow.progress_view(id).sellable);check.is_true(workspace._serve.disabled)
    var unchanged:=candidate.items.snapshot();workspace._serve.pressed.emit();check.equal(candidate.items.snapshot(),unchanged);check.equal(candidate.workflow.progress_view(id).portions,int(recipe.portions)-1)
    candidate.queue_free()
   else:print("RESTORE ",restored.message_key,restored.details)
  codec.queue_free();panel.queue_free();session.queue_free();await tree.process_frame
 store.free()
func _workspace(panel: RecipePanel) -> FryerWorkspace:
 return panel._progress[0].get("fryer_workspace") as FryerWorkspace if not panel._progress.is_empty() else null
