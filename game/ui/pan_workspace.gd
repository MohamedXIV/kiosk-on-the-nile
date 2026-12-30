class_name PanWorkspace
extends VBoxContainer
signal cooking_feedback(kind: String)
signal addition_rejected(result: ActionResult)
var _art: PanWorkspaceArt
var _session: GameSession
var _job_id: StringName
var _materials: Array=[]
var _late_additions: Dictionary={}
var _buttons: Dictionary={}
var _status: Label
var _start: Button
var _stir: Button
var _portions_total:=0
var _portions_reference:=1
var _heat_buttons: Dictionary={}
func _bin_sprite_for(material: String) -> String:
 if material=="oil":return "oil"
 if material=="onion":return "onion"
 if material=="green_pepper":return "pepper"
 if material in ["ful_beans","dry_ful"]:return "beans"
 return "spice"
func _sync_art_context(progress: Dictionary) -> void:
 if not is_instance_valid(_art) or _session==null:return
 if _session.time!=null:_art.set_lighting_for_minute(int(_session.time.minute_of_day))
 var loaded: Array=progress.get("pan_loaded",[])
 var entries: Array[Dictionary]=[]
 for mat in _materials:
  var m_id := str(mat)
  var stock := int(_session.inventory.stock_count(_session.location_id,StringName(m_id))) if _session.inventory!=null else 0
  entries.append({"id":m_id,"label_ar":ItemText.definition(_session,m_id),"label_en":ItemText.definition(_session,m_id),"sprite_key":_bin_sprite_for(m_id),"stock":stock,"dose":1 if m_id in loaded else 0,"pinned":true,"unlocked":true})
 _art.set_inventory_bins(entries)
func configure(session: GameSession,job: Dictionary,advance: Callable, change_heat: Callable) -> void:
 name="PanWorkspace";_session=session;_job_id=StringName(job.id);_portions_total=int(job.definition.portions);_portions_reference=int(job.definition.get("default_batch_size",_portions_total))
 _late_additions=PanPreparation.spec(job.definition).late_additions
 var step: Dictionary=job.definition.steps[int(job.step_index)]
 _art=PanWorkspaceArt.new();add_child(_art)
 _art.feedback_started.connect(cooking_feedback.emit)
 _art.bin_added.connect(func(m_id: String):
  if _buttons.has(m_id) and not _buttons[m_id].disabled:_add(m_id)
 )
 _status=SheetControls.label();_status.theme_type_variation="DuskLabel";add_child(_status)
 var row:=HFlowContainer.new();add_child(row)
 for input in job.definition.inputs:
  var material: String=input.definition_id;_materials.append(material)
  if step.kind!="prepare" and (step.kind!="passive_heat" or not _late_additions.has(material) or material in job.pan_loaded):continue
  var button:=CookingDragButton.new();button.text=ItemText.definition(session,material)+" · "+ItemText.quantity(session,material,int(input.quantity))
  button.custom_minimum_size.y=48;button.theme_type_variation="QuietButton"
  button.payload={"kind":"pan_input","job":str(_job_id),"definition_id":material}
  button.configure_visual(session.items.definition(StringName(material)),material)
  button.pressed.connect(func():_add(material));UiText.attach_juice(button,&"default");row.add_child(button);_buttons[material]=button
 if step.kind in ["prepare","passive_heat"]:
  _art.accepts=func(data):return data is Dictionary and data.get("kind")=="pan_input" and data.get("job")==str(_job_id) and _buttons.has(data.get("definition_id")) and not _buttons[data.definition_id].disabled
  _art.transfer=func(data):_add(str(data.definition_id))
 if step.kind=="prepare":
  _start=SheetControls.button(UiText.localized("pan.start",{},"Start cooking"),advance);_start.custom_minimum_size.y=48;SheetControls.primary(_start);add_child(_start)
 elif step.kind=="passive_heat":
  _art.stir=func():_turn(true)
  _stir=SheetControls.button(UiText.localized("pan.stir",{},"Stir"),func():_turn(false))
  _stir.custom_minimum_size.y=48;_stir.theme_type_variation="NileButton"
  _stir.icon=CozyTheme.icon_texture("stir");_stir.expand_icon=true;_stir.add_theme_constant_override("icon_max_width",22)
  add_child(_stir)
 if step.kind in ["passive_heat","batch_hold"]:
  var heat_row:=HBoxContainer.new();add_child(heat_row)
  var flame_icons := {"off":"flame_off","low":"flame_low","medium":"flame_med","high":"flame_high"}
  for heat in RecipeProcesses.HEATS:
   var heat_id: String=heat
   var heat_button:=SheetControls.button(UiText.localized("cooking.heat."+heat_id,{},heat_id),func():
    var prev_heat := str(_session.workflow.progress_view(_job_id).get("heat","off"))
    if prev_heat=="off" and heat_id!="off":
     cooking_feedback.emit("gas_ignite")
     Haptics.light()
    change_heat.call(heat_id))
   heat_button.icon=CozyTheme.icon_texture(str(flame_icons.get(heat_id,"flame_off")))
   heat_button.expand_icon=true;heat_button.add_theme_constant_override("icon_max_width",20)
   heat_button.custom_minimum_size=Vector2(0,48);heat_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heat_row.add_child(heat_button);_heat_buttons[heat_id]=heat_button
 update_active(session.workflow.progress_view(_job_id))
