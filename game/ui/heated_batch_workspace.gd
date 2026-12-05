class_name HeatedBatchWorkspace
extends VBoxContainer
## Shared presentation of authored device-bound batches. RecipeWorkflow owns mutations.
var _prefix: String
var _session: GameSession
var _job_id: StringName
var _station: StringName
var _batch_id: StringName
var _kind: String
var _food: String
var _total: int
var _capacity: int
var _device: String
var _art: Control
var _status: Label
var _advance: Button
var _source: CookingDragButton
var _serve: Button
var _heat_buttons: Dictionary={}
var _command: Callable
func configure_batch(session: GameSession,job: Dictionary,station: StringName,command: Callable,change_heat: Callable,art_script: Script,prefix: String,workspace_name: String) -> void:
 name=workspace_name;_prefix=prefix;_session=session;_job_id=StringName(job.id);_station=station;_command=command
 _batch_id=StringName(job.get("bowl_id",""));_total=int(job.definition.portions);_food=str(job.definition.output.food_id)
 for heating_step in job.definition.steps:
  if heating_step.kind!="passive_heat":continue
  _device=str(session.items.station_record(StringName(job.devices[heating_step.capability])).get("definition_id",""))
  _capacity=int(session.items.definition(StringName(_device)).get("batch_capacity",_total));break
 var step: Dictionary=job.definition.steps[int(job.step_index)];_kind=str(step.kind)
 _art=art_script.new();add_child(_art)
 _status=SheetControls.label();add_child(_status)
 if _kind=="prepare":add_child(SheetControls.label(ItemText.requirements(session,job.definition)))
 if _kind=="transfer":
  _source=CookingDragButton.new();_source.name="CarriedFryBatch";_source.text=UiText.localized(_prefix+".carried")
  _source.payload={"kind":"fry_batch" if _prefix=="fryer" else _prefix+"_batch","job_id":str(_job_id),"item_id":str(_batch_id),"station_id":str(_station),"definition_id":str(job.definition.vessel_definition)}
  _source.preview_definition=session.items.definition(StringName(job.definition.vessel_definition));add_child(_source)
  _source.pressed.connect(_trigger)
  _art.accepts=_accepts;_art.transfer=func(_data):_trigger()
 if _kind in ["prepare","transfer"]:
  _advance=SheetControls.button(ItemText.step(str(job.recipe_id),step),_trigger)
  _advance.name=workspace_name.trim_suffix("Workspace")+"Advance";_advance.custom_minimum_size.y=44;_advance.set_meta("recipe_focus",str(_job_id)+":advance");SheetControls.primary(_advance);add_child(_advance)
 if _kind=="passive_heat" or (_kind=="batch_hold" and _prefix!="fryer"):
  var row:=HFlowContainer.new();row.name=workspace_name.trim_suffix("Workspace")+"Heat";add_child(row)
  for heat in RecipeProcesses.HEATS:
   var heat_id: String=heat
   var button:=SheetControls.button(UiText.localized("cooking.heat."+heat_id),func():
    if _current(_session.workflow.progress_view(_job_id)):change_heat.call(heat_id))
   button.custom_minimum_size=Vector2(76,44);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   button.set_meta("recipe_focus",str(_job_id)+":heat:"+heat_id);row.add_child(button);_heat_buttons[heat_id]=button
 update_active(session.workflow.progress_view(_job_id))
func bind_serve(button: Button) -> void:
 _serve=button;update_active(_session.workflow.progress_view(_job_id))
func _current(progress: Dictionary) -> bool:
 if progress.is_empty() or progress.kind!=_kind:return false
 var job:=_session.workflow.job(_job_id)
 var step: Dictionary=job.definition.steps[int(job.step_index)]
 return str(job.devices[step.capability])==str(_station) and _session.workflow._near(_station,StringName(job.location_id))
func _available(progress: Dictionary) -> bool:
 if not _current(progress):return false
 var job:=_session.workflow.job(_job_id)
 if _kind=="transfer":return _session.inventory.held_id()==_batch_id and _session.items.get_item(_batch_id).get("container_id")=="player_hand"
 if _kind=="prepare":return progress.elapsed>=progress.duration and (job.definition.steps[int(job.step_index)].get("vessel_after")=="device" or _session.inventory.held_id().is_empty())
 if _kind=="batch_hold":return progress.sellable and progress.portions>0 and _session.inventory.held_id().is_empty()
 return false
func _accepts(data: Variant) -> bool:
 return is_instance_valid(_source) and data is Dictionary and data==_source.payload and _available(_session.workflow.progress_view(_job_id))
func _trigger() -> void:
 if _available(_session.workflow.progress_view(_job_id)):_command.call()
func update_active(progress: Dictionary) -> void:
 var valid:=_current(progress)
 var available:=_available(progress)
 if is_instance_valid(_advance):_advance.disabled=not available
 if is_instance_valid(_source):_source.disabled=not available
 if is_instance_valid(_serve):_serve.disabled=not available
 for heat in _heat_buttons:_heat_buttons[heat].disabled=not valid or progress.get("heat")==heat
 if progress.is_empty() or progress.kind!=_kind:return
 var ratio:=clampf(float(progress.elapsed)/maxf(0.001,float(progress.duration)),0,1)
 var status:=_kind
 if _kind=="prepare":status="coat" if _food=="kebda_pane" else "prepare"
 if _kind=="passive_heat" and progress.heat=="off":status="paused"
 if _kind=="batch_hold" and not progress.sellable:status="unservable"
 _status.text=UiText.localized(_prefix+"."+status,{"count":progress.portions,"total":_total})
 var texture:=str(progress.get("texture_stage",""))
 if _prefix=="fryer" and _kind=="batch_hold" and progress.sellable and not texture.is_empty():_status.text+=" · "+UiText.localized("fryer.texture."+texture)
 _art.update_state({"texture_stage":texture,"kind":_kind,"food":_food,"ratio":ratio,"heat":progress.heat,"portions":progress.portions,"total":_total,"sellable":progress.sellable,"device":_device,"capacity":_capacity})
