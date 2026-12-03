class_name ChoppingWorkspace
extends VBoxContainer
var _board: ChoppingBoard
var _buttons: Dictionary={}
var _spec: Dictionary
var _session: GameSession
var _id: StringName
func configure(session: GameSession,job: Dictionary) -> void:
 name="ChoppingWorkspace"
 _session=session;_id=StringName(job.id);_spec=ChoppingPreparation.targets(job.definition)
 add_child(SheetControls.label(UiText.localized("chopping.hint",{},"Slice through each ingredient")))
 _board=ChoppingBoard.new();add_child(_board);_board.configure(_spec,_cut)
 var row:=HBoxContainer.new();add_child(row)
 for key in _spec:
  var material: String=key
  var button:=SheetControls.button("",func():_cut(material));button.custom_minimum_size.x=0;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  row.add_child(button);_buttons[material]=button
 update_active(session.workflow.progress_view(_id))
func _cut(material: String) -> void:
 var result:=_session.workflow.act(_id,&"chop",{"material":material})
 if result.ok:update_active(_session.workflow.progress_view(_id))
func update_active(progress: Dictionary) -> void:
 var counts: Dictionary=progress.get("chop_counts",{})
 _board.update_counts(counts)
 for key in _buttons:
  var count:=int(counts.get(key,0));var goal:=int(_spec[key]);var button: Button=_buttons[key]
  button.text=UiText.localized("chopping.cut",{"item":ItemText.definition(_session,key),"count":count,"goal":goal},"Cut")
  button.disabled=count>=goal
