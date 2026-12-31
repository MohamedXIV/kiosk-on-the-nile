class_name Main
extends Node2D
const Candidate3D = preload("res://game/world/three_d/compact_runtime_layout_3d.gd")
var _content := ContentStore.new()
var _save := SaveCoordinator.new()
var _config: SessionConfig
var _config_3d: SessionConfig
var _locale := LocaleService.new()
var _text: UiText
var _session: GameSession
var _tuning_panel: TuningPanel
var _fatigue_overlay: FatigueOverlay
var _fatigue_layer: CanvasLayer
var _visitor_panel: VisitorPanel
var _payment_panel: PaymentPanel
var _recipe_panel: RecipePanel
var _unified_cooking: UnifiedCookingOverlay
var _modals := ModalCoordinator.new()
var _supplier_panel: SupplierPanel
var _district_panel: DistrictPanel
var _shop_panel: ShopPanel
var _market_hub: MarketHub
var _market_backdrop: MarketBackdrop
var _journey_panel: JourneyPanel
var _inventory_panel: InventoryPanel
var _menu_panel: MenuPanel
var _build_panel: BuildPanel
var _placement_preview: PlacementPreview
var _physical: PhysicalWorldController
var _world: Node2D
var _world_3d: World3DBridge
var _use_world_3d: bool = true
var _start_kiosk_3d: bool = false
var _rooms: Dictionary = {}
var _motor: ActorMotor
var _character: CharacterView
var _camera: Camera2D
var _visitors: VisitorController
var _router: InteractionRouter
var _ui_layer: CanvasLayer
var _hud: Hud
var _pause_menu: PauseMenu
var _loading_screen: LoadingScreen
var _settings := UserSettings.new()
var _title: TitleScreen
var _transition: LocationTransition
var _captions: SpatialCaptions
var _probe: QaProbe
var _focused: bool = true
var _application_paused: bool=false
var _busy: bool = false
var _notebook_refresh_tick: int=-1
var _sound: Soundscape
var _atmosphere: Atmosphere
var _adaptive_viewport: AdaptiveViewport
var _mobile_controls: MobileControls
var _touch_enabled: bool=false
func _ready() -> void:
 RuntimePerformance.configure()
 if OS.is_debug_build() and OS.has_feature("web"):
  var qa: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa')")
  if qa=="cozy":
   add_child(load("res://tests/qualification/cozy_ui_boot.tscn").instantiate())
   return
  if qa in ["ink","spatial","kiosk","rooftop"]:
   add_child(load("res://tests/qualification/ink_boot.tscn").instantiate())
   return
 # QA scenes deliberately set their own logical extents; only production
 # Main installs the window policy after the debug fixture early returns.
 _adaptive_viewport=AdaptiveViewport.new()
 add_child(_adaptive_viewport)
 _adaptive_viewport.configure(get_window())
 # Keep loading and title controls on the same viewport-sized UI canvas.
 _ui_layer = CanvasLayer.new()
 _ui_layer.layer = 5
 add_child(_ui_layer)
 _settings.load_settings()
 _loading_screen = LoadingScreen.new()
 add_child(_loading_screen)
 _loading_screen.show_loading("بنجهّز القعدة…\nGetting things ready…", 0.25)
 _content.required_sections = SessionConfig.REQUIRED_SECTIONS.duplicate()
 add_child(_content)
 add_child(_save)
 var result: ActionResult
 if OS.has_feature("web"):
  result = await _content.load_http(str(JavaScriptBridge.eval("new URL('content/', document.baseURI).href")))
 else:
  var directory := "res://content"
  var arguments := OS.get_cmdline_user_args()
  var index := arguments.find("--content-dir")
  if index>=0 and index+1<arguments.size(): directory=arguments[index+1]
  result = _content.load_directory(directory)
 if not result.ok:
  push_error("Content rejected: "+str(result.details))
  _loading_screen.set_progress(0.0, "تعذّر تجهيز القعدة. جرّب تفتح اللعبة تاني.\nCould not prepare the game. Please reopen it.")
  return
 _loading_screen.set_progress(0.65)
 _config = SessionConfig.new(_content.bundle(),_content.fingerprint,_content.source_root)
 var localized := _locale.configure(_content.bundle())
 if not localized.ok:push_error("Invalid locale catalogs");return
 _locale.set_locale(_settings.language)
 _text = UiText.new(_content.section("ui"))
 _save.configure_feedback(_config.section("ui").get("save_feedback",{}))
 _locale.changed.connect(func():
  _settings.set_language(_locale.locale)
  UiText.refresh_tree(self))
 Engine.physics_ticks_per_second = roundi(1.0/float(_config.section("time").fixed_step))
 _configure_input()
 var user_args := OS.get_cmdline_user_args()
 _touch_enabled=OS.has_feature("mobile") or user_args.has("--touch-controls")
 _use_world_3d=not user_args.has("--world-2d")
 _start_kiosk_3d=user_args.has("--start-kiosk")
 if _use_world_3d:
  _save.store = SaveStore.new("user://saves/kiosk_3d_preview.json")
 _sound = Soundscape.new()
 add_child(_sound)
 _sound.configure(_config.section("atmosphere").audio)
 _sound.set_muted(DisplayServer.get_name() == "headless" or _settings.audio_muted)
 _atmosphere = Atmosphere.new()
 add_child(_atmosphere)
 _atmosphere.configure(_config.section("atmosphere"))
 _transition = LocationTransition.new()
 add_child(_transition)
 _transition.configure(_text.data.transition,_text.make_theme())
 _save.started.connect(func():
  if _hud:_hud.show_save_status("saving"))
 _save.completed.connect(func(result):
  if _hud:
   _hud.show_save_status("save_unconfirmed" if _save.unconfirmed else "")
   if result.message_key!=&"web_save_unconfirmed":_hud.toast.show_message(_save_message(result), "save" if result.ok else "warn"))
 _mount_title()
 await _loading_screen.fade_out(0.20)
 if OS.is_debug_build():
  _probe = QaProbe.new()
  add_child(_probe)
