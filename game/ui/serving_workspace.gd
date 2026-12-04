class_name ServingWorkspace
extends VBoxContainer
## Draft-only visual assembly. MenuService and RecipeWorkflow commit the actual
## serving plan and batch/stock together; abandoning a draft consumes nothing.
var _session: GameSession
var _job_id: StringName
var _food: String
var _portion: int
var _location: StringName
var _draft: Dictionary={}
var _definition: Dictionary={}
var _art: ServingWorkspaceArt
var _buttons: Dictionary={}
var _serve: Button
var _status: Label
var _orders: Label
var _changed: Callable
var _commit: Callable
var _ready:=false
func configure(session: GameSession,job: Dictionary,draft: Dictionary,changed: Callable,commit: Callable) -> void:
 name="ServingWorkspace";_session=session;_job_id=StringName(job.id);_food=str(job.definition.output.food_id);_location=StringName(job.location_id);_portion=int(job.portions_served);_changed=changed;_commit=commit
 _definition=job.definition.duplicate(true)
 _draft={"portion":_portion,"format":"","scooped":false,"filling_units":1,"additions":[],"takeaway":false}
 if draft.get("portion")==_portion:_draft=draft.duplicate(true)
 var heading:=SheetControls.label(UiText.localized("assembly.title",{},"Assemble a portion"));SheetControls.title(heading);add_child(heading)
 _orders=SheetControls.label();add_child(_orders)
 _art=ServingWorkspaceArt.new();_art.food_id=_food;add_child(_art);_art.accepts=_accepts;_art.transfer=func(data):_stage(str(data.action))
 var row:=HFlowContainer.new();add_child(row)
 var formats: Array=[]
 for variant in session.menu.variants(_food):
  var format:=variant.get_slice("/",1)
  if not format in formats:formats.append(format)
 for format in formats:
  var made:=session.menu.plan(StringName(_food),{"variant_id":MenuService.variant_id(_food,format,"here"),"additions":[]})
  var material: String=made.details.plan.inputs[0].definition_id
  _source(row,"format:"+format,material,ItemText.definition(session,material))
 _source(row,"scoop","prepared_food",UiText.localized("assembly.scoop",{},"Scoop one portion"))
 if not _definition.get("filling_sizes",{}).is_empty():_source(row,"extra_scoop","prepared_food",UiText.localized("assembly.extra_scoop",{},"Extra filling"))
 for addition in session.menu._data.foods[_food].additions:
  var material: String=session.menu._data.additions[addition].inputs[0].definition_id
  _source(row,"addition:"+addition,material,UiText.localized("addition."+addition,{},addition))
 _source(row,"wrap","takeaway_wrap",UiText.localized("assembly.wrap",{},"Wrap to go"))
 var actions:=HBoxContainer.new();add_child(actions)
 var reset:=SheetControls.button(UiText.localized("assembly.reset",{},"Start over"),_reset);reset.custom_minimum_size.x=132;actions.add_child(reset)
 _serve=SheetControls.button(UiText.localized("assembly.finish",{},"Finish portion"),_finish);_serve.custom_minimum_size.x=0;_serve.size_flags_horizontal=Control.SIZE_EXPAND_FILL;SheetControls.primary(_serve);actions.add_child(_serve)
 _status=SheetControls.label();add_child(_status)
 update_active(session.workflow.progress_view(_job_id))
func _source(row: HFlowContainer,action: String,material: String,label: String) -> void:
 var button:=CookingDragButton.new();button.text=label;button.set_meta("source_label",label);button.payload={"kind":"assembly","job":str(_job_id),"portion":_portion,"action":action,"definition_id":material};button.preview_definition=_session.items.definition(StringName(material));button.pressed.connect(func():_stage(action));row.add_child(button);_buttons[action]=button
func _accepts(data: Variant) -> bool:
 return data is Dictionary and data.get("kind")=="assembly" and data.get("job")==str(_job_id) and data.get("portion")==_portion and _buttons.has(data.get("action")) and not _buttons[data.action].disabled
func _stage(action: String) -> void:
 update_active(_session.workflow.progress_view(_job_id))
 if not _buttons.has(action) or _buttons[action].disabled:return
 if action.begins_with("format:"):_draft.format=action.trim_prefix("format:")
 elif action=="scoop":_draft.scooped=true
 elif action=="extra_scoop":_draft.filling_units=FillingSize.next_amount(_definition,_draft.format,int(_draft.get("filling_units",1)),int(_session.workflow.progress_view(_job_id).portions))
 elif action.begins_with("addition:"):_draft.additions.append(action.trim_prefix("addition:"));_draft.additions.sort()
 elif action=="wrap":_draft.takeaway=true
 _changed.call(_draft.duplicate(true));update_active(_session.workflow.progress_view(_job_id))
