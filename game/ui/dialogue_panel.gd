class_name DialoguePanel
extends PanelContainer
signal choice_selected(session_id: StringName, choice_id: StringName)
signal advance_requested
signal topic_selected(key: String)
signal group_advance_requested(session_id: StringName)
signal group_leave_requested(session_id: StringName)
signal leave_requested
var _box: VBoxContainer
var _layout: VBoxContainer
var _speaker: Label
var _leave: Button
var _header: HBoxContainer
var _header_spacer: Control
var _reading: ScrollContainer
var _reading_box: VBoxContainer
var _history: VBoxContainer
var _history_toggle: Button
var _current_line: Label
var _choice_pager: OverlayActionPager
var _compact: bool=false
var _layout_configured: bool=false
var _fit_extent := Vector2.ZERO
var _fit_width: float=0.0
var _fit_pending: bool=false
var _scroll: ScrollContainer
var _signature: String=""
var top_inset: float=122.0
var _text: UiText
func _ready() -> void:
 theme_type_variation="CompactDialogueFrame"
 clip_contents=true
 _layout=VBoxContainer.new()
 _layout.add_theme_constant_override("separation",4)
 add_child(_layout)
 _header=HBoxContainer.new()
 _header.theme_type_variation="BannerRow"
 _layout.add_child(_header)
 _speaker=SheetControls.label()
 _speaker.theme_type_variation="SpeakerTag"
 # The speaker must retain a real horizontal line before the scroll area is measured.
 _speaker.autowrap_mode=TextServer.AUTOWRAP_OFF
 _speaker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 _speaker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _speaker.custom_minimum_size.y=36
 _header.add_child(_speaker)
 _header_spacer=Control.new()
 _header_spacer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 _header_spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _header.add_child(_header_spacer)
 var body := HBoxContainer.new()
 body.theme_type_variation="BannerRow"
 body.size_flags_vertical=Control.SIZE_EXPAND_FILL
 _layout.add_child(body)
 _reading=ScrollContainer.new()
 _reading.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 _reading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _reading.size_flags_stretch_ratio=1.0
 _reading.size_flags_vertical=Control.SIZE_EXPAND_FILL
 _reading.custom_minimum_size=Vector2(96,44)
 body.add_child(_reading)
 _reading_box=VBoxContainer.new()
 _reading_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _reading_box.add_theme_constant_override("separation",4)
 _reading.add_child(_reading_box)
 _reading_box.minimum_size_changed.connect(_queue_content_fit)
 _scroll=ScrollContainer.new()
 _scroll.follow_focus=true
 _scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 _scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
 _scroll.custom_minimum_size=Vector2(96,44)
 _scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _scroll.size_flags_stretch_ratio=1.0
 body.add_child(_scroll)
 _box=VBoxContainer.new()
 _box.add_theme_constant_override("separation",4)
 _box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _scroll.add_child(_box)
 _box.minimum_size_changed.connect(_queue_content_fit)
 get_viewport().size_changed.connect(_queue_content_fit)
 hide()
func configure(text: UiText) -> void:
 _text=text
 theme=CozyTheme.make_compact()
func present(conversation: ConversationSession, choices: Array[Dictionary], speaker_name: String="") -> void:
 var joined: bool=conversation!=null and bool(conversation.context_extra.get("peer_participating",false))
 if conversation==null or (choices.is_empty() and not joined):hide();_signature="";return
 var signature := str(LocaleService.current.revision if LocaleService.current else 0)+str(conversation.id)+":"+str(conversation.beat)+JSON.stringify(choices)
 if _begin(signature,speaker_name):
  _current_line=_line(LocalizedNarrative.line(conversation.current))
  if choices.is_empty():_button(_text.text("dialogue_continue"),func():group_advance_requested.emit(conversation.id),true)
  else:_choices(conversation,choices)
  if joined:_leave_button(func():group_leave_requested.emit(conversation.id))
 _fit()
