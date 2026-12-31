class_name PotWorkspace
extends VBoxContainer
## A view of the portable vessel job; no independent inventory, timer or heat.
const Art = preload("res://game/ui/pot_workspace_art.gd")
var _session: GameSession
var _job_id: StringName
var _station: StringName
var _batch_id: String
var _kind: String
var _art: Control
var _status: Label
var _advance: Button
var _source: CookingDragButton
var _target: CookingDragButton
var _heat_buttons: Dictionary={}
var _total: int
var _capacity: int
func _sync_art_context() -> void:
 if not is_instance_valid(_art) or _session==null:return
 if _session.clock!=null:_art.set_lighting_for_minute(int(_session.clock.minutes))
 var beans_stock := int(_session.inventory.stock_count(_session.location_id,&"ful_beans")) if _session.inventory!=null else 0
 var oil_stock := int(_session.inventory.stock_count(_session.location_id,&"oil")) if _session.inventory!=null else 0
 var bins: Array[Dictionary] = [
  {"id":"ful_beans","label_ar":"فول","label_en":"Ful Beans","sprite_key":"beans","stock":beans_stock,"dose":0,"pinned":true,"unlocked":true},
  {"id":"oil","label_ar":"زيت","label_en":"Oil","sprite_key":"oil","stock":oil_stock,"dose":0,"pinned":false,"unlocked":oil_stock>0},
 ]
 _art.set_inventory_bins(bins)
func configure(session: GameSession,job: Dictionary,station: StringName,advance: Callable,change_heat: Callable) -> void:
 name="PotWorkspace";_session=session;_job_id=StringName(job.id);_station=station
 _batch_id=str(job.get("bowl_id",""));_total=int(job.definition.portions)
 _capacity=int(session.items.definition(StringName(job.definition.cookware_definition)).batch_capacity)
 var step: Dictionary=job.definition.steps[int(job.step_index)]
 _kind=str(step.kind)
 _art=Art.new();add_child(_art)
 _status=SheetControls.label();_status.theme_type_variation="DuskLabel";add_child(_status)
 if _kind=="prepare":
  var req_lbl := SheetControls.label(ItemText.requirements(session,job.definition))
  req_lbl.theme_type_variation="DuskMuted"
  add_child(req_lbl)
 if _kind=="transfer":
  var row:=SheetControls.columns(self,480)
  _source=CookingDragButton.new();_source.name="CarriedPot";_source.text=UiText.localized("pot.carried")
  _source.custom_minimum_size.y=48;_source.theme_type_variation="QuietButton"
  _source.payload={"kind":"portable_pot","job_id":str(_job_id),"batch_id":_batch_id,"station_id":str(_station),"definition_id":str(job.definition.cookware_definition)}
  _source.preview_definition=session.items.definition(StringName(job.definition.cookware_definition))
  _source.pressed.connect(advance);row.add_child(_source)
  _source.set_meta("recipe_focus",str(_job_id)+":carried_pot")
  _target=CookingDragButton.new();_target.name="LoadPot";_target.text=ItemText.step(str(job.recipe_id),step)
  _target.custom_minimum_size.y=48;_target.theme_type_variation="PrimaryButton"
  _target.accepts=_accepts
  _target.transfer=func(_data):
   Soundscape.play_ui(&"cookware_clank");Haptics.medium();advance.call()
  _target.pressed.connect(func():
   Soundscape.play_ui(&"cookware_clank");Haptics.medium();advance.call())
  _target.set_meta("recipe_focus",str(_job_id)+":advance");row.add_child(_target)
  _art.accepts=_accepts;_art.transfer=func(_data):advance.call()
 elif _kind in ["prepare","soak"]:
  _advance=SheetControls.button(ItemText.step(str(job.recipe_id),step),advance)
  _advance.name="PotAdvance";_advance.custom_minimum_size.y=48;_advance.set_meta("recipe_focus",str(_job_id)+":advance")
  SheetControls.primary(_advance);add_child(_advance)
 if _kind in ["passive_heat","batch_hold"]:
  var heat_row:=HFlowContainer.new();heat_row.name="PotHeat";add_child(heat_row)
  var flame_icons := {"off":"flame_off","low":"flame_low","medium":"flame_med","high":"flame_high"}
  for heat in RecipeProcesses.HEATS:
   var heat_id: String=heat
   var button:=SheetControls.button(UiText.localized("cooking.heat."+heat_id),func():
    var prev_heat := str(_session.workflow.progress_view(_job_id).get("heat","off"))
    if prev_heat=="off" and heat_id!="off":
     Soundscape.play_ui(&"gas_ignite");Haptics.light()
    change_heat.call(heat_id))
   button.icon=CozyTheme.icon_texture(str(flame_icons.get(heat_id,"flame_off")))
   button.expand_icon=true;button.add_theme_constant_override("icon_max_width",20)
   button.custom_minimum_size=Vector2(84,48);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   button.set_meta("recipe_focus",str(_job_id)+":heat:"+heat_id);heat_row.add_child(button);_heat_buttons[heat_id]=button
 update_active(session.workflow.progress_view(_job_id))