func _reset() -> void:
 _draft={"portion":_portion,"format":"","scooped":false,"filling_units":1,"additions":[],"takeaway":false};_changed.call(_draft.duplicate(true));update_active(_session.workflow.progress_view(_job_id))
func _options() -> Dictionary:
 return {"variant_id":MenuService.variant_id(_food,_draft.format,"takeaway" if _draft.takeaway else "here"),"additions":_draft.additions.duplicate(),"filling_units":int(_draft.get("filling_units",1))}
func _finish() -> void:
 update_active(_session.workflow.progress_view(_job_id))
 if _serve.disabled:return
 _commit.call(_options())
func update_active(progress: Dictionary) -> void:
 _ready=not progress.is_empty() and progress.kind=="batch_hold" and progress.portions>0 and int(progress.get("portions_served",-1))==_portion
 for action in _buttons:
  var allowed: bool=_ready and not _draft.takeaway
  if action.begins_with("format:"):allowed=allowed and _draft.format.is_empty()
  elif action=="scoop":allowed=allowed and not _draft.format.is_empty() and not _draft.scooped
  elif action=="extra_scoop":allowed=allowed and _draft.scooped and FillingSize.next_amount(_definition,_draft.format,int(_draft.get("filling_units",1)),int(progress.get("portions",0)))>int(_draft.get("filling_units",1))
  elif action.begins_with("addition:"):allowed=allowed and _draft.scooped and not action.trim_prefix("addition:") in _draft.additions
  elif action=="wrap":allowed=allowed and _draft.scooped
  var button: Button=_buttons[action]
  button.disabled=not allowed
  var staged: bool=(action=="format:"+str(_draft.format)) or (action=="scoop" and _draft.scooped) or (action=="extra_scoop" and int(_draft.get("filling_units",1))>1) or (action=="wrap" and _draft.takeaway) or (action.begins_with("addition:") and action.trim_prefix("addition:") in _draft.additions)
  var label: String=button.get_meta("source_label",button.text)
  button.text=label+" ✓" if staged else label
 _art.update_state(_draft)
 var complete: bool=_ready and _draft.scooped and not _draft.format.is_empty()
 _serve.disabled=not progress.get("sellable",true) or not complete or int(_draft.get("filling_units",1))>int(progress.get("portions",0)) or not FillingSize.allowed(_definition,_draft.format,_draft.get("filling_units",1)) or not _session.inventory.held_id().is_empty()
 var line:=UiText.localized("assembly.choose",{},"Choose bread or a plate.") if _draft.format.is_empty() else UiText.localized("assembly.fill",{},"Scoop a portion from the pan.") if not _draft.scooped else UiText.localized("assembly.extras",{},"Add extras or wrap, then finish.")
 if complete:
  var planned:=_session.menu.plan(StringName(_food),_options())
  if planned.ok:
   var inputs: Array[Dictionary]=[];inputs.assign(planned.details.plan.inputs)
   var stock:=_session.inventory.available(_location,inputs)
   if not stock.ok:_serve.disabled=true;line=UiText.localized("assembly.stock",{},"Not enough serving ingredients.")
  else:_serve.disabled=true
  if not _session.inventory.held_id().is_empty():line=UiText.localized("assembly.hands",{},"Free your hands before finishing.")
 if complete and _definition.get("filling_sizes",{}).has(_draft.format):line+=" · "+UiText.localized("assembly.filling_amount",{"count":int(_draft.get("filling_units",1))},"Filling portions: {count}")
 if not progress.get("sellable",true):line=UiText.localized("pan.holding_unservable",{},"This batch is no longer servable.")
 _status.text=line
 var orders: PackedStringArray=[]
 for order in _session.service.pending_orders(StringName(_food)):
  var profile: Dictionary=_session.visitors.character(StringName(order.character_id))
  var customer:=NotebookView.name(str(order.character_id),str(profile.get("name",order.character_id)))
  orders.append(customer+": "+OutingText.serving(_session,order.quote))
 _orders.text=UiText.localized("assembly.orders",{},"Waiting orders")+"\n"+"\n".join(orders) if not orders.is_empty() else ""
 _orders.visible=not orders.is_empty()