func present_personal(view: Dictionary, director: NarrativeDirector) -> void:
 var conversation: ConversationSession=view.get("conversation")
 var signature := str(LocaleService.current.revision if LocaleService.current else 0)+JSON.stringify([view.get("actor_id"),str(conversation.id) if conversation else "",conversation.beat if conversation else 0,view.topics,view.opening])
 if _begin(signature,NotebookView.name(str(view.actor_id),str(view.name))):
  if conversation:
   # Current speech and choices remain first in compact mode; the preceding
   # lines remain available through a history disclosure, not deleted.
   var recent: Array=view.get("recent",[])
   if not recent.is_empty():
    _history=VBoxContainer.new()
    _reading_box.add_child(_history)
    _history.hide()
    for event in recent:
     var preceding := SheetControls.label(str(event.name)+": "+str(event.text))
     SheetControls.muted(preceding)
     _history.add_child(preceding)
   _current_line=_line(_conversation_line(conversation))
   var choices := director.choices(conversation)
   if choices.is_empty():_button(_text.text("dialogue_continue"),func():advance_requested.emit(),true)
   else:_choices(conversation,choices)
   if is_instance_valid(_history):
    _history_toggle=SheetControls.button(_text.text("journal_title"),_toggle_history)
    _history_toggle.toggle_mode=true
    _history_toggle.custom_minimum_size=Vector2(0,44)
    _box.add_child(_history_toggle)
  else:
   SheetControls.muted(_line(_text.text("dialogue_topics")))
   for topic in view.topics:_button(_topic_label(topic),func():topic_selected.emit(str(topic.key)))
  _leave_button(func():leave_requested.emit())
 _fit()
func _conversation_line(conversation: ConversationSession) -> String:
 if conversation.is_cne_session() and not conversation.cne_last_reply.is_empty():
  var lang := LocaleService.current.locale if LocaleService.current!=null else "ar_EG"
  var localized := str(conversation.cne_last_reply.get("text_en" if lang=="en" else "text_ar",""))
  if not localized.is_empty():return localized
 return LocalizedNarrative.line(conversation.current)
func _topic_label(topic: Dictionary) -> String:
 if str(topic.get("key",""))=="cne_free_chat":
  var en := LocaleService.current!=null and LocaleService.current.locale=="en"
  return str(topic.get("label_en","Free chat")) if en else str(topic.get("label_ar","دردشة حرة"))
 return OutingText.manual_topic(topic)
func _begin(signature: String, speaker_name: String="") -> bool:
 if signature==_signature:return false
 _signature=signature
 if is_instance_valid(_choice_pager):_choice_pager.set_navigation_host(null)
 for child in _box.get_children():child.free()
 for child in _reading_box.get_children():child.free()
 if is_instance_valid(_leave):_leave.free()
 _history=null;_history_toggle=null;_current_line=null;_choice_pager=null
 _layout_configured=false
 _fit_width=0.0
 _speaker.text=speaker_name
 _speaker.visible=not speaker_name.is_empty()
 _scroll.scroll_vertical=0
 _reading.scroll_vertical=0
 return true
func _line(value: String) -> Label:
 var label := SheetControls.label(value)
 label.text_direction=Control.TEXT_DIRECTION_AUTO
 label.theme_type_variation="DialogueLine"
 _reading_box.add_child(label)
 return label
func _button(value: String, action: Callable, primary: bool=false) -> void:
 var button := SheetControls.button(value,action)
 button.custom_minimum_size=Vector2(0,44)
 if primary:SheetControls.primary(button)
 else:button.theme_type_variation="QuietButton"
 _box.add_child(button)
func _leave_button(action: Callable) -> void:
 _leave=SheetControls.button(UiText.localized("ui.dialogue_leave_short"),action)
 _leave.tooltip_text=_text.text("dialogue_leave")
 _leave.theme_type_variation="QuietButton"
 _leave.custom_minimum_size=Vector2(92,44)
 _header.add_child(_leave)
