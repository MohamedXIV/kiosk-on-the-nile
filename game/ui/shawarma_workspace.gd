class_name ShawarmaWorkspace
extends VBoxContainer
## Read-only views of the existing batch/assembly jobs. All transfers use their owners.
const Art=preload("res://game/ui/shawarma_workspace_art.gd")
var _session: GameSession
var _job_id: StringName
var _station: StringName
var _kind: String
var _batch_id: StringName
var _total: int=1
var _advance: Button
var _source: CookingDragButton
var _art: Control
var _status: Label
var _transfer_kind: String
var _command: Callable
var _feedback: Callable
func _sync_art_context() -> void:
 if not is_instance_valid(_art) or _session==null:return
 if _session.clock!=null and _art.has_method("set_lighting_for_minute"):_art.set_lighting_for_minute(int(_session.clock.minutes))
 if not _art.has_method("set_inventory_bins") or _session.inventory==null:return
 var loc := _session.location_id
 var on_s := int(_session.inventory.stock_count(loc,&"onion"))
 var pep_s := int(_session.inventory.stock_count(loc,&"pepper"))
 var sp_s := int(_session.inventory.stock_count(loc,&"spices"))
 var oil_s := int(_session.inventory.stock_count(loc,&"oil"))
 var bins: Array[Dictionary] = [
  {"id":"onion","label_ar":"بصل","label_en":"Onion","sprite_key":"onion","stock":on_s,"dose":0,"pinned":true,"unlocked":true},
  {"id":"pepper","label_ar":"فلفل","label_en":"Pepper","sprite_key":"pepper","stock":pep_s,"dose":0,"pinned":true,"unlocked":true},
  {"id":"spices","label_ar":"توابل","label_en":"Spices","sprite_key":"spice","stock":sp_s,"dose":0,"pinned":true,"unlocked":true},
  {"id":"oil","label_ar":"زيت","label_en":"Oil","sprite_key":"oil","stock":oil_s,"dose":0,"pinned":false,"unlocked":oil_s>0},
 ]
 _art.set_inventory_bins(bins)
func configure(session: GameSession,job: Dictionary,station: StringName,command: Callable,feedback: Callable) -> void:
 name="ShawarmaWorkspace";_session=session;_job_id=StringName(job.id);_station=station;_command=command;_feedback=feedback
 _batch_id=StringName(job.get("bowl_id",""));_total=int(job.definition.get("portions",1))
 _kind=str(job.definition.steps[int(job.step_index)].kind)
 if _kind=="cold_wait":
  _transfer_kind="load" if str(station)==str(job.devices.roast_rotisserie) else "store" if session.inventory.held_id()==_batch_id else "take"
 _art=Art.new();add_child(_art)
 _status=SheetControls.label();_status.theme_type_variation="DuskLabel";add_child(_status)
 if _kind in ["prepare","assemble"]:
  var req_lbl := SheetControls.label(ItemText.requirements(session,job.definition))
  req_lbl.theme_type_variation="DuskMuted"
  add_child(req_lbl)
 if _kind=="cold_wait" and _transfer_kind in ["store","load"]:
  _source=CookingDragButton.new();_source.name="CarriedMarinade";_source.text=UiText.localized("shawarma.carried")
  _source.custom_minimum_size.y=48;_source.theme_type_variation="QuietButton"
  _source.payload={"kind":"shawarma_bowl","job_id":str(_job_id),"item_id":str(_batch_id),"station_id":str(_station),"definition_id":str(job.definition.vessel_definition)}
  _source.preview_definition=session.items.definition(StringName(job.definition.vessel_definition));add_child(_source)
  _source.pressed.connect(_trigger);UiText.attach_juice(_source,&"default")
  _art.accepts=_accepts;_art.transfer=func(_data):_trigger()
 _advance=SheetControls.button(ItemText.step(str(job.recipe_id),job.definition.steps[int(job.step_index)]),_trigger)
 _advance.name="ShawarmaAdvance";_advance.custom_minimum_size.y=48;_advance.set_meta("recipe_focus",str(_job_id)+":advance");SheetControls.primary(_advance);add_child(_advance)
 if _kind=="cold_wait":_advance.text=UiText.localized("shawarma."+_transfer_kind)
 update_active(session.workflow.progress_view(_job_id))
func _available(progress: Dictionary) -> bool:
 if not is_inside_tree() or is_queued_for_deletion() or not is_visible_in_tree() or progress.is_empty() or progress.kind!=_kind:return false
 var job:=_session.workflow.job(_job_id)
 if not _session.workflow._near(_station,StringName(job.location_id)):return false
 var hand:=_session.inventory.held_id()
 if _kind=="cold_wait":
  var container:=str(_session.items.get_item(_batch_id).get("container_id",""))
  if _transfer_kind=="store":return hand==_batch_id and container=="player_hand"
  if _transfer_kind=="take":return hand.is_empty() and container==str(_station)+":cold"
  return hand==_batch_id and container=="player_hand" and progress.elapsed>=progress.duration
 if _kind=="batch_heat":return hand.is_empty() and progress.elapsed>=progress.duration and not progress.slicing and progress.sellable and progress.portions>0
 return hand.is_empty() and progress.elapsed>=progress.duration
func _accepts(data: Variant) -> bool:
 return is_instance_valid(_source) and data is Dictionary and data==_source.payload and _available(_session.workflow.progress_view(_job_id))
func _trigger() -> void:
 if not _available(_session.workflow.progress_view(_job_id)):return
 if _kind=="cold_wait" and _transfer_kind=="store":_feedback.call(_session.inventory.store_held(StringName(str(_station)+":cold")))
 elif _kind=="cold_wait" and _transfer_kind=="take":_feedback.call(_session.inventory.pick_up_storage(_batch_id))
 else:_command.call()
func update_active(progress: Dictionary) -> void:
 if progress.is_empty() or progress.kind!=_kind:
  _advance.disabled=true
  if is_instance_valid(_source):_source.disabled=true
  return
 var ratio:=clampf(float(progress.elapsed)/maxf(0.001,float(progress.duration)),0,1)
 var status:=_kind
 if _kind=="cold_wait":status=_transfer_kind if _transfer_kind!="take" else "marinated" if ratio>=1 else "marinating"
 if _kind=="cold_wait" and _transfer_kind=="take" and _session.items.get_item(_batch_id).get("container_id")!=str(_station)+":cold":status="elsewhere"
 if _kind=="batch_heat":status="slice_pending" if progress.slicing else "burnt" if progress.get("roast_burnt",false) else "unservable" if not progress.sellable else "overdone" if float(progress.get("roast_overdone",0))>0 else "ready" if ratio>=1 else "roasting"
 _status.text=UiText.localized("shawarma.status."+status,{"count":progress.portions})
 _sync_art_context()
 _art.update_state({"kind":_kind,"transfer":_transfer_kind,"present":status!="elsewhere","ratio":ratio,"portions":progress.portions,"total":_total,"heat_on":progress.heat_on,"overdone":progress.get("roast_overdone",0),"sellable":progress.sellable,"slicing":progress.slicing})
 _advance.disabled=not _available(progress)
 if not _advance.disabled:UiJuice.pulse_ready_badge(_advance)
 else:UiJuice.stop_ready_badge(_advance)
 if is_instance_valid(_source):_source.disabled=_advance.disabled
