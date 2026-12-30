class_name TeaWorkspace
extends VBoxContainer
signal cooking_feedback(kind: String)
## A measured draft is presentation-only until start reserves the exact lots.
## After start the workbench observes the frozen job and dispatches real actions.
var _doses: Dictionary
var _spec: Dictionary
var _station: String
var _changed: Callable
var _amount: Label
var _start: Button
var _personal: Button
var _sources: Dictionary={}
var _remove: Dictionary={}
var _target: CookingDragButton
var _active_source: CookingDragButton
var _active_target: CookingDragButton
var _art: TeaWorkspaceArt
var _status: Label
var _job_id: String
var _stir_button: Button
var _stir_status: Label
var _stir_action: Callable
var _session_ref: GameSession
var _step_pills: Array[Label]=[]

static func tr_key(key: String,args: Dictionary={}) -> String:
 return UiText.localized("tea_workspace."+key,args,key)

static func _detect_apparatus(session: GameSession, station_id: String, cookware_def: String = "") -> String:
 if cookware_def == "stovetop_tea_pot":
  return "stovetop_gas"
 if session != null and session.items != null and not station_id.is_empty():
  var inst: Dictionary = session.items.station_record(StringName(station_id))
  var def_id := str(inst.get("definition_id", ""))
  if def_id == "gas_burner" or def_id == "electric_hotplate":
   return "stovetop_gas"
 return "electric_kettle"

func _sync_inventory_bins(session: GameSession) -> void:
 if not is_instance_valid(_art) or session == null or session.inventory == null:
  return
 var tea_cnt := int(session.inventory.stock_count(session.location_id,&"tea_portion"))
 var sug_cnt := int(session.inventory.stock_count(session.location_id,&"sugar"))
 _art.set_inventory_stock(tea_cnt,sug_cnt)

func _build_step_bar(session: GameSession, active_idx: int) -> void:
 var ar := WorldDishCatalog.is_arabic()
 var bar := HBoxContainer.new()
 bar.add_theme_constant_override("separation",6)
 add_child(bar)
 var steps := ["١. المقادير","٢. الغليان","٣. التقليب","٤. التقديم"] if ar else ["1. Measure","2. Boil","3. Brew & Stir","4. Serve"]
 _step_pills.clear()
 for i in range(steps.size()):
  var pill := Label.new()
  pill.text=steps[i]
  pill.theme_type_variation="RecipeStepDone" if i<active_idx else ("RecipeStepNow" if i==active_idx else "RecipeStepLater")
  bar.add_child(pill)
  _step_pills.append(pill)
 var spacer := Control.new()
 spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 bar.add_child(spacer)
 var prof := session.learning.craft_mastery_profile(&"tea") if (session!=null and session.learning!=null) else RecipeLearning.default_craft_mastery_profile(0)
 var tier := int(prof.get("tier",0))
 var zone_pct := int(round(float(prof.get("sweet_spot_width",0.12))*100.0))
 var tier_lbl := str(prof.get("label_ar","مبتدئ") if ar else prof.get("label_en","Novice"))
 var m_badge := Label.new()
 m_badge.theme_type_variation="AmberBadge" if tier>=3 else "MintBadge"
 m_badge.text=("إتقان: %s • سريع %d%%" % [tier_lbl,zone_pct]) if ar else ("Craft: %s • Quick %d%%" % [tier_lbl,zone_pct])
 bar.add_child(m_badge)

func _update_step_pills(active_idx: int) -> void:
 for i in range(_step_pills.size()):
  if is_instance_valid(_step_pills[i]):
   _step_pills[i].theme_type_variation="RecipeStepDone" if i<active_idx else ("RecipeStepNow" if i==active_idx else "RecipeStepLater")

func _sync_art_lighting(session: GameSession, burner_lit: bool) -> void:
 if not is_instance_valid(_art):return
 var minute := 840
 if session!=null and session.clock!=null:
  minute=int(session.clock.minutes)
 _art.set_lighting_for_minute(minute,burner_lit)

