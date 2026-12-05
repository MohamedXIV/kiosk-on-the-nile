extends RefCounted
const Fixture=preload("res://tests/support/fryer_fixture.gd")
func run(check,tree) -> void:
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var definitions:=store.section("foods")
 var invalid:=definitions.duplicate(true);invalid.potato_fried.fried_texture.soft_minutes=0
 check.is_true(not FoodRegistry.validate(invalid).ok)
 check.is_true(FoodFreshness.texture_view({},60).is_empty())
 for scenario in ["potato_fried","kebda_pane_drag","kebda_pane_press"]:
  var recipe_id: String="potato_fried" if scenario=="potato_fried" else "kebda_pane"
  check.case("fryer_workspace_"+scenario)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  var equipped:=Fixture.equip(session,recipe_id);check.is_true(equipped.ok)
  if not equipped.ok:print("EQUIP ",equipped.message_key,equipped.details);session.queue_free();continue
  var recipe: Dictionary=store.section("recipe_workflows")[recipe_id]
  var invalid_recipe:=recipe.duplicate(true);invalid_recipe.hold_heat="low"
  check.is_true(not RecipeProcesses.validate(invalid_recipe,session.items).ok)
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
  check.equal(session.workflow.progress_view(id).texture_stage,"crisp")
  check.is_true(workspace._heat_buttons.is_empty())
  var ready_snapshot:=session.items.snapshot()
  check.is_true(not session.workflow.act(id,&"heat:low").ok);check.equal(session.items.snapshot(),ready_snapshot)
  check.is_true(not workspace._serve.disabled);workspace._serve.pressed.emit();panel._refresh();workspace=_workspace(panel)
  check.equal(session.workflow.progress_view(id).portions,int(recipe.portions)-1)
  var food:=session.cooking.held_item();check.is_true(food!=null)
  if food!=null:check.equal(food.food_id,StringName(recipe_id));check.equal(food.batch_id,batch)
  check.is_true(workspace._serve.disabled)
  var profile: Dictionary=definitions[recipe_id].fried_texture
  var fresh:=session.cooking.freshness(food)
  check.equal(fresh.texture_stage,"crisp");check.is_true(fresh.sellable)
  var origin:=food.prepared_at
  # Cold storage slows exposure, not the irreversible clock since frying.
  Fixture.approach(session,&"kiosk_fridge");check.is_true(session.inventory.store_held(&"kiosk_fridge:cold").ok)
  session.workflow.tick(session.clock.elapse_minutes(float(profile.crisp_minutes)+1))
  Fixture.approach(session,&"kiosk_fridge");check.is_true(session.inventory.pick_up_storage(food.id).ok)
  food=session.cooking.held_item();check.equal(food.prepared_at,origin)
  var softening:=session.cooking.freshness(food);check.equal(softening.texture_stage,"softening");check.is_true(softening.present_quality<fresh.present_quality)
  check.is_true(float(softening.age)<session.clock.world_minutes-origin)
  session.workflow.tick(session.clock.elapse_minutes(float(profile.soft_minutes)))
  var soft:=session.cooking.freshness(food);check.equal(soft.texture_stage,"soft");check.is_true(soft.sellable and soft.present_quality<softening.present_quality)
  Fixture.approach(session,Fixture.FRYER);panel._update_progress()
  check.equal(session.workflow.progress_view(id).texture_stage,"soft");check.is_true(session.workflow.progress_view(id).sellable)
  check.is_true(workspace._status.text.contains(UiText.localized("fryer.texture.soft")))
  check.equal(workspace._art._state.texture_stage,"soft")
  check.is_true(ItemText.freshness(session,session.items.get_item(food.id).attributes).contains(UiText.localized("fryer.texture.soft")))
  var frozen:=session.workflow.snapshot();var legacy:=frozen.duplicate(true)
  legacy.jobs[str(id)].definition.erase("batch_sizes");legacy.jobs[str(id)].definition.erase("default_batch_size")
  var rejected:=session.workflow.restore(legacy);check.is_true(not rejected.ok);check.equal(rejected.message_key,&"incompatible_fryer_batch");check.equal(session.workflow.snapshot(),frozen)
  var forged:=frozen.duplicate(true);forged.jobs[str(id)].heat="low"
  check.is_true(not session.workflow.restore(forged).ok);check.equal(session.workflow.snapshot(),frozen)
  var codec:=SaveCodec.new();tree.root.add_child(codec);var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  if decoded.ok:
   var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
   if restored.ok:
    var candidate:GameSession=restored.details.session;check.equal(candidate.workflow.progress_view(id).portions,int(recipe.portions)-1);check.equal(candidate.cooking.held_item().food_id,StringName(recipe_id))
    var restored_age:=candidate.cooking.freshness(candidate.cooking.held_item());check.equal(restored_age.texture_stage,"soft");check.near(restored_age.present_quality,soft.present_quality)
    check.is_true(candidate.inventory.discard_held().ok);Fixture.approach(candidate,Fixture.FRYER)
    if scenario=="kebda_pane_drag":
     check.is_true(candidate.workflow.act(id,&"serve").ok)
     var second:=candidate.cooking.held_item();check.equal(second.prepared_at,origin);check.equal(candidate.cooking.freshness(second).texture_stage,"soft");check.equal(candidate.workflow.job(id).status,"completed")
     check.is_true(not candidate.workflow.act(id,&"serve").ok)
     var second_age:=candidate.cooking.freshness(second);check.is_true(second_age.present_quality<fresh.present_quality)
     var visit:=candidate.visitors.spawn(&"amgad");check.is_true(visit!=null)
     if visit!=null:
      visit.phase=&"staying";visit.pose.ground=candidate.player_ground
      candidate.service.quote_provider=func(_visit,_food):return candidate.menu.quote(second.variant_id)
      var order:=candidate.service.place_order(visit.id,second.food_id);check.is_true(order!=null)
      if order!=null:
       visit.order_id=order.id;check.is_true(candidate.service.complete(order.id,&"paid").ok)
       check.equal(order.served_quality,int(second_age.grade))
       candidate.clock.elapse_minutes(float(store.section("customer_experience").taste_delay_minutes))
       var tasted:=candidate.customer_experience.confirm_taste(order,candidate.character_life,candidate.foods,candidate.menu)
       check.is_true(tasted.ok and tasted.details.get("tasted",false));check.is_true(candidate.customer_experience.validate_tastes(candidate).ok)
       var saved:=SaveCodec.decode_text(StableJson.stringify(codec.encode(candidate)));check.is_true(saved.ok)
       if saved.ok:
        var verified:=await codec.create_candidate(saved.details.data,config,tree.root);check.is_true(verified.ok)
        if verified.ok:verified.details.session.queue_free()
     candidate.queue_free();codec.queue_free();panel.queue_free();session.queue_free();await tree.process_frame;continue
    Fixture.advance(candidate,1440)
    panel.queue_free();panel=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),candidate);panel.present(Fixture.FRYER);workspace=_workspace(panel)
    check.is_true(not candidate.workflow.progress_view(id).sellable);check.is_true(workspace._serve.disabled)
    var unchanged:=candidate.items.snapshot();workspace._serve.pressed.emit();check.equal(candidate.items.snapshot(),unchanged);check.equal(candidate.workflow.progress_view(id).portions,int(recipe.portions)-1)
    candidate.queue_free()
   else:print("RESTORE ",restored.message_key,restored.details)
  codec.queue_free();panel.queue_free();session.queue_free();await tree.process_frame
 for recipe_id in ["potato_fried","kebda_pane"]:
  check.case("single_portion_"+recipe_id)
  var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
  check.is_true(Fixture.equip(session,recipe_id).ok)
  var portable: bool=recipe_id=="kebda_pane"
  var station: StringName=Fixture.COUNTER if portable else Fixture.FRYER
  Fixture.approach(session,station)
  var devices:=PackedStringArray([str(station),str(Fixture.FRYER)] if portable else [str(station)])
  var recipe: Dictionary=store.section("recipe_workflows")[recipe_id]
  var baseline:=session.items.snapshot()
  check.is_true(not session.workflow.start(StringName(recipe_id),&"kiosk",devices,false,{},{},3).ok);check.equal(session.items.snapshot(),baseline)
  var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(station)
  var picker: OptionButton=null
  for control in panel.find_children("*","OptionButton",true,false):
   if control.get_meta("recipe_focus","")==recipe_id+":batch_size":picker=control
  check.is_true(picker!=null)
  if picker==null:panel.queue_free();session.queue_free();continue
  check.equal(picker.item_count,2);check.equal(picker.get_item_metadata(0),1);picker.select(0);picker.item_selected.emit(0);panel._refresh()
  var button: Button=null
  for control in panel.find_children("*","Button",true,false):
   if control.get_meta("recipe_focus","")==recipe_id+":start":button=control
  check.is_true(button!=null and not button.disabled)
  if button==null or button.disabled:panel.queue_free();session.queue_free();continue
  button.pressed.emit();panel._refresh()
  var job:=session.workflow.active_at(station);check.is_true(not job.is_empty())
  if job.is_empty():panel.queue_free();session.queue_free();continue
  var id:=StringName(job.id);check.equal(job.definition.portions,1);recipe=job.definition;panel.queue_free()
  Fixture.advance(session,float(recipe.steps[0].duration));check.is_true(session.workflow.act(id,StringName(recipe.steps[0].action)).ok)
  for input in recipe.inputs:
   var qty:=0
   for item in baseline.items.values():
    if item.definition_id==input.definition_id:qty+=int(item.quantity)
   var remaining:=0
   for item in session.items.instances(StringName(input.definition_id)):remaining+=int(item.quantity)
   check.equal(qty-remaining,int(recipe.batch_sizes["1"][input.definition_id]))
  if portable:
   Fixture.approach(session,Fixture.FRYER);check.is_true(session.workflow.act(id,&"load").ok)
  Fixture.advance(session,float(recipe.steps[-2].duration));check.equal(session.workflow.progress_view(id).portions,1)
  check.is_true(session.workflow.act(id,&"serve").ok);check.equal(session.workflow.job(id).status,"completed");check.is_true(not session.workflow.act(id,&"serve").ok)
  check.equal(session.cooking.freshness(session.cooking.held_item()).texture_stage,"crisp")
  var codec:=SaveCodec.new();tree.root.add_child(codec);var decoded:=SaveCodec.decode_text(StableJson.stringify(codec.encode(session)));check.is_true(decoded.ok)
  if decoded.ok:
   var restored:=await codec.create_candidate(decoded.details.data,config,tree.root);check.is_true(restored.ok)
   if restored.ok:restored.details.session.queue_free()
  codec.queue_free();session.queue_free();await tree.process_frame
 store.free()
func _workspace(panel: RecipePanel) -> FryerWorkspace:
 return panel._progress[0].get("fryer_workspace") as FryerWorkspace if not panel._progress.is_empty() else null