func _refresh_title_preview(target_title: TitleScreen) -> void:
 if not _use_world_3d or DisplayServer.get_name() == "headless":
  return
 if not is_instance_valid(target_title):
  return
 var preview: GameSession = null
 var has_save := false
 if _save.store.has_save():
  var read_res := _save.store.read()
  if read_res.ok:
   var codec := SaveCodec.new()
   add_child(codec)
   var rest_res := await codec.create_candidate(read_res.details.data, _active_config(), self)
   codec.queue_free()
   if rest_res.ok:
    preview = rest_res.details.session as GameSession
    if preview != null:
     preview.running = false
     if preview.get_parent() == self:
      remove_child(preview)
     has_save = true
 if preview == null:
  preview = GameSession.new()
  preview.running = false
  var cfg_res := preview.configure(_active_config())
  if not cfg_res.ok:
   preview.free()
   return
  preview.start_new()
  preview.running = false
 if is_instance_valid(target_title):
  target_title.set_preview_session(preview, has_save)
 else:
  preview.free()
func _mount_title() -> void:
 if is_instance_valid(_title):
  _title.queue_free()
 _title = TitleScreen.new()
 _ui_layer.add_child(_title)
 _title.configure(_text,_save.store.has_save(),_config,null,false)
 _refresh_title_preview(_title)
 _title.set_world_3d(_use_world_3d)
 _title.set_muted(_settings.audio_muted)
 UiText.refresh_tree(_title)
 _title.new_requested.connect(begin_new_game)
 _title.continue_requested.connect(continue_game)
 _title.world_3d_toggled.connect(_on_world_3d_toggled)
 _title.mute_toggled.connect(func(muted: bool):
  _settings.set_audio_muted(muted)
  if _sound: _sound.set_muted(DisplayServer.get_name() == "headless" or muted))
 _title.quit_requested.connect(func(): get_tree().quit())
func return_to_title(save_first: bool = false) -> void:
 if _busy: return
 _busy = true
 if save_first and _session != null:
  _save.save_at_boundary(_session)
 if is_instance_valid(_pause_menu):
  _pause_menu.hide()
  _pause_menu.queue_free()
  _pause_menu = null
 if is_instance_valid(_hud):
  _hud.queue_free()
  _hud = null
 if is_instance_valid(_fatigue_layer):
  _fatigue_layer.queue_free()
  _fatigue_layer = null
  _fatigue_overlay = null
 if is_instance_valid(_world_3d):
  _world_3d.deactivate()
  _world_3d.queue_free()
  _world_3d = null
 if is_instance_valid(_world):
  _world.queue_free()
  _world = null
 if is_instance_valid(_session):
  _session.queue_free()
  _session = null
 _mobile_controls = null
 _modals = ModalCoordinator.new()
 if _probe: _probe.session = null
 _mount_title()
 _busy = false
func _on_world_3d_toggled(enabled: bool) -> void:
 _use_world_3d = enabled
 _save.store = SaveStore.new("user://saves/kiosk_3d_preview.json") if _use_world_3d else SaveStore.new()
 if is_instance_valid(_title):
  _title.set_can_continue(_save.store.has_save())
  if enabled:
   _refresh_title_preview(_title)
func _active_config() -> SessionConfig:
 if not _use_world_3d: return _config
 if _config_3d == null:
  _config_3d = SessionConfig.new(Candidate3D.bundle(_content.bundle()),_content.fingerprint,_content.source_root)
 return _config_3d
func _is_3d_active() -> bool:
 return _use_world_3d and is_instance_valid(_world_3d) and _world_3d.is_active()
func _configure_input() -> void:
 for action in _text.data.input:
  if not InputMap.has_action(action): InputMap.add_action(action)
  InputMap.action_erase_events(action)
  for key in _text.data.input[action]:
   var event := InputEventKey.new()
   event.physical_keycode = OS.find_keycode_from_string(key)
   InputMap.action_add_event(action,event)
func begin_new_game() -> void:
 if _busy: return
 _busy = true
 if is_instance_valid(_loading_screen):
  _loading_screen.show_loading("بنجهّز يوم جديد…" if _locale.rtl() else "Starting a new day…", 0.15)
  await get_tree().process_frame
 var candidate := GameSession.new()
 add_child(candidate)
 var result := candidate.configure(_active_config())
 if not result.ok:
  candidate.queue_free()
  push_error("Session rejected: "+str(result.details))
  if is_instance_valid(_loading_screen): _loading_screen.hide_instant()
  _busy = false
  return
 if _use_world_3d and _start_kiosk_3d:
  candidate.location_id = &"kiosk"
  candidate.player_ground = Vector2(-0.5,-0.5)
 var local := candidate.tuning.load_local()
 if not local.ok:push_warning("Invalid local tuning ignored")
 if is_instance_valid(_loading_screen):
  _loading_screen.set_progress(0.55)
  await get_tree().process_frame
 _install(candidate)
 if is_instance_valid(_loading_screen):
  _loading_screen.set_progress(1.0)
  await _loading_screen.fade_out(0.22)
 _busy = false
