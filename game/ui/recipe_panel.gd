class_name RecipePanel
extends PanelContainer
signal action_feedback(result: ActionResult)
signal cooking_feedback(kind: String)
var _session: GameSession
var _text: UiText
var _instance_id: StringName
var _host_id: StringName
var _slot_picker := OptionButton.new()
var _station_strip := HFlowContainer.new()
var _ticket_rail := HFlowContainer.new()
var _heading := SheetControls.label()
var _held := SheetControls.label()
var _station_art: ItemGlyph
var _station_summary: PanelContainer
var _station_row: HBoxContainer
var _header: HBoxContainer
var _manage: Button
var _close: Button
var _active_feedback: Label
var _gameplay_mode: bool=false
var _action_pages: Dictionary={}
var _action_pagers: Array[OverlayActionPager]=[]
var _tabs := TabContainer.new()
var _care := VBoxContainer.new()
var _active := VBoxContainer.new()
var _recipes := VBoxContainer.new()
var _scrolls: Array[ScrollContainer]=[]
var _feedback := SheetControls.label()
var _cleanliness: Label
var _clean_progress: Label
var _clean_button: Button
var _stop_button: Button
var _progress: Array[Dictionary]=[]
var _selected_ingredients: Dictionary={}
var _tea_drafts: Dictionary={}
var _batch_drafts: Dictionary={}
var _serving_options: Dictionary={}
var _assembly_drafts: Dictionary={}
var _last_result: ActionResult
var _hygiene_data: Dictionary
var _dirty: bool=true
var _elapsed: float=0
var _next_raw_expiry:=INF
var _reheat_label: Label
var _reheat_button: Button
var _reheat_meter: ProgressBar
var _reheat_item_id: StringName
var _reheat_taking:=false
var _last_tab_index: int = 0
var _warned_jobs: Dictionary = {}
var _ready_notified_jobs: Dictionary = {}
const COMPACT_WIDTH := 740.0
const COMPACT_STATION_SIZE := 40.0
const REGULAR_STATION_SIZE := 64.0
func configure(text: UiText, session: GameSession) -> void:
 _session=session;_text=text;theme=text.make_theme();_hygiene_data=session.config.section("hygiene")
 SheetControls.shell(self,1100,92,14)
 theme_type_variation="CookingBoard"
 add_child(SheetControls.dusk_dot_grid())
 var column := VBoxContainer.new();column.theme_type_variation="ContentStack";add_child(column)
 SheetControls.header(column,_heading,text,hide,"hunger","SectionClay")
 _header=_heading.get_parent() as HBoxContainer
 var banner_panel := _header.get_parent() as PanelContainer
 if is_instance_valid(banner_panel):
  banner_panel.add_child(SheetControls.brass_rivets())
 _close=_header.get_child(_header.get_child_count()-1) as Button
 _manage=SheetControls.button(UiText.localized("cozy.station_management_short"),func():_tabs.current_tab=2 if _recipes.get_meta("has_recipes",false) else 0)
 _manage.theme_type_variation="QuietButton"
 _manage.custom_minimum_size=Vector2(96,46)
 _header.add_child(_manage)
 _header.move_child(_manage,_header.get_child_count()-2)
 _manage.hide()
 var hands := PanelContainer.new();hands.theme_type_variation="StationStatus";column.add_child(hands)
 _station_summary=hands
 var station_row := HBoxContainer.new();hands.add_child(station_row)
 _station_row=station_row
 _station_art=ItemGlyph.new();_station_art.custom_minimum_size=Vector2.ONE*REGULAR_STATION_SIZE;station_row.add_child(_station_art)
 resized.connect(_fit_station_art)
 resized.connect(_fit_action_pages)
 _held.theme_type_variation="DuskLabel"
 station_row.add_child(_held)
 _slot_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_slot_picker.fit_to_longest_item=false;_slot_picker.clip_text=true;column.add_child(_slot_picker)
 _slot_picker.item_selected.connect(_choose_slot)
 _slot_picker.hide()
 _station_strip.add_theme_constant_override("h_separation",6)
 _station_strip.add_theme_constant_override("v_separation",4)
 column.add_child(_station_strip)
 _station_strip.hide()
 _ticket_rail.add_theme_constant_override("h_separation",8)
 _ticket_rail.add_theme_constant_override("v_separation",4)
 column.add_child(_ticket_rail)
 _ticket_rail.hide()
 _tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(_tabs)
 _tabs.get_tab_bar().theme_type_variation="NotebookTabs"
 for rows in [_care,_active,_recipes]:
  var scroll := SheetControls.scroll(rows);_scrolls.append(scroll);_tabs.add_child(scroll)
 _feedback.theme_type_variation="DuskLabel"
 _feedback.add_theme_color_override("font_color",CozyTheme.AMBER)
 column.add_child(_feedback)
 _tabs.tab_changed.connect(func(tab: int):
  var dir := 1 if tab >= _last_tab_index else -1
  _last_tab_index = tab
  _sync_surface()
  if tab >= 0 and tab < _scrolls.size() and is_instance_valid(_scrolls[tab]):
   UiJuice.animate_tab_content(_scrolls[tab], dir))
 clip_contents=true
 session.workflow.changed.connect(func():_dirty=true)
 session.items.changed.connect(func(_revision):_dirty=true)
 session.cooking.changed.connect(func(_id):_dirty=true)
 LocaleService.current.changed.connect(_refresh_language)
 _refresh_language()
 hide()
func _fit_station_art() -> void:
 if not is_instance_valid(_station_art):return
 var extent := get_viewport_rect().size
 var short_land := CozyTheme.short_landscape_for(extent)
 _station_art.custom_minimum_size=Vector2.ONE*(32.0 if _gameplay_mode else COMPACT_STATION_SIZE if CozyTheme.compact_for(extent) else REGULAR_STATION_SIZE)
 if is_instance_valid(_station_strip):
  var tab_h := 36.0 if short_land else 46.0
  for child in _station_strip.get_children():
   if child is Button:
    child.custom_minimum_size.y = tab_h
 if is_instance_valid(_feedback):
  _feedback.visible = not _feedback.text.is_empty()

func _fit_action_pages() -> void:
 var paged := bool(get_meta("gameplay_overlay",false)) and CozyTheme.compact_for(get_viewport_rect().size)
 var header_navigation := paged and _action_pagers.size()==1
 if is_instance_valid(_close):
  _header.add_theme_constant_override("separation",4 if header_navigation else 10)
  # Keep header chrome on one line. Native minimum width accommodates the
  # localized label; do not wrap Station into two lines and steal work area.
  for button in [_close,_manage]:
   button.autowrap_mode=TextServer.AUTOWRAP_OFF if header_navigation else TextServer.AUTOWRAP_WORD_SMART
   button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
   button.custom_minimum_size.x=64 if header_navigation else 96
  _heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if header_navigation else TextServer.OVERRUN_NO_TRIMMING
  _heading.autowrap_mode=TextServer.AUTOWRAP_OFF if header_navigation else TextServer.AUTOWRAP_WORD_SMART
  _heading.tooltip_text=_heading.text
 for pager in _action_pagers:
  if not is_instance_valid(pager):continue
  if pager._paged!=paged:pager.set_paged(paged)
  pager.set_navigation_host(_header if header_navigation else null)
  if header_navigation:
   _header.move_child(pager._row,maxi(0,_header.get_child_count()-3))
   pager._counter.add_theme_color_override("font_color",CozyTheme.IVORY)
  else:pager._counter.remove_theme_color_override("font_color")
 _fit_job_summaries()

