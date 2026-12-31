extends Node2D
## Debug-only deterministic previews of production UI. Never reads or writes saves.
## Run this scene with -- --area history --lang ar_EG [--capture-dir /tmp/cozy].
const OvenFixture=preload("res://tests/support/oven_fixture.gd")
const FryerFixture=preload("res://tests/support/fryer_fixture.gd")
const ShawarmaFixture=preload("res://tests/support/shawarma_fixture.gd")
var session: GameSession
var hud: Hud
var _store := ContentStore.new()
var _locale := LocaleService.new()
var _text: UiText
var _physical := PhysicalWorldController.new()
var _area: String="hud"
var _limitations: Array[String]=[]
var _visit: VisitState
var _capture_dir: String=""
var _prepared: bool=false
func _ready() -> void:
 # InkGD installs its runtime singleton at root; wait until scene attachment ends.
 await get_tree().process_frame
 _area=_parameter("area","hud")
 _capture_dir=_parameter("capture-dir","")
 var extent := get_window().size
 if OS.has_feature("web"):
  extent=Vector2i(int(JavaScriptBridge.eval("window.innerWidth")),int(JavaScriptBridge.eval("window.innerHeight")))
 extent=Vector2i(int(_parameter("width",str(extent.x))),int(_parameter("height",str(extent.y))))
 # Exercise responsive logical layout instead of scaling a fixed 1280 px canvas.
 get_window().content_scale_size=extent
 if not OS.has_feature("web"):get_window().size=extent
 add_child(_store)
 var result: ActionResult
 if OS.has_feature("web"):
  result=await _store.load_http(str(JavaScriptBridge.eval("new URL('content/',document.baseURI).href")))
 else:result=_store.load_directory("res://content")
 if not _require(result,"content"):return
 if not _require(_locale.configure(_store.bundle()),"locale"):return
 var language := _parameter("lang","ar_EG")
 if language=="ar":language="ar_EG"
 if not _require(_locale.set_locale(language),"language"):return
 _text=UiText.new(_store.section("ui"))
 var fixture := _store.bundle()
 if _area.begins_with("shawarma_"):fixture=ShawarmaFixture.known_bundle(fixture)
 fixture.visitors.seed=1703
 session=GameSession.new();add_child(session)
 if not _require(session.configure(SessionConfig.new(fixture,_store.fingerprint,_store.source_root)),"session"):return
 session.start_new()
 if _area not in ["title","sleep","supplier","tuning"]:
  if not _require(session.travel.depart(&"to_kiosk"),"kiosk journey"):return
  _finish_journey()
 if _area in ["dialogue","visitor","payment","payment_recovery","payment_withdraw","notes","people","history","notebook","accounts","receipts"]:
  _spawn_social_fixture()
  if _area not in ["visitor","payment","payment_recovery","payment_withdraw"]:await _hear_authored_conversation()
 if _area in ["shop","shop_basket","market_hub","district","journey"]:
  if not _require(session.travel.depart(&"district" if _area=="district" else &"market"),"outing"):return
  if _area!="journey":_finish_journey()
 # The simulation stays at its prepared domain state after these finite commands.
 session.running=false
 var world := Node2D.new();add_child(world)
 if not _require(_physical.configure(session,world),"physical world"):return
 _physical.character.present(session.player_pose,Color(session.config.section("spatial").character.player_color),true)
 _physical.camera.position_smoothing_enabled=false
 _physical.camera.offset.y=-(float(session.config.section("spatial").camera_vertical_anchor)-0.5)*get_viewport_rect().size.y
 var layer := CanvasLayer.new();layer.layer=5;add_child(layer)
 hud=Hud.new();layer.add_child(hud);hud.configure(_text);hud.bind(session)
 _locale.changed.connect(func():UiText.refresh_tree(self))
 hud.present(null)
 await _open_area(layer)
 UiText.refresh_tree(hud)
 if _area!="hud":hud.suppress_prompts()
 for index in range(10):await get_tree().process_frame
 _prepared=true
 # Reapply compact dialogue sizing after fonts and wrapping have settled.
 if _area=="dialogue":hud.present(null)
 # Catch the actual geometry regressions found in the first rendered review.
 for index in range(4):await get_tree().process_frame
 var layout_ok := _review_layout()
 if layout_ok:layout_ok=await _review_action_geometry()
 if not layout_ok:
  push_error("Cozy UI preview rejected: visible layout regression in "+_area)
  if not _capture_dir.is_empty():await _capture(1)
  else:get_tree().quit(1)
  return
 var status := {"ready":true,"area":_area,"locale":_locale.locale,"limitations":_limitations,"world_minutes":session.clock.world_minutes}
 # Report the actual bounded gameplay surface, including its frame.
 var surface: Control=_visible_area_panel()
 if is_instance_valid(surface):
  var measured_extent: Vector2=get_viewport_rect().size
  var footprint: Rect2=surface.get_global_rect()
  status["density_profile"]=CozyTheme.density_name(measured_extent)
  status["surface_width"]=footprint.size.x
  status["surface_height"]=footprint.size.y
  status["surface_area_ratio"]=SheetControls.gameplay_area_ratio(footprint,measured_extent)
  if surface is DialoguePanel:
   status["surface_class"]="gameplay_dialogue"
  elif surface is RecipePanel:
   status["surface_class"]="gameplay_cooking" if surface._tabs.current_tab==1 and not surface._progress.is_empty() else "station_management"
  else:
   status["surface_class"]="other"

 print("COZY_UI_STATUS ",JSON.stringify(status))
 if OS.has_feature("web"):JavaScriptBridge.eval("window.cozyStatus="+JSON.stringify(status))
 if not _capture_dir.is_empty():await _capture()
func _process(_delta: float) -> void:
 if not _prepared or not is_instance_valid(hud) or _area=="title":return
 hud.present(null)
 if _area!="hud":hud.suppress_prompts()
func _parameter(key: String, fallback: String) -> String:
 if OS.has_feature("web"):
  var value: Variant=JavaScriptBridge.eval("new URLSearchParams(window.location.search).get("+JSON.stringify(key)+")")
  return str(value) if value!=null else fallback
 var args := OS.get_cmdline_user_args()
 var position := args.find("--"+key)
 return args[position+1] if position>=0 and position+1<args.size() else fallback
func _require(result: ActionResult, stage: String) -> bool:
 if result.ok:return true
 var message := stage+": "+str(result.message_key)+" "+str(result.details)
 push_error("Cozy UI preview rejected: "+message)
 if OS.has_feature("web"):JavaScriptBridge.eval("window.cozyStatus="+JSON.stringify({"ready":false,"area":_area,"error":message}))
 return false
func _finish_journey() -> void:
 var remaining := float(session.travel.journey.data.due_at)-session.clock.world_minutes
 var seconds := (remaining+0.02)/float(session.config.section("time").minutes_per_second)
 # The coordinator owns clock, travel arrival, accounts and the rest of the world.
 while seconds>0:
  var step := minf(0.25,seconds)
  session.tick(step)
  seconds-=step
func _spawn_social_fixture() -> void:
 # Arrival pose is an explicit test fixture, not a saved or shipping game mutation.
 _visit=session.visitors.spawn(&"amgad")
 if _visit==null:
  for value: VisitState in session.visitors.visits.values():
   if value.character_id==&"amgad":_visit=value;break
 if _visit==null:_limitations.append("Amgad was unavailable in this fixture.");return
 _visit.phase=&"staying";_visit.pose.ground=Vector2(-0.7,1.8);_visit.destination=_visit.pose.ground
 session.player_ground=Vector2(0.2,1.8)