func _add(material: String) -> void:
 if not is_inside_tree() or is_queued_for_deletion():return
 var before: Array=_session.workflow.progress_view(_job_id).get("pan_loaded",[])
 var result:=_session.workflow.act(_job_id,&"pan_add",{"material":material})
 if result.ok:
  var after:=_session.workflow.progress_view(_job_id)
  update_active(after)
  if not material in before and material in after.get("pan_loaded",[]):_art.pulse("add",material)
 else:addition_rejected.emit(result)
func _turn(sweet_spot: bool = false) -> void:
 if not is_inside_tree() or is_queued_for_deletion():return
 var before:=int(_session.workflow.progress_view(_job_id).get("pan_turns",0))
 var result:=_session.workflow.act(_job_id,&"pan_stir",{"sweet_spot":sweet_spot})
 if result.ok:
  var after:=_session.workflow.progress_view(_job_id)
  update_active(after)
  if int(after.get("pan_turns",0))>before:
   _art.pulse("stir")
   if sweet_spot:_art.pulse_mastery()
func update_active(progress: Dictionary) -> void:
 if progress.is_empty():return
 var value:={"holding":progress.get("holding",{}),"pan_loaded":progress.pan_loaded,"pan_additions":progress.pan_additions,"late_additions":_late_additions,"pan_base_duration":progress.pan_base_duration,"pan_turns":progress.pan_turns,"pan_target":progress.pan_target,"kind":progress.kind,"heat":progress.heat,"portions":progress.portions,"pan_portions_total":_portions_total,"pan_portions_reference":_portions_reference,"elapsed":progress.elapsed if progress.kind=="passive_heat" else 0.0,"duration":progress.duration}
 for heat in _heat_buttons:
  _heat_buttons[heat].disabled=progress.heat==heat or (progress.pan_waiting and heat!="off")
  _heat_buttons[heat].theme_type_variation="StationTabActive" if progress.heat==heat else "StationTabIdle"
 _art.set_ambient_heat(progress.kind in ["passive_heat","batch_hold"] and bool(progress.get("heat_on",false)) and progress.heat!="off")
 _sync_art_context(progress)
 _art.update_state(value,_materials)
 for material in _buttons:_buttons[material].disabled=material in progress.pan_loaded
 if is_instance_valid(_start):
  _start.disabled=not progress.pan_can_start or float(progress.elapsed)<float(progress.duration)
  if not _start.disabled:UiJuice.pulse_ready_badge(_start)
  else:UiJuice.stop_ready_badge(_start)
  _status.text=UiText.localized("pan.load",{"count":progress.pan_loaded.size(),"total":_materials.size()},"Add ingredients")
  if progress.pan_can_start and progress.pan_loaded.size()<_materials.size():_status.text+="\n"+UiText.localized("pan.defer",{},"You can add the remaining ingredients during cooking.")
 elif is_instance_valid(_stir):
  _stir.disabled=progress.heat=="off" or progress.pan_turns>=progress.pan_target
  _status.text=UiText.localized("pan.turns",{"count":progress.pan_turns,"target":progress.pan_target},"Stir")
  if progress.pan_waiting:_status.text+="\n"+UiText.localized("pan.waiting",{},"Heat paused. Add the remaining ingredients, then turn the heat back on.")
  elif progress.pan_loaded.size()<_materials.size():_status.text+="\n"+UiText.localized("pan.defer",{},"You can add the remaining ingredients during cooking.")
  elif progress.heat=="off":_status.text+="\n"+UiText.localized("pan.resume",{},"Turn on the heat to continue cooking.")
 else:
  _status.text=UiText.localized("pan.hold",{"count":progress.portions},"Portions ready")
  var holding: Dictionary=progress.get("holding",{})
  if not holding.is_empty():
   var temperature: String="hot" if float(holding.warmth)>=0.7 else "warm" if float(holding.warmth)>=0.25 else "cold"
   _status.text+=" · "+UiText.localized("pan.temperature."+temperature,{},temperature)
   if holding.burnt:_status.text+=" · "+UiText.localized("pan.holding_burnt",{},"Burnt")
   elif holding.dry:_status.text+=" · "+UiText.localized("pan.holding_dry",{},"Drying out")
   elif progress.heat in ["medium","high"]:_status.text+=" · "+UiText.localized("pan.holding_overheat",{},"Too much heat for holding")
