extends RefCounted
func run(check,tree) -> void:
 check.case("pot_workbench_executes_portable_ful_cycle_without_parallel_state")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)).ok);session.start_new();session.location_id=&"kiosk"
 var recipe: Dictionary=store.section("recipe_workflows").ful
 var counter:=&"counter_2";var burner:=&"kebda";var pot:=&"starter_ful_pot"
 var grants: Dictionary={}
 for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)
 var plan:=session.menu.plan(&"ful");check.is_true(plan.ok)
 if not plan.ok:session.queue_free();store.free();return
 for input in plan.details.plan.inputs:grants[input.definition_id]=int(grants.get(input.definition_id,0))+int(input.quantity)*int(recipe.portions)
 check.is_true(session.inventory.restock_legacy(grants,"starter").ok);_approach(session,counter)
 check.is_true(session.workflow.mount_cookware(counter,pot,&"kiosk").ok)
 var started:=session.workflow.start(&"ful",&"kiosk",PackedStringArray([str(counter),str(burner)]));check.is_true(started.ok)
 if not started.ok:session.queue_free();store.free();return
 var id:=StringName(started.details.job_id)
 var panel:=RecipePanel.new();tree.root.add_child(panel);panel.configure(UiText.new(store.section("ui")),session);panel.present(counter)
 var workspace:=_workspace(panel);check.is_true(workspace!=null)
 if workspace==null:panel.queue_free();session.queue_free();store.free();return
 check.equal(workspace._kind,"prepare");check.is_true(workspace._advance.disabled);check.is_true(not panel.get_meta("gameplay_overlay"))
 var before:=session.items.snapshot();_advance(session,float(recipe.steps[0].duration));panel._update_progress();check.is_true(not workspace._advance.disabled)
 workspace._advance.pressed.emit();panel._refresh();workspace=_workspace(panel);check.equal(workspace._kind,"soak")
 var batch:=StringName(session.workflow.job(id).bowl_id)
 for input in recipe.inputs:
  var qty:=0
  for item in before.items.values():
   if item.definition_id==input.definition_id:qty+=int(item.quantity)
  var after:=0
  for item in session.items.instances(StringName(input.definition_id)):after+=int(item.quantity)
  check.equal(qty-after,int(input.quantity))
 _advance(session,float(recipe.steps[1].duration));panel._update_progress()
 check.equal(workspace._status.text,UiText.localized("pot.soaked"))
 workspace._advance.pressed.emit();check.equal(session.inventory.held_id(),batch)
 _approach(session,burner);panel.present(burner);workspace=_workspace(panel);check.equal(workspace._kind,"transfer");check.is_true(workspace._target.is_inside_tree() and workspace._target.pressed.get_connections().size()==1)
 var payload:=workspace._source.payload.duplicate(true);var stale:=payload.duplicate(true);stale.batch_id="other"
 check.is_true(workspace._target._can_drop_data(Vector2.ZERO,payload));check.is_true(not workspace._target._can_drop_data(Vector2.ZERO,stale))
 workspace._art.size=Vector2(360,136)
 check.is_true(workspace._art._can_drop_data(Vector2(180,90),payload));check.is_true(not workspace._art._can_drop_data(Vector2(20,20),payload))
 var ground:=session.player_ground;session.player_ground+=Vector2(100,100)
 check.is_true(not workspace._target._can_drop_data(Vector2.ZERO,payload));session.player_ground=ground
 workspace._art._drop_data(Vector2(180,90),payload);panel._refresh();workspace=_workspace(panel)
 check.equal(workspace._kind,"passive_heat");check.equal(session.inventory.held_id(),&"");check.equal(session.items.get_item(pot).container_id,str(burner)+":cookware")
 check.is_true(not workspace._accepts(payload));check.is_true(workspace._heat_buttons.low.disabled)
 workspace._heat_buttons.off.pressed.emit();panel._refresh();workspace=_workspace(panel)
 var elapsed: float=session.workflow.progress_view(id).elapsed
 _advance(session,60);panel._update_progress();check.equal(session.workflow.progress_view(id).elapsed,elapsed);check.equal(workspace._status.text,UiText.localized("pot.paused"))
 workspace._heat_buttons.low.pressed.emit();panel._refresh();_advance(session,float(recipe.steps[3].duration));panel._refresh();workspace=_workspace(panel)
 check.equal(workspace._kind,"batch_hold");check.equal(session.workflow.progress_view(id).portions,int(recipe.portions))
 for language in ["ar_EG","en"]:
  locale.set_locale(language);panel._refresh();workspace=_workspace(panel)
  check.equal(workspace._status.text,UiText.localized("pot.batch_hold",{"count":int(recipe.portions),"total":int(recipe.portions)})+" · "+UiText.localized("pan.temperature.hot"))
 var serve: Button=null
 for button in panel._action_pagers[0]._controls:
  if str(button.get_meta("recipe_focus",""))==str(id)+":advance":serve=button
 check.is_true(serve!=null)
 if serve!=null:serve.pressed.emit()
 check.equal(session.workflow.progress_view(id).portions,int(recipe.portions)-1)
 var food:=session.cooking.held_item();check.is_true(food!=null)
 if food!=null:check.equal(food.food_id,&"ful");check.equal(food.batch_id,batch)
 # The original portion keeps its evidence; later holding cannot change it.
 var initial:=float(session.workflow.job(id).initial_quality)
 var first_id:=food.id if food!=null else &""
 check.is_true(session.cooking.take_held(first_id)!=null)
 check.near(float(session.workflow.job(id).portion_results[str(first_id)].holding_damage),0)
 var profile: Dictionary=recipe.holding_heat
 var rev:=session.items.revision
 session.workflow.tick(session.clock.elapse_minutes(30));panel._update_progress()
 check.equal(session.items.revision,rev)
 check.near(float(session.workflow.progress_view(id).holding.warmth),1)
 check.near(float(session.workflow.progress_view(id).holding.damage),0)
 workspace._heat_buttons.medium.pressed.emit();panel._refresh();workspace=_workspace(panel)
 session.workflow.tick(session.clock.elapse_minutes(20));panel._update_progress()
 var medium_damage:=20*float(profile.medium_damage)
 check.near(float(session.workflow.progress_view(id).holding.damage),medium_damage)
 check.is_true(workspace._status.text.contains(UiText.localized("pan.holding_overheat")))
 workspace._heat_buttons.high.pressed.emit();panel._refresh();workspace=_workspace(panel)
 session.workflow.tick(session.clock.elapse_minutes(25));panel._update_progress()
 var damage:=medium_damage+25*float(profile.high_damage)
 check.near(float(session.workflow.progress_view(id).holding.damage),damage)
 check.is_true(workspace._status.text.contains(UiText.localized("pot.holding_dry")))
 check.is_true(workspace._art._state.dry)
 workspace._heat_buttons.off.pressed.emit();panel._refresh();panel.hide()
 session.location_id=&"rooftop"
 rev=session.items.revision
 session.workflow.tick(session.clock.elapse_minutes(float(profile.cool_minutes)))
 var cooled:=session.workflow.progress_view(id)
 check.equal(session.items.revision,rev)
 check.near(float(cooled.holding.warmth),0);check.near(float(cooled.holding.damage),damage)
 check.is_true(cooled.sellable)
 var age:=FoodFreshness.exposure(session.items.get_item(batch).attributes.freshness,session.clock.world_minutes)
 check.is_true(not session.workflow.act(id,&"heat:low").ok)
 session.location_id=&"kiosk";_approach(session,burner);panel.present(burner);workspace=_workspace(panel)
 check.is_true(workspace._status.text.contains(UiText.localized("pan.temperature.cold")))
 check.equal(workspace._art._state.temperature,"cold")
 check.is_true(not panel._progress[0].pot_serve.disabled)
 workspace._heat_buttons.low.pressed.emit();panel._refresh();workspace=_workspace(panel)
 session.workflow.tick(session.clock.elapse_minutes(float(profile.reheat_minutes)));panel._update_progress()
 var reheated:=session.workflow.progress_view(id)
 check.near(float(reheated.holding.warmth),1);check.near(float(reheated.holding.damage),damage)
 check.near(FoodFreshness.exposure(session.items.get_item(batch).attributes.freshness,session.clock.world_minutes),age+float(profile.reheat_minutes)*float(FoodFreshness.RATES.warm))
 check.is_true(workspace._status.text.contains(UiText.localized("pan.temperature.hot")))
 panel._progress[0].pot_serve.pressed.emit();panel._refresh()
 var second:=session.cooking.held_item();check.is_true(second!=null)
 if second==null:panel.queue_free();session.queue_free();store.free();return
 check.near(second.initial_quality,initial-damage)
 check.near(float(session.workflow.job(id).portion_results[str(first_id)].initial_quality),initial)
 check.equal(second.prepared_at,session.workflow.job(id).ready_at)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var restored:=await codec.create_candidate(codec.encode(session),SessionConfig.new(store.bundle(),store.fingerprint,store.source_root),tree.root)
 check.is_true(restored.ok)
 if restored.ok:
  var resumed: GameSession=restored.details.session
  check.near(float(resumed.workflow.progress_view(id).holding.damage),damage)
  check.near(float(resumed.workflow.progress_view(id).holding.warmth),1)
  check.equal(resumed.items.get_item(batch),session.items.get_item(batch))
  check.equal(CookwareBinding.mounted(resumed.items,burner).id,str(pot))
  check.near(resumed.cooking.held_item().initial_quality,second.initial_quality)
  # Expiry is independent of heat damage, even when kept on low heat.
  check.is_true(resumed.cooking.take_held(second.id)!=null)
  var limit:=float(store.section("foods").ful.freshness.unservable_after)
  resumed.workflow.tick(resumed.clock.elapse_minutes(limit/float(FoodFreshness.RATES.warm)))
  var expired:=resumed.workflow.progress_view(id)
  check.near(float(expired.holding.damage),damage)
  check.near(float(expired.holding.warmth),1)
  check.is_true(not expired.holding.burnt and not expired.sellable)
  var expired_items:=resumed.items.snapshot()
  check.is_true(not resumed.workflow.act(id,&"serve").ok)
  check.equal(resumed.items.snapshot(),expired_items)
  resumed.queue_free()
 # The pre-profile contract is rejected, not silently reinterpreted.
 var legacy:=session.workflow.snapshot();legacy.jobs[str(id)].definition.erase("holding_heat")
 check.equal(session.workflow.restore(legacy).message_key,&"invalid_holding_state")
 var legacy_save:=codec.encode(session)
 legacy_save.state.workflow=legacy
 legacy_save.erase("checksum");legacy_save["checksum"]=StableJson.stringify(legacy_save).sha256_text()
 var rejected:=await codec.create_candidate(legacy_save,SessionConfig.new(store.bundle(),store.fingerprint,store.source_root),tree.root)
 check.is_true(not rejected.ok);check.equal(rejected.message_key,&"invalid_holding_state")
 if rejected.ok:rejected.details.session.queue_free()
 var forged:=session.items.candidate();forged.state.items[str(batch)].attributes.holding.damage=0
 check.is_true(not session.items.commit(forged).ok)
 check.is_true(session.cooking.take_held(second.id)!=null)
 check.is_true(session.workflow.act(id,&"heat:high").ok)
 session.workflow.tick(session.clock.elapse_minutes(150));panel._refresh();panel._update_progress();workspace=_workspace(panel)
 check.is_true(session.workflow.progress_view(id).holding.burnt)
 check.is_true(not session.workflow.progress_view(id).sellable)
 check.is_true(panel._progress[0].pot_serve.disabled)
 check.is_true(not &"ful" in session.workflow.available_foods(&"kiosk"))
 check.is_true(workspace._status.text.contains(UiText.localized("pan.holding_burnt")))
 before=session.items.snapshot();check.is_true(not session.workflow.act(id,&"serve").ok);check.equal(session.items.snapshot(),before)
 check.is_true(session.workflow.act(id,&"heat:low").ok)
 check.is_true(not session.workflow.progress_view(id).sellable)
 check.is_true(session.workflow.act(id,&"cancel").ok)
 check.equal(CookwareBinding.mounted(session.items,burner).id,str(pot))
 check.is_true(session.items.get_item(batch).is_empty())
 codec.queue_free();panel.queue_free();session.queue_free();store.free();await tree.process_frame
func _workspace(panel: RecipePanel) -> PotWorkspace:
 return panel._progress[0].get("pot_workspace") as PotWorkspace if not panel._progress.is_empty() else null
func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
func _approach(session: GameSession,station: StringName) -> void:
 var ground:=session.spaces.ground(station)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