func _hear_authored_conversation() -> void:
 if _visit==null:return
 var opened := await session.personal.open_for(_visit.id)
 if not opened.ok:_limitations.append("Personal conversation unavailable: "+str(opened.message_key));return
 var selected := false
 for topic in session.narrative.manual_topics_for(_visit.id):
  if str(topic.encounter)=="amgad":
   var result := await session.personal.select_topic(str(topic.key))
   selected=result.ok
   break
 if not selected:_limitations.append("No authored Amgad topic was available; showing the real topic list.");return
 if _area=="dialogue":return
 # Advance actual authored speech into the journal without inventing history text.
 for index in range(8):
  var view := session.personal.view()
  var conversation: ConversationSession=view.get("conversation")
  if conversation==null:break
  var choices := session.narrative.choices(conversation)
  if not choices.is_empty():
   if not _require(session.narrative.choose(conversation.id,StringName(choices[0].id)),"authored choice"):break
  elif not session.personal.advance().ok:break
 session.personal.leave()
func _open_area(layer: CanvasLayer) -> void:
 match _area:
  "title":
   hud.hide()
   var title := TitleScreen.new();layer.add_child(title);title.configure(_text,false,session.config);UiText.refresh_tree(title)
  "hud":pass
  "market_hub":
   var backdrop := MarketBackdrop.mount(hud);backdrop.present(session)
   var panel := MarketHub.new();hud.add_child(panel);panel.configure(_text,session);panel.present()
  "shop","shop_basket":
   var backdrop := MarketBackdrop.mount(hud);backdrop.present(session)
   var panel := ShopPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(&"market")
   if _area=="shop_basket":
    for i in range(mini(2,panel._offers.size())):
     panel._select(str(panel._offers[i].id));panel._quantity.value=2+i;panel._add.pressed.emit()
    panel._switch_page.pressed.emit()
    panel._review_button.pressed.emit()
  "inventory","inventory_raw","inventory_raw_expired":
   var panel := InventoryPanel.new();hud.add_child(panel);panel.configure(_text,session)
   if _area.begins_with("inventory_raw"):
    var raw: Dictionary=session.items.instances(&"kebda_portion")[0]
    if _area=="inventory_raw_expired":session.clock.elapse_minutes(float(session.items.definition(&"kebda_portion").raw_expiry_minutes)*4+1)
    panel._filter.select(InventoryPanel.KINDS.find("cold"));panel._active_container_id=str(raw.container_id);panel._selected_item_id=str(raw.id)
   panel.open()
  "liver_marinating","liver_marinated","liver_marinated_coat":
   if not _require(FryerFixture.equip(session,"kebda_pane"),"liver preparation stock"):return
   var target:=FryerFixture.COUNTER;_approach_station(target)
   var raw:Dictionary={}
   for item in session.items.instances(&"kebda_portion"):
    if item.quantity>=200:raw=item;break
   if raw.is_empty():return
   var prepared:=session.inventory.marinate_liver(target,StringName(raw.id),200)
   if not _require(prepared,"liver preparation"):return
   if _area!="liver_marinating":session.clock.elapse_minutes(float(LiverPreparation.profile(session.items._definitions).cold_minutes))
   if _area=="liver_marinated_coat":
    if not _require(session.workflow.start(&"kebda_pane_marinated",&"kiosk",PackedStringArray([str(target),str(FryerFixture.FRYER)]),false,{},{},1),"marinated pane start"):return
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "recipe","recipe_v2":
   var target: StringName=&"kebda" if _area=="recipe_v2" else &"tea"
   session.player_ground=session.spaces.ground(target)+Vector2(0,0.8)
   if _area=="recipe":
    var started := session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{},{"tea":4,"sugar":12})
    if not _require(started,"measured tea preview"):return
   else:_limitations.append("V2 liver recipe shows genuine initial ingredient availability; no unearned stock or progress is injected.")
   var panel := RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "stovetop_tea_measure","stovetop_tea_heat","stovetop_tea_brew":
   var target:=&"kebda"
   var grant:=session.items.prepare_grants([{"id":"review_tea_pot","definition_id":"stovetop_tea_pot","quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
   if not _require(grant,"tea pot grant"):return
   if not _require(session.items.commit(grant.details.change),"tea pot stock"):return
   _approach_station(target)
   if not _require(session.workflow.mount_cookware(target,&"review_tea_pot",&"kiosk"),"tea pot mount"):return
   if _area!="stovetop_tea_measure":
    var started:=session.workflow.start(&"tea",&"kiosk",PackedStringArray([str(target)]),false,{}, {"tea":4,"sugar":12})
    if not _require(started,"stovetop tea start"):return
    if _area=="stovetop_tea_brew":
     _advance_recipe(4.0)
     if not _require(session.workflow.act(StringName(started.details.job_id),&"add_tea"),"stovetop tea pour"):return
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "sausage_prep","sausage_cook","sausage_hold","sausage_live","sausage_waiting","sausage_finish_addition":
   var station:=&"kebda"
   var recipe: Dictionary=_store.section("recipe_workflows").sausage
   var cold:=session.items.prepare_grants([{"definition_id":"sausage","quantity":300,"container_id":"kiosk_fridge:cold","attributes":{"acquisition":{"source_kind":"starter","cost_known":true}}}])
   if not _require(cold,"sausage cold ingredients"):return
   if not _require(session.items.commit(cold.details.change),"sausage cold stock"):return
   var grants: Dictionary={"bread":3,"bread_fino":3,"paper_plate":3,"takeaway_wrap":3,"chili_sauce":30,"tahini":60,"pickles":60}
   for input in recipe.inputs:
    if input.definition_id!="sausage":grants[input.definition_id]=int(input.quantity)
   if not _require(session.inventory.restock_legacy(grants,"starter"),"sausage dry stock"):return
   _approach_station(station)
   if not _require(session.workflow.mount_cookware(station,&"starter_frying_pan",&"kiosk"),"sausage mount"):return
   var started:=session.workflow.start(&"sausage",&"kiosk",PackedStringArray([str(station)]))
   if not _require(started,"sausage start"):return
   var id:=StringName(started.details.job_id)
   for material in recipe.chopping:
    for n in range(int(recipe.chopping[material])):
     if not _require(session.workflow.act(id,&"chop",{"material":material}),"sausage chop"):return
   for input in recipe.inputs:
    if _area in ["sausage_live","sausage_waiting","sausage_finish_addition"] and input.definition_id=="green_pepper":continue
    if not _require(session.workflow.act(id,&"pan_add",{"material":input.definition_id}),"sausage add"):return
   if _area!="sausage_prep":
    session.clock.advance(float(recipe.steps[0].duration));session.workflow.tick(session.clock.frame(float(recipe.steps[0].duration)))
    if not _require(session.workflow.act(id,&"prepare_batch"),"sausage cook"):return
    for n in range(int(recipe.pan_workspace.stir_target)):
     if not _require(session.workflow.act(id,&"pan_stir"),"sausage stir"):return
    var seconds: float=float(recipe.steps[1].duration) if _area in ["sausage_hold","sausage_waiting","sausage_finish_addition"] else 5.0
    session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
    if _area=="sausage_finish_addition":
     if not _require(session.workflow.act(id,&"pan_add",{"material":"green_pepper"}),"sausage late pepper"):return
     if not _require(session.workflow.act(id,&"heat:medium"),"sausage resume"):return
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(station)
   if _area=="sausage_hold" and not panel._progress.is_empty():
    var workspace:=panel._progress[0].get("serving_workspace") as ServingWorkspace
    if is_instance_valid(workspace):
     for action in ["format:sandwich_fino","scoop","addition:tahini"]:workspace._buttons[action].pressed.emit()
  "ful_soak","ful_transfer","ful_cook","ful_hold":
   var counter:=&"counter_2";var burner:=&"kebda"
   var recipe: Dictionary=_store.section("recipe_workflows").ful
   var grants: Dictionary={}
   for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)
   var plan:=session.menu.plan(&"ful")
   if not _require(plan,"ful serving plan"):return
   for input in plan.details.plan.inputs:grants[input.definition_id]=int(grants.get(input.definition_id,0))+int(input.quantity)*int(recipe.portions)
   if not _require(session.inventory.restock_legacy(grants,"starter"),"ful fixture ingredients"):return
   _approach_station(counter)
   if not _require(session.workflow.mount_cookware(counter,&"starter_ful_pot",&"kiosk"),"ful mount"):return
   var started:=session.workflow.start(&"ful",&"kiosk",PackedStringArray([str(counter),str(burner)]))
   if not _require(started,"ful start"):return
   var id:=StringName(started.details.job_id)
   _advance_recipe(float(recipe.steps[0].duration))
   if not _require(session.workflow.act(id,&"soak"),"ful soak"):return
   var target:=counter
   if _area!="ful_soak":
    _advance_recipe(float(recipe.steps[1].duration))
    if not _require(session.workflow.act(id,&"take_pot"),"ful take pot"):return
    target=burner;_approach_station(burner)
    if _area!="ful_transfer":
     if not _require(session.workflow.act(id,&"load"),"ful load pot"):return
     _advance_recipe(float(recipe.steps[3].duration) if _area=="ful_hold" else float(recipe.steps[3].duration)*0.5)
    else:_advance_recipe(float(recipe.steps[1].duration)*0.5)
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "reheat_cold","reheat_heating","reheat_done","reheat_microwave_cold","reheat_microwave_heating","reheat_microwave_done":
   if not _require(FryerFixture.equip(session,"potato_fried"),"reheat fryer"):return
   var microwave:=_area.begins_with("reheat_microwave_")
   var device:=OvenFixture.OVEN
   if microwave:
    var grant:=session.items.prepare_grants([{"id":"test_microwave","definition_id":"microwave","quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
    if not _require(grant,"microwave grant") or not _require(session.items.commit(grant.details.change),"microwave grant commit"):return
    device=&"test_microwave"
    var host:=session.spaces.placement(&"counter_2")
    if not _require(session.spaces.place(PlacementRequest.from_dict({"instance_id":str(device),"location_id":"kiosk","cell":host.cell,"rotation":0,"host_id":"counter_2","slot_id":"top"})),"microwave place"):return
   elif not _require(OvenFixture.equip(session),"reheat oven"):return
   _approach_station(FryerFixture.FRYER)
   var started:=session.workflow.start(&"potato_fried",&"kiosk",PackedStringArray([str(FryerFixture.FRYER)]),false,{},{},1)
   if not _require(started,"reheat start portion"):return
   var job:=StringName(started.details.job_id)
   var recipe:Dictionary=session.workflow.job(job).definition
   _advance_recipe(float(recipe.steps[0].duration))
   if not _require(session.workflow.act(job,&"prepare_batch"),"reheat prep"):return
   _advance_recipe(float(recipe.steps[1].duration))
   if not _require(session.workflow.act(job,&"serve"),"reheat serve"):return
   var food:=session.inventory.held_id()
   _approach_station(&"kiosk_fridge")
   if not _require(session.inventory.store_held(&"kiosk_fridge:cold"),"reheat chill"):return
   session.workflow.tick(session.clock.elapse_minutes(float(_store.section("foods").potato_fried.fried_texture.soft_minutes)+1))
   if not _require(session.inventory.pick_up_storage(food),"reheat take cold"):return
   _approach_station(device)
   if not _area.ends_with("_cold"):
    if not _require(session.inventory.reheat_held(device,food),"reheat load"):return
    session.workflow.tick(session.clock.elapse_minutes(PreparedTemperature.duration(session.inventory.reheat_mode(device))*(0.5 if _area.ends_with("_heating") else 1.0)))
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(device)
  "oven_capacity","oven_large_cook":
   var large: bool=_area=="oven_large_cook"
   if not _require(OvenFixture.equip(session,"baladi_oven" if large else "oven"),"batch capacity equipment"):return
   var recipe: Dictionary=BatchSizing.apply(_store.section("recipe_workflows").potato_baked,4).details.definition
   var grants: Dictionary={"paper_plate":4}
   for input in recipe.inputs:grants[input.definition_id]=int(input.quantity)
   if not _require(session.inventory.restock_legacy(grants,"starter"),"batch capacity ingredients"):return
   var target:=OvenFixture.OVEN;_approach_station(target)
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
   for control in panel._recipes.find_children("*","OptionButton",true,false):
    if control.get_meta("recipe_focus","")=="potato_baked:batch_size":control.select(2);control.item_selected.emit(2);break
   panel._refresh()
   if large:
    var started:=session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(target)]),false,{},{},4)
    if not _require(started,"large oven start"):return
    var id:=StringName(started.details.job_id);_advance_recipe(float(recipe.steps[0].duration))
    if not _require(session.workflow.act(id,&"prepare_batch"),"large oven prepare"):return
    _advance_recipe(float(recipe.steps[1].duration)*0.5);panel.present(target)
  "oven_prep","oven_cook","oven_hold":
   if not _require(OvenFixture.equip(session),"oven equipment"):return
   var recipe: Dictionary=_store.section("recipe_workflows").potato_baked
   var target:=OvenFixture.OVEN;_approach_station(target)
   var started:=session.workflow.start(&"potato_baked",&"kiosk",PackedStringArray([str(target)]))
   if not _require(started,"oven start"):return
   var id:=StringName(started.details.job_id)
   if _area!="oven_prep":
    _advance_recipe(float(recipe.steps[0].duration))
    if not _require(session.workflow.act(id,&"prepare_batch"),"oven prepare"):return
    _advance_recipe(float(recipe.steps[1].duration)*(1.0 if _area=="oven_hold" else 0.5))
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "fryer_potato_prep","fryer_potato_cook","fryer_potato_hold","fryer_pane_prep","fryer_pane_transfer","fryer_pane_hold","fryer_pane_soft","fryer_potato_soft":
   var portable:=_area.begins_with("fryer_pane_")
   var recipe_id: String="kebda_pane" if portable else "potato_fried"
   if not _require(FryerFixture.equip(session,recipe_id),"fryer equipment"):return
   var recipe: Dictionary=_store.section("recipe_workflows")[recipe_id]
   var target: StringName=FryerFixture.COUNTER if portable else FryerFixture.FRYER
   _approach_station(target)
   var devices:=PackedStringArray([str(FryerFixture.COUNTER),str(FryerFixture.FRYER)] if portable else [str(FryerFixture.FRYER)])
   var started:=session.workflow.start(StringName(recipe_id),&"kiosk",devices)
   if not _require(started,"fryer start"):return
   var id:=StringName(started.details.job_id)
   if not _area.ends_with("_prep"):
    _advance_recipe(float(recipe.steps[0].duration))
    if not _require(session.workflow.act(id,StringName(recipe.steps[0].action)),"fryer prepare"):return
    if portable:
     target=FryerFixture.FRYER;_approach_station(target)
     if not _area.ends_with("_transfer"):
      if not _require(session.workflow.act(id,&"load"),"fryer load"):return
    if not _area.ends_with("_transfer"):
     _advance_recipe(float(recipe.steps[-2].duration)*(1.0 if _area.ends_with("_hold") or _area.ends_with("_soft") else 0.5))
     if _area.ends_with("_soft"):session.workflow.tick(session.clock.elapse_minutes(float(_store.section("foods")[recipe_id].fried_texture.soft_minutes)))
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "shawarma_prep","shawarma_cold","shawarma_load","shawarma_roast","shawarma_ready","shawarma_next","shawarma_burnt","shawarma_assemble":
   if not _require(ShawarmaFixture.equip(session),"shawarma fixture equipment"):return
   var counter:=ShawarmaFixture.COUNTER;var fridge:=ShawarmaFixture.FRIDGE;var spit:=ShawarmaFixture.SPIT
   _approach_station(counter)
   var started:=session.workflow.start(&"shawarma_batch",&"kiosk",PackedStringArray([str(counter),str(fridge),str(spit)]))
   if not _require(started,"shawarma start"):return
   var id:=StringName(started.details.job_id);var target:=counter
   if _area!="shawarma_prep":
    _advance_recipe(3)
    if not _require(session.workflow.act(id,&"refrigerate"),"shawarma bowl"):return
    target=fridge;_approach_station(fridge)
    if not _require(session.inventory.store_held(&"kiosk_fridge:cold"),"shawarma cold storage"):return
    _advance_recipe(7 if _area=="shawarma_cold" else 15)
    if _area!="shawarma_cold":
     if not _require(session.inventory.pick_up_storage(StringName(session.workflow.job(id).bowl_id)),"shawarma take bowl"):return
     target=spit;_approach_station(spit)
     if _area!="shawarma_load":
      if not _require(session.workflow.act(id,&"load_spit"),"shawarma load spit"):return
      _advance_recipe(10 if _area=="shawarma_roast" else 20)
      if _area=="shawarma_burnt":
       _advance_recipe(float(BatchPreparation.roast_step(session.workflow.job(id)).burnt_after)-20)
      if _area=="shawarma_next":
       if not _require(session.workflow.act(id,&"slice"),"shawarma first layer slice"):return
       _advance_recipe(1)
       if not _require(session.inventory.discard_held(),"shawarma remove sliced portion"):return
       _advance_recipe(4)
      if _area=="shawarma_assemble":
       if not _require(session.workflow.act(id,&"slice"),"shawarma slice"):return
       _advance_recipe(1);target=counter;_approach_station(counter)
       if not _require(session.workflow.start(&"shawarma_assemble",&"kiosk",PackedStringArray([str(counter)])),"shawarma assembly"):return
       _advance_recipe(2)
   var panel:=RecipePanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(target)
  "dialogue":
   hud.dialogue.choice_selected.connect(func(id,choice):session.narrative.choose(id,choice);hud.present(null))
   hud.dialogue.advance_requested.connect(func():session.personal.advance();hud.present(null))
   hud.dialogue.leave_requested.connect(func():session.personal.leave();hud.present(null))
   hud.dialogue.topic_selected.connect(func(key):await session.personal.select_topic(key);hud.present(null))
   hud.present(null)
  "notebook","notes","people","history","accounts","receipts":
   hud.notebook.open()
   hud.notebook._tabs.current_tab={"people":1,"history":2,"accounts":3,"receipts":3}.get(_area,0)
   if _area=="receipts":
    hud.notebook._accounts._mode.select(1)
    _limitations.append("Receipts show the actual empty initial ledger; no fabricated signed records.")
   hud.notebook.refresh()
  "visitor":
   if _visit!=null:
    var panel := VisitorPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(_visit.id)
  "payment_withdraw":
   if _visit!=null:
    session.service.quote_provider=func(_visit_id,food):return session.menu.quote(StringName(session.menu.default_variant(str(food))))
    var order := session.service.place_order(_visit.id,&"tea")
    if order!=null:
     _visit.order_id=order.id;_visit.food_id=order.food_id;_visit.shopping_state=&"pending"
     if not _require(session._sync_experience(_visit.id,order.id),"withdraw order source"):return
     if not _require(await session.personal.open_for(_visit.id),"withdraw personal hub"):return
     var review := await session.personal.select_topic("order_review")
     if not _require(review,"withdraw order review"):return
     var panel := PaymentPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(StringName(review.details.show_payment))
  "payment", "payment_recovery":
   if _visit!=null:
    # Prepare real measured tea for both the payable and wrong-dish reviews.
    var original_ground := session.player_ground
    session.player_ground=session.spaces.ground(&"tea")+Vector2(0,0.8)
    var started := session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8})
    if not _require(started,"payment tea start"):return
    var id := StringName(started.details.job_id)
    var recipe: Dictionary=_store.section("recipe_workflows").tea
    for index in range(2):
     var seconds := float(recipe.steps[index].duration)/float(recipe.presentation_minutes_per_second)
     session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
     if not _require(session.workflow.act(id,&"add_tea" if index==0 else &"pour"),"payment tea preparation"):return
    session.player_ground=original_ground
    session.service.quote_provider=func(_visit_id,food):return session.menu.quote(StringName(session.menu.default_variant(str(food))))
    var order := session.service.place_order(_visit.id,&"kebda" if _area=="payment_recovery" else &"tea")
    if order!=null:
     _visit.order_id=order.id
     var panel := PaymentPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present(order.id)
  "supplier":
   var points := session.contact.points()
   if not points.is_empty():
    var point: Dictionary=points[0]
    for value in points:
     if value.location_id==str(session.location_id):point=value;break
    session.location_id=StringName(point.location_id);session.player_ground=point.ground
    var connected := await session.contact.begin(str(point.host_id))
    if connected.ok:
     # The real phone/contact gate is open; show the production contract editor.
     session.contact.panel_requested=true
     var panel := SupplierPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present()
    else:_limitations.append("Supplier phone unavailable: "+str(connected.message_key))
   else:_limitations.append("No placed phone host in the initial layout.")
  "district":
   var panel := DistrictPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present();panel._quote("settle")
  "sleep":hud.sleep_panel.present(session.routine)
  "journey":
   var panel := JourneyPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.present()
  "build":
   if _require(session.build.begin(session.location_id),"arrangement"):
    var panel := BuildPanel.new();hud.add_child(panel);panel.configure(_text,session.build,session);panel.open()
    # Select a real existing fixture item, without moving or placing it.
    if panel._choices.item_count>0:
     panel._choices.select(0)
     panel._select(StringName(panel._choices.get_item_metadata(0)))
  "menu":
   var panel := MenuPanel.new();hud.add_child(panel);panel.configure(_text,session);panel.open()
  "tuning":
   var panel := TuningPanel.new();hud.add_child(panel);panel.configure(session);panel.open()
  _:_limitations.append("Unknown area; showing the real HUD.")
 if session.locations.is_physical(session.location_id):_physical.set_active_location(session.location_id)
 _physical.character.present(session.player_pose,Color(session.config.section("spatial").character.player_color),true)