func _choices(conversation: ConversationSession, choices: Array[Dictionary]) -> void:
 for choice in choices:
  _button(LocalizedNarrative.choice(choice,conversation.current),func():choice_selected.emit(conversation.id,StringName(choice.id)))
func _toggle_history() -> void:
 if not is_instance_valid(_history):return
 _history.visible=_history_toggle.button_pressed
 if _history.visible:_reading.ensure_control_visible.call_deferred(_history)
 else:_reading.set_deferred("scroll_vertical",0)
 _queue_content_fit()

func _queue_content_fit() -> void:
 if _fit_pending:return
 _fit_pending=true
 _fit_content_deferred.call_deferred()

func _fit_content_deferred() -> void:
 # Container wrapping/minimum sizes settle after a frame. Never use stale
 # dimensions from the previous beat or viewport width.
 await get_tree().process_frame
 await get_tree().process_frame
 _fit_pending=false
 if visible and is_inside_tree():_fit()

func _fit() -> void:
 var extent := get_viewport_rect().size
 var desired_theme := CozyTheme.for_gameplay(extent)
 if theme!=desired_theme:theme=desired_theme
 _compact=CozyTheme.compact_for(extent)
 var envelope := SheetControls.gameplay_rect(extent,top_inset)
 _speaker.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
 _speaker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 var font := _speaker.get_theme_font("font")
 var name_width := font.get_string_size(_speaker.text,HORIZONTAL_ALIGNMENT_LEFT,-1,_speaker.get_theme_font_size("font_size")).x+30.0
 _speaker.custom_minimum_size.x=clampf(name_width,96.0,minf(280.0,maxf(96.0,envelope.size.x-125.0)))
 _speaker.tooltip_text=_speaker.text
 if not _layout_configured:
  _layout_configured=true
  var actions: Array[Control]=[]
  for child in _box.get_children():
   if child is Button:actions.append(child)
  if not actions.is_empty():
   _choice_pager=OverlayActionPager.new()
   _box.add_child(_choice_pager)
   _choice_pager.configure(actions)
   _choice_pager.page_changed.connect(func(_index):_queue_content_fit())
  if is_instance_valid(_history):_reading_box.move_child(_history,_reading_box.get_child_count()-1)
  _reading.set_deferred("scroll_vertical",0)
  _scroll.set_deferred("scroll_vertical",0)
 if is_instance_valid(_choice_pager):
  if _choice_pager._paged!=_compact:_choice_pager.set_paged(_compact)
  _choice_pager.set_navigation_host(_header if _compact else null)
  if _compact:
   _header.move_child(_choice_pager._row,1)
   _speaker.custom_minimum_size.x=minf(_speaker.custom_minimum_size.x,132.0)
   _header_spacer.hide()
  else:_header_spacer.show()
 # Start with the maximum allowed rectangle only when the width changes.
 # At the settled width, use the intrinsic height of the two content columns.
 # The scroll views remain bounded for long speech, history and choices.
 var width_changed := not is_equal_approx(_fit_width,envelope.size.x) or _fit_extent!=extent
 _fit_extent=extent
 _fit_width=envelope.size.x
 var target_height := envelope.size.y
 if not width_changed:
  var frame := get_theme_stylebox("panel")
  var content_height := maxf(44.0,maxf(_reading_box.get_combined_minimum_size().y,_box.get_combined_minimum_size().y))
  var natural_height := frame.get_minimum_size().y+_header.get_combined_minimum_size().y+_layout.get_theme_constant("separation")+content_height
  target_height=minf(envelope.size.y,ceilf(natural_height+2.0))
 target_height=maxf(target_height,get_combined_minimum_size().y)
 var target := Vector2(envelope.size.x,target_height)
 var origin := Vector2(envelope.position.x,extent.y-target_height-SheetControls.GAMEPLAY_EDGE)
 if size!=target or position!=origin:
  set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
  size=target
  position=origin
  _queue_content_fit()
 if width_changed:_queue_content_fit()
 show()