func _fit_job_summaries() -> void:
 # Density controls presentation only. Keep the current stage's full text
 # whenever the selected command does not already communicate that stage.
 var compact := bool(get_meta("gameplay_overlay",false)) and CozyTheme.compact_for(get_viewport_rect().size)
 for entry in _progress:
  if not entry.has("summary"):continue
  var heading: Label=entry.heading
  var stage: Label=entry.stage
  var summary: VBoxContainer=entry.summary
  var progress: Label=entry.label
  var meter: ProgressBar=entry.meter
  var track: HFlowContainer=entry.track
  var pager: OverlayActionPager=entry.get("pager")
  var action: Control=pager.selected_control() if is_instance_valid(pager) else null
  var duplicate: bool = compact and action is Button and str(action.get_meta("recipe_focus",""))==str(entry.job_id)+":advance" and str(action.text)==str(entry.step_text)
  var heading_text: String=entry.recipe_name
  if compact:heading_text+=" · "+str(entry.step_number)+" / "+str(entry.step_count)
  if heading.text!=heading_text:heading.text=heading_text
  heading.tooltip_text=str(entry.recipe_name)+" · "+str(entry.step_text)
  stage.visible=not duplicate
  track.visible=not compact and not entry.has("tea_workspace") and not entry.has("chopping_workspace") and not entry.has("pan_workspace") and not entry.has("pot_workspace") and not entry.has("shawarma_workspace") and not entry.has("fryer_workspace") and not entry.has("oven_workspace")
  # Put live timer and meter before less-frequent reading details, rather
  # than wasting the short work area on a repeated instruction and markers.
  if compact:
   if summary.get_child(1)!=progress:summary.move_child(progress,1)
   if summary.get_child(2)!=meter:summary.move_child(meter,2)
  else:
   if summary.get_child(1)!=stage:summary.move_child(stage,1)
   if summary.get_child(2)!=meter:summary.move_child(meter,2)
   if summary.get_child(3)!=progress:summary.move_child(progress,3)

func _refresh_language() -> void:
 for i in range(3):_tabs.set_tab_title(i,ItemText.t(["care","active","recipes"][i]))
 _manage.text=UiText.localized("cozy.station_management_short")
 _dirty=true
func present(instance_id: StringName, _unused_recipes: Array[Dictionary] = []) -> void:
 var changed_target := _host_id!=instance_id
 _host_id=instance_id
 var stations := _session.items.station_ids(instance_id)
 if changed_target or not str(_instance_id) in stations:_instance_id=StringName(stations[0]) if not stations.is_empty() else instance_id
 if changed_target:
  _action_pages.clear()
  _last_result=null
  for scroll in _scrolls:scroll.get_v_scroll_bar().value=0
 _refresh()
 if not _progress.is_empty():_tabs.current_tab=1
 elif changed_target:_tabs.current_tab=2 if _recipes.has_meta("has_recipes") and _recipes.get_meta("has_recipes") else 0
 _sync_surface()
 show()
func _sync_slots() -> void:
 _slot_picker.clear()
 SheetControls.clear(_station_strip)
 var stations := _session.items.station_ids(_host_id)
 _slot_picker.visible=false
 _station_strip.visible=stations.size()>1
 for idx in range(stations.size()):
  var station: String=stations[idx]
  var slot := CookingSlots.slot_id(station)
  var label := UiText.localized("cooking.slot."+slot,{},slot)
  var job := _session.workflow.active_at(StringName(station))
  var flame_key := "flame_off"
  var slot_ready := false
  if not job.is_empty():
   label+=" · "+ItemText.recipe(str(job.recipe_id),str(job.definition.label))
   var h := str(job.get("heat","off"))
   flame_key = "flame_high" if h=="high" else "flame_med" if h=="medium" else "flame_low" if h=="low" else "flame_off"
   var pv := _session.workflow.progress_view(StringName(str(job.id)))
   if not pv.is_empty():
    slot_ready = (pv.kind == "batch_hold" and bool(pv.get("sellable", true)) and int(pv.get("portions", 0)) > 0) or (float(pv.duration) > 0.0 and float(pv.elapsed) >= float(pv.duration))
  _slot_picker.add_item(label);_slot_picker.set_item_metadata(_slot_picker.item_count-1,station)
  var selected := station==str(_instance_id)
  if selected:_slot_picker.select(_slot_picker.item_count-1)
  if stations.size()>1:
   var tab := UiText.button(label, func(): _choose_slot(idx))
   tab.theme_type_variation = "StationTabActive" if selected else "StationTabIdle"
   tab.autowrap_mode = TextServer.AUTOWRAP_OFF
   tab.custom_minimum_size = Vector2(0, 38 if CozyTheme.short_landscape_for(get_viewport_rect().size) else 46)
   tab.icon = CozyTheme.icon_texture(flame_key)
   tab.expand_icon = true
   tab.add_theme_constant_override("icon_max_width", 18)
   UiText.attach_juice(tab, &"primary" if selected else &"default")
   if slot_ready:
    UiJuice.pulse_ready_badge(tab)
   _station_strip.add_child(tab)
 _sync_order_tickets()
func _sync_order_tickets() -> void:
 SheetControls.clear(_ticket_rail)
 if _session == null or _session.service == null:
  _ticket_rail.hide()
  return
 var pending: Array = []
 var snap: Dictionary = _session.service.snapshot()
 for order_id in snap.get("orders", {}):
  var o: Dictionary = snap.orders[order_id]
  if str(o.get("status", "")) == "pending" and _session.visitors.is_available(StringName(str(o.get("visit_id", "")))):
   pending.append(o)
 _ticket_rail.visible = not pending.is_empty()
 var compact := CozyTheme.compact_for(get_viewport_rect().size)
 var idx := 0
 for o in pending:
  var holder := MarginContainer.new()
  holder.add_theme_constant_override("margin_left", 2)
  holder.add_theme_constant_override("margin_right", 2)
  holder.add_theme_constant_override("margin_top", 2)
  holder.add_theme_constant_override("margin_bottom", 2)
  var ticket := PanelContainer.new()
  ticket.theme_type_variation = "OrderTicket"
  ticket.mouse_filter = Control.MOUSE_FILTER_PASS
  if not compact:
   ticket.rotation_degrees = -1.0 if idx % 2 == 0 else 0.8
  idx += 1
  holder.add_child(ticket)
  var row := HBoxContainer.new()
  row.add_theme_constant_override("separation", 6)
  ticket.add_child(row)
  var pin := ColorRect.new()
  pin.custom_minimum_size = Vector2(4, 24)
  pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
  pin.color = CozyTheme.NILE
  pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
  row.add_child(pin)
  var food_id := str(o.get("food_id", o.get("quote", {}).get("food_id", "")))
  var glyph := ItemGlyph.new()
  glyph.configure_item({}, {"kind":"prepared","definition_id":"prepared_food","attributes":{"food_id":food_id}})
  glyph.custom_minimum_size = Vector2(28, 28)
  glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
  row.add_child(glyph)
  var lbl := Label.new()
  lbl.text = OutingText.serving(_session, o.get("quote", {"food_id": food_id}))
  lbl.text_direction = Control.TEXT_DIRECTION_AUTO
  lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
  lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  lbl.add_theme_font_override("font", CozyTheme.display_font())
  lbl.add_theme_font_size_override("font_size", 12)
  lbl.add_theme_color_override("font_color", CozyTheme.INK)
  row.add_child(lbl)
  _ticket_rail.add_child(holder)