func _visible_area_panel() -> Control:
 # A successful capture must show the requested real panel, not only the HUD.
 if _area in ["notebook","notes","people","history","accounts","receipts"]:return hud.notebook
 if _area=="dialogue":return hud.dialogue
 if _area=="sleep":return hud.sleep_panel
 if _area=="hud":return hud._strip
 if _area=="title":
  for child in hud.get_parent().get_children():
   if child is TitleScreen:return child
  return null
 for child in hud.get_children():
  if _area.begins_with("inventory") and child is InventoryPanel:return child
  if _area=="market_hub" and child is MarketHub:return child
  if _area in ["shop","shop_basket"] and child is ShopPanel:return child
  if (_area in ["recipe","recipe_v2","ful_soak","ful_transfer","ful_cook","ful_hold","sausage_prep","sausage_cook","sausage_hold","sausage_live","sausage_waiting","sausage_finish_addition"] or _area.begins_with("stovetop_tea_") or _area.begins_with("shawarma_") or _area.begins_with("fryer_") or _area.begins_with("oven_") or _area.begins_with("reheat_") or _area.begins_with("liver_marinated") or _area=="liver_marinating") and child is RecipePanel:return child
  if _area=="visitor" and child is VisitorPanel:return child
  if _area in ["payment","payment_recovery","payment_withdraw"] and child is PaymentPanel:return child
  if _area=="supplier" and child is SupplierPanel:return child
  if _area=="district" and child is DistrictPanel:return child
  if _area=="journey" and child is JourneyPanel:return child
  if _area=="build" and child is BuildPanel:return child
  if _area=="menu" and child is MenuPanel:return child
  if _area=="tuning" and child is TuningPanel:return child
 return null