func continue_game() -> void:
 if _busy: return
 _busy = true
 if is_instance_valid(_loading_screen):
  _loading_screen.show_loading("بنكمّل القعدة…" if _locale.rtl() else "Resuming your kiosk…", 0.2)
  await get_tree().process_frame
 var result := await _save.load_candidate(_active_config())
 if result.ok:
  var candidate: GameSession = result.details.session
  if is_instance_valid(_loading_screen):
   _loading_screen.set_progress(0.6)
   await get_tree().process_frame
  _install(candidate)
  var report: Dictionary=result.details.get("migration_report",{})
  if not report.is_empty() and (not report.moved.is_empty() or not report.stored.is_empty()):
   _hud.toast.show_message(_text.text("building_migration",{"moved":report.moved.size(),"stored":report.stored.size()}))
  if is_instance_valid(_loading_screen):
   _loading_screen.set_progress(1.0)
   await _loading_screen.fade_out(0.22)
 else:
  if is_instance_valid(_loading_screen): _loading_screen.hide_instant()
  push_warning("Save load rejected: %s (%s)" % [result.message_key,result.details])
  _title.show_error(result)
 _busy = false
func _install(candidate: GameSession) -> void:
 if _fatigue_layer:_fatigue_layer.free()
 if is_instance_valid(_world_3d): _world_3d.deactivate(); _world_3d.free(); _world_3d = null
 if _world: _world.free()
 if _session: _session.queue_free()
 _session = candidate
 _notebook_refresh_tick=-1
 _fatigue_layer=CanvasLayer.new()
 _fatigue_layer.layer=1
 add_child(_fatigue_layer)
 _fatigue_overlay=FatigueOverlay.new()
 _fatigue_layer.add_child(_fatigue_overlay)
 _world = Node2D.new()
 add_child(_world)
 _physical = PhysicalWorldController.new()
 var world_result := _physical.configure(_session,_world)
 if not world_result.ok: push_error(str(world_result.details));return
 _rooms = _physical.rooms
 _motor = _physical.motor
 _character = _physical.character
 _camera = _physical.camera
 AdaptiveViewport.fit_camera(_camera,get_viewport_rect().size,float(_session.config.section("spatial").camera_vertical_anchor))
 _visitors = _physical.visitors
 _physical.input_provider = func():
  var locked := _transition.active or _hud==null or _hud.notebook.visible or _hud.sleep_panel.visible or _session.build.active or _modals.blocking()
  if locked:return Vector2.ZERO
  var keys:=Input.get_vector("move_left","move_right","move_up","move_down")
  return keys if _mobile_controls==null else (keys+_mobile_controls.direction()).limit_length()
 _session.social_life.participation_blocked=func():
  return _transition.active or _hud==null or _hud.notebook.visible or _hud.sleep_panel.visible or _session.build.active or _modals.blocking() or not _session.travel.snapshot().journey.is_empty()
 _session.motion_step = _step_motion
 var room: LocationView = _rooms.get(str(_session.location_id))
 _router = InteractionRouter.new(_session,room,_text)
 _router.touch_controls=_touch_enabled
 if _use_world_3d:
  _world_3d = World3DBridge.new()
  add_child(_world_3d)
  _world_3d.configure(_session)
  _world_3d.toast_callback = func(msg: String):
   if is_instance_valid(_hud): _hud.toast.show_message(msg, "info")
  _world_3d.prompt_callback = func(data: Dictionary):
   if is_instance_valid(_hud): _hud.set_external_prompt(data)
 _mobile_controls=null
 if _hud: _hud.free()
 _hud = Hud.new()
 _ui_layer.add_child(_hud)
 _hud.configure(_text)
 UiText.refresh_tree(_hud)
 _hud.bind(_session)
 _session.system_failed.connect(func(result):_hud.toast.show_message(_text.outcome(result)))
 _tuning_panel=TuningPanel.new()
 _hud.add_child(_tuning_panel)
 _tuning_panel.configure(_session)
 _hud.tuning_requested.connect(func():_tuning_panel.open())
 _build_panel=BuildPanel.new()
 _hud.add_child(_build_panel)
 _build_panel.configure(_text,_session.build,_session)
 _menu_panel=MenuPanel.new();_hud.add_child(_menu_panel);_menu_panel.configure(_text,_session)
 _hud.menu_requested.connect(func():_menu_panel.open())
 _inventory_panel=InventoryPanel.new()
 _hud.add_child(_inventory_panel)
 _inventory_panel.configure(_text,_session)
 _recipe_panel=RecipePanel.new()
 _hud.add_child(_recipe_panel)
 _recipe_panel.configure(_text,_session)
 _recipe_panel.action_feedback.connect(_sound.play_action)
 _recipe_panel.cooking_feedback.connect(_sound.play_cooking_feedback)
 _unified_cooking=UnifiedCookingOverlay.new()
 _hud.add_child(_unified_cooking)
 _unified_cooking.configure(_text,_session)
 _unified_cooking.action_feedback.connect(_sound.play_action)
 _unified_cooking.cooking_feedback.connect(_sound.play_cooking_feedback)
 _unified_cooking.classic_requested.connect(func(inst_id):_recipe_panel.present(inst_id))
 _unified_cooking.overlay_visibility_changed.connect(func(opened, _inst_id):
  if _is_3d_active() and is_instance_valid(_world_3d):
   _world_3d.set_cooking_focus(opened)
 )
 _visitor_panel=VisitorPanel.new()
 _hud.add_child(_visitor_panel)
 _visitor_panel.configure(_text,_session)
 _payment_panel=PaymentPanel.new();_hud.add_child(_payment_panel);_payment_panel.configure(_text,_session)
 _payment_panel.completed.connect(func(result):
  _sound.play_action(result)
  var msg := _text.text("payment_gift_done") if result.details.get("settlement")=="gift" else _text.text("payment_discount_done" if int(result.details.get("discount_minor",0))>0 else "payment_paid_done",{"amount":NotebookView.money(int(result.details.get("payment",0)))})
  _hud.toast.show_message(msg, "sparkle" if bool(result.details.get("craft_mastery", false)) else "money"))
 _payment_panel.withdrawn.connect(func(result):
  var actor := StringName(result.details.character_id)
  var name := NotebookView.name(str(actor),str(_session.visitors.character(actor).name))
  _hud.toast.show_message(_text.text("payment_withdraw_reply_familiar" if result.details.familiar else "payment_withdraw_reply",{"name":name})))
 _hud.inventory_requested.connect(func():_inventory_panel.open())
 _journey_panel=JourneyPanel.new()
 _hud.add_child(_journey_panel)
 _journey_panel.configure(_text,_session)
 _shop_panel=ShopPanel.new()
 _hud.add_child(_shop_panel)
 _shop_panel.configure(_text,_session)
 _market_backdrop=MarketBackdrop.mount(_hud)
 _market_hub=MarketHub.new();_hud.add_child(_market_hub);_market_hub.configure(_text,_session)
 _market_hub.set_decor_shop_enabled(_use_world_3d and is_instance_valid(_world_3d))
 _market_hub.decor_shop_requested.connect(func():
  if _use_world_3d and is_instance_valid(_world_3d):
   _world_3d.open_market_decor_shop())
 _shop_panel.market_closed.connect(_market_hub.close_shop)
 _supplier_panel=SupplierPanel.new();_hud.add_child(_supplier_panel);_supplier_panel.configure(_text,_session)
 _hud.consume_requested.connect(func():_hud.toast.show_message(_text.outcome(_session.life.consume_held())))
 _hud.supplier_requested.connect(func():
  for point in _session.contact.points():
   if _session.contact.near_point(str(point.host_id)):
    var call_result := await _session.contact.begin(str(point.host_id))
    if not call_result.ok:_hud.toast.show_message(_text.text("phone_busy"))
    return
  _hud.toast.show_message(_text.text("phone_near")))
 _district_panel=DistrictPanel.new()
 _hud.add_child(_district_panel)
 _district_panel.configure(_text,_session)
 _pause_menu = PauseMenu.new()
 _hud.add_child(_pause_menu)
 var visuals_provider := Callable()
 if _use_world_3d and is_instance_valid(_world_3d):
  visuals_provider = func(): return _world_3d.build_embedded_visuals_controls()
 _pause_menu.configure(_text, _session, _touch_enabled, visuals_provider)
 _pause_menu.save_requested.connect(_request_save)
 _pause_menu.return_to_title_requested.connect(return_to_title)
 _pause_menu.quit_requested.connect(func(): get_tree().quit())
 _hud.pause_requested.connect(func(): _toggle_pause("main"))
 _hud.settings_requested.connect(func(): _toggle_pause("settings"))
 _session.fatigue.visual_scale = _settings.fatigue_visual_scale
 _modals=ModalCoordinator.new()
 for entry in [["pause",_pause_menu],["menu",_menu_panel],["payment",_payment_panel],["inventory",_inventory_panel],["recipes",_recipe_panel],["unified_cooking",_unified_cooking],["visitor",_visitor_panel],["tuning",_tuning_panel],["notebook",_hud.notebook],["sleep",_hud.sleep_panel]]:_modals.register(str(entry[0]),entry[1])
 _modals.register("build",_build_panel,_end_arrange)
 _modals.register("supplier",_supplier_panel,func():_session.contact.panel_requested=false;_supplier_panel.hide())
 if _use_world_3d and is_instance_valid(_world_3d) and is_instance_valid(_world_3d.decor_dock()):
  _modals.register("decor_3d", _world_3d.decor_dock(), func(): _world_3d.close_decor_dock())
 if _touch_enabled:
  _mobile_controls=MobileControls.new()
  _hud.add_child(_mobile_controls)
  _mobile_controls.available=_touch_available
  _mobile_controls.action_requested.connect(_touch_action)
  _hud.set_touch_controls(true)

 _session.travel.changed.connect(_travel_changed)
 _hud.travel_requested.connect(func(route_id):
  if _session.build.active or _hud.sleep_panel.visible:return
  var result := _session.travel.depart(route_id)
  if not result.ok:_hud.toast.show_message(_text.outcome(result)))
 _hud.arrange_requested.connect(_begin_arrange)
 _hud.clean_floor_requested.connect(func():
  var result := _session.hygiene.begin_clean(StringName("floor:"+str(_session.location_id)))
  _hud.toast.show_message(_text.outcome(result)))
 _hud.save_requested.connect(_request_save)
 _hud.notebook_requested.connect(_toggle_notebook)
 _hud.diagnostics_requested.connect(_diagnostics)
 _session.narrative.failed.connect(func(_result):_hud.toast.show_message(_text.text("narrative_failed")))
 _hud.dialogue.group_advance_requested.connect(func(id):_session.narrative.advance_manual(id))
 _hud.dialogue.group_leave_requested.connect(func(id):_session.narrative.leave_peer(id))
 _hud.dialogue.choice_selected.connect(_choose)
 _hud.dialogue.advance_requested.connect(func():_session.personal.advance())
 _hud.dialogue.topic_selected.connect(func(key):
  var result := await _session.personal.select_topic(key)
  if result.ok and result.details.has("show_payment"):_payment_panel.present(StringName(result.details.show_payment))
  elif not result.ok:_hud.toast.show_message(_text.outcome(result)))
 _hud.dialogue.leave_requested.connect(func():_session.personal.leave())
 _hud.sleep_panel.confirmed.connect(_begin_sleep)
 _captions = SpatialCaptions.new()
 _captions.theme = _text.make_theme()
 _captions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
 _hud.add_child(_captions)
 _hud.move_child(_captions,0)
 if is_instance_valid(_title):
  _title.hide()
  _title.queue_free()
  _title=null
 _session.start_new()
 _session.running = true
 if _session.build.active: _session.build.cancel()
 _modals.close_active()
 _sync_world_presentation()
 if is_instance_valid(_world_3d) and _world_3d.is_build_mode_active():
  _world_3d.close_decor_dock()
 get_viewport().gui_release_focus()
 _sound.set_muted(DisplayServer.get_name() == "headless" or _settings.audio_muted)
 if _probe: _probe.session = _session