func _choose_slot(index: int) -> void:
 if index<0 or index>=_slot_picker.item_count:return
 _instance_id=StringName(_slot_picker.get_item_metadata(index))
 _last_result=null
 _refresh()
 _tabs.current_tab=1 if not _progress.is_empty() else 2 if _recipes.get_meta("has_recipes",false) else 0
 _sync_surface()
func _sync_surface() -> void:
 # Explicit management tabs may be large. The active-job tab never is.
 _gameplay_mode=_tabs.current_tab==1
 # Interactive workspaces use a full work surface rather than the small action overlay.
 var full_workspace := _progress.any(func(entry):return entry.has("tea_workspace") or entry.has("chopping_workspace") or entry.has("pan_workspace") or entry.has("pot_workspace") or entry.has("shawarma_workspace") or entry.has("fryer_workspace") or entry.has("oven_workspace"))
 set_meta("gameplay_overlay",_gameplay_mode and not full_workspace)
 _tabs.tabs_visible=not _gameplay_mode
 _station_summary.visible=not _gameplay_mode and not (_tabs.current_tab==2 and _recipes.get_meta("has_tea_workspace",false))
 _manage.visible=_gameplay_mode
 var art_parent: Control=_header if _gameplay_mode else _station_row
 if _station_art.get_parent()!=art_parent:
  _station_art.reparent(art_parent,false)
  art_parent.move_child(_station_art,0)
 for child in _header.get_children():
  if child is TextureRect:child.visible=not _gameplay_mode
 if _gameplay_mode:
  _heading.add_theme_font_size_override("font_size",16)
  _heading.text=ItemText.definition(_session,str(_session.items.get_item(_host_id).get("definition_id","")))
 else:
  _heading.remove_theme_font_size_override("font_size")
  _heading.text=_text.text("item_actions_title",{"item":ItemText.definition(_session,str(_session.items.get_item(_host_id).get("definition_id","")))})
 _feedback.visible=not _gameplay_mode and not _feedback.text.is_empty()
 if is_instance_valid(_active_feedback):_active_feedback.visible=_gameplay_mode and not _active_feedback.text.is_empty()
 _fit_station_art()
 _fit_action_pages()
 SheetControls._queue_sheet_fit(weakref(self),1100,92,14)

func _refresh() -> void:
 _dirty=false
 _next_raw_expiry=_session.items.next_raw_expiry(_session.location_id)
 _sync_slots()
 var focus_key := _focused_key()
 var offsets: Array=[]
 for scroll in _scrolls:offsets.append(scroll.get_v_scroll_bar().value)
 _progress.clear()
 for pager in _action_pagers:
  if is_instance_valid(pager):pager.set_navigation_host(null)
 _action_pagers.clear()
 _recipes.set_meta("has_recipes",false)
 _recipes.set_meta("has_tea_workspace",false)
 for rows in [_care,_active,_recipes]:SheetControls.clear(rows)
 _cleanliness=null;_clean_progress=null;_clean_button=null;_stop_button=null;_active_feedback=null
 _reheat_label=null;_reheat_button=null;_reheat_meter=null;_reheat_item_id=&""
 var instance := _session.items.get_item(_host_id)
 var placement := _session.spaces.placement(_host_id)
 var definition_id := str(instance.get("definition_id",""))
 _station_art.visible=not instance.is_empty()
 _station_art.configure(_session.items.definition(StringName(definition_id)),definition_id)
 _heading.text=_text.text("item_actions_title",{"item":ItemText.definition(_session,str(instance.get("definition_id","")))})
 var held := _session.items.get_item(_session.inventory.held_id())
 _held.text=ItemText.t("held",{"item":ItemText.instance(_session,held)}) if not held.is_empty() else ItemText.t("hands_empty")
 if instance.is_empty() or placement.get("location_id","")!=str(_session.location_id):
  for rows in [_care,_active,_recipes]:
   var gone := SheetControls.label(ItemText.t("station_gone"))
   gone.theme_type_variation="DuskLabel"
   rows.add_child(gone)
  _tabs.current_tab=0
 else:
  _render_care(instance)
  _render_jobs()
  _render_recipes()
  if _tabs.current_tab==1 and _progress.is_empty():_tabs.current_tab=2 if _recipes.get_meta("has_recipes",false) else 0
 _feedback.text=ItemText.missing(_session,_text,_last_result) if _last_result and not _last_result.ok else ""
 _active_feedback=SheetControls.label(_feedback.text)
 _active_feedback.theme_type_variation="DuskLabel"
 _active_feedback.add_theme_color_override("font_color",CozyTheme.AMBER)
 _active.add_child(_active_feedback)
 _active.move_child(_active_feedback,0)
 _sync_surface()
 for i in range(_scrolls.size()):_scrolls[i].get_v_scroll_bar().set_deferred("value",offsets[i])
 _update_progress()
 _restore_focus(focus_key)
func _render_care(instance: Dictionary) -> void:
 var definition := _session.items.definition(StringName(instance.definition_id))
 if definition.get("surface",false):
  var slot := StringName(str(_instance_id)+":top")
  if not _session.inventory.held_id().is_empty():_care.add_child(_action(_text.text("surface_put"),"surface_put",func():_session.hygiene.interrupt_clean();_apply(_session.inventory.put_down(slot))))
  elif not _session.items.items_in(slot).is_empty():_care.add_child(_action(_text.text("surface_take"),"surface_take",func():_session.hygiene.interrupt_clean();_apply(_session.inventory.pick_up(slot))))
 var hygiene := _session.hygiene.state(_host_id)
 if not hygiene.is_empty():
  var card := SheetControls.card(_care)
  _cleanliness=SheetControls.label();SheetControls.title(_cleanliness);card.add_child(_cleanliness)
  _clean_progress=SheetControls.label();SheetControls.muted(_clean_progress);card.add_child(_clean_progress)
  var actions := SheetControls.columns(card,540)
  _clean_button=_action(_text.text("clean_item"),"clean",func():_apply(_session.hygiene.begin_clean(_host_id)));SheetControls.primary(_clean_button);actions.add_child(_clean_button)
  _stop_button=_action(_text.text("clean_stop"),"stop_clean",func():_session.hygiene.interrupt_clean());actions.add_child(_stop_button)
 if _care.get_child_count()==0:
  var care_empty := SheetControls.label(ItemText.t("care_empty"))
  care_empty.theme_type_variation="DuskMuted"
  _care.add_child(care_empty)