func _review_layout() -> bool:
 var surface := _visible_area_panel()
 if not is_instance_valid(surface) or not surface.is_visible_in_tree():
  print("COZY_REVIEW_MISSING_SURFACE ",_area," ",_limitations)
  return false
 var bounds := get_viewport_rect()
 var desired := CozyTheme.for_viewport(bounds.size)
 var desktop := CozyTheme.make()
 if desktop.default_font_size!=14:return false
 var face := desired.default_font as FontVariation
 if face==null or face.base_font==null:return false
 var speech_size := desired.get_font_size("font_size","DialogueLine")
 if face.get_height(speech_size)>face.base_font.get_height(speech_size)-1:return false
 if desired.get_constant("line_spacing","Label")!=2:return false
 if desktop.get_constant("separation","ScrollStack")!=12:return false
 if CozyTheme.short_landscape_for(bounds.size):
  if desired.default_font_size!=13 or desired.get_constant("separation","ScrollStack")!=4:return false
  if desired.get_font_size("font_size","DialogueLine")<13:return false
  if desired.get_stylebox("normal","Button").get_margin(SIDE_LEFT)>=desktop.get_stylebox("normal","Button").get_margin(SIDE_LEFT):return false
  if surface is DialoguePanel and surface.theme!=desired:return false
  if surface is RecipePanel and surface.theme!=desired:return false
  if _area=="hud" and surface.theme!=desired:return false
 if not bounds.grow(1).encloses(surface.get_global_rect()):
  print("COZY_REVIEW_OVERFLOW ",_area," ",surface.get_global_rect()," viewport=",bounds)
  return false
 if surface is TitleScreen:
  if not bounds.grow(1).encloses(surface._actions.get_global_rect()):return false
  var tray_content := surface._actions.get_child(0) as Control
  if tray_content==null or not surface._actions.get_global_rect().grow(-5).encloses(tray_content.get_global_rect()):return false
  if not bounds.grow(1).encloses(surface._masthead.get_global_rect()):return false
  if CozyTheme.short_landscape_for(bounds.size) and surface._actions.get_global_rect().intersects(surface._masthead.get_global_rect()):return false
 if surface is RecipePanel:
  if surface._tabs.current_tab==1:
   if not surface._gameplay_mode or surface._tabs.tabs_visible:return false
   var compact_overlay: bool=bool(surface.get_meta("gameplay_overlay",false))
   if compact_overlay and SheetControls.gameplay_area_ratio(surface.get_global_rect(),bounds.size)>SheetControls.GAMEPLAY_AREA_LIMIT:return false
   if surface._scrolls[1].size.y<44:return false
   if not surface.get_global_rect().grow(1).encloses(surface._manage.get_global_rect()):return false
   if _area in ["recipe","stovetop_tea_heat","stovetop_tea_brew"]:
    # Active tea has an illustrated workbench, not the legacy compact pager.
    # Its whole frame still has to fit; the content may scroll vertically.
    if compact_overlay or surface._progress.size()!=1:return false
    var workspace := surface._progress[0].get("tea_workspace") as TeaWorkspace
    if not is_instance_valid(workspace) or not workspace.is_visible_in_tree():return false
    if workspace._doses!={"tea":4,"sugar":12} or not workspace._active_source.disabled or not workspace._active_target.disabled:return false
    if _area=="stovetop_tea_heat" and workspace._active_source.payload.definition_id!="stovetop_tea_pot":return false
    if not is_instance_valid(workspace._art) or not workspace._art.is_visible_in_tree():return false
   if _area.begins_with("sausage_"):
    if compact_overlay or surface._progress.size()!=1:return false
    var pan:=surface._progress[0].get("pan_workspace") as PanWorkspace
    if not is_instance_valid(pan) or not pan._art.is_visible_in_tree():return false
    if _area=="sausage_prep" and not surface._progress[0].has("chopping_workspace"):return false
    if _area in ["sausage_live","sausage_waiting"]:
     if not pan._buttons.has("green_pepper") or pan._buttons.green_pepper.disabled:return false
     if pan._art.ambient_heat!=(_area=="sausage_live") or pan._heat_buttons.high.disabled!=(_area=="sausage_waiting"):return false
    if _area=="sausage_finish_addition":
     if pan._buttons.has("green_pepper") or not pan._art.ambient_heat or not "green_pepper" in pan._art._state.pan_loaded:return false
     if float(pan._art._state.duration)<=float(pan._art._state.pan_base_duration):return false
    if _area=="sausage_hold":
     var serving:=surface._progress[0].get("serving_workspace") as ServingWorkspace
     if not is_instance_valid(serving) or serving._food!="sausage" or not serving._art.is_visible_in_tree():return false
   if _area.begins_with("fryer_") or _area.begins_with("oven_"):
    if compact_overlay or surface._progress.size()!=1:return false
    var fryer:=surface._progress[0].get("oven_workspace" if _area.begins_with("oven_") else "fryer_workspace") as HeatedBatchWorkspace
    if not is_instance_valid(fryer) or not fryer._art.is_visible_in_tree():return false
    var expected: String="prepare" if _area.ends_with("_prep") else "transfer" if _area.ends_with("_transfer") else "batch_hold" if _area.ends_with("_hold") or _area.ends_with("_soft") else "passive_heat"
    if fryer._kind!=expected:return false
    if _area.ends_with("_transfer") and fryer._advance.disabled:return false
    if expected=="batch_hold" and (not is_instance_valid(fryer._serve) or fryer._serve.disabled):return false
    if _area.begins_with("fryer_") and expected=="batch_hold":
     if fryer._art._state.get("texture_stage")!=("soft" if _area.ends_with("_soft") else "crisp") or not fryer._heat_buttons.is_empty():return false
   if _area.begins_with("shawarma_"):
    if compact_overlay or surface._progress.size()!=1:return false
    var shawarma:=surface._progress[0].get("shawarma_workspace") as ShawarmaWorkspace
    if not is_instance_valid(shawarma) or not shawarma._art.is_visible_in_tree():return false
    if shawarma._kind!={"shawarma_prep":"prepare","shawarma_cold":"cold_wait","shawarma_load":"cold_wait","shawarma_roast":"batch_heat","shawarma_ready":"batch_heat","shawarma_next":"batch_heat","shawarma_burnt":"batch_heat","shawarma_assemble":"assemble"}[_area]:return false
    if _area=="shawarma_load" and (shawarma._transfer_kind!="load" or shawarma._advance.disabled):return false
    if _area=="shawarma_ready" and (shawarma._advance.disabled or not shawarma._art._state.heat_on or shawarma._art._state.portions!=3):return false
    if _area=="shawarma_next" and (not shawarma._advance.disabled or not shawarma._art._state.heat_on or shawarma._art._state.portions!=2):return false
    if _area=="shawarma_burnt" and (not shawarma._advance.disabled or shawarma._art._state.heat_on or shawarma._art._state.sellable):return false
   if _area.begins_with("ful_"):
    if compact_overlay or surface._progress.size()!=1:return false
    var pot:=surface._progress[0].get("pot_workspace") as PotWorkspace
    if not is_instance_valid(pot) or not pot.is_visible_in_tree() or not pot._art.is_visible_in_tree():return false
    if pot._kind!={"ful_soak":"soak","ful_transfer":"transfer","ful_cook":"passive_heat","ful_hold":"batch_hold"}[_area]:return false
   if compact_overlay and CozyTheme.compact_for(bounds.size):
    # Compact non-workbench jobs retain the pager geometry contract.
    if surface._action_pagers.size()==1:
     for button in [surface._manage,surface._close]:
      if button.size.y>56 or button.autowrap_mode!=TextServer.AUTOWRAP_OFF:return false
    for pager in surface._action_pagers:
     if not pager._paged or not _first_action_fits(pager,surface._scrolls[1]):return false
     if surface._action_pagers.size()==1 and pager._row.get_parent()!=surface._header:return false
     if not _check_action_pages(pager):return false
  var tracks: Array[Node] = surface._active.find_children("RecipeStepTrack","HFlowContainer",true,false)
  if not surface._progress.is_empty() and tracks.size()!=surface._progress.size():return false
  for track in tracks:
   var current_count := 0
   for marker in track.get_children():
    if marker.theme_type_variation=="RecipeStepNow":current_count+=1
   if current_count!=1:return false
  if CozyTheme.compact_for(bounds.size) and surface._station_art.custom_minimum_size.y>44:return false
 if surface is MarketHub:
  if surface._buttons.size()!=6:return false
  for button in surface._buttons.values():
   if button.disabled or button.size.x<44 or button.size.y<44 or not surface.get_global_rect().grow(1).encloses(button.get_global_rect()):return false
  for button in surface._return_buttons.values():
   if button.disabled or not surface.get_global_rect().grow(1).encloses(button.get_global_rect()):return false
  var backdrop: MarketBackdrop
  for child in hud.get_children():
   if child is MarketBackdrop:backdrop=child;break
  if backdrop==null or not backdrop.visible or backdrop.texture==null or backdrop.mouse_filter!=Control.MOUSE_FILTER_IGNORE:return false
  if not backdrop.get_global_rect().size.is_equal_approx(bounds.size):return false
 if surface is ShopPanel:
  if CozyTheme.compact_for(bounds.size) and surface._selection_art.custom_minimum_size.y>44:return false
  if _area=="shop_basket":
   if not surface._basket_page.visible or surface._basket.size()!=2 or surface._quote==null:return false
   if surface._basket_scroll.size.y<44:return false
   for button in surface._basket_rows.find_children("*","Button",true,false):
    if str(button.get_meta("basket_focus","")).ends_with(":remove") and button.autowrap_mode!=TextServer.AUTOWRAP_OFF:return false
  for button in surface.find_children("*","Button",true,false):
   if button.is_visible_in_tree() and button.get_meta("text_ref","") in ["ui.basket_add","ui.shop_review","ui.shop_confirm","ui.journey_return","market.back"] and not bounds.grow(1).encloses(button.get_global_rect()):return false
 # All production shortcuts must center the artwork on the face, not on
 # the bottom shadow or text baseline. Check both captured locales.
 if _area=="hud":
  var atlas: Image=CozyTheme.ICON_ATLAS.get_image()
  for key in CozyTheme.ICON_INDEX:
   var index: int=CozyTheme.ICON_INDEX[key]
   var cell := atlas.get_region(Rect2i(index*CozyTheme.ICON_CELL,0,CozyTheme.ICON_CELL,CozyTheme.ICON_CELL))
   var used := cell.get_used_rect()
   if used.size==Vector2i.ZERO:return false
   var center := Vector2(used.position)+Vector2(used.size)*0.5
   if center.distance_to(Vector2.ONE*CozyTheme.ICON_CELL*0.5)>1.6:return false
  if CozyTheme.compact_for(bounds.size) and hud._strip._clock_dial.custom_minimum_size.x>86:return false
  for label in [hud._strip._money,hud._strip._state]:
   var badge := label.get_parent().get_parent() as PanelContainer
   if badge==null or badge.size.y<28:return false
   if not badge.get_global_rect().grow(1).encloses(label.get_global_rect()):return false
  for label in [hud._strip._clock,hud._strip._day]:
   if not hud._strip._clock_dial.get_global_rect().grow(1).encloses(label.get_global_rect()):return false
  for key in hud._strip._shortcut_buttons:
   var button: Button=hud._strip._shortcut_buttons[key]
   if button.size.x<44 or button.size.y<44:return false
   var art := button.get_node_or_null("CenteredIcon") as TextureRect
   if art==null or art.texture==null or art.mouse_filter!=Control.MOUSE_FILTER_IGNORE:return false
   var target := button.get_global_rect().get_center()+Vector2(0,UiText.BUTTON_FACE_CENTER_Y)
   if art.get_global_rect().get_center().distance_to(target)>0.5:return false
 if _area=="dialogue":
  var panel := hud.dialogue
  if not panel.visible or panel._box.get_child_count()==0:return false
  if SheetControls.gameplay_area_ratio(panel.get_global_rect(),bounds.size)>SheetControls.GAMEPLAY_AREA_LIMIT:return false
  if panel._speaker.visible and (panel._speaker.size.x<96 or panel._speaker.size.y>80):return false
  if panel._scroll.size.y<44 or panel._reading.size.y<44:return false
  if panel.get_global_rect().position.y<hud._strip.get_global_rect().end.y:return false
  if is_instance_valid(panel._leave):
   if panel._leave.size.y<44 or panel._leave.get_parent()!=panel._header:return false
   if not panel.get_global_rect().grow(1).encloses(panel._leave.get_global_rect()):return false
  if is_instance_valid(panel._current_line):
   if not panel._current_line.is_visible_in_tree() or panel._current_line.get_theme_font_size("font_size")<13:return false
   # The short actual authored fixture must be wholly readable. Long beats
   # remain scrollable and require separate qualification.
   if not panel._reading.get_global_rect().grow(1).encloses(panel._current_line.get_global_rect()):return false
   var speech_style := panel._current_line.get_theme_stylebox("normal")
   if speech_style.get_margin(SIDE_LEFT)<8 or speech_style.get_margin(SIDE_BOTTOM)<6:return false
   print("TYPOGRAPHY_SPEECH height=",panel._current_line.size.y," lines=",panel._current_line.get_line_count()," font_height=",panel._current_line.get_theme_font("font").get_height(panel._current_line.get_theme_font_size("font_size")))
  if not is_instance_valid(panel._choice_pager):return false
  if CozyTheme.compact_for(bounds.size):
   if not panel._choice_pager._paged or not _first_action_fits(panel._choice_pager,panel._scroll):return false
   if panel._choice_pager._row.get_parent()!=panel._header:return false
   if not _check_action_pages(panel._choice_pager):return false
  if is_instance_valid(panel._history) and panel._history.visible:return false
 if _area=="build":
  for child in hud.get_children():
   if child is BuildPanel:
    var dock: BuildPanel=child
    if not dock.visible or dock._actions.size.y<44:return false
    var dock_bounds := dock.get_global_rect()
    for button in [dock._rotate,dock._confirm,dock._store]:
     if not dock_bounds.grow(1).encloses(button.get_global_rect()):return false
    if dock._choices.item_count>0 and (dock._choices.selected<0 or not dock._piece_art.visible):return false
    return dock._tools_scroll.size.y>=64
  return false
 if _area.begins_with("inventory"):
  for child in hud.get_children():
   if child is InventoryPanel:return child._search.size.y<=64 and child._filter.size.y<=64 and child._grid_scroll.size.y>=100
  return false
 return true
