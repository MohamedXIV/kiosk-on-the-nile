class_name ChoppingWorkspace
extends VBoxContainer
signal cooking_feedback(kind: String)
var _board: ChoppingBoard
var _buttons: Dictionary={}
var _spec: Dictionary
var _session: GameSession
var _id: StringName
func configure(session: GameSession,job: Dictionary) -> void:
 name="ChoppingWorkspace"
 _session=session;_id=StringName(job.id);_spec=ChoppingPreparation.targets(job.definition)
 var hint := SheetControls.label(UiText.localized("chopping.hint",{},"Slice through each ingredient"))
 hint.theme_type_variation="DuskLabel"
 add_child(hint)
 _board=ChoppingBoard.new();add_child(_board);_board.configure(_spec,_cut)
 _board.feedback_started.connect(cooking_feedback.emit)
 var row:=HBoxContainer.new();add_child(row)
 for key in _spec:
  var material: String=key
  var button:=SheetControls.button("",func():_cut(material,false));button.custom_minimum_size=Vector2(0,48);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.theme_type_variation="QuietButton"
  button.icon=ItemGlyph.texture_for(material);button.expand_icon=true;button.add_theme_constant_override("icon_max_width",24)
  row.add_child(button);_buttons[material]=button
 update_active(session.workflow.progress_view(_id))
func _cut(material: String, sweet_spot: bool = true) -> void:
 if not is_inside_tree() or is_queued_for_deletion():return
 var before:=int(_session.workflow.progress_view(_id).get("chop_counts",{}).get(material,0))
 var result:=_session.workflow.act(_id,&"chop",{"material":material,"sweet_spot":sweet_spot})
 if result.ok:
  var after:=_session.workflow.progress_view(_id)
  update_active(after)
  if int(after.get("chop_counts",{}).get(material,0))>before:
   _board.pulse("cut",material)
   if sweet_spot:_board.pulse_mastery()
func update_active(progress: Dictionary) -> void:
 var counts: Dictionary=progress.get("chop_counts",{})
 _board.update_counts(counts)
 for key in _buttons:
  var count:=int(counts.get(key,0));var goal:=int(_spec[key]);var button: Button=_buttons[key]
  button.text=UiText.localized("chopping.cut",{"item":ItemText.definition(_session,key),"count":count,"goal":goal},"Cut")
  button.disabled=count>=goal
