class_name Hud
extends Control
signal consume_requested
signal supplier_requested
signal tuning_requested
signal clean_floor_requested
signal travel_requested(route_id: StringName)
signal menu_requested
signal inventory_requested
signal arrange_requested
signal save_requested
signal notebook_requested
signal diagnostics_requested
var dialogue: DialoguePanel
var sleep_panel: SleepPanel
var notebook: Notebook
var toast: ToastStack
var _session: GameSession
var _text: UiText
var _strip: StatusStrip
var _menu: PopupPanel
var _menu_tabs: TabContainer
var _prompt_panel: PanelContainer
var _prompt: Label
var _station: Label
var _thought: Label
var _touch_controls: bool=false
var _help: Label
func set_touch_controls(value: bool) -> void:
 _touch_controls=value
 if not value:return
 UiText.bind_control(_help,"ui.touch_help")
 _prompt_panel.anchor_left=0.5;_prompt_panel.anchor_right=0.5
 _prompt_panel.offset_bottom=-12
 resized.connect(_touch_prompt_layout)
 _touch_prompt_layout()

func _touch_prompt_layout() -> void:
 # Symmetric centered lane keeps the prompt clear of both physical touch zones,
 # even after Arabic layout mirroring.
 var half_width:=maxf(0.0,size.x*0.5-MobileControls.ACTION_SIZE.x-MobileControls.MARGIN*2)
 _prompt_panel.offset_left=-half_width;_prompt_panel.offset_right=half_width
func show_save_status(key: String) -> void:
 _strip.show_save_status(key)