func configure_draft(session: GameSession,station: String,definition: Dictionary,doses: Dictionary,changed: Callable,start: Callable) -> void:
 name="TeaMeasureWorkspace"
 _session_ref=session
 _station=station;_spec=definition.measurement_workspace;_doses=doses.duplicate(true);_changed=changed
 _build_step_bar(session,0)
 _art=TeaWorkspaceArt.new();_art.custom_minimum_size.y=216;add_child(_art)
 _art.set_apparatus(_detect_apparatus(session,station,str(definition.get("cookware_definition",""))))
 _sync_inventory_bins(session)
 _art.bin_scooped.connect(func(bid: String):
  if bid=="tea" or bid=="sugar":_adjust(bid,1)
 )
 _art.feedback_started.connect(cooking_feedback.emit)
 _sync_art_lighting(session,false)
 var row := HBoxContainer.new();add_child(row)
 for kind in ["tea","sugar"]:
  var column := VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(column)
  var id: String= "tea_portion" if kind=="tea" else "sugar"
  var source := CookingDragButton.new();source.name="Measure"+kind.capitalize()
  source.text=tr_key("spoon_"+kind,{"amount":_spec[kind+"_step"]})
  source.custom_minimum_size.y=46
  source.payload={"kind":"tea_measure","material":kind,"station":station,"definition_id":id}
  source.configure_visual(session.items.definition(StringName(id)),id)
  source.pressed.connect(func():_adjust(kind,1));UiText.attach_juice(source,&"default");column.add_child(source);_sources[kind]=source
  var remove := SheetControls.button(tr_key("remove_"+kind),func():_adjust(kind,-1));remove.custom_minimum_size=Vector2(0,40);remove.theme_type_variation="QuietButton";column.add_child(remove);_remove[kind]=remove
 _target=CookingDragButton.new();_target.name="MeasureDrop";_target.text=tr_key("drop_measure");_target.custom_minimum_size.y=46
 _target.accepts=func(data):return _sources.has(str(data.get("material",""))) and data==_sources[data.material].payload and not _sources[data.material].disabled
 _target.transfer=func(data):_adjust(str(data.material),1)
 _target.focus_mode=Control.FOCUS_NONE;row.add_child(_target)
 _art.accepts=_target.accepts;_art.transfer=_target.transfer
 _amount=SheetControls.label();_amount.theme_type_variation="DuskLabel";add_child(_amount)
 var stock_lbl := SheetControls.label(tr_key("stock",{"tea":session.inventory.stock_count(session.location_id,&"tea_portion"),"sugar":session.inventory.stock_count(session.location_id,&"sugar")}));stock_lbl.theme_type_variation="DuskMuted";add_child(stock_lbl)
 var actions := HBoxContainer.new();add_child(actions)
 _start=SheetControls.button(tr_key("heat"),func():start.call(_doses.duplicate(true),false));_start.name="StartMeasuredTea";_start.custom_minimum_size=Vector2(0,48);_start.size_flags_horizontal=Control.SIZE_EXPAND_FILL;SheetControls.primary(_start);actions.add_child(_start)
 _personal=SheetControls.button(tr_key("self"),func():start.call(_doses.duplicate(true),true));_personal.name="StartPersonalTea";_personal.custom_minimum_size=Vector2(0,48);_personal.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_personal.theme_type_variation="NileButton";actions.add_child(_personal)
 _refresh_draft()

func _adjust(kind: String,direction: int) -> void:
 if not is_inside_tree() or is_queued_for_deletion():return
 var step := int(_spec[kind+"_step"])
 var choices: Variant=_spec.tea_doses if kind=="tea" else _spec.sugar_labels
 var previous:=int(_doses.get(kind,0))
 _doses[kind]=clampi(int(_doses.get(kind,0))+step*direction,0,TeaMeasurement.max_dose(choices))
 if int(_doses[kind])==previous:return
 _changed.call(_doses.duplicate(true));_refresh_draft()
 _art.pulse("measure",kind)

func _refresh_draft() -> void:
 _amount.text=tr_key("amounts",{"tea":_doses.tea,"sugar":_doses.sugar})
 for kind in ["tea","sugar"]:
  var choices: Variant=_spec.tea_doses if kind=="tea" else _spec.sugar_labels
  _sources[kind].disabled=int(_doses[kind])>=TeaMeasurement.max_dose(choices)
  _remove[kind].disabled=int(_doses[kind])==0
 var valid := TeaMeasurement.valid_doses(_spec,_doses)
 _start.disabled=not valid;_personal.disabled=not valid
 _sync_inventory_bins(_session_ref)
 _art.set_state("measure",int(_doses.tea),int(_doses.sugar),0.0,false)