func _render_jobs() -> void:
 for job in _session.workflow.jobs_at(_instance_id):
  var step: Dictionary=job.definition.steps[int(job.step_index)]
  var card := SheetControls.card(_active)
  card.get_parent().theme_type_variation="ActiveJobTray"
  var split := HBoxContainer.new()
  split.theme_type_variation="BannerRow"
  card.add_child(split)
  var summary := VBoxContainer.new();summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL;summary.add_theme_constant_override("separation",4);split.add_child(summary)
  var commands := VBoxContainer.new();commands.size_flags_horizontal=Control.SIZE_EXPAND_FILL;commands.add_theme_constant_override("separation",4);split.add_child(commands)
  var heading := SheetControls.label(ItemText.recipe(str(job.recipe_id),str(job.definition.label)));heading.theme_type_variation="DuskMuted";summary.add_child(heading)
  var stage := SheetControls.label("%s / %s  ·  %s" % [int(job.step_index)+1,job.definition.steps.size(),ItemText.step(str(job.recipe_id),step)])
  stage.text_direction=Control.TEXT_DIRECTION_AUTO
  stage.theme_type_variation="DuskHeading"
  stage.add_theme_font_size_override("font_size",15)
  stage.add_theme_color_override("font_color",CozyTheme.NILE_LIGHT);summary.add_child(stage)
  if job.has("cookware_id"):
   var pan := _session.items.get_item(StringName(job.cookware_id))
   var utensil := SheetControls.label(ItemText.t("required_cookware",{"item":ItemText.instance(_session,pan)}));utensil.theme_type_variation="DuskMuted";summary.add_child(utensil)
  var meter := ProgressBar.new();meter.theme_type_variation="CookingProgress";meter.show_percentage=false;meter.custom_minimum_size.y=12;meter.mouse_filter=Control.MOUSE_FILTER_IGNORE;summary.add_child(meter)
  var progress := SheetControls.label();progress.theme_type_variation="DuskLabel";summary.add_child(progress)
  var track := _step_track(summary,job)
  if job.recipe_id=="tea":track.hide()
  var ready_badge := UiText.label(UiText.localized("cooking.ready_badge",{},"جاهز للتقديم" if (LocaleService.current == null or LocaleService.current.rtl()) else "Ready"))
  ready_badge.theme_type_variation="MintBadge"
  ready_badge.autowrap_mode=TextServer.AUTOWRAP_OFF
  ready_badge.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
  ready_badge.hide()
  summary.add_child(ready_badge)
  var presentation: Dictionary={"job_id":str(job.id),"step_id":str(step.id),"label":progress,"meter":meter,
   "heading":heading,"stage":stage,"summary":summary,"track":track,"ready_badge":ready_badge,"recipe_name":heading.text,
   "step_text":ItemText.step(str(job.recipe_id),step),"step_number":int(job.step_index)+1,"step_count":job.definition.steps.size()}
  _progress.append(presentation)
  if step.kind=="cold_wait":
   var cw := SheetControls.label(ItemText.t("cold_wait"));cw.theme_type_variation="DuskMuted";summary.add_child(cw)
  var id := StringName(str(job.id));var action := StringName(str(step.action))
  var pot_workbench: bool=job.recipe_id=="ful"
  var fry_workbench: bool=RecipeProcesses.supports(job.definition) and job.definition.get("method")=="fry"
  var oven_workbench: bool=RecipeProcesses.supports(job.definition) and step.capability=="bake" and step.kind in ["prepare","passive_heat","batch_hold"]
  var interactive_serving: bool=not PanPreparation.spec(job.definition).is_empty() and step.kind=="batch_hold"
  if not interactive_serving and (step.kind=="batch_hold" or not job.definition.has("vessel_definition") and int(job.step_index)==job.definition.steps.size()-1):_serving_controls(commands,job)
  if job.recipe_id in ["shawarma_batch","shawarma_assemble"]:
   var workspace:=ShawarmaWorkspace.new();card.add_child(workspace);card.move_child(workspace,0)
   workspace.configure(_session,job,_instance_id,func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))),_apply)
   if workspace._art is CookingFeedbackSurface:workspace._art.feedback_started.connect(cooking_feedback.emit)
   presentation["shawarma_workspace"]=workspace
  elif fry_workbench or oven_workbench:
   var workspace: HeatedBatchWorkspace=FryerWorkspace.new() if fry_workbench else HeatedBatchWorkspace.new()
   card.add_child(workspace);card.move_child(workspace,0)
   var command:=func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{})))
   var change_heat:=func(heat):_apply(_session.workflow.act(id,StringName("heat:"+heat)))
   if fry_workbench:(workspace as FryerWorkspace).configure(_session,job,_instance_id,command,change_heat)
   else:workspace.configure_batch(_session,job,_instance_id,command,change_heat,preload("res://game/ui/oven_workspace_art.gd"),"oven","OvenWorkspace")
   if workspace._art is CookingFeedbackSurface:workspace._art.feedback_started.connect(cooking_feedback.emit)
   presentation["fryer_workspace" if fry_workbench else "oven_workspace"]=workspace
   if step.kind=="batch_hold":
    var serve:=_action(ItemText.step(str(job.recipe_id),step),str(id)+":advance",workspace._trigger)
    SheetControls.primary(serve);commands.add_child(serve);workspace.bind_serve(serve)
  elif pot_workbench:
   var workspace:=PotWorkspace.new();card.add_child(workspace);card.move_child(workspace,0)
   workspace.configure(_session,job,_instance_id,func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))),func(heat):_apply(_session.workflow.act(id,StringName("heat:"+heat))))
   if workspace._art is CookingFeedbackSurface:workspace._art.feedback_started.connect(cooking_feedback.emit)
   presentation["pot_workspace"]=workspace
  elif job.recipe_id=="tea":
   var workspace := TeaWorkspace.new();card.add_child(workspace)
   workspace.cooking_feedback.connect(cooking_feedback.emit)
   workspace.configure_active(_session,job,func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))))
   presentation["tea_workspace"]=workspace
  elif step.kind=="prepare" and not ChoppingPreparation.targets(job.definition).is_empty():
   var workspace := ChoppingWorkspace.new();card.add_child(workspace);card.move_child(workspace,0);workspace.configure(_session,job)
   workspace.cooking_feedback.connect(cooking_feedback.emit)
   presentation["chopping_workspace"]=workspace
   var advance := _action(ItemText.step(str(job.recipe_id),step),str(id)+":advance",func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))))
   if PanPreparation.spec(job.definition).is_empty():SheetControls.primary(advance);commands.add_child(advance)
   else:advance.free()
  elif step.kind!="passive_heat" and not interactive_serving:
   var advance := _action(ItemText.step(str(job.recipe_id),step),str(id)+":advance",func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))))
   SheetControls.primary(advance);commands.add_child(advance)
  if pot_workbench and step.kind=="batch_hold":
   var serve:=_action(ItemText.step(str(job.recipe_id),step),str(id)+":advance",func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))))
   SheetControls.primary(serve);commands.add_child(serve)
   serve.disabled=not _session.workflow.progress_view(id).sellable
   presentation["pot_serve"]=serve
  if not PanPreparation.spec(job.definition).is_empty():
   var pan_workspace:=PanWorkspace.new();card.add_child(pan_workspace)
   pan_workspace.cooking_feedback.connect(cooking_feedback.emit)
   pan_workspace.addition_rejected.connect(_apply)
   # Natural Prep Flow: ChoppingBoard -> PanWorkspace -> compact controls below (never Cancel in between!).
   var insert_idx := 1 if (step.kind=="prepare" and presentation.has("chopping_workspace")) else 0
   card.move_child(pan_workspace,insert_idx)
   pan_workspace.configure(_session,job,func():_apply(_session.workflow.act(id,action,_serving_options.get(str(id),{}))),func(heat):_apply(_session.workflow.act(id,StringName("heat:"+heat))))
   presentation["pan_workspace"]=pan_workspace
  if interactive_serving:
   var assembly:=ServingWorkspace.new();card.add_child(assembly);card.move_child(assembly,0)
   assembly.configure(_session,job,_assembly_drafts.get(str(id),{}),func(draft):_assembly_drafts[str(id)]=draft,func(options):
    var result:=_session.workflow.act(id,action,options)
    if result.ok:_assembly_drafts.erase(str(id))
    _apply(result))
   if assembly._art is CookingFeedbackSurface:assembly._art.feedback_started.connect(cooking_feedback.emit)
   presentation["serving_workspace"]=assembly
  if step.kind=="soak" and not pot_workbench:
   var soak_lbl := SheetControls.label(ItemText.t("soak_hint"));soak_lbl.theme_type_variation="DuskMuted";summary.add_child(soak_lbl)
  if RecipeProcesses.supports(job.definition):
   var method_lbl := SheetControls.label(ItemText.t("method",{"method":UiText.localized("cooking.method."+str(job.definition.method),{},str(job.definition.method))}))
   method_lbl.theme_type_variation="DuskMuted"
   summary.add_child(method_lbl)
   if step.kind in ["passive_heat","batch_hold"] and PanPreparation.spec(job.definition).is_empty() and not pot_workbench and not fry_workbench and not oven_workbench:
    var flame_icons := {"off":"flame_off","low":"flame_low","medium":"flame_med","high":"flame_high"}
    for heat in RecipeProcesses.HEATS:
     var heat_id: String=heat
     var heat_button := _action(UiText.localized("cooking.heat."+heat_id,{},heat_id),str(id)+":heat:"+heat_id,func():
      var prev_h := str(_session.workflow.progress_view(id).get("heat","off"))
      if prev_h=="off" and heat_id!="off":
       cooking_feedback.emit("gas_ignite");Haptics.light()
      _apply(_session.workflow.act(id,StringName("heat:"+heat_id))))
     heat_button.theme_type_variation="StationTabActive" if job.heat==heat_id else "StationTabIdle"
     heat_button.icon=CozyTheme.icon_texture(str(flame_icons.get(heat_id,"flame_off")))
     heat_button.expand_icon=true;heat_button.add_theme_constant_override("icon_max_width",18)
     heat_button.disabled=job.heat==heat_id;commands.add_child(heat_button)
  if step.kind=="batch_heat" and job.recipe_id!="shawarma_batch":commands.add_child(_action(_text.text("recipe_stop_heat"),str(id)+":stop_heat",func():_apply(_session.workflow.act(id,&"stop_heat"))))
  if job.recipe_id!="tea":
   var cancel_hint := SheetControls.label(ItemText.t("cancel_hint"));cancel_hint.theme_type_variation="DuskMuted";summary.add_child(cancel_hint)
  var cancel := _action(_text.text("recipe_cancel"),str(id)+":cancel",func():
   var result:=_session.workflow.act(id,&"cancel")
   if result.ok:_assembly_drafts.erase(str(id))
   _apply(result))
  SheetControls.danger(cancel);commands.add_child(cancel)
  # Preserve all real serving/heat/advance/cancel controls, with a stable
  # selected control key across workflow refreshes instead of a second job state.
  var actions: Array[Control]=[]
  for child in commands.get_children():
   if child is Control:actions.append(child)
  var pager := OverlayActionPager.new();commands.add_child(pager)
  pager.configure(actions)
  _action_pagers.append(pager)
  presentation["pager"]=pager
  var page_key := str(job.id)
  var saved := str(_action_pages.get(page_key,""))
  for index in range(actions.size()):
   if str(actions[index].get_meta("recipe_focus",""))==saved:pager.select(index);break
  pager.page_changed.connect(func(index):
   _action_pages[page_key]=str(actions[index].get_meta("recipe_focus",""))
   _fit_job_summaries())
 if _progress.is_empty():
  var empty_act := SheetControls.label(ItemText.t("active_empty"))
  empty_act.theme_type_variation="DuskMuted"
  _active.add_child(empty_act)