func configure(text: UiText) -> void:
 _text = text
 theme = text.make_theme()
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 var margin := float(text.data.hud.margin)
 _strip = StatusStrip.new()
 _strip.anchor_right = 1
 _strip.offset_left = margin
 _strip.offset_right = -margin
 _strip.offset_top = margin
 add_child(_strip)
 _strip.configure(text)
 _strip.menu_requested.connect(_open_menu)
 _strip.inventory_requested.connect(func():inventory_requested.emit())
 _strip.notebook_requested.connect(func():notebook_requested.emit())
 _strip.outings_requested.connect(func():_open_menu(1))
 _strip.settings_requested.connect(func():_open_menu(2))
 _menu = PopupPanel.new()
 _menu.theme = theme
 add_child(_menu)
 var tabs := TabContainer.new();_menu_tabs=tabs
 tabs.custom_minimum_size=Vector2(300,200)
 tabs.get_tab_bar().theme_type_variation="NotebookTabs"
 _menu.add_child(tabs)
 var pages: Array[String]=["cozy.daily","cozy.outings","cozy.settings"]
 var columns: Array[VBoxContainer]=[]
 for page in pages:
  var actions := VBoxContainer.new()
  var scroll := SheetControls.scroll(actions)
  tabs.add_child(scroll);tabs.set_tab_title(tabs.get_tab_count()-1,UiText.localized(page))
  columns.append(actions)
 var daily := GridContainer.new();daily.columns=2;columns[0].add_child(daily)
 for entry in [{"key":"inventory","action":func():inventory_requested.emit()},{"key":"notebook","action":func():notebook_requested.emit()},{"key":"menu_prices","action":func():menu_requested.emit()},{"key":"arrange","action":func():arrange_requested.emit()},{"key":"clean_floor","action":func():clean_floor_requested.emit()},{"key":"consume","action":func():consume_requested.emit()},{"key":"save","action":func():save_requested.emit()}]:
  var callback: Callable=entry.action
  var button := text.key_button(entry.key,func():_menu.hide();callback.call())
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  button.custom_minimum_size.y=54
  daily.add_child(button)
 var outings := GridContainer.new()
 outings.columns=2
 outings.add_theme_constant_override("h_separation",8)
 outings.add_theme_constant_override("v_separation",8)
 columns[1].add_child(outings)
 _destination_tile(outings,"supplier","supplier_phone",func():supplier_requested.emit())
 for entry in [{"id":"district","key":"district_trip"},{"id":"market","key":"shop_market"},{"id":"appliances","key":"shop_appliances"},{"id":"homewares","key":"shop_homewares"}]:
  var route_id := StringName(entry.id)
  _destination_tile(outings,str(route_id),str(entry.key),func():travel_requested.emit(route_id))
 var settings := columns[2]
 var preferences := PanelContainer.new()
 preferences.theme_type_variation="SettingsPage"
 settings.add_child(preferences)
 var preference_rows := VBoxContainer.new()
 preferences.add_child(preference_rows)
 var language := SheetControls.label(UiText.localized("cozy.language"));UiText.bind_control(language,"cozy.language");preference_rows.add_child(language)
 preference_rows.add_child(LocaleService.current.picker())
 preference_rows.add_child(text.key_button("fatigue_accessibility",func():
  if _session!=null:_session.fatigue.visual_scale=0.35 if _session.fatigue.visual_scale>0.5 else 0.0 if _session.fatigue.visual_scale>0 else 1.0
  _menu.hide()))
 _help = text.key_label("help",{"move_keys":" / ".join([text.data.input.move_up[0],text.data.input.move_left[0],text.data.input.move_down[0],text.data.input.move_right[0]]),"primary_key":text.data.input.interact_primary[0],"secondary_key":text.data.input.interact_secondary[0],"notebook_key":text.data.input.notebook[0]})
 _help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;SheetControls.muted(_help)
 var help_page := PanelContainer.new();help_page.theme_type_variation="SettingsPage";settings.add_child(help_page);help_page.add_child(_help)
 var developer := VBoxContainer.new();developer.name="DeveloperTools";settings.add_child(developer)
 var dev_heading := SheetControls.label(UiText.localized("cozy.developer"));UiText.bind_control(dev_heading,"cozy.developer");SheetControls.muted(dev_heading);developer.add_child(dev_heading)
 developer.add_child(text.key_button("tuning",func():_menu.hide();tuning_requested.emit()))
 developer.add_child(text.key_button("diagnostics",func():_menu.hide();diagnostics_requested.emit()))
 LocaleService.current.changed.connect(_refresh_menu_titles)
 _menu.popup_hide.connect(func():_strip.focus_menu())
 var prompt_panel := PanelContainer.new()
 _prompt_panel = prompt_panel
 prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
 prompt_panel.anchor_left = 1.0-float(text.data.hud.prompt_width_ratio)
 prompt_panel.anchor_right = 0.98
 prompt_panel.anchor_top = 1
 prompt_panel.anchor_bottom = 1
 prompt_panel.offset_top = -18
 prompt_panel.offset_bottom = -18
 add_child(prompt_panel)
 var prompts := VBoxContainer.new()
 prompt_panel.add_child(prompts)
 _prompt = UiText.label()
 _prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 prompts.add_child(_prompt)
 _station = UiText.label()
 _station.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 prompts.add_child(_station)
 dialogue = DialoguePanel.new()
 dialogue.anchor_left = 1.0-float(text.data.hud.dialogue_width_ratio)
 dialogue.anchor_right = 0.98
 dialogue.anchor_top = 0
 dialogue.anchor_bottom = 0
 add_child(dialogue)
 dialogue.configure(text)
 notebook = Notebook.new()
 add_child(notebook)
 notebook.configure(text)
 var sleep_scrim := ColorRect.new()
 sleep_scrim.color = Color(text.data.sleep_dim_color)
 sleep_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 sleep_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
 sleep_scrim.hide()
 add_child(sleep_scrim)
 sleep_panel = SleepPanel.new()
 add_child(sleep_panel)
 sleep_panel.configure(text)
 sleep_panel.visibility_changed.connect(func():sleep_scrim.visible=sleep_panel.visible)
 toast = ToastStack.new()
 toast.text_direction = Control.TEXT_DIRECTION_RTL
 toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 toast.anchor_left = 0.2
 toast.anchor_right = 0.8
 toast.anchor_top = 0.75
 toast.anchor_bottom = 0.83
 toast.duration = float(text.data.toasts.duration)
 add_child(toast)
func bind(session: GameSession) -> void:
 _menu.find_child("DeveloperTools",true,false).visible=session.config.section("tuning").dev_panel_enabled
 _session = session
 notebook.bind_session(session)
 _thought=UiText.label("")
 _thought.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _thought.add_theme_stylebox_override("normal",CozyTheme.box(CozyTheme.IVORY,CozyTheme.LINE,12,12))
 _thought.anchor_left=0.05;_thought.anchor_right=0.48;_thought.anchor_top=0.65;_thought.anchor_bottom=0.8
 _thought.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(_thought)