func configure_active(session: GameSession, job: Dictionary, advance: Callable) -> void:
 name="TeaActiveWorkspace"
 _session_ref=session
 _job_id=str(job.id)
 var step: Dictionary=job.definition.steps[int(job.step_index)]
 var doses: Dictionary=job.definition.get("measured_doses",{})
 if doses.is_empty():
  doses={"tea":0,"sugar":0}
  for input in job.definition.inputs:
   if input.definition_id=="tea_portion":doses.tea+=int(input.quantity)
   elif input.definition_id=="sugar":doses.sugar+=int(input.quantity)
 _doses=doses.duplicate(true)
 var adding: bool=step.kind=="heat"
 _build_step_bar(session,1 if adding else 2)
 _art=TeaWorkspaceArt.new();_art.custom_minimum_size.y=216;add_child(_art)
 _art.set_apparatus(_detect_apparatus(session,str(job.get("station_id","")),str(job.definition.get("cookware_definition",""))))
 _sync_inventory_bins(session)
 _art.feedback_started.connect(cooking_feedback.emit)
 _sync_art_lighting(session,adding)
 var amounts_lbl := SheetControls.label(tr_key("amounts",{"tea":_doses.tea,"sugar":_doses.sugar}));amounts_lbl.theme_type_variation="DuskMuted";add_child(amounts_lbl)
 _status=SheetControls.label();_status.theme_type_variation="DuskLabel";add_child(_status)
 var row := HBoxContainer.new();add_child(row)
 _active_source=CookingDragButton.new();_active_source.name="TeaActionSource";_active_source.custom_minimum_size.y=48;_active_source.theme_type_variation="QuietButton"
 _active_source.text=tr_key("pour_kettle" if adding else "brewed_cup")
 var definition_id := str(job.definition.get("cookware_definition","kettle")) if adding else "paper_cup"
 _active_source.payload={"kind":"tea_action","job":_job_id,"step":str(step.id),"definition_id":definition_id}
 _active_source.configure_visual(session.items.definition(StringName(definition_id)),definition_id)
 _active_source.pressed.connect(advance);UiText.attach_juice(_active_source,&"default");row.add_child(_active_source)
 _active_target=CookingDragButton.new();_active_target.name="TeaActionTarget";_active_target.custom_minimum_size.y=48;_active_target.theme_type_variation="PrimaryButton"
 _active_target.text=tr_key("pour_into_cup" if adding else "serve_cup")
 _active_target.accepts=func(data):return data==_active_source.payload and not _active_source.disabled
 _active_target.transfer=func(_data):advance.call()
 _active_target.pressed.connect(advance);UiText.attach_juice(_active_target,&"primary");row.add_child(_active_target)
 _art.accepts=_active_target.accepts;_art.transfer=_active_target.transfer
 _art.drag_source=_active_source
 if not adding and TeaMeasurement.stir_target(job.definition)>0:
  _stir_action=func(sweet_spot: bool = false):
   if not is_inside_tree() or is_queued_for_deletion():return
   var before:=int(session.workflow.progress_view(StringName(_job_id)).get("stir_turns",0))
   var result := session.workflow.act(StringName(_job_id),&"stir",{"sweet_spot":sweet_spot})
   if result.ok:
    var after:=session.workflow.progress_view(StringName(_job_id))
    update_active(after)
    if int(after.get("stir_turns",0))>before:
     _art.pulse("stir")
     if sweet_spot:_art.pulse_mastery()
  _art.stir_action=func():_stir_action.call(true)
  var stirring := HBoxContainer.new();add_child(stirring);move_child(stirring,row.get_index())
  _stir_button=SheetControls.button(tr_key("stir"),func():_stir_action.call(false));_stir_button.name="StirTea";_stir_button.custom_minimum_size=Vector2(0,48);_stir_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_stir_button.theme_type_variation="NileButton"
  _stir_button.icon=CozyTheme.icon_texture("stir");_stir_button.expand_icon=true;_stir_button.add_theme_constant_override("icon_max_width",22)
  stirring.add_child(_stir_button)
  _stir_status=SheetControls.label();_stir_status.theme_type_variation="DuskMuted";_stir_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stirring.add_child(_stir_status)
 update_active(session.workflow.progress_view(StringName(_job_id)))

func update_active(progress: Dictionary) -> void:
 if progress.is_empty() or not is_instance_valid(_active_source):return
 var ready: bool=float(progress.elapsed)>=float(progress.duration)
 _active_source.disabled=not ready;_active_target.disabled=not ready
 if ready:
  UiJuice.pulse_ready_badge(_active_target)
 else:
  UiJuice.stop_ready_badge(_active_target)
 var adding: bool=progress.kind=="heat"
 _update_step_pills(1 if adding else (3 if ready else 2))
 _status.text=tr_key(("boiled" if ready else "heating") if adding else ("ready" if ready else "brewing"))
 if is_instance_valid(_stir_button):
  var turns:=int(progress.get("stir_turns",0));var goal:=int(progress.get("stir_target",0))
  _stir_button.disabled=turns>=goal
  _stir_status.text=tr_key("stir_done" if turns>=goal else "stir_hint",{"count":turns,"target":goal})
  _art.set_stir_progress(turns,goal)
 var burner_on: bool = adding and bool(progress.get("heat_on",false)) and str(progress.get("heat","off"))!="off"
 _art.set_ambient_heat(burner_on)
 _sync_art_lighting(_session_ref,burner_on or adding)
 _art.set_state("heat" if adding else "brew",int(_doses.tea),int(_doses.sugar),clampf(float(progress.elapsed)/maxf(0.001,float(progress.duration)),0.0,1.0),ready)