# Exercise the real navigation buttons, let Godot settle the new layout,
# and check every action in the existing compact fixtures, not just page one.
# No choice or recipe command callback is invoked by this check.
func _review_action_geometry() -> bool:
 var surface := _visible_area_panel()
 if _area.begins_with("reheat_") and surface is RecipePanel:
  if surface._tabs.current_tab!=2 or not is_instance_valid(surface._reheat_button) or surface._reheat_button.disabled:return false
  if surface._reheat_taking!=(not _area.ends_with("_cold")):return false
  if not _area.ends_with("_cold") and not is_instance_valid(surface._reheat_meter):return false
  if _area.ends_with("_done") and not surface._reheat_label.text.contains(UiText.localized("reheat.microwave_finished" if _area.begins_with("reheat_microwave_") else "reheat.finished")):return false
  if not surface._reheat_label.text.contains(UiText.localized("fryer.texture.soft")):return false
  var scroll:ScrollContainer=surface._scrolls[2]
  scroll.ensure_control_visible(surface._reheat_button)
  for frame in range(4):await get_tree().process_frame
  if not scroll.get_global_rect().grow(1).encloses(surface._reheat_button.get_global_rect()):return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if _area in ["liver_marinating","liver_marinated"] and surface is RecipePanel:
  if surface._tabs.current_tab!=2:return false
  var scroll:ScrollContainer=surface._scrolls[2]
  var expected:=UiText.localized("marination.waiting" if _area=="liver_marinating" else "marination.ready")
  var status_found:=false
  for label in surface._recipes.find_children("*","Label",true,false):
   if label.has_meta("marination_status") and label.text==expected:status_found=true
  if not status_found:return false
  var start_found:=false;var actions:=0
  var before:=session.items.snapshot()
  for button in surface._recipes.find_children("*","Button",true,false):
   var key:=str(button.get_meta("recipe_focus",""))
   if key=="kebda_pane_marinated:start":
    start_found=true
    if button.disabled!=(_area=="liver_marinating"):return false
   elif not key.begins_with("marinate:"):continue
   actions+=1
   scroll.ensure_control_visible(button)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(button.get_global_rect()):return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return start_found and actions>1 and session.items.snapshot()==before
 if _area=="liver_marinated_coat" and surface is RecipePanel:
  if surface._progress.size()!=1 or surface._tabs.current_tab!=1:return false
  var workspace:=surface._progress[0].get("fryer_workspace") as HeatedBatchWorkspace
  return is_instance_valid(workspace) and workspace._kind=="prepare" and workspace._art.is_visible_in_tree()
 if _area.begins_with("inventory_raw") and surface is InventoryPanel:
  var raw: Dictionary=session.items.instances(&"kebda_portion")[0]
  for control in surface._inspector_box.find_children("*","Button",true,false):
   if control.get_meta("inventory_focus","")!="discard_raw:"+str(raw.id):continue
   if control.disabled!=(_area=="inventory_raw"):return false
   var insp_scroll := surface._inspector_box.get_parent() as ScrollContainer
   insp_scroll.size.x -= 1
   insp_scroll.size.x += 1
   for frame in range(4):await get_tree().process_frame
   insp_scroll.ensure_control_visible(control)
   for frame in range(4):await get_tree().process_frame
   return insp_scroll.get_global_rect().grow(1).encloses(control.get_global_rect())
  return false
 if _area=="stovetop_tea_measure" and surface is RecipePanel:
  if surface._tabs.current_tab!=2:return false
  var workspace:=surface._recipes.find_child("TeaMeasureWorkspace",true,false) as TeaWorkspace
  if not is_instance_valid(workspace) or not workspace.is_visible_in_tree():return false
  var scroll:ScrollContainer=surface._scrolls[2]
  for action in [workspace._sources.tea,workspace._sources.sugar,workspace._start]:
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if _area in ["recipe","stovetop_tea_heat","stovetop_tea_brew"] and surface is RecipePanel:
  var workspace := surface._progress[0].get("tea_workspace") as TeaWorkspace
  var scroll: ScrollContainer=surface._scrolls[1]
  var original_scroll := scroll.scroll_vertical
  # Scroll the real controls into view and reject any clipped action, rather
  # than treating an intentionally scrollable workbench as a compact overlay.
  for action in [workspace._active_source,workspace._active_target]:
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):
    print("COZY_REVIEW_CLIPPED_WORKBENCH_ACTION ",action.name," ",action.get_global_rect()," visible=",scroll.get_global_rect())
    return false
  scroll.scroll_vertical=original_scroll
  for frame in range(4):await get_tree().process_frame
  return true
 if _area.begins_with("sausage_") and surface is RecipePanel:
  var scroll: ScrollContainer=surface._scrolls[1]
  var actions: Array[Control]=[]
  for key in ["chopping_workspace","pan_workspace","serving_workspace"]:
   var workspace: Control=surface._progress[0].get(key)
   if is_instance_valid(workspace):
    for button in workspace.find_children("*","Button",true,false):
     if button.visible:actions.append(button)
  for button in surface._action_pagers[0]._controls:actions.append(button)
  var before:=session.items.snapshot();var job_before:=session.workflow.snapshot()
  for action in actions:
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):
    print("COZY_REVIEW_CLIPPED_SAUSAGE_ACTION ",action.name," ",action.get_global_rect()," visible=",scroll.get_global_rect());return false
  if session.items.snapshot()!=before or session.workflow.snapshot()!=job_before:return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if _area=="oven_capacity" and surface is RecipePanel:
  if surface._tabs.current_tab!=2 or not surface._progress.is_empty():return false
  var picker: OptionButton=null;var start: Button=null;var reason:=false
  for control in surface._recipes.find_children("*","OptionButton",true,false):
   if control.get_meta("recipe_focus","")=="potato_baked:batch_size":picker=control;break
  for control in surface._recipes.find_children("*","Button",true,false):
   if control.get_meta("recipe_focus","")=="potato_baked:start":start=control;break
  for label in surface._recipes.find_children("*","Label",true,false):
   if label.text.contains(UiText.localized("cooking.capacity_limit",{"count":2})):reason=true;break
  if picker==null or start==null or picker.get_selected_metadata()!=4 or not start.disabled or not reason:return false
  var scroll: ScrollContainer=surface._scrolls[2]
  scroll.ensure_control_visible(start)
  for frame in range(4):await get_tree().process_frame
  if not scroll.get_global_rect().grow(1).encloses(start.get_global_rect()):return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if (_area.begins_with("fryer_") or _area.begins_with("oven_")) and surface is RecipePanel:
  var workspace:=surface._progress[0].get("oven_workspace" if _area.begins_with("oven_") else "fryer_workspace") as HeatedBatchWorkspace
  var scroll: ScrollContainer=surface._scrolls[1]
  var actions: Array[Control]=[]
  for button in workspace.find_children("*","Button",true,false):
   if button.visible:actions.append(button)
  for button in surface._action_pagers[0]._controls:actions.append(button)
  var before:=session.items.snapshot();var job_before:=session.workflow.snapshot()
  for action in actions:
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):
    print("COZY_REVIEW_CLIPPED_HEATED_BATCH_ACTION ",action.name," ",action.get_global_rect()," visible=",scroll.get_global_rect());return false
  if session.items.snapshot()!=before or session.workflow.snapshot()!=job_before:return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if _area.begins_with("shawarma_") and surface is RecipePanel:
  var workspace:=surface._progress[0].get("shawarma_workspace") as ShawarmaWorkspace
  var scroll: ScrollContainer=surface._scrolls[1]
  var actions: Array[Control]=[]
  for button in workspace.find_children("*","Button",true,false):
   if button.visible:actions.append(button)
  for button in surface._action_pagers[0]._controls:actions.append(button)
  var before:=session.items.snapshot();var job_before:=session.workflow.snapshot()
  for action in actions:
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):
    print("COZY_REVIEW_CLIPPED_SHAWARMA_ACTION ",action.name," ",action.get_global_rect()," visible=",scroll.get_global_rect());return false
  if session.items.snapshot()!=before or session.workflow.snapshot()!=job_before:return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if _area.begins_with("ful_") and surface is RecipePanel:
  var workspace:=surface._progress[0].get("pot_workspace") as PotWorkspace
  var scroll: ScrollContainer=surface._scrolls[1]
  var actions: Array[Control]=[]
  for button in workspace.find_children("*","Button",true,false):
   if button.visible:actions.append(button)
  for button in surface._action_pagers[0]._controls:actions.append(button)
  var before:=session.items.snapshot();var job_before:=session.workflow.snapshot()
  for action in actions:
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if action.size.y<44 or not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):
    print("COZY_REVIEW_CLIPPED_POT_ACTION ",action.name," ",action.get_global_rect()," visible=",scroll.get_global_rect());return false
  if session.items.snapshot()!=before or session.workflow.snapshot()!=job_before:return false
  scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if surface is PaymentPanel:
  var scroll: ScrollContainer=surface._scroll
  if scroll.size.y<44:return false
  for action in surface._choices.get_children():
   scroll.ensure_control_visible(action)
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):return false
  if _area=="payment_withdraw":
   var before := session.service.snapshot();var items := session.items.snapshot();var funds := session.wallet.balance
   if surface._choices.get_child_count()!=2 or surface._choices.get_child(0).text!=_text.text("payment_withdraw"):return false
   surface._choices.get_child(0).pressed.emit()
   for frame in range(4):await get_tree().process_frame
   if not surface._confirm_withdraw or surface._choices.get_child_count()!=2 or surface._choices.get_child(0).text!=_text.text("payment_withdraw_yes"):return false
   for action in surface._choices.get_children():
    if action.size.y<44:return false
    scroll.ensure_control_visible(action)
    for frame in range(4):await get_tree().process_frame
    if not scroll.get_global_rect().grow(1).encloses(action.get_global_rect()):return false
   surface._choices.get_child(1).pressed.emit()
   for frame in range(4):await get_tree().process_frame
   if surface._confirm_withdraw or session.service.snapshot()!=before or session.items.snapshot()!=items or session.wallet.balance!=funds:return false
   # Capture the explicit confirmation, without cancelling the fixture order.
   surface._choices.get_child(0).pressed.emit()
   scroll.scroll_vertical=0
  elif _area=="payment_recovery":
   var before := session.service.snapshot();var items := session.items.snapshot();var balance := session.wallet.balance
   if surface._choices.get_child_count()!=3 or surface._choices.get_child(0).text!=_text.text("payment_apologize_remake"):return false
   surface._choices.get_child(0).pressed.emit()
   for frame in range(4):await get_tree().process_frame
   if not surface._feedback.visible or surface._remake_reply.is_empty() or surface._choices.get_child_count()!=1:return false
   if session.service.snapshot()!=before or session.items.snapshot()!=items or session.wallet.balance!=balance:return false
   scroll.ensure_control_visible(surface._choices.get_child(0))
   for frame in range(4):await get_tree().process_frame
   if not scroll.get_global_rect().grow(1).encloses(surface._choices.get_child(0).get_global_rect()):return false
  else:
   var order := session.service.order(surface._order_id)
   var discount := OrderState.voluntary_discount(order.base_price)
   var label := _text.text("payment_discount",{"percent":OrderState.VOLUNTARY_DISCOUNT_PERCENT,"amount":NotebookView.money(order.base_price-discount)})
   if discount<=0 or order.discount_minor!=0 or order.payment!=-1 or surface._choices.get_child_count()<3 or surface._choices.get_child(1).text!=label:return false
   scroll.scroll_vertical=0
  for frame in range(4):await get_tree().process_frame
  return true
 if not CozyTheme.compact_for(get_viewport_rect().size):return true
 if surface is DialoguePanel:
  return await _review_pager_geometry(surface._choice_pager,surface._scroll)
 if surface is RecipePanel and bool(surface.get_meta("gameplay_overlay",false)) and surface._action_pagers.size()==1:
  return await _review_pager_geometry(surface._action_pagers[0],surface._scrolls[1])
 return true