func _sync_world_presentation() -> void:
 if _session == null: return
 if _use_world_3d and is_instance_valid(_world_3d) and _session.location_id in [&"kiosk", &"rooftop"]:
  var res := _world_3d.activate(_session)
  if res.ok:
   _session.motion_step = _step_motion
   _world.visible = false
   _atmosphere.visible = false
   _router = InteractionRouter.new(_session,_world_3d.geometry(),_text,func(nearby: bool):return _world_3d.geometry().interaction_targets(_session,nearby))
   _router.touch_controls = _touch_enabled
   _router.context_action_provider = func(): return _world_3d.get_context_action() if is_instance_valid(_world_3d) else {}
   return
 if is_instance_valid(_world_3d) and _world_3d.is_active():
  _world_3d.deactivate()
  _physical.rebind_session_adapters()
 _session.motion_step = _step_motion
 _world.visible = true
 _atmosphere.visible = true
 _physical.set_active_location(_session.location_id)
 _router = InteractionRouter.new(_session,_rooms.get(str(_session.location_id)),_text)
 _router.touch_controls = _touch_enabled
func _process(delta: float) -> void:
 RuntimePerformance.frame()
 if _session==null or not _focused or _application_paused:return
 _present(delta)
func _physics_process(delta: float) -> void:
 if _session==null or not _focused or _application_paused:return
 var perf := RuntimePerformance.begin()
 _session.tick(delta)
 RuntimePerformance.finish("simulation_tick",perf)
 _save.transition_active = _transition.active
 _save.boundary(_session)