func _accepts(data: Variant) -> bool:
 if not data is Dictionary or not is_instance_valid(_source) or data!=_source.payload:return false
 var job:=_session.workflow.job(_job_id)
 return job.get("status")=="active" and int(job.step_index)<job.definition.steps.size() and job.definition.steps[int(job.step_index)].kind=="transfer" and job.get("bowl_id")==_batch_id and _session.inventory.held_id()==StringName(_batch_id) and str(job.devices.burner)==str(_station) and _session.location_id==StringName(job.location_id) and _session.workflow._near(_station,_session.location_id) and CookwareBinding.mounted(_session.items,_station).is_empty()
func update_active(progress: Dictionary) -> void:
 if progress.is_empty() or progress.kind!=_kind:return
 var ratio:=clampf(float(progress.elapsed)/maxf(0.001,float(progress.duration)),0,1)
 var holding: Dictionary=progress.get("holding",{})
 var temperature := "hot" if float(holding.get("warmth",1))>=0.7 else "warm" if float(holding.get("warmth",1))>=0.25 else "cold"
 _sync_art_context()
 _art.update_state({"kind":_kind,"ratio":ratio,"heat":str(progress.heat),"portions":int(progress.portions),"total":_total,"capacity":_capacity,"sellable":bool(progress.sellable),"temperature":temperature,"dry":bool(holding.get("dry",false)),"burnt":bool(holding.get("burnt",false))})
 var status:=UiText.localized("pot."+_kind,{"count":progress.portions,"total":_total})
 if _kind=="soak":
  status=UiText.localized("pot.soaked" if ratio>=1 else "pot.soaking")
 if _kind=="passive_heat" and progress.heat=="off":status=UiText.localized("pot.paused")
 if _kind=="batch_hold":
  if not progress.sellable:status=UiText.localized("pan.holding_unservable")
  if not holding.is_empty():
   status+=" · "+UiText.localized("pan.temperature."+temperature)
   if holding.burnt:status+=" · "+UiText.localized("pan.holding_burnt")
   elif holding.dry:status+=" · "+UiText.localized("pot.holding_dry")
   elif progress.heat in ["medium","high"]:status+=" · "+UiText.localized("pan.holding_overheat")
 if _status.text!=status:_status.text=status
 if is_instance_valid(_advance):
  _advance.disabled=_kind=="prepare" and ratio<1
  if not _advance.disabled and (_kind=="prepare" or (_kind=="soak" and ratio>=1)):UiJuice.pulse_ready_badge(_advance)
  else:UiJuice.stop_ready_badge(_advance)
 if is_instance_valid(_target):
  var can_load:=_accepts(_source.payload)
  _source.disabled=not can_load;_target.disabled=not can_load
  if can_load:UiJuice.pulse_ready_badge(_target)
  else:UiJuice.stop_ready_badge(_target)
 for heat in _heat_buttons:
  _heat_buttons[heat].disabled=progress.heat==heat
  _heat_buttons[heat].theme_type_variation="StationTabActive" if progress.heat==heat else "StationTabIdle"