func _step_track(parent: VBoxContainer,job: Dictionary) -> HFlowContainer:
 # Steps come directly from the current job definition; no parallel progress state.
 var track := HFlowContainer.new()
 track.name="RecipeStepTrack"
 track.add_theme_constant_override("h_separation",4)
 track.add_theme_constant_override("v_separation",4)
 parent.add_child(track)
 var current := int(job.step_index)
 for index in range(job.definition.steps.size()):
  var step: Dictionary=job.definition.steps[index]
  var marker := UiText.label(str(index+1))
  marker.theme_type_variation="RecipeStepDone" if index<current else "RecipeStepNow" if index==current else "RecipeStepLater"
  marker.custom_minimum_size=Vector2(42,28)
  marker.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  marker.set_meta("centered",true)
  marker.tooltip_text=ItemText.step(str(job.recipe_id),step)
  marker.mouse_filter=Control.MOUSE_FILTER_STOP
  track.add_child(marker)
 return track

func _render_recipes() -> void:
 var station_sizes: Dictionary=_batch_drafts.get(str(_instance_id),{})
 var available := _session.workflow.available_recipes(_session.location_id,_instance_id,_selected_ingredients,station_sizes)
 var can_prepare:=_session.equipment.is_usable(_instance_id,_session.location_id,&"prep_surface") and not LiverPreparation.profile(_session.items._definitions).is_empty()
 var can_reheat:=_session.inventory.reheat_usable(_instance_id) and _render_reheat()
 _recipes.set_meta("has_recipes",not available.is_empty() or can_prepare or can_reheat)
 if can_prepare:_render_marination()
 # A station has one physical cookware slot, rendered as an interactive stovetop stage.
 var required: Array[String]=[]
 for recipe in available:
  var utensil:=str(recipe.definition.get("cookware_definition",""))
  if not utensil.is_empty() and not utensil in required:required.append(utensil)
 var mounted_item := CookwareBinding.mounted(_session.items,_instance_id)
 var mounted_def := str(mounted_item.get("definition_id",""))
 if not required.is_empty():
  var stage := StovetopStage.new()
  stage.cooking_feedback.connect(cooking_feedback.emit)
  _recipes.add_child(stage)
  stage.configure(_session,_instance_id,_session.location_id,required,_apply)
 var muted_recipes: Array[Dictionary] = []
 for recipe in available:
  var definition: Dictionary=recipe.definition
  var needs_utensil := str(definition.get("cookware_definition",""))
  if not required.is_empty() and not needs_utensil.is_empty() and needs_utensil != mounted_def:
   muted_recipes.append(recipe)
   continue
  var card := SheetControls.card(_recipes)
  card.get_parent().theme_type_variation="RecipePaper"
  var tea_ready: bool=definition.has("measurement_workspace") and (not definition.has("cookware_definition") or mounted_def==definition.cookware_definition)
  if tea_ready:_recipes.set_meta("has_tea_workspace",true)
  else:
   var heading := SheetControls.label(ItemText.recipe(str(recipe.id),str(definition.label)));SheetControls.title(heading);card.add_child(heading)
   if definition.has("batch_sizes"):_batch_picker(card,definition,str(recipe.id))
   _ingredient_strip(card,definition)
   var equipment := SheetControls.label(ItemText.equipment(definition));SheetControls.muted(equipment);card.add_child(equipment)
  if definition.has("cookware_definition"):
   var badge := PanelContainer.new()
   badge.theme_type_variation = "MasteryBadge"
   badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
   var brow := HBoxContainer.new();brow.add_theme_constant_override("separation",4);badge.add_child(brow)
   brow.add_child(CozyTheme.pixel_icon("check",16.0))
   var rtl := LocaleService.current == null or LocaleService.current.rtl()
   brow.add_child(SheetControls.badge_label(("جاهز على العين: " if rtl else "Ready on burner: ") + ItemText.definition(_session,str(definition.cookware_definition)), 13))
   card.add_child(badge)
  if not recipe.available and not definition.has("measurement_workspace"):
   var reason := ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,recipe.missing,recipe.details)
   card.add_child(SheetControls.label(_text.text("recipe_missing",{"reason":ItemText.missing(_session,_text,reason)})))
  var id := StringName(str(recipe.id))
  for input in definition.inputs:
   var input_id: String=str(input.definition_id)
   var options := _session.workflow.grade_options(StringName(input_id),_session.location_id,str(input.get("preparation","")))
   var selected := str(_selected_ingredients.get(str(id),{}).get(input_id,""))
   if options.size()<2 and selected.is_empty():continue
   var row := SheetControls.columns(card,620)
   row.add_child(SheetControls.label(ItemText.definition(_session,input_id)))
   var picker := OptionButton.new();picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;picker.fit_to_longest_item=false;picker.clip_text=true;picker.custom_minimum_size.y=46;picker.set_meta("recipe_focus",str(id)+":grade:"+input_id);row.add_child(picker)
   picker.add_item(ItemText.t("oldest_grade"));picker.set_item_metadata(0,"")
   for grade in options:
    picker.add_item(UiText.localized("ingredient.grade."+grade,{},grade));picker.set_item_metadata(picker.item_count-1,grade)
   if not selected.is_empty() and not selected in options:
    picker.add_item(UiText.localized("ingredient.grade."+selected,{},selected)+" · "+ItemText.t("grade_empty"));picker.set_item_metadata(picker.item_count-1,selected);picker.set_item_disabled(picker.item_count-1,true)
   for index in range(picker.item_count):
    if picker.get_item_metadata(index)==selected:picker.select(index)
   picker.item_selected.connect(func(index):
    var picks: Dictionary=_selected_ingredients.get(str(id),{}).duplicate(true)
    var grade := str(picker.get_item_metadata(index))
    if grade.is_empty():picks.erase(input_id)
    else:picks[input_id]=grade
    _selected_ingredients[str(id)]=picks;_dirty=true)
  if definition.has("measurement_workspace"):
   if not tea_ready:continue
   var station := str(_instance_id)
   var workspace := TeaWorkspace.new();card.add_child(workspace)
   workspace.cooking_feedback.connect(cooking_feedback.emit)
   workspace.configure_draft(_session,station,definition,_tea_drafts.get(station,{"tea":0,"sugar":0}),func(doses):_tea_drafts[station]=doses,func(doses,personal):
    var result := _session.workflow.start(id,_session.location_id,PackedStringArray([station]),personal,_selected_ingredients.get(str(id),{}),doses)
    if result.ok:_tea_drafts.erase(station)
    _apply(result))
   continue
  var actions := SheetControls.columns(card,720)
  var start := _action(_text.text("recipe_start"),str(id)+":start",func():_apply(_session.workflow.start(id,_session.location_id,PackedStringArray([str(_instance_id)]),false,_selected_ingredients.get(str(id),{}),{},int(station_sizes.get(str(id),0)))))
  SheetControls.primary(start)
  start.disabled=not recipe.available;actions.add_child(start)
  var personal := _action(_text.text("self_cooking"),str(id)+":personal",func():_apply(_session.workflow.start(id,_session.location_id,PackedStringArray([str(_instance_id)]),true,_selected_ingredients.get(str(id),{}),{},int(station_sizes.get(str(id),0)))))
  personal.disabled=not recipe.available;actions.add_child(personal)
 if not muted_recipes.is_empty():
  var rtl := LocaleService.current == null or LocaleService.current.rtl()
  var hint_tray := PanelContainer.new();hint_tray.theme_type_variation="Inset";_recipes.add_child(hint_tray)
  var hint_col := VBoxContainer.new();hint_col.add_theme_constant_override("separation",4);hint_tray.add_child(hint_col)
  var hint_title := SheetControls.label("وصفات تحتاج أداة أخرى على العين:" if rtl else "Other recipes (swap cookware on burner):")
  hint_title.add_theme_font_size_override("font_size",12);SheetControls.muted(hint_title);hint_col.add_child(hint_title)
  var hint_flow := HFlowContainer.new();hint_flow.add_theme_constant_override("h_separation",8);hint_flow.add_theme_constant_override("v_separation",6);hint_col.add_child(hint_flow)
  for recipe in muted_recipes:
   var def: Dictionary = recipe.definition
   var chip := PanelContainer.new();chip.theme_type_variation="ItemSlot";hint_flow.add_child(chip)
   var crow := HBoxContainer.new();crow.add_theme_constant_override("separation",6);chip.add_child(crow)
   var ug := ItemGlyph.new();var uid := str(def.get("cookware_definition",""))
   ug.configure(_session.items.definition(StringName(uid)),uid);ug.custom_minimum_size=Vector2(30,30);crow.add_child(ug)
   var cl := Label.new();cl.text=ItemText.recipe(str(recipe.id),str(def.label))+" · "+ItemText.definition(_session,uid)
   cl.add_theme_font_size_override("font_size",12);cl.add_theme_color_override("font_color",CozyTheme.DUSK_MUTED);crow.add_child(cl)
 if available.is_empty() and not can_prepare and not can_reheat:
  var rec_empty := SheetControls.label(ItemText.t("recipes_empty"))
  rec_empty.theme_type_variation="DuskMuted"
  _recipes.add_child(rec_empty)