func _present(delta: float = 0.0) -> void:
 _fatigue_overlay.present(_session.fatigue.view())
 var perf := RuntimePerformance.begin()
 _sound.present(_session.location_id,_session.cooking,_session.home,_session.items,_session.spaces,_session.workflow)
 RuntimePerformance.finish("audio_projection",perf)
 if _is_3d_active():
  _world_3d.present(_session,delta)
 else:
  _atmosphere.present(_session.clock.minutes,_session.location_id)
  _character.present(_session.player_pose,Color(_session.config.section("spatial").character.player_color),true)
  var slot := _session.seat_use.player_slot()
  _character.present_seat(not slot.is_empty(),(_motor._mapping.to_canvas(slot.anchor,float(slot.height))-_motor._mapping.to_canvas(_session.player_ground)+Vector2(0,14)) if not slot.is_empty() else Vector2.ZERO,float(slot.height)*_motor._mapping.height_scale if not slot.is_empty() else 0.0)
  _character.get_node("HeldItem").present_record(_session.items.get_item(_session.inventory.held_id()))
  _camera.global_position = _motor.global_position
  AdaptiveViewport.fit_camera(_camera,get_viewport_rect().size,float(_session.config.section("spatial").camera_vertical_anchor))
 perf=RuntimePerformance.begin()
 var nearest := _router.nearest()
 if _is_3d_active() and is_instance_valid(_world_3d):
  _world_3d.set_context_action_key_hint("F" if (nearest != null and nearest.secondary_is_context) else "E")
 RuntimePerformance.finish("interaction_projection",perf)
 perf=RuntimePerformance.begin()
 _hud.present(nearest)
 RuntimePerformance.finish("hud_projection",perf)
 if not _hud.notebook.visible:_notebook_refresh_tick=-1
 elif _notebook_refresh_tick<0 or _session.clock.tick-_notebook_refresh_tick>=60:
  _hud.notebook.refresh()
  _notebook_refresh_tick=_session.clock.tick
 _captions.top_inset = _hud.top_occupied_height()
 _journey_panel.present()
 _market_hub.present()
 _shop_panel.present(_market_hub.selected_shop if MarketHub.browsing(_session) else null)
 if _use_world_3d and is_instance_valid(_world_3d) and MarketHub.browsing(_session):
  if not _world_3d.is_market_active():
   _world_3d.activate_market(_session)
  _world_3d.present_market(_session, _market_hub.selected_shop, delta)
  _market_backdrop.hide()
  _world.visible = false
  _atmosphere.visible = false
 else:
  if is_instance_valid(_world_3d) and _world_3d.is_market_active():
   _world_3d.deactivate()
   _sync_world_presentation()
  _market_backdrop.present(_session)
 _supplier_panel.present()
 _district_panel.present()
 if _modals.blocking():
  _district_panel.hide()
  _shop_panel.hide()
  _market_hub.hide()
  _journey_panel.hide()
 if _district_panel.visible:_journey_panel.hide()
 if _shop_panel.visible or _market_hub.visible:_journey_panel.hide()
 if not _session.locations.is_physical(_session.location_id):
  _hud.dialogue.hide()
  _hud.suppress_prompts()
 _captions.visible=_session.locations.is_physical(_session.location_id)
 if is_instance_valid(_world_3d):
  var suppress_3d := (_modals.blocking() and _modals.active_id() != "decor_3d") or _shop_panel.visible or _market_hub.visible or _district_panel.visible or _journey_panel.visible or _hud.dialogue.visible
  _world_3d.set_overlay_buttons_suppressed(suppress_3d)
 if _is_3d_active() and _world_3d.is_build_mode_active():
  _world_3d.step_build_camera_pan(_raw_move_input(), delta)
 if _modals.blocking():
  _hud.dialogue.hide()
  _hud.suppress_prompts()
 perf=RuntimePerformance.begin()
 if _captions.visible:_captions.present(_session,_rooms[str(_session.location_id)],_camera,_world_3d.project_ground if _is_3d_active() else Callable())
 RuntimePerformance.finish("captions_projection",perf)
 if _mobile_controls!=null:_mobile_controls.set_available(_touch_available())

