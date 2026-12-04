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
  check.equal(workspace._status.text,UiText.localized("pot.batch_hold",{"count":int(recipe.portions),"total":int(recipe.portions)}))
 var serve: Button=null
 for button in panel._action_pagers[0]._controls:
  if str(button.get_meta("recipe_focus",""))==str(id)+":advance":serve=button
 check.is_true(serve!=null)
 if serve!=null:serve.pressed.emit()
 check.equal(session.workflow.progress_view(id).portions,int(recipe.portions)-1)
 var food:=session.cooking.held_item();check.is_true(food!=null)
 if food!=null:check.equal(food.food_id,&"ful");check.equal(food.batch_id,batch)
 panel.queue_free();session.queue_free();store.free();await tree.process_frame
func _workspace(panel: RecipePanel) -> PotWorkspace:
 return panel._progress[0].get("pot_workspace") as PotWorkspace if not panel._progress.is_empty() else null
func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
func _approach(session: GameSession,station: StringName) -> void:
 var ground:=session.spaces.ground(station)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