func _render_reheat() -> bool:
 var placed:=_session.inventory.reheat_at(_instance_id)
 var held:=_session.items.get_item(_session.inventory.held_id())
 _reheat_taking=not placed.is_empty()
 var item:=placed if _reheat_taking else held
 var station:=_instance_id
 var mode:=_session.inventory.reheat_mode(station)
 if item.get("kind")!="prepared" or not PreparedTemperature.eligible(item.attributes,_session.items.food_definitions):
  if mode!="microwave":return false
  var empty_card:=SheetControls.card(_recipes)
  var empty_title:=SheetControls.label(UiText.localized("reheat.title"));SheetControls.title(empty_title);empty_card.add_child(empty_title)
  empty_card.add_child(SheetControls.label(UiText.localized("ui.error.reheat_incompatible")))
  return true
 var id:=StringName(item.id)
 _reheat_item_id=id
 var card:=SheetControls.card(_recipes)
 card.get_parent().theme_type_variation="RecipePaper"
 var title:=SheetControls.label(UiText.localized("reheat.title"));SheetControls.title(title);card.add_child(title)
 card.add_child(SheetControls.label(ItemText.instance(_session,item)))
 _reheat_label=SheetControls.label();card.add_child(_reheat_label)
 if _reheat_taking:
  _reheat_meter=ProgressBar.new();_reheat_meter.show_percentage=false;_reheat_meter.custom_minimum_size.y=12;_reheat_meter.max_value=PreparedTemperature.duration(mode);card.add_child(_reheat_meter)
  _reheat_button=_action(UiText.localized("reheat.microwave_take" if mode=="microwave" else "reheat.take"),"reheat:take",func():_apply(_session.inventory.take_reheated(station,id)))
 else:
  _reheat_button=_action(UiText.localized("reheat.microwave_start" if mode=="microwave" else "reheat.start"),"reheat:start",func():_apply(_session.inventory.reheat_held(station,id)))
 SheetControls.primary(_reheat_button);card.add_child(_reheat_button)
 _update_reheat()
 return true