func _review_pager_geometry(pager: OverlayActionPager, scroll: ScrollContainer) -> bool:
 if not is_instance_valid(pager):return false
 var original := pager._index
 pager.select(0)
 for index in range(pager._controls.size()):
  if index>0:pager._next.pressed.emit()
  for frame in range(4):await get_tree().process_frame
  if pager._index!=index:return false
  if not _first_action_fits(pager,scroll):return false
  var surface := _visible_area_panel()
  if surface is RecipePanel:
   for entry in surface._progress:
    if entry.get("pager")!=pager:continue
    var action: Control=pager.selected_control()
    var duplicate: bool = action is Button and str(action.get_meta("recipe_focus",""))==str(entry.job_id)+":advance" and str(action.text)==str(entry.step_text)
    if entry.stage.visible==duplicate:return false
  if pager._row.visible and not pager._row.get_parent().get_global_rect().grow(1).encloses(pager._row.get_global_rect()):return false
 while pager._index>original:
  pager._previous.pressed.emit()
  for frame in range(2):await get_tree().process_frame
 for frame in range(4):await get_tree().process_frame
 return pager._index==original

func _first_action_fits(pager: OverlayActionPager, scroll: ScrollContainer) -> bool:
 var action := pager.selected_control()
 if not is_instance_valid(action):return false
 var view := scroll.get_global_rect()
 if not view.grow(1).encloses(action.get_global_rect()):
  print("COZY_REVIEW_CLIPPED_ACTION ",_area," ",action.get_global_rect()," visible=",view)
  return false
 return true