func _touch_available() -> bool:
 return _session!=null and _focused and not _application_paused and not _busy and not _transition.active and not _session.build.active and not _modals.blocking() and not _hud._menu.visible and _session.locations.is_physical(_session.location_id) and not _session.travel.active()

func _touch_action(action: StringName) -> void:
 if not _touch_available():return
 var event:=InputEventAction.new()
 event.action=action;event.pressed=true
 _unhandled_input(event)

func _unhandled_input(event: InputEvent) -> void:
 if _session==null or not _focused or _application_paused or _busy or _transition.active: return
 if event is InputEventKey and event.echo: return
 if event is InputEventKey and event.pressed and event.keycode==KEY_F9 and (_is_3d_active() or (is_instance_valid(_world_3d) and _world_3d.is_market_active())):
  _world_3d.toggle_visuals_panel()
  get_viewport().set_input_as_handled()
  return
 if _modals.blocking() and event.is_action_pressed("cancel"):
  # Protect non-dismissible payment settlement from Escape/Back.
  if _payment_panel != null and _payment_panel.visible:
   return
  if _modals.active_id() == "decor_3d" and _is_3d_active():
   if _world_3d.handle_build_cancel():
    get_viewport().set_input_as_handled()
    return
  if _pause_menu != null and _pause_menu.visible:
   _pause_menu.close_menu()
  else:
   _modals.close_active()
  get_viewport().set_input_as_handled()
  return
 if _supplier_panel!=null and _supplier_panel.visible:
  if event.is_action_pressed("cancel"):_session.contact.panel_requested=false;_supplier_panel.hide()
  return
 if _tuning_panel!=null and _tuning_panel.visible:
  if event.is_action_pressed("cancel"):_tuning_panel.hide()
  return
 if event is InputEventKey and event.pressed and event.keycode==KEY_F8 and _session.config.section("tuning").dev_panel_enabled:
  _tuning_panel.open()
  return
 if _menu_panel.visible:
  if event.is_action_pressed("cancel"):_menu_panel.hide()
  return
 if _payment_panel.visible:return
 if _visitor_panel.visible:
  if event.is_action_pressed("cancel"):_visitor_panel.hide()
  return
 if _unified_cooking != null and _unified_cooking.visible:
  return
 if _recipe_panel.visible:
  if event.is_action_pressed("cancel"):_recipe_panel.hide()
  return
 if _inventory_panel.visible:
  if event.is_action_pressed("cancel"):_inventory_panel.hide()
  return
 if _session.build.active and _build_panel.visible and not (_is_3d_active() and _world_3d.is_build_mode_active()):
  if event.is_action_pressed("cancel"):
   _session.build.cancel()
   _build_panel.hide()
   if is_instance_valid(_world_3d): _world_3d.refresh_preview()
  elif event is InputEventKey and event.pressed and event.keycode==KEY_R: _build_panel.rotate_selection()
  elif event is InputEventKey and event.pressed and event.keycode==KEY_ENTER: _session.build.confirm()
  elif (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
   if _is_3d_active():
    var tap_pos: Vector2 = event.position if event is InputEventScreenTouch else get_viewport().get_mouse_position()
    var ground_3d := _world_3d.screen_to_ground(tap_pos)
    _build_panel.ground_clicked(ground_3d,1.0)
   else:
    var room: LocationView=_rooms[str(_session.location_id)]
    var ground := room.mapping.to_ground(room.get_local_mouse_position())
    _build_panel.ground_clicked(ground,room.mapping.height_scale/room.mapping.depth_scale)
  get_viewport().set_input_as_handled()
  return
 if _hud.sleep_panel.visible:
  if event.is_action_pressed("cancel"):
   _hud.sleep_panel.hide()
   get_viewport().set_input_as_handled()
  return
 var focus_owner := get_viewport().gui_get_focus_owner()
 var typing_text := focus_owner is LineEdit or focus_owner is TextEdit
 if not typing_text and event.is_action_pressed("notebook"):
  _toggle_notebook()
  get_viewport().set_input_as_handled()
  return
 if not typing_text and event is InputEventKey and event.pressed and not event.ctrl_pressed and not event.alt_pressed:
  if (event.keycode == KEY_B or event.keycode == KEY_I) and not _payment_panel.visible and not MarketHub.browsing(_session):
   if _inventory_panel.visible: _inventory_panel.hide()
   else: _inventory_panel.open()
   get_viewport().set_input_as_handled()
   return
  if event.keycode == KEY_M and not _modals.blocking() and not MarketHub.browsing(_session):
   if _hud._menu.visible: _hud._menu.hide()
   else: _hud._open_menu(1)
   get_viewport().set_input_as_handled()
   return
 if _hud.notebook.visible: return
 if MarketHub.browsing(_session):
  if event.is_action_pressed("cancel") and _shop_panel.visible:_shop_panel._return()
  get_viewport().set_input_as_handled()
  return
 var peer_focus := _session.narrative.focused_session()
 if peer_focus!=null and peer_focus.context_extra.get("peer_participating",false):
  if event.is_action_pressed("cancel"):
   _session.narrative.leave_peer(peer_focus.id);get_viewport().set_input_as_handled();return
  if event.is_action_pressed("ui_accept"):
   _session.narrative.advance_manual(peer_focus.id);get_viewport().set_input_as_handled();return
 if _session.personal.active():
  if event.is_action_pressed("cancel"):
   _session.personal.leave()
   get_viewport().set_input_as_handled()
   return
  if event.is_action_pressed("ui_accept"):
   _session.personal.advance()
   get_viewport().set_input_as_handled()
   return
 if event.is_action_pressed("cancel") and _session.seat_use.player_seated():
  _session.seat_use.stand();get_viewport().set_input_as_handled();return
 if event.is_action_pressed("cancel") and not _modals.blocking():
  _toggle_pause("main")
  get_viewport().set_input_as_handled()
  return
 if event.is_action_pressed("interact_primary") or event.is_action_pressed("interact_secondary"):
  get_viewport().set_input_as_handled()
  _busy = true
  var result := await _router.execute(event.is_action_pressed("interact_secondary"))
  if result.ok and bool(result.details.get("physical_hand", false)) and _is_3d_active() and is_instance_valid(_world_3d):
   _world_3d.trigger_player_pick_pulse()
  if result.ok and result.details.get("trigger_world_context", false):
   if _is_3d_active() and is_instance_valid(_world_3d): _world_3d.trigger_nearby_interaction()
   _busy = false
   return
  if result.ok and result.details.has("show_payment"):
   _payment_panel.present(StringName(result.details.show_payment))
   _busy=false
   return
  if result.ok and result.details.has("show_visitor"):
   _visitor_panel.present(StringName(result.details.show_visitor))
   _busy=false
   return
  if result.ok and result.details.has("show_recipes"):
   if _is_3d_active() and _unified_cooking != null:
    _unified_cooking.present(StringName(result.details.show_recipes))
   else:
    _recipe_panel.present(StringName(result.details.show_recipes))
   _busy=false
   return
  if result.ok and result.details.get("show_inventory",false):
   _inventory_panel.open()
   _busy=false
   return
  if result.ok and result.details.get("choose_sleep",false):
   _hud.sleep_panel.present(_session.routine)
   _busy = false
   return
  if result.ok and result.details.get("transition",false):
   _save.transition_active = true
   var message := _text.text("to_kiosk") if result.details.destination=="kiosk" else _text.text("back_home")
   result = await _transition.run(func():return _commit_transition(result.details),message)
   _save.transition_active = false
  _sound.play_action(result)
  if result.ok and result.details.get("mood_penalty",0)>0:
   _hud.toast.show_message(_text.text("craft_mood_penalty",{"quality":_session.cooking.quality_label(result.details.item)}))
  elif not result.ok or result.details.get("saved",false):
   _hud.toast.show_message(_text.outcome(result))
  _busy = false
func _commit_transition(details: Dictionary) -> ActionResult:
 var result := _session.life.sleep(int(details.sleep_hours)) if details.has("sleep_hours") else _session.life.travel(StringName(details.destination))
 if not result.ok: return result
 _travel_changed()
 return result
func _request_save() -> void:
 if _session==null: return
 _save.save_at_boundary(_session)
func _choose(session_id: StringName, choice_id: StringName) -> void:
 var result := _session.narrative.choose(session_id,choice_id)
 _sound.play_action(result)
 if not result.ok: _hud.toast.show_message(_text.outcome(result))
func _toggle_notebook() -> void:
 if _hud.sleep_panel.visible or _transition.active: return
 _session.hygiene.interrupt_clean()
 if _hud.notebook.visible: _hud.notebook.hide()
 else:_hud.notebook.open()
func _toggle_pause(view: String = "main") -> void:
 if _pause_menu == null or _transition.active: return
 if _pause_menu.visible:
  _pause_menu.close_menu()
 else:
  _pause_menu.open(view)
func _notification(what: int) -> void:
 if what==NOTIFICATION_WM_GO_BACK_REQUEST:
  if _session == null: return
  if _payment_panel != null and _payment_panel.visible: return
  if _pause_menu != null and _pause_menu.visible:
   _pause_menu.close_menu()
  elif _modals.active_id() == "decor_3d" and _is_3d_active() and _world_3d.handle_build_cancel():
   return
  elif _modals.blocking():
   _modals.close_active()
  else:
   _toggle_pause("main")
 elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  _focused = false
  if _mobile_controls!=null:_mobile_controls.reset()
  if _sound: _sound.set_muted(true)
  if _text:
   for action in _text.data.input: Input.action_release(action)
 elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
  _focused = true
  if _sound and _session and not _application_paused: _sound.set_muted(DisplayServer.get_name() == "headless" or _settings.audio_muted)
 elif what==NOTIFICATION_APPLICATION_PAUSED:
  _application_paused=true
  if _mobile_controls!=null:_mobile_controls.reset()
  if _sound:_sound.set_muted(true)
  if _text:
   for action in _text.data.input:Input.action_release(action)
 elif what==NOTIFICATION_APPLICATION_RESUMED:
  _application_paused=false
  if _sound and _session and _focused:_sound.set_muted(DisplayServer.get_name() == "headless" or _settings.audio_muted)

func _raw_move_input() -> Vector2:
 var keys := Input.get_vector("move_left","move_right","move_up","move_down")
 return keys if _mobile_controls==null else (keys+_mobile_controls.direction()).limit_length()

func _step_motion(delta: float) -> void:
 if _is_3d_active():
  if _world_3d.is_build_mode_active():
   return
  var dir: Vector2 = _physical.input_provider.call() if _physical.input_provider.is_valid() else Vector2.ZERO
  _world_3d.step(dir,delta)
 else:
  _physical.step(delta)

func _diagnostics() -> void:
 var diagnostics := Diagnostics.new()
 add_child(diagnostics)
 var result := await diagnostics.inspect(_config)
 diagnostics.queue_free()
 _hud.toast.show_message(_text.text("diagnostics_ok") if result.ok else _text.text("diagnostics_failed"))

func _save_message(result: ActionResult) -> String:
 if result.message_key==&"web_save_unconfirmed":return _text.text("save_unconfirmed")
 if not result.ok: return _text.text("save_failed")
 return _text.text("saved")

func _begin_sleep(hours: int) -> void:
 if _busy or _transition.active or not _hud.sleep_panel.visible: return
 var preview := _session.routine.preview(hours)
 if not preview.ok:
  _hud.toast.show_message(_text.outcome(preview))
  return
 _busy = true
 _hud.sleep_panel.hide()
 # The fade is presentation only; keep the quoted time/condition stable.
 _session.running = false
 _save.transition_active = true
 var details := {"sleep_hours":hours,"destination":"rooftop"}
 var result := await _transition.run(func():return _commit_transition(details),_text.text("sleeping"))
 _save.transition_active = false
 _session.running = true
 if result.ok:
  var minute := int(_session.clock.minutes)
  _hud.toast.show_message(_text.text("sleep_completed",{"day":_session.clock.day,"hour":"%02d" % (minute/60),"minute":"%02d" % (minute%60)}))
 else: _hud.toast.show_message(_text.outcome(result))
 _sound.play_action(result)
 _busy = false

func _begin_arrange() -> void:
 if _busy or _transition.active or _hud.sleep_panel.visible: return
 _session.hygiene.interrupt_clean()
 if _is_3d_active():
  _world_3d.open_unified_build()
  return
 var result := _session.build.begin(_session.location_id)
 if not result.ok:
  _hud.toast.show_message(_text.outcome(result))
  return
 if _placement_preview: _placement_preview.queue_free(); _placement_preview = null
 var room: LocationView=_rooms[str(_session.location_id)]
 _placement_preview=PlacementPreview.new()
 room.add_child(_placement_preview)
 _placement_preview.configure(_session.build,_session.spaces,_session.items,room.mapping)
 _build_panel.open()

func _travel_changed() -> void:
 _sync_world_presentation()
 if _session.build.active:
  _session.build.cancel()
  _build_panel.hide()
  if is_instance_valid(_world_3d): _world_3d.refresh_preview()
 _menu_panel.hide()
 _inventory_panel.hide()
 _recipe_panel.hide()

func _end_arrange() -> void:
 _session.build.cancel()
 _build_panel.hide()
 if is_instance_valid(_placement_preview):_placement_preview.queue_free()
 _placement_preview=null
 if is_instance_valid(_world_3d): _world_3d.refresh_preview()