func _update_reheat() -> void:
 if not is_instance_valid(_reheat_label) or not is_instance_valid(_reheat_button):return
 var item:=_session.items.get_item(_reheat_item_id)
 if item.is_empty():_dirty=true;return
 var now:=_session.clock.world_minutes
 var attrs: Dictionary=item.attributes
 var line:=ItemText.freshness(_session,attrs)
 var mode:=_session.inventory.reheat_mode(_instance_id)
 var duration:=PreparedTemperature.duration(mode)
 if _reheat_taking:
  var remaining:=maxf(0,duration-(now-float(attrs.temperature.at)))
  if is_instance_valid(_reheat_meter):_reheat_meter.value=duration-remaining
  line+="\n"+UiText.localized("reheat.heating",{"minutes":"%.1f" % remaining}) if remaining>0 else "\n"+UiText.localized("reheat.microwave_finished" if mode=="microwave" else "reheat.finished")
  _reheat_button.disabled=not _session.inventory.held_id().is_empty() or not _session.inventory._reheat_reachable(_instance_id)
  if remaining<=0 and not _reheat_button.disabled:
   UiJuice.pulse_ready_badge(_reheat_button)
   var rk := "reheat:" + str(_reheat_item_id)
   if not _ready_notified_jobs.has(rk):
    _ready_notified_jobs[rk] = true
    cooking_feedback.emit("oven_bell_ding")
  else:
   UiJuice.stop_ready_badge(_reheat_button)
 else:
  var allowed:=_session.inventory.can_reheat(_instance_id,_reheat_item_id)
  _reheat_button.disabled=not allowed.ok
  line+="\n"+UiText.localized("reheat.hint",{"minutes":int(duration)}) if allowed.ok else "\n"+_text.outcome(allowed)
 _reheat_label.text=line
func _render_marination() -> void:
 var card:=SheetControls.card(_recipes)
 var title:=SheetControls.label(UiText.localized("marination.title"));SheetControls.title(title);card.add_child(title)
 var profile:=LiverPreparation.profile(_session.items._definitions)
 card.add_child(SheetControls.label(UiText.localized("marination.hint",{"minutes":int(profile.cold_minutes)})))
 var reserved:=_session.items.reserved_quantities()
 var found:=false
 var lots:=_session.items.material_instances(&"kebda_portion")
 lots.sort_custom(func(a,b):return not LiverPreparation.marker(a).is_empty() and LiverPreparation.marker(b).is_empty())
 for item in lots:
  var container:=_session.items.get_container(StringName(item.container_id))
  if container.get("location_id")!=str(_session.location_id) or container.get("kind")!="cold" or not _session.items.raw_usable(item):continue
  found=true
  var detail:=SheetControls.label(ItemText.t("quantity",{"name":ItemText.instance(_session,item),"quantity":ItemText.quantity(_session,item.definition_id,item.quantity)}));card.add_child(detail)
  if not LiverPreparation.marker(item).is_empty():
   var status:=SheetControls.label(ItemText.marination_status(_session,item));status.set_meta("marination_status",item.id);card.add_child(status)
   continue
  var row:=SheetControls.columns(card,460)
  for quantity in profile.amounts:
   var amount:=int(quantity)
   var item_id:=StringName(item.id)
   var button:=_action(UiText.localized("marination.prepare",{"amount":ItemText.quantity(_session,item.definition_id,amount),"seasoning":int(profile.amounts[quantity])}),"marinate:"+str(item_id)+":"+quantity,func():_apply(_session.inventory.marinate_liver(_instance_id,item_id,amount)))
   button.disabled=int(item.quantity)<amount or int(reserved.get(item.id,0))>0 or not _session.inventory._usable_storage(container,_session.location_id,"cold") or _session.equipment.is_busy(_instance_id)
   row.add_child(button)
 if not found:card.add_child(SheetControls.label(UiText.localized("marination.no_liver")))

func _batch_picker(card: VBoxContainer, definition: Dictionary, recipe_id: String) -> void:
 var station := str(_instance_id)
 var row := SheetControls.columns(card,620)
 row.add_child(SheetControls.label(UiText.localized("cooking.batch_size")))
 var picker := OptionButton.new();picker.name="BatchSizePicker";picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;picker.fit_to_longest_item=false;picker.clip_text=true;picker.custom_minimum_size.y=46
 picker.set_meta("recipe_focus",recipe_id+":batch_size");row.add_child(picker)
 for count in BatchSizing.sizes(definition):
  var durations: Dictionary=definition.batch_process[str(count)].durations
  var minutes:=0.0
  for step in definition.steps:
   if step.kind=="passive_heat":minutes=float(durations[step.id]);break
  picker.add_item(UiText.localized("cooking.batch_count_time",{"count":count,"minutes":str(minutes)}));picker.set_item_metadata(picker.item_count-1,count)
  if count==int(definition.portions):picker.select(picker.item_count-1)
 picker.item_selected.connect(func(index):
  var picks: Dictionary=_batch_drafts.get(station,{}).duplicate(true)
  picks[recipe_id]=int(picker.get_item_metadata(index));_batch_drafts[station]=picks;_dirty=true)

func _render_cookware(card: VBoxContainer, required: Array[String]) -> void:
 var stage := StovetopStage.new()
 stage.cooking_feedback.connect(cooking_feedback.emit)
 card.add_child(stage)
 stage.configure(_session,_instance_id,_session.location_id,required,_apply)

func _cookware_drag_button(label: String,key: String,item: Dictionary,station: StringName,location: StringName) -> CookingDragButton:
 var source := CookingDragButton.new()
 source.text=label;source.set_meta("recipe_focus",key)
 source.payload={"kind":"cookware","item_id":item.id,"definition_id":item.definition_id,"from_container":item.container_id,"station_id":str(station),"location_id":str(location)}
 source.preview_definition=_session.items.definition(StringName(item.definition_id))
 return source

func _matches_cookware_drag(data: Dictionary,item: Dictionary,station: StringName,location: StringName) -> bool:
 if data.get("kind")!="cookware" or data.get("item_id")!=item.id or data.get("definition_id")!=item.definition_id or data.get("station_id")!=str(station) or data.get("location_id")!=str(location) or data.get("from_container")!=item.container_id:return false
 # Reject stale payloads. The authoritative command checks reach, busy state and ownership again.
 return _session.items.get_item(StringName(item.id)).get("container_id")==item.container_id

func _ingredient_strip(parent: VBoxContainer,definition: Dictionary) -> void:
 var strip := HFlowContainer.new()
 strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 strip.add_theme_constant_override("h_separation",8)
 strip.add_theme_constant_override("v_separation",6)
 parent.add_child(strip)
 for input in definition.inputs:
  var input_id := str(input.definition_id)
  var slot := PanelContainer.new()
  slot.theme_type_variation="ItemSlot"
  slot.custom_minimum_size.x=126
  strip.add_child(slot)
  var column := VBoxContainer.new()
  column.add_theme_constant_override("separation",2)
  slot.add_child(column)
  var glyph := ItemGlyph.new()
  glyph.configure(_session.items.definition(StringName(input_id)),input_id)
  glyph.custom_minimum_size=Vector2(56,56)
  glyph.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
  column.add_child(glyph)
  var quantity := SheetControls.label(ItemText.t("quantity",{"name":ItemText.requirement_name(_session,input),"quantity":ItemText.quantity(_session,input_id,input.quantity)}))
  quantity.theme_type_variation="DuskLabel"
  quantity.add_theme_font_size_override("font_size",12)
  quantity.custom_minimum_size.x=100
  quantity.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  quantity.set_meta("centered",true)
  column.add_child(quantity)