func present(target: InteractionTarget) -> void:
 if _session==null: return
 _strip.present(_session)
 dialogue.top_inset = _strip.position.y+_strip.size.y+float(_text.data.hud.margin)
 _prompt.text = _text.text("interaction",{"primary":target.primary,"primary_key":"A"} if _touch_controls else {"primary":target.primary}) if target else ""
 var secondary: String = target.secondary if target else ""
 if secondary.is_empty() and _session.cooking.held_item(): secondary = _text.text("consume")
 if not secondary.is_empty(): _prompt.text += "\n"+_text.text("secondary",{"secondary":secondary,"secondary_key":"B"} if _touch_controls else {"secondary":secondary})
 var station_labels := PackedStringArray()
 for id in _session.cooking.station_ids():
  var status := StationController.new(_session.cooking,"A" if _touch_controls else str(_text.data.input.interact_primary[0])).status_label(StringName(id),true)
  if not status.is_empty(): station_labels.append(status)
 _station.text = "  ·  ".join(station_labels)
 var cleaning := _session.hygiene.active_action()
 if not cleaning.is_empty():_station.text+="\n"+_text.text("clean_progress",{"minutes":ceili(maxf(0,float(cleaning.required_minutes)-float(cleaning.completed_minutes)))})
 var penalty := _session.mood_policy.quality_penalty(_session.needs.mood)
 if penalty>0 and not station_labels.is_empty(): _station.text += "\n"+_text.text("work_mood_hint",{"penalty":penalty})
 _prompt.visible = not _prompt.text.is_empty()
 _station.visible = not _station.text.is_empty()
 _prompt_panel.visible = _prompt.visible or _station.visible
 _prompt_panel.offset_top = _prompt_panel.offset_bottom-_prompt_panel.get_combined_minimum_size().y
 var focused := _session.narrative.focused_session()
 if notebook.visible or sleep_panel.visible:dialogue.hide()
 elif _session.personal.active():dialogue.present_personal(_session.personal.view(),_session.narrative)
 else:
  var speaker_name := ""
  if focused!=null and focused.context_extra.has("peer_id"):
   var actor := str(focused.current.speaker_id)
   speaker_name=LocalizedNarrative.speaker(actor,_session.tuning.display_name(actor,str(_session.presence.profile(StringName(actor)).get("name",actor))))
  dialogue.present(focused,_session.narrative.choices(focused),speaker_name)
 if dialogue.visible:_prompt_panel.hide()
 var thought := _session.inner.view()
 _thought.text="" if thought.is_empty() else _text.text("thought_name")+": "+str(thought.text)
 _thought.visible=not thought.is_empty() and not _session.personal.active() and focused==null and not notebook.visible and not sleep_panel.visible

func _destination_tile(parent: GridContainer,route: String,key: String,action: Callable) -> void:
 var button := _text.key_button(key,func():_menu.hide();action.call())
 button.icon=DestinationArt.texture(route)
 button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
 button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
 button.expand_icon=true
 button.add_theme_constant_override("icon_max_width",84)
 button.theme_type_variation="QuietButton"
 button.custom_minimum_size=Vector2(120,96)
 button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 parent.add_child(button)

func _open_menu(page: int=0) -> void:
 _menu_tabs.current_tab=page
 var extent := get_viewport_rect().size
 var anchor := _strip.menu_anchor()
 var popup_size := Vector2i(int(minf(460,extent.x-24)),int(minf(460,maxf(220,extent.y-anchor.end.y-20))))
 var pos := Vector2i(int(clampf(anchor.get_center().x-popup_size.x*0.5,12,extent.x-popup_size.x-12)),int(clampf(anchor.end.y+6,8,extent.y-popup_size.y-8)))
 _menu.popup(Rect2i(pos,popup_size))

func _refresh_menu_titles() -> void:
 var pages: Array[String]=["cozy.daily","cozy.outings","cozy.settings"]
 for index in pages.size():_menu_tabs.set_tab_title(index,UiText.localized(pages[index]))

func top_occupied_height() -> float:
 return _strip.position.y+_strip.size.y+float(_text.data.hud.margin)

func suppress_prompts() -> void:
 _prompt_panel.hide()
 _thought.hide()
