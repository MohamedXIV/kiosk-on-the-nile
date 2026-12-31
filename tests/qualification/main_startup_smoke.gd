extends SceneTree
## Exercise the shipping Main scene and actual HUD signal wiring, not a mock.
## Run only with a temporary user data directory (tools/check-ui-startup.sh).
func _initialize() -> void:
 call_deferred("_run")

func _require(ok: bool, stage: String) -> bool:
 if ok:return true
 push_error("STARTUP_SMOKE_FAILED: "+stage)
 quit(1)
 return false

func _run() -> void:
 var scene := load("res://game/app/main.tscn") as PackedScene
 if not _require(scene!=null,"load main scene"):return
 var main := scene.instantiate() as Main
 if not _require(main!=null,"instantiate Main"):return
 root.add_child(main)
 current_scene=main
 for frame in range(12):await process_frame
 if not _require(is_instance_valid(main._title) and main._title.visible,"title is visible"):return
 if not _require(is_instance_valid(main._title._actions) and main._title._actions.is_inside_tree(),"title actions configured"):return
 if not _require(main._session==null,"title does not start a session"):return
 var loading := TitleScreen.boot(main._ui_layer)
 # Change the native window size, not content_scale_size. This exercises
 # the same policy as the shipping scene, unlike the capture fixtures.
 for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
  root.size=extent
  for frame in range(8):await process_frame
  if not _require(root.get_visible_rect().size.is_equal_approx(Vector2(extent)),"title logical resize "+str(extent)):return
  if not _require(root.get_visible_rect().grow(1).encloses(main._title._actions.get_global_rect()),"title action bounds "+str(extent)):return
  if not _require(loading.get_global_rect().size.is_equal_approx(root.get_visible_rect().size),"loading label fills viewport "+str(extent)):return
  print("RESPONSIVE_TITLE ",extent," logical=",root.get_visible_rect().size)
 loading.queue_free()
 await process_frame
 main._on_world_3d_toggled(false)
 main._title.new_requested.emit()
 for frame in range(24):await process_frame
 if not _require(is_instance_valid(main._session) and main._session.running,"new game running"):return
 if not _require(main._title==null and is_instance_valid(main._hud) and main._hud.is_inside_tree(),"game HUD installed"):return
 if not _require(is_instance_valid(main._inventory_panel) and is_instance_valid(main._recipe_panel),"work panels installed"):return
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"locale "+language):return
  await process_frame
  for id in main._supplier_panel._basket_labels:
   var label: Label=main._supplier_panel._basket_labels[id]
   if not _require(label.text.begins_with(ItemText.definition(main._session,str(id))+" · "),"supplier label "+str(id)+" "+language):return
  main._hud._strip._shortcut_buttons["bag"].pressed.emit()
  await process_frame
  if not _require(main._inventory_panel.visible and main._modals.active_id()=="inventory","inventory shortcut "+language):return
  main._modals.close_active()
  await process_frame
  main._hud._strip._shortcut_buttons["notebook"].pressed.emit()
  await process_frame
  if not _require(main._hud.notebook.visible and main._modals.active_id()=="notebook","notebook shortcut "+language):return
  main._modals.close_active()
  await process_frame
 if not _require(not main._modals.blocking(),"modal close"):return
 # Keep one real management panel open across a live resize round trip.
 main._hud._strip._shortcut_buttons["bag"].pressed.emit()
 await process_frame
 for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
  root.size=extent
  for frame in range(10):await process_frame
  var logical := root.get_visible_rect().size
  if not _require(logical.is_equal_approx(Vector2(extent)),"live logical resize "+str(extent)):return
  if not _require(main._hud._strip.theme==CozyTheme.for_viewport(logical),"live HUD density "+str(extent)):return
  if not _require(main._modals.active_id()=="inventory" and main._inventory_panel.visible,"inventory retained "+str(extent)):return
  if not _require(root.get_visible_rect().grow(1).encloses(main._inventory_panel.get_global_rect()),"live inventory bounds "+str(extent)):return
  if not _require(is_equal_approx(logical.y/main._camera.zoom.y,float(AdaptiveViewport.REFERENCE.y)),"world vertical framing "+str(extent)):return
  print("RESPONSIVE_LIVE ",extent," density=",CozyTheme.density_name(logical)," camera_zoom=",main._camera.zoom)
 main._modals.close_active()
 await process_frame
 if not _require(not main._modals.blocking(),"responsive modal close"):return
 # Exercise the actual recipe panel drag/drop endpoints and button fallback in both languages.
 var session := main._session
 session.running=false
 var pan := &"starter_frying_pan"
 var stove := &"kebda"
 session.location_id=&"kiosk"
 var ground := session.spaces.ground(stove)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;break
 var burner: Variant=main._rooms.kiosk._item_visuals.get(str(stove))
 if not _require(burner is BurnerView and not burner._pan_present,"actual empty stove visual"):return
 if not _require(main._rooms.kiosk.definition.data.interactions.any(func(target):return target.get("instance_id")==str(stove) and target.action=="recipes"),"world stove opens its own recipe panel"):return
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"cookware locale "+language):return
  main._recipe_panel.present(stove)
  for frame in range(5):await process_frame
  var source := _cookware_control(main._recipe_panel,"cookware:mount:starter_frying_pan")
  var target := _cookware_control(main._recipe_panel,"cookware:drop_stove")
  if not _require(source!=null and target!=null and target._can_drop_data(Vector2.ZERO,source.payload),"cookware drag endpoint "+language):return
  var bad: Dictionary = (source as CookingDragButton).payload.duplicate(true);bad.item_id="invented_pan"
  if not _require(not target._can_drop_data(Vector2.ZERO,bad),"cookware invalid drag "+language):return
  target._drop_data(Vector2.ZERO,source.payload)
  for frame in range(5):await process_frame
  if not _require(session.items.get_item(pan).container_id=="kebda:cookware","mounted via drop handler "+language):return
  if not _require(burner._pan_present,"mounted utensil drawn on stove "+language):return
  var mounted := _cookware_control(main._recipe_panel,"cookware:mounted")
  var remove := _cookware_control(main._recipe_panel,"cookware:remove")
  if not _require(mounted!=null and remove!=null and remove._can_drop_data(Vector2.ZERO,mounted.payload),"unmount endpoint "+language):return
  remove.pressed.emit()
  for frame in range(5):await process_frame
  if not _require(session.items.get_item(pan).container_id=="kiosk_furniture","unmounted via button "+language):return
  if not _require(not burner._pan_present,"empty stove visual after removal "+language):return
  main._recipe_panel.hide()
  await process_frame
 # The owned ful pot can use a free prep surface, not the direct grill or kettle.
 var counter := &"counter_2"
 var pot := &"starter_ful_pot"
 var counter_ground := session.spaces.ground(counter)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=counter_ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;break
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"pot locale "+language):return
  main._recipe_panel.present(counter)
  for frame in range(5):await process_frame
  var source := _cookware_control(main._recipe_panel,"cookware:mount:starter_ful_pot")
  if not _require(source!=null,"pot mount control "+language):return
  source.pressed.emit()
  for frame in range(5):await process_frame
  if not _require(session.items.get_item(pot).container_id=="counter_2:cookware","pot placed "+language):return
  if not _require(main._rooms.kiosk._surface_foods["counter_2:top"]._raw.get("id")==str(pot),"actual pot drawn on counter "+language):return
  var remove := _cookware_control(main._recipe_panel,"cookware:remove")
  if not _require(remove!=null,"pot remove control "+language):return
  remove.pressed.emit()
  for frame in range(5):await process_frame
  if not _require(session.items.get_item(pot).container_id=="kiosk_furniture","pot removed "+language):return
  if not _require(main._rooms.kiosk._surface_foods["counter_2:top"]._raw.is_empty(),"counter visual cleared "+language):return
  main._recipe_panel.hide()
  await process_frame
 # Ful workbench uses the mounted owned vessel and real world stations.
 var ful: Dictionary=session.workflow.recipes().ful
 var ful_grants: Dictionary={}
 for input in ful.inputs:ful_grants[input.definition_id]=int(input.quantity)
 if not _require(session.inventory.restock_legacy(ful_grants,"starter").ok,"ful stock"):return
 if not _require(session.workflow.mount_cookware(counter,pot,&"kiosk").ok,"ful workbench mount"):return
 var ful_start:=session.workflow.start(&"ful",&"kiosk",PackedStringArray([str(counter),str(stove)]))
 if not _require(ful_start.ok,"ful workbench start"):return
 var ful_id:=StringName(ful_start.details.job_id)
 main._recipe_panel.present(counter)
 for frame in range(5):await process_frame
 var pot_workbench:=main._recipe_panel._progress[0].get("pot_workspace") as PotWorkspace
 if not _require(is_instance_valid(pot_workbench) and pot_workbench._kind=="prepare" and pot_workbench._advance.disabled,"ful prepare workbench"):return
 var ful_seconds:=float(ful.steps[0].duration)
 session.clock.advance(ful_seconds);session.workflow.tick(session.clock.frame(ful_seconds));main._recipe_panel._update_progress()
 pot_workbench._advance.pressed.emit()
 for frame in range(5):await process_frame
 pot_workbench=main._recipe_panel._progress[0].get("pot_workspace") as PotWorkspace
 if not _require(is_instance_valid(pot_workbench) and pot_workbench._kind=="soak","ful soak workbench"):return
 # Qualify early collection as a real option; domain tests cover full soaking.
 pot_workbench._advance.pressed.emit()
 for frame in range(5):await process_frame
 var carried:=session.inventory.held_id()
 if not _require(not carried.is_empty(),"ful carried vessel"):return
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 main._recipe_panel.present(stove)
 for frame in range(5):await process_frame
 pot_workbench=main._recipe_panel._progress[0].get("pot_workspace") as PotWorkspace
 if not _require(is_instance_valid(pot_workbench) and pot_workbench._kind=="transfer" and pot_workbench._target._can_drop_data(Vector2.ZERO,pot_workbench._source.payload),"ful transfer workbench"):return
 pot_workbench._target.pressed.emit()
 for frame in range(5):await process_frame
 if not _require(session.items.get_item(pot).container_id=="kebda:cookware" and session.inventory.held_id().is_empty(),"ful pot actually transferred"):return
 if not _require(burner._pot_present and not burner._pan_present,"loaded pot in actual stove visual"):return
 session.workflow.tick(session.clock.elapse_minutes(float(ful.steps[3].duration)))
 for frame in range(5):await process_frame
 if not _require(session.workflow.progress_view(ful_id).kind=="batch_hold","ful actual ready transition"):return
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"ful holding locale "+language):return
  main._recipe_panel.present(stove)
  for frame in range(5):await process_frame
  pot_workbench=main._recipe_panel._progress[0].get("pot_workspace") as PotWorkspace
  if not _require(is_instance_valid(pot_workbench) and pot_workbench._kind=="batch_hold","ful holding workspace "+language):return
  if not _require(pot_workbench._status.text.contains(UiText.localized("pan.temperature.hot")),"hot ful label "+language):return
  pot_workbench._heat_buttons.off.pressed.emit()
  for frame in range(5):await process_frame
  session.workflow.tick(session.clock.elapse_minutes(float(ful.holding_heat.cool_minutes)))
  main._recipe_panel._update_progress()
  pot_workbench=main._recipe_panel._progress[0].get("pot_workspace") as PotWorkspace
  if not _require(pot_workbench._status.text.contains(UiText.localized("pan.temperature.cold")),"cold ful label "+language):return
  await _tea_capture("ful-cold-"+language)
  pot_workbench._heat_buttons.low.pressed.emit()
  for frame in range(5):await process_frame
  session.workflow.tick(session.clock.elapse_minutes(float(ful.holding_heat.reheat_minutes)))
  main._recipe_panel._update_progress()
  pot_workbench=main._recipe_panel._progress[0].get("pot_workspace") as PotWorkspace
  if not _require(pot_workbench._status.text.contains(UiText.localized("pan.temperature.hot")),"reheated ful label "+language):return
  await _tea_capture("ful-reheated-"+language)
 print("FUL_HOLDING_MAIN_SMOKE_PASS")
 if not _require(session.workflow.act(ful_id,&"cancel").ok,"ful fixture cancel"):return
 if not _require(session.items.get_item(pot).container_id=="kebda:cookware","ful cancelled pot preserved"):return
 if not _require(session.workflow.unmount_cookware(stove,&"kiosk").ok,"ful return pot to storage"):return
 main._recipe_panel.hide()
 print("FUL_WORKSPACE_MAIN_SMOKE_PASS")
 # A range is one physical object with separately selectable working slots.
 var range_id := &"smoke_range"
 var range_grant := session.items.prepare_grants([{"id":str(range_id),"definition_id":"gas_range","quantity":1,"container_id":"kiosk_furniture","attributes":{}}])
 if not _require(range_grant.ok,"range grant"):return
 if not _require(session.items.commit(range_grant.details.change).ok,"range grant commit"):return
 if not _require(_place_range(session,range_id),"range placement"):return
 for frame in range(8):await process_frame
 var range_ground := session.spaces.ground(range_id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=range_ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):
   session.player_ground=point;break
 var range_view: Variant=main._rooms.kiosk._item_visuals.get(str(range_id))
 if not _require(range_view is BurnerView,"world range visual"):return
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"range locale "+language):return
  main._recipe_panel.present(range_id)
  for frame in range(5):await process_frame
  var picker := main._recipe_panel._slot_picker
  var strip := main._recipe_panel._station_strip
  if not _require(strip.visible and picker.item_count==3 and strip.get_child_count()==3,"range slot selector "+language):return
  if not _require(picker.get_item_text(0)==UiText.localized("cooking.slot.left") and picker.get_item_text(1)==UiText.localized("cooking.slot.right") and picker.get_item_text(2)==UiText.localized("cooking.slot.oven"),"localized range slots "+language):return
  picker.select(1);picker.item_selected.emit(1)
  for frame in range(5):await process_frame
  if not _require(main._recipe_panel._instance_id==&"smoke_range@right","right burner selection "+language):return
  var source := _cookware_control(main._recipe_panel,"cookware:mount:starter_frying_pan")
  var target := _cookware_control(main._recipe_panel,"cookware:drop_stove")
  if not _require(source!=null and target!=null and target._can_drop_data(Vector2.ZERO,source.payload),"right burner drag "+language):return
  target._drop_data(Vector2.ZERO,source.payload)
  for frame in range(5):await process_frame
  if not _require(session.items.get_item(pan).container_id=="smoke_range@right:cookware","right burner mounted "+language):return
  if not _require(range_view._range_utensils.get("right")=="frying_pan" and range_view._range_utensils.get("left")=="","right burner visual "+language):return
  picker.select(2);picker.item_selected.emit(2)
  for frame in range(5):await process_frame
  if not _require(main._recipe_panel._instance_id==&"smoke_range@oven" and _cookware_control(main._recipe_panel,"cookware:mounted")==null,"oven selection "+language):return
  for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
   root.size=extent
   for frame in range(8):await process_frame
   if not _require(root.get_visible_rect().grow(1).encloses(main._recipe_panel.get_global_rect()),"range panel bounds "+language+str(extent)):return
   if not _require(main._recipe_panel.get_global_rect().grow(1).encloses(strip.get_global_rect()),"range picker bounds "+language+str(extent)):return
  picker.select(1);picker.item_selected.emit(1)
  for frame in range(5):await process_frame
  var remove := _cookware_control(main._recipe_panel,"cookware:remove")
  if not _require(remove!=null,"remove right pan "+language):return
  remove.pressed.emit()
  for frame in range(5):await process_frame
  if not _require(range_view._range_utensils.get("right")=="" and session.items.get_item(pan).container_id=="kiosk_furniture","right burner cleared "+language):return
  main._recipe_panel.hide()
  await process_frame
 if not _require(session.spaces.store(range_id).ok,"empty range stored"):return
 print("MULTISLOT_RANGE_MAIN_SMOKE_PASS")
 print("PORTABLE_COOKWARE_MAIN_SMOKE_PASS")
 print("COOKWARE_MAIN_SMOKE_PASS")
 # Exercise real tea workbench controls and graphical drop zones, not only workflow calls.
 var tea_ground := session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=tea_ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var tea: Dictionary=session.workflow.recipes().tea
 main._sound.set_muted(false)
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"tea locale "+language):return
  main._recipe_panel.present(&"tea")
  for frame in range(5):await process_frame
  var workspace := main._recipe_panel.find_child("TeaMeasureWorkspace",true,false) as TeaWorkspace
  if not _require(workspace!=null and workspace.is_visible_in_tree(),"tea draft visible "+language):return
  var source: CookingDragButton=workspace._sources.tea
  var target := _tea_point(workspace._art,Vector2(55,73))
  if not _require(workspace._art._can_drop_data(target,source.payload),"tea graphical measure target "+language):return
  if not _require(not workspace._art._can_drop_data(_tea_point(workspace._art,Vector2(305,77)),source.payload),"wrong tea drop target "+language):return
  workspace._art._drop_data(target,source.payload)
  if not _require(workspace._art.feedback_subject=="tea" and workspace._art.pulse_fraction("measure")>0.0,"measure feedback "+language):return
  if not _require(main._sound._cooking_player.stream==main._sound._cooking_cues["measure"],"measure audio feedback "+language):return
  source.pressed.emit()
  workspace._sources.sugar.pressed.emit();workspace._sources.sugar.pressed.emit();workspace._sources.sugar.pressed.emit()
  if not _require(workspace._doses=={"tea":4,"sugar":12} and not workspace._start.disabled,"tea measured draft "+language):return
  var limit_stock:=session.items.snapshot()
  var max_tea:=TeaMeasurement.max_dose(tea.measurement_workspace.tea_doses)
  var tea_step:=int(tea.measurement_workspace.tea_step)
  for extra in range(int((max_tea-int(workspace._doses.tea))/float(tea_step))):source.pressed.emit()
  if not _require(workspace._doses.tea==max_tea and source.disabled and not workspace._start.disabled and not workspace._art._can_drop_data(target,source.payload),"tea maximum dose "+language):return
  for extra in range(int((max_tea-4)/float(tea_step))):workspace._remove.tea.pressed.emit()
  if not _require(workspace._doses.tea==4 and not source.disabled and session.items.snapshot()==limit_stock,"tea draft reversible "+language):return
  await _tea_capture("measure-"+language)
  workspace._start.pressed.emit()
  for frame in range(5):await process_frame
  var job := session.workflow.active_at(&"tea")
  if not _require(not job.is_empty() and job.definition.measured_doses=={"tea":4,"sugar":12},"measured job "+language):return
  workspace=main._recipe_panel.find_child("TeaActiveWorkspace",true,false) as TeaWorkspace
  if not _require(workspace!=null and workspace._active_source.disabled,"waiting for hot water "+language):return
  if not _require(workspace._art.ambient_heat,"kettle heat feedback "+language):return
  var seconds := float(tea.steps[0].duration)/float(tea.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds));main._recipe_panel._update_progress()
  var kettle := _tea_point(workspace._art,Vector2(305,77))
  if not _require(workspace._art._can_drop_data(kettle,workspace._active_source.payload),"boiled kettle graphical target "+language):return
  workspace._art._drop_data(kettle,workspace._active_source.payload)
  for frame in range(5):await process_frame
  workspace=main._recipe_panel.find_child("TeaActiveWorkspace",true,false) as TeaWorkspace
  if not _require(workspace!=null and workspace._active_source.disabled,"brewing visual "+language):return
  if not _require(is_instance_valid(workspace._stir_button) and not workspace._stir_button.disabled,"stirring available "+language):return
  # Dispatch synthetic mouse events via the shipping Viewport input path.
  var art := workspace._art
  var initial := art.get_global_transform_with_canvas()*_tea_point(art,TeaWorkspaceArt.CUP_CENTER+Vector2(20,0))
  var press := InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=initial;press.global_position=initial
  root.push_input(press,true)
  for i in range(1,33):
   var pos := art.get_global_transform_with_canvas()*_tea_point(art,TeaWorkspaceArt.CUP_CENTER+Vector2.from_angle(TAU*i/32.0)*20)
   var motion := InputEventMouseMotion.new();motion.position=pos;motion.global_position=pos;motion.button_mask=MOUSE_BUTTON_MASK_LEFT
   root.push_input(motion,true)
  var release := InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=initial;release.global_position=initial
  root.push_input(release,true)
  if not _require(session.workflow.progress_view(StringName(job.id)).stir_turns==1,"pointer stir turn "+language):return
  if not _require(art.pulse_fraction("stir")>0.0 and not art.ambient_heat,"tea stir feedback "+language):return
  if not _require(main._sound._cooking_player.stream==main._sound._cooking_cues["stir"],"stir audio feedback "+language):return
  await _tea_capture("stir-"+language)
  workspace._stir_button.pressed.emit()
  if not _require(session.workflow.progress_view(StringName(job.id)).stir_turns==2 and workspace._stir_button.disabled,"accessible stir alternative "+language):return
  seconds=float(tea.steps[1].duration)/float(tea.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds));main._recipe_panel._update_progress()
  for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
   root.size=extent
   for frame in range(8):await process_frame
   if not _require(root.get_visible_rect().grow(1).encloses(main._recipe_panel.get_global_rect()),"tea workbench bounds "+language+str(extent)):return
  await _tea_capture("brew-"+language)
  var cup := _tea_point(workspace._art,Vector2(77,74))
  if not _require(workspace._art._can_drop_data(cup,workspace._active_source.payload),"cup graphical target "+language):return
  workspace._art._drop_data(cup,workspace._active_source.payload)
  for frame in range(5):await process_frame
  var drink := session.cooking.held_item()
  if not _require(drink!=null and drink.food_id==&"tea" and drink.sugar_id==&"extra","served tea "+language):return
  if not _require(session.cooking.take_held(drink.id)!=null,"clear tea for next fixture "+language):return
  main._recipe_panel.hide();await process_frame
 print("TEA_WORKSPACE_MAIN_SMOKE_PASS")
 var kebda: Dictionary=session.config.section("recipe_workflows").kebda
 for language in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(language).ok,"chopping locale "+language):return
  session.location_id=&"kiosk"
  for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
   var point: Vector2=ground+direction
   if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
  var grants:={}
  for input in kebda.inputs:
   var missing:=maxi(0,int(input.quantity)-session.inventory.stock_count(&"kiosk",StringName(input.definition_id)))
   if missing>0:grants[input.definition_id]=missing
  if not _require(session.inventory.restock_legacy(grants,"starter").ok,"chopping stock"):return
  if not _require(session.workflow.mount_cookware(stove,pan,&"kiosk").ok,"chopping mount"):return
  main._recipe_panel.present(stove)
  for frame in range(5):await process_frame
  var size_picker:=main._recipe_panel.find_child("BatchSizePicker",true,false) as OptionButton
  if not _require(size_picker!=null and size_picker.item_count==3,"batch sizes visible "+language):return
  size_picker.select(0);size_picker.item_selected.emit(0)
  for frame in range(5):await process_frame
  if not _require(main._recipe_panel._batch_drafts[str(stove)].kebda==1,"batch size selection "+language):return
  await _tea_capture("batch-"+language)
  size_picker=main._recipe_panel.find_child("BatchSizePicker",true,false) as OptionButton
  if not _require(size_picker!=null and size_picker.get_selected_metadata()==1,"batch selection retained "+language):return
  size_picker.select(1);size_picker.item_selected.emit(1)
  for frame in range(5):await process_frame
  var start_button: Button=null
  for candidate in main._recipe_panel._recipes.find_children("*","Button",true,false):
   if candidate.get_meta("recipe_focus","")=="kebda:start":start_button=candidate;break
  if not _require(start_button!=null and not start_button.disabled,"batch start available "+language):return
  start_button.pressed.emit()
  var started:=session.workflow.active_at(stove)
  if not _require(not started.is_empty() and started.definition.get("selected_batch_size")==3,"batch selection start "+language):return
  var id:=StringName(started.id)
  main._recipe_panel.present(stove)
  for frame in range(10):await process_frame
  var workspace:=main._recipe_panel.find_child("ChoppingWorkspace",true,false) as ChoppingWorkspace
  if not _require(workspace!=null and workspace.is_visible_in_tree(),"chopping workspace visible "+language):return
  var board:=workspace._board
  var material: String=board.materials[0];var lane:=board.cut_lane(0)
  var transform:=board.get_global_transform_with_canvas()
  var origin: Vector2=(board.size-ChoppingBoard.BOARD*board._factor())*0.5
  var first: Vector2=transform*(origin+Vector2(lane.get_center().x,lane.position.y+8)*board._factor())
  var last: Vector2=transform*(origin+Vector2(lane.get_center().x,lane.end.y-8)*board._factor())
  var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=first;press.global_position=first;root.push_input(press,true)
  var motion:=InputEventMouseMotion.new();motion.position=last;motion.global_position=last;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
  var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=last;release.global_position=last;root.push_input(release,true)
  if not _require(session.workflow.progress_view(id).chop_counts[material]==1,"pointer cut "+language):return
  if not _require(board.feedback_subject==material and board.pulse_fraction("cut")>0.0,"chop feedback "+language):return
  if not _require(main._sound._cooking_player.stream==main._sound._cooking_cues["cut"],"cut audio feedback "+language):return
  workspace._buttons[material].pressed.emit()
  if not _require(session.workflow.progress_view(id).chop_counts[material]==2,"accessible cut "+language):return
  await _tea_capture("chopping-"+language)
  for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
   root.size=extent
   for frame in range(8):await process_frame
   if not _require(root.get_visible_rect().grow(1).encloses(main._recipe_panel.get_global_rect()),"chopping workbench bounds "+language+str(extent)):return
  var pan_workbench:=main._recipe_panel.find_child("PanWorkspace",true,false) as PanWorkspace
  if not _require(pan_workbench!=null and pan_workbench._start.disabled,"pan load available "+language):return
  var surface:=pan_workbench._art
  var target: Vector2=(surface.size-PanWorkspaceArt.SURFACE*surface._factor())*0.5+PanWorkspaceArt.CENTER*surface._factor()
  var oil: CookingDragButton=pan_workbench._buttons["oil"]
  if not _require(surface._can_drop_data(target,oil.payload),"pan drop target "+language):return
  surface._drop_data(target,oil.payload)
  if not _require(session.workflow.progress_view(id).pan_loaded==["oil"] and oil.disabled,"pan oil loaded "+language):return
  if not _require(surface.feedback_subject=="oil" and surface.pulse_fraction("add")>0.0,"pan load feedback "+language):return
  if not _require(main._sound._cooking_player.stream==main._sound._cooking_cues["add"],"add audio feedback "+language):return
  for input in kebda.inputs:
   if input.definition_id!="oil":pan_workbench._buttons[input.definition_id].pressed.emit()
  var prep_seconds:=float(kebda.steps[0].duration)/float(kebda.presentation_minutes_per_second)
  session.clock.advance(prep_seconds);session.workflow.tick(session.clock.frame(prep_seconds))
  pan_workbench.update_active(session.workflow.progress_view(id))
  if not _require(not pan_workbench._start.disabled,"pan ready "+language):return
  pan_workbench._start.pressed.emit()
  for frame in range(12):await process_frame
  pan_workbench=main._recipe_panel.find_child("PanWorkspace",true,false) as PanWorkspace
  if not _require(pan_workbench!=null and is_instance_valid(pan_workbench._stir),"pan stirring available "+language):return
  surface=pan_workbench._art
  var pan_transform:=surface.get_global_transform_with_canvas()
  var pan_origin: Vector2=(surface.size-PanWorkspaceArt.SURFACE*surface._factor())*0.5
  var start_point: Vector2=pan_transform*(pan_origin+(PanWorkspaceArt.CENTER+Vector2(36,0))*surface._factor())
  press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=start_point;press.global_position=start_point;root.push_input(press,true)
  for index in range(1,17):
   var point: Vector2=pan_transform*(pan_origin+(PanWorkspaceArt.CENTER+Vector2.from_angle(TAU*float(index)/16.0)*36)*surface._factor())
   motion=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
  release=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=start_point;release.global_position=start_point;root.push_input(release,true)
  if not _require(session.workflow.progress_view(id).pan_turns==1,"pan circular pointer "+language):return
  if not _require(surface.ambient_heat and surface.pulse_fraction("stir")>0.0,"pan stir feedback "+language):return
  if not _require(main._sound._cooking_player.stream==main._sound._cooking_cues["stir"],"stir audio feedback "+language):return
  pan_workbench._stir.pressed.emit()
  if not _require(session.workflow.progress_view(id).pan_turns==2,"pan accessible stir "+language):return
  await _tea_capture("pan-"+language)
  var cook_seconds:=float(kebda.steps[1].duration)
  session.clock.advance(cook_seconds);session.workflow.tick(session.clock.frame(cook_seconds))
  for frame in range(12):await process_frame
  pan_workbench=main._recipe_panel.find_child("PanWorkspace",true,false) as PanWorkspace
  if not _require(pan_workbench!=null and session.workflow.progress_view(id).heat=="low","pan holding "+language):return
  await _tea_capture("pan-hold-"+language)
  var assembly:=main._recipe_panel.find_child("ServingWorkspace",true,false) as ServingWorkspace
  if not _require(assembly!=null and assembly._serve.disabled,"assembly ready "+language):return
  var supplies:={"bread":1,"chili_sauce":10,"takeaway_wrap":1}
  if not _require(session.inventory.restock_legacy(supplies,"starter").ok,"assembly supplies"):return
  for frame in range(10):await process_frame
  assembly=main._recipe_panel.find_child("ServingWorkspace",true,false) as ServingWorkspace
  var bread: CookingDragButton=assembly._buttons["format:sandwich"]
  var board_target: Vector2=assembly._art.surface_position(ServingWorkspaceArt.CENTER)
  if not _require(assembly._art._can_drop_data(board_target,bread.payload),"assembly bread drop "+language):return
  assembly._art._drop_data(board_target,bread.payload)
  await _tea_capture("scoop-ready-"+language)
  var pan_target: Vector2=assembly._art.surface_position(ServingWorkspaceArt.PAN_CENTER)
  var before_scoop:=session.items.snapshot()
  if DisplayServer.get_name()=="headless":
   # Headless DisplayServer cannot reliably complete the native GUI drag.
   # The rendered run exercises Viewport pointer events and the actual drag.
   var scoop:=assembly._art._scoop_payload_at(pan_target)
   if not _require(not scoop.is_empty() and assembly._art._can_drop_data(board_target,scoop),"headless pan scoop endpoints "+language):return
   assembly._art._drop_data(board_target,scoop)
  else:
   var pan_global: Vector2=assembly._art.get_global_transform_with_canvas()*pan_target
   var board_global: Vector2=assembly._art.get_global_transform_with_canvas()*board_target
   press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=pan_global;press.global_position=pan_global;root.push_input(press,true)
   var previous:=pan_global
   for fraction in [0.15,0.5,1.0]:
    var point: Vector2=pan_global.lerp(board_global,fraction)
    motion=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;motion.relative=point-previous;root.push_input(motion,true)
    previous=point
    await process_frame
   if not _require(root.gui_is_dragging(),"direct pan scoop drag active "+language):return
   release=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=board_global;release.global_position=board_global;root.push_input(release,true)
   await process_frame
   if not _require(root.gui_is_drag_successful(),"direct pan scoop drag accepted "+language):return
  if not _require(assembly._draft.scooped and session.items.snapshot()==before_scoop,"direct pan scoop draft only "+language):return
  await _tea_capture("scoop-staged-"+language)
  assembly._buttons["addition:chili"].pressed.emit()
  assembly._buttons["wrap"].pressed.emit()
  if not _require(not assembly._serve.disabled and assembly._draft.takeaway,"assembly portion ready "+language):return
  await _tea_capture("assembly-"+language)
  for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
   root.size=extent
   for frame in range(8):await process_frame
   if not _require(root.get_visible_rect().grow(1).encloses(main._recipe_panel.get_global_rect()),"assembly workbench bounds "+language+str(extent)):return
  assembly._serve.pressed.emit()
  for frame in range(10):await process_frame
  var portion:=session.cooking.held_item()
  if not _require(portion!=null and portion.variant_id==&"kebda/sandwich/takeaway" and Array(portion.additions)==["chili"],"actual assembled portion "+language):return
  if not _require(session.workflow.progress_view(id).portions==int(kebda.portions)-1,"assembly uses one portion "+language):return
  if not _require(session.cooking.take_held(portion.id)!=null,"clear assembled portion"):return
  if not _require(session.workflow.act(id,&"cancel").ok,"cancel chopping"):return
  if not _require(session.workflow.unmount_cookware(stove,&"kiosk").ok,"remove pan"):return
  main._recipe_panel.hide();await process_frame
 main._sound.set_muted(DisplayServer.get_name()=="headless" or main._settings.audio_muted)
 print("CHOPPING_WORKSPACE_MAIN_SMOKE_PASS")
 # Exercise the real Main route and storefront wiring on the production
 # canvas, not only the isolated panel fixtures. Freeze ticks and advance
 # finite journey deadlines explicitly for deterministic time assertions.
 main._session.running=false
 var travel := main._session.travel
 var start_minutes := main._session.clock.world_minutes
 var balance := main._session.wallet.balance
 main._hud.travel_requested.emit(&"market")
 for frame in range(4):await process_frame
 if not _require(travel.journey.data.get("phase")=="outbound" and main._journey_panel.visible and not main._market_hub.visible,"market outbound"):return
 main._session.clock.elapse_minutes(float(travel.journey.data.due_at)-main._session.clock.world_minutes)
 travel.tick({})
 for frame in range(8):await process_frame
 if not _require(main._market_hub.visible and main._market_backdrop.visible and not main._shop_panel.visible and not main._journey_panel.visible,"market hub arrival"):return
 for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
  root.size=extent
  for frame in range(8):await process_frame
  if not _require(root.get_visible_rect().grow(1).encloses(main._market_hub.get_global_rect()),"market hub resize "+str(extent)):return
  if not _require(main._market_backdrop.get_global_rect().size.is_equal_approx(Vector2(extent)),"market backdrop resize "+str(extent)):return
  for button in main._market_hub._buttons.values():
   if not _require(not button.disabled and main._market_hub.get_global_rect().grow(1).encloses(button.get_global_rect()),"market storefront "+str(extent)):return
 for id in [&"market",&"attar"]:
  main._market_hub._buttons[id].pressed.emit()
  for frame in range(8):await process_frame
  if not _require(main._shop_panel.visible and main._shop_panel._shop_id==id and not main._market_hub.visible and main._market_backdrop.visible,"open market shop "+str(id)):return
  main._shop_panel._quantity.value=1
  main._shop_panel._add.pressed.emit()
  main._shop_panel._switch_page.pressed.emit()
  main._shop_panel._review_button.pressed.emit()
  if not _require(main._shop_panel._quote!=null,"market review "+str(id)):return
  main._shop_panel._confirm.pressed.emit()
  if not _require(main._shop_panel._bought,"market purchase "+str(id)):return
  main._shop_panel._back.pressed.emit()
  for frame in range(4):await process_frame
  if not _require(main._market_hub.visible and not main._shop_panel.visible,"back to market "+str(id)):return
 if not _require(main._session.shops.snapshot().receipts.size()==2 and main._session.wallet.balance<balance,"two market receipts"):return
 var market_route: Dictionary = main._session.config.section("travel").routes.market
 var outbound_min := float(market_route.outbound_minutes)
 var return_min := float(market_route.return_minutes)
 if not _require(is_equal_approx(main._session.clock.world_minutes-start_minutes,outbound_min),"one outbound market leg"):return
 main._market_hub._return_buttons[&"kiosk"].pressed.emit()
 for frame in range(4):await process_frame
 if not _require(travel.journey.data.phase=="returning" and not main._market_backdrop.visible and main._journey_panel.visible,"market return begins"):return
 main._session.clock.elapse_minutes(float(travel.journey.data.due_at)-main._session.clock.world_minutes)
 travel.tick({})
 for frame in range(8):await process_frame
 if not _require(main._session.location_id==&"kiosk" and not main._market_hub.visible and not main._shop_panel.visible and not main._market_backdrop.visible and not main._journey_panel.visible,"market return completes"):return
 if not _require(is_equal_approx(main._session.clock.world_minutes-start_minutes,outbound_min+return_min),"one market return leg"):return
 print("MARKET_MAIN_SMOKE_PASS")
 # Open a live ordinary order through the actual personal topic signal,
 # then exercise both confirmation paths on the installed Main payment panel.
 main._session.personal.leave()
 for chapter in main._session.narrative.sessions.keys():main._session.narrative.cancel(StringName(chapter))
 main._session.visitors.clear_visits()
 var guest := main._session.visitors.spawn(&"farid")
 if not _require(guest!=null and main._session.cooking.held_item()==null,"withdrawal empty-handed fixture"):return
 guest.phase=&"staying";guest.pose.ground=main._session.player_ground;guest.destination=guest.pose.ground
 main._session.service.quote_provider=func(_visit,_food):return main._session.menu.quote(&"tea/cup/here")
 var order := main._session.service.place_order(guest.id,&"tea")
 if not _require(order!=null,"withdrawal accepted order"):return
 guest.order_id=order.id;guest.food_id=order.food_id;guest.shopping_state=&"pending"
 if not _require(main._session._sync_experience(guest.id,order.id).ok,"withdrawal history source"):return
 var opened := await main._session.personal.open_for(guest.id)
 if not _require(opened.ok,"withdrawal personal hub"):return
 main._hud.dialogue.topic_selected.emit("order_review")
 for frame in range(8):await process_frame
 var payment := main._payment_panel
 if not _require(payment.visible and not main._session.personal.active(),"withdrawal actual Main topic route"):return
 var wallet := main._session.wallet.balance;var inventory := main._session.items.snapshot()
 payment._choices.get_child(0).pressed.emit()
 if not _require(payment._confirm_withdraw,"withdrawal confirmation"):return
 payment._choices.get_child(1).pressed.emit()
 if not _require(not payment._confirm_withdraw and order.status==&"pending","withdrawal back"):return
 payment._choices.get_child(0).pressed.emit();payment._choices.get_child(0).pressed.emit()
 if not _require(not payment.visible and order.status==&"cancelled" and guest.phase==&"staying" and guest.shopping_state==&"declined","withdrawal confirmed in Main"):return
 if not _require(main._session.wallet.balance==wallet and main._session.items.snapshot()==inventory,"withdrawal finances and inventory unchanged"):return
 print("ORDER_WITHDRAWAL_MAIN_SMOKE_PASS")
 # Stop simulation and presentation before explicitly draining session resources.
 # Keep the completion marker after cleanup; the shell also requires exit zero.
 main.set_process(false)
 main.set_physics_process(false)
 main._session.running=false
 main._session.personal.leave()
 for id in main._session.narrative.sessions.keys():main._session.narrative.cancel(StringName(id))
 await process_frame
 for player in main._session.ink_players.get_children():
  player.destroy()
  player.queue_free()
 for frame in range(3):await process_frame
 main.queue_free()
 for frame in range(4):await process_frame
 print("STARTUP_SMOKE_PASS")
 quit(0)

func _cookware_control(panel: RecipePanel,key: String) -> Control:
 for control in panel.find_children("*","Control",true,false):
  if control.get_meta("recipe_focus","")==key:
   if key!="cookware:drop_stove" and not (control is CookingDragButton):continue
   return control
 if key=="cookware:mounted":
  return _cookware_control(panel,"cookware:remove")
 return null

func _place_range(session: GameSession,id: StringName) -> bool:
 for y in range(-12,12):
  for x in range(-12,12):
   var request := PlacementRequest.from_dict({"instance_id":str(id),"location_id":"kiosk","cell":[x,y],"rotation":0,"host_id":"","slot_id":""})
   if session.spaces.can_place(request).ok:return session.spaces.place(request).ok
 return false

func _tea_point(art: TeaWorkspaceArt,point: Vector2) -> Vector2:
 var scale_factor := minf(art.size.x/360.0,art.size.y/126.0)
 return (art.size-Vector2(360,126)*scale_factor)*0.5+point*scale_factor

func _tea_capture(name: String) -> void:
 var directory := OS.get_environment("KIOSK_TEA_CAPTURE")
 if directory.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(directory+"/"+name+".png")