func _apply(result: ActionResult) -> void:
 _last_result=result;_dirty=true
 action_feedback.emit(result)
 if result.ok:
  _action_pages.clear()
  if result.details.has("job_id"):_tabs.current_tab=1
 else:
  var fb: Control = _active_feedback if (_gameplay_mode and is_instance_valid(_active_feedback)) else _feedback
  if is_instance_valid(fb):
   UiJuice.pulse_denied(fb)
func _process(delta: float) -> void:
 if not visible:return
 # Only rebuild the recipe list at an actual expiry, never mid-gesture.
 if _tabs.current_tab==2 and _session.clock.world_minutes>=_next_raw_expiry:_dirty=true
 if _dirty:_refresh()
 _elapsed+=delta
 if _elapsed>=0.2:_elapsed=0;_update_progress()
func _update_progress() -> void:
 _update_reheat()
 for entry in _progress:
  var value := _session.workflow.progress_view(StringName(entry.job_id))
  if value.is_empty() or value.step_id!=entry.step_id:_dirty=true;continue
  entry.meter.visible=float(value.duration)>0
  entry.meter.max_value=maxf(0.001,float(value.duration))
  entry.meter.value=minf(float(value.elapsed),float(value.duration))
  var line := _text.text("recipe_progress",{"elapsed":"%.1f" % float(value.elapsed),"duration":value.duration})
  if value.kind in ["batch_heat","batch_hold"]:
   line+=" · "+_text.text("recipe_portions",{"count":value.portions})
   if not value.heat_on:line+="\n"+ItemText.t("heat_off")
   if value.slicing:line+="\n"+_text.outcome(ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"slice_in_progress"))
  if not str(value.get("freshness_stage","")).is_empty():line+=" · "+UiText.localized("freshness."+str(value.freshness_stage),{},str(value.freshness_stage))
  entry.label.text=line
  var job_key := str(entry.job_id)
  var is_ready: bool = (value.kind == "batch_hold" and bool(value.get("sellable", true)) and int(value.get("portions", 0)) > 0) or (float(value.duration) > 0.0 and float(value.elapsed) >= float(value.duration))
  if entry.has("ready_badge") and is_instance_valid(entry.ready_badge):
   var badge: Label = entry.ready_badge
   var show_ready := is_ready and not bool(get_meta("gameplay_overlay", false))
   badge.visible = show_ready
   if show_ready:
    UiJuice.pulse_ready_badge(badge)
   else:
    UiJuice.stop_ready_badge(badge)
  if is_ready and entry.has("oven_workspace") and not _ready_notified_jobs.has(job_key):
   _ready_notified_jobs[job_key] = true
   cooking_feedback.emit("oven_bell_ding")
  var holding_state: Dictionary = value.get("holding", {})
  var burning := bool(holding_state.get("burnt", false)) or bool(holding_state.get("dry", false)) or bool(value.get("roast_burnt", false)) or float(value.get("roast_overdone", 0.0)) > 0.0
  if burning and not _warned_jobs.has(job_key):
   _warned_jobs[job_key] = true
   cooking_feedback.emit("burn_warning")
   Haptics.denied()
  elif not burning and _warned_jobs.has(job_key):
   _warned_jobs.erase(job_key)
  if entry.has("tea_workspace") and is_instance_valid(entry.tea_workspace):entry.tea_workspace.update_active(value)
  if entry.has("chopping_workspace") and is_instance_valid(entry.chopping_workspace):entry.chopping_workspace.update_active(value)
  if entry.has("pan_workspace") and is_instance_valid(entry.pan_workspace):entry.pan_workspace.update_active(value)
  if entry.has("serving_workspace") and is_instance_valid(entry.serving_workspace):entry.serving_workspace.update_active(value)
  if entry.has("pot_workspace") and is_instance_valid(entry.pot_workspace):entry.pot_workspace.update_active(value)
  if entry.has("pot_serve") and is_instance_valid(entry.pot_serve):entry.pot_serve.disabled=not value.sellable
  if entry.has("shawarma_workspace") and is_instance_valid(entry.shawarma_workspace):entry.shawarma_workspace.update_active(value)
  if entry.has("fryer_workspace") and is_instance_valid(entry.fryer_workspace):entry.fryer_workspace.update_active(value)
  if entry.has("oven_workspace") and is_instance_valid(entry.oven_workspace):entry.oven_workspace.update_active(value)
 if is_instance_valid(_cleanliness):
  var state := _session.hygiene.state(_host_id)
  _cleanliness.text=ItemText.hygiene(_hygiene_data,state)
  var cleaning := _session.hygiene.is_cleaning(_host_id)
  _clean_button.disabled=cleaning or float(state.get("cleanliness",100))>=100
  _stop_button.visible=cleaning
  _clean_progress.visible=cleaning
  if cleaning:
   var progress: Dictionary=state.get("cleaning",{})
   _clean_progress.text=ItemText.t("cleaning",{"minutes":"%.1f" % maxf(0,float(progress.get("required_minutes",0))-float(progress.get("completed_minutes",0)))})

func _serving_controls(card: VBoxContainer, job: Dictionary) -> void:
 var food := str(job.definition.output.food_id)
 var options: Dictionary=_serving_options.get(str(job.id),{"variant_id":_session.menu.default_variant(food),"additions":[]})
 var variants := _session.menu.variants(food)
 var picker := OptionButton.new();picker.fit_to_longest_item=false;picker.clip_text=true;picker.custom_minimum_size.y=46;picker.set_meta("recipe_focus",str(job.id)+":serving");card.add_child(picker)
 for id in variants:
  picker.add_item(UiText.localized("serving."+id.get_slice("/",1),{},id.get_slice("/",1))+" · "+UiText.localized("serving."+id.get_slice("/",2),{},id.get_slice("/",2)))
  if id==str(options.variant_id):picker.select(picker.item_count-1)
 picker.item_selected.connect(func(index):options.variant_id=variants[index];_serving_options[str(job.id)]=options.duplicate(true))
 for addition in _session.menu._data.foods[food].additions:
  var id: String=str(addition)
  var toggle := CheckBox.new();toggle.text=UiText.localized("addition."+id,{},id);toggle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;toggle.custom_minimum_size.y=46;toggle.set_meta("recipe_focus",str(job.id)+":addition:"+id);toggle.button_pressed=id in options.additions;card.add_child(toggle)
  toggle.toggled.connect(func(enabled):
   if enabled and not id in options.additions:options.additions.append(id)
   elif not enabled:options.additions.erase(id)
   _serving_options[str(job.id)]=options.duplicate(true))
func _action(value: String, key: String, action: Callable) -> Button:
 var button := SheetControls.button(value,action);button.set_meta("recipe_focus",key);button.custom_minimum_size=Vector2(0,46);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 return button
func _focused_key() -> String:
 var focused := get_viewport().gui_get_focus_owner()
 return str(focused.get_meta("recipe_focus","")) if focused!=null and is_ancestor_of(focused) else ""
func _restore_focus(key: String) -> void:
 if key.is_empty():return
 for control in _tabs.find_children("*","BaseButton",true,false):
  if str(control.get_meta("recipe_focus",""))==key and not control.disabled:
   control.call_deferred("grab_focus");return