func _check_action_pages(pager: OverlayActionPager) -> bool:
 # Exercise paging through every existing action without invoking its callback.
 # Geometry is qualified separately after containers have settled.
 var original := pager._index
 for index in range(pager._controls.size()):
  pager.select(index)
  if pager.selected_control()!=pager._controls[index]:return false
  for j in range(pager._controls.size()):
   if pager._controls[j].visible!=(j==index):return false
  if pager._next.disabled!=(index==pager._controls.size()-1):return false
  if pager._previous.disabled!=(index==0):return false
 pager.select(original)
 return true

func _capture(exit_code: int=0) -> void:
 if DisplayServer.get_name()=="headless":
  print("COZY_UI_CAPTURE skipped: headless display has no rendered image")
 else:
  await RenderingServer.frame_post_draw
  DirAccess.make_dir_recursive_absolute(_capture_dir)
  var path := _capture_dir.path_join(_area+"-"+_locale.locale+".png")
  var error := get_viewport().get_texture().get_image().save_png(path)
  print("COZY_UI_CAPTURE ",path," status=",error)
 # Exercise the production button binding after the review image is captured.
 if exit_code==0 and _area=="inventory_raw_expired" and _parameter("verify-discard","0")=="1":
  var surface:=_visible_area_panel() as InventoryPanel
  var raw: Dictionary=session.items.instances(&"kebda_portion")[0]
  var discard: Button
  for control in surface._inspector_box.find_children("*","Button",true,false):
   if control.get_meta("inventory_focus","")!="discard_raw:"+str(raw.id):continue
   discard=control;break
  if not is_instance_valid(discard) or discard.disabled:exit_code=1
  else:
   discard.pressed.emit()
   await get_tree().process_frame
   var receipt: Dictionary=session.items.snapshot().discarded.get(raw.id,{})
   if not session.items.get_item(StringName(raw.id)).is_empty() or receipt.get("reason")!="raw_expired" or receipt.get("item",{}).get("quantity")!=raw.quantity:exit_code=1
   else:print("RAW_DISCARD_BUTTON_PASS")
 # Let InkGD finish its deferred runtime-removal callbacks before native exit.
 session.personal.leave()
 for id in session.narrative.sessions.keys():session.narrative.cancel(StringName(id))
 await get_tree().process_frame
 for player in session.ink_players.get_children():
  player.destroy()
  player.queue_free()
 for index in range(3):await get_tree().process_frame
 get_tree().quit(exit_code)

func _approach_station(station: StringName) -> void:
 var ground:=session.spaces.ground(station)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
func _advance_recipe(seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
