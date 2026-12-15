extends Control
## Developer-only candidate. Uses existing sheets and an isolated native save slot.
const Candidate=preload("res://tests/qualification/compact_runtime_layout.gd")
const CornicheVisual=preload("res://tests/qualification/corniche_visual_r1.gd")
const KioskVisual=preload("res://tests/qualification/kiosk_visual_3d.gd")
const PsxPostFx=preload("res://tests/qualification/psx_post_fx.gd")
const KioskAtmosphere=preload("res://tests/qualification/kiosk_atmosphere_3d.gd")
var session: GameSession
var runtime: KioskActors3D
var camera: Camera3D
var viewport: SubViewport
var display: SubViewportContainer
var router: InteractionRouter
var touch: MobileControls
var status: Label
var hint: Label
var choices: OptionButton
var locale: LocaleService
var text: UiText
var props: Node3D
var roof: Node3D
var preview: MeshInstance3D
var actors: Dictionary={}
var revision: int=-1
var _dispatching:=false
var _ready_to_play:=false
var _smoke:=false
var _roof_auto:=true
var _psx_preset: String="bayer_4x4_psx"
var _psx_material: ShaderMaterial
var _psx_button: Button
var _visuals_button: Button
var _visual_cfg: Dictionary={}
var _visual_panel: Control
var _visual_sync: Callable
var atmosphere: Node3D
var _result: String=""
var _status_counter: float=0.0
var _modals := ModalCoordinator.new()
var _sheets: Control
var _inventory: InventoryPanel
var _recipes: RecipePanel
var _payment: PaymentPanel
var _visitor: VisitorPanel
var _dialogue: DialoguePanel
var _save := SaveCoordinator.new()
var _save_pending:=false
var _loading:=false
func _ready()->void:
 var store:=ContentStore.new()
 assert(store.load_directory("res://content").ok)
 locale=LocaleService.new();assert(locale.configure(store.bundle()).ok)
 text=UiText.new(store.section("ui"))
 session=GameSession.new();add_child(session)
 assert(session.configure(SessionConfig.new(Candidate.bundle(store.bundle()),store.fingerprint,store.source_root)).ok)
 store.free();session.start_new()
 _smoke="--smoke" in OS.get_cmdline_user_args()
 _save.store=SaveStore.new("user://qualification/kiosk-3d-r2" if not _smoke else "user://qualification/kiosk-3d-smoke-%d"%Time.get_ticks_usec())
 add_child(_save)
 _save.configure_feedback(session.config.section("ui").get("save_feedback",{}))
 _save.started.connect(func():_save_pending=true)
 _save.completed.connect(func(result: ActionResult):
  _save_pending=false
  _result=text.text("saved") if result.ok else text.outcome(result))
 session.running=not _smoke
 session.location_id=&"kiosk";session.player_ground=Vector2(-0.5,-0.5)
 var layout:=VBoxContainer.new();add_child(layout);layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var top:=HBoxContainer.new();layout.add_child(top)
 for pair in [["EN",func():locale.set_locale("en")],["عربي",func():locale.set_locale("ar_EG")],["A / Interact",func():interact(false)],["B",func():interact(true)],["Build",_begin_build],["Rotate",_rotate],["Place",_confirm],["Store",_store],["Cancel",_cancel],["Roof",func():_roof_auto=not _roof_auto],["Save",_request_save],["Load",_request_load]]:
  var button:=Button.new();button.text=pair[0];button.pressed.connect(pair[1]);top.add_child(button)
  if OS.has_feature("web") and pair[0] in ["Save","Load"]:button.disabled=true
 _psx_button=Button.new();_psx_button.text="PSX: 4x4";_psx_button.pressed.connect(_cycle_psx);top.add_child(_psx_button)
 _visuals_button=Button.new();_visuals_button.text="Visuals";_visuals_button.pressed.connect(_toggle_visual_panel);top.add_child(_visuals_button)
 choices=OptionButton.new();top.add_child(choices);choices.item_selected.connect(_select)
 display=SubViewportContainer.new();display.stretch=true;display.stretch_shrink=2;display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;display.size_flags_vertical=Control.SIZE_EXPAND_FILL;layout.add_child(display)
 viewport=SubViewport.new();viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;display.add_child(viewport)
 _visual_cfg=PsxPostFx.load_config(not _smoke)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--psx="):_visual_cfg=PsxPostFx.config_for_preset(arg.trim_prefix("--psx="),str(_visual_cfg.time_mode))
  elif arg.begins_with("--time="):_visual_cfg.time_mode=arg.trim_prefix("--time=")
 _visual_cfg=PsxPostFx.sanitize_config(_visual_cfg)
 _psx_preset=str(_visual_cfg.preset)
 _psx_material=PsxPostFx.create_material(_psx_preset)
 _psx_button.text=PsxPostFx.apply_config(_psx_material,_visual_cfg)
 display.material=_psx_material
 viewport.size_changed.connect(func():PsxPostFx.sync_resolution(_psx_material,viewport))
 call_deferred("_sync_psx_resolution")
 _attach_runtime()
 camera=Camera3D.new();viewport.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=10;camera.far=40;camera.position=Vector3(0.3,0.15,0.1)+GroundSpace3D.camera_direction()*18;camera.look_at(Vector3(0.3,0.15,0.1));camera.current=true
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#234b58");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#c9d6d8");env.environment.ambient_light_energy=0.42;viewport.add_child(env)
 var sun:=DirectionalLight3D.new();viewport.add_child(sun);sun.light_color=Color("#fff0d4");sun.light_energy=1.12;sun.rotation_degrees=Vector3(-46,-32,0);sun.shadow_enabled=true;sun.directional_shadow_max_distance=30
 var scenery:=Node3D.new();viewport.add_child(scenery)
 CornicheVisual.build(scenery, session.config.section("locations").kiosk)
 KioskVisual.build_static_floor(scenery)
 roof=KioskVisual.build_cutaway_roof(scenery)
 atmosphere=KioskAtmosphere.new();viewport.add_child(atmosphere)
 atmosphere.configure(env,sun,roof,session.config.section("atmosphere"),session.config.section("locations").kiosk)
 atmosphere.set_time_mode(str(_visual_cfg.time_mode))
 atmosphere.set_water_pixel_snap(float(_visual_cfg.water_snap))
 hint=Label.new();hint.text_direction=Control.TEXT_DIRECTION_AUTO;layout.add_child(hint)
 status=Label.new();layout.add_child(status)
 touch=MobileControls.new();display.add_child(touch);touch.set_available(true);touch.action_requested.connect(_touch_action)
 touch.available=func():return not _blocked()
 _attach_sheets()
 var vpanel:=PsxPostFx.build_settings_panel(_visual_cfg,_on_visual_config_changed,_on_visual_config_reset)
 _visual_panel=vpanel.panel;_visual_sync=vpanel.sync;add_child(_visual_panel)
 if "--visuals-panel" in OS.get_cmdline_user_args():_visual_panel.visible=true
 locale.changed.connect(func():UiText.refresh_tree(_sheets))
 # Seed a repeatable claim only in the deterministic smoke test.
 if _smoke:
  _seed_smoke_visit()
 _ready_to_play=true
 if _smoke:call_deferred("_run_smoke")
func _attach_runtime()->void:
 runtime=KioskActors3D.new();viewport.add_child(runtime);assert(runtime.configure(session).ok)
 router=InteractionRouter.new(session,runtime.geometry,text,func(nearby: bool):return runtime.geometry.interaction_targets(session,nearby))
 router.touch_controls=true
 session.build.changed.connect(_refresh_preview)
func _attach_sheets()->void:
 _modals=ModalCoordinator.new()
 _sheets=Control.new();add_child(_sheets);_sheets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);_sheets.mouse_filter=Control.MOUSE_FILTER_IGNORE
 _inventory=InventoryPanel.new();_recipes=RecipePanel.new();_payment=PaymentPanel.new();_visitor=VisitorPanel.new()
 for pair in [["inventory",_inventory],["recipes",_recipes],["payment",_payment],["visitor",_visitor]]:
  var panel: Control=pair[1]
  _sheets.add_child(panel);panel.configure(text,session);_modals.register(pair[0],panel)
  panel.visibility_changed.connect(func():
   if _modals.blocking():touch.reset())
 _recipes.action_feedback.connect(func(result: ActionResult):_result=text.outcome(result))
 _payment.completed.connect(func(result: ActionResult):_result=text.outcome(result))
 _payment.withdrawn.connect(func(result: ActionResult):_result=text.outcome(result))
 _dialogue=DialoguePanel.new();_sheets.add_child(_dialogue);_dialogue.configure(text)
 _dialogue.choice_selected.connect(func(id: StringName, choice: StringName):_result=text.outcome(session.narrative.choose(id,choice)))
 _dialogue.advance_requested.connect(func():_result=text.outcome(session.personal.advance()))
 _dialogue.group_advance_requested.connect(func(id: StringName):_result=text.outcome(session.narrative.advance_manual(id)))
 _dialogue.group_leave_requested.connect(func(id: StringName):session.narrative.leave_peer(id))
 _dialogue.leave_requested.connect(func():session.personal.leave();_present_dialogue())
 _dialogue.topic_selected.connect(_select_topic)
 UiText.refresh_tree(_sheets)
func _select_topic(key: String)->void:
 if _blocked():return
 _dispatching=true
 var result:=await session.personal.select_topic(key)
 _dispatch_result(result)
 _dispatching=false
 _present_dialogue()
func _present_dialogue()->void:
 if _modals.blocking() or session.build.active or _loading:
  _dialogue.hide();return
 if session.personal.active():
  _dialogue.present_personal(session.personal.view(),session.narrative);return
 var focused:=session.narrative.focused_session()
 var speaker_name: String=""
 if focused!=null and focused.context_extra.has("peer_id"):
  var actor:=str(focused.current.speaker_id)
  speaker_name=LocalizedNarrative.speaker(actor,session.tuning.display_name(actor,str(session.presence.profile(StringName(actor)).get("name",actor))))
 _dialogue.present(focused,session.narrative.choices(focused),speaker_name)
func _blocked()->bool:
 return _loading or _dispatching or _modals.blocking()
func _request_save()->void:
 if OS.has_feature("web") or _blocked() or session.build.active or _save_pending:return
 _save.save_at_boundary(session)
func _request_load()->void:
 if OS.has_feature("web") or _blocked() or session.build.active or _save_pending:return
 _loading=true;touch.reset()
 var was_running:=session.running
 session.running=false
 var result:=await _save.load_candidate(session.config)
 if not result.ok:
  session.running=was_running;_result=text.outcome(result);_loading=false;return
 var candidate: GameSession=result.details.session
 if candidate.location_id!=&"kiosk":
  candidate.queue_free();session.running=was_running;_result=text.text("action_unavailable");_loading=false;return
 # The old presentation must be removed before rebinding callbacks and UI.
 _ready_to_play=false
 _sheets.hide();_sheets.queue_free();runtime.free();session.queue_free()
 session=candidate;actors.clear();props=null;preview=null;revision=-1
 _attach_runtime();_attach_sheets()
 session.running=was_running
 _result=text.text("success");_ready_to_play=true;_loading=false
func _seed_smoke_visit()->void:
 var visitor:=session.visitors.spawn(&"mahmoud");visitor.phase=&"staying";visitor.pose.ground=Vector2(-7,2.8);visitor.destination=session.visitors.seat_catalog.lookup("chair_1:seat").access
 var claims: Dictionary={str(visitor.id):{"seat":"chair_1:seat","seated":false,"decided":true,"willing":true,"tries":1,"remaining":0.0}}
 assert(session.visitors.seating.restore(claims,session.visitors.visits).ok)
func _box(parent: Node3D, p: Vector3, s: Vector3, color: Color)->MeshInstance3D:
 var node:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=s
 var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.roughness=0.9;mesh.material=mat
 node.mesh=mesh;node.position=p;parent.add_child(node);return node
func _prop(record: Dictionary)->void:
 var g: Array=record.ground;var s: Array=record.get("size",[0.5,0.5,0.8]);var h:=float(record.get("height_offset",0.0));var id:=str(record.get("instance_id",""))
 if id.is_empty():return
 var c:=Color("#a57548") if id.begins_with("counter_") else Color("#d1d5cb") if id=="kiosk_fridge" else Color("#5e8190") if id=="table_1" else Color("#b68d62") if id.begins_with("chair_") else Color("#586765")
 _box(props,Vector3(g[0],h+float(s[2])/2,g[1]),Vector3(s[0],s[2],s[1]),c)
 for child in record.get("children",[]):_prop(child)
func _refresh_visuals()->void:
 if revision==session.spaces.revision:return
 revision=session.spaces.revision
 if is_instance_valid(props):runtime.remove_child(props);props.queue_free()
 props=Node3D.new();runtime.add_child(props)
 KioskVisual.build_dynamic_kiosk(props,session,runtime.geometry)
func _refresh_preview()->void:
 if is_instance_valid(preview):preview.queue_free();preview=null
 if not session.build.active or session.build.request==null:return
 var request:=session.build.request
 var space: Dictionary=session.spaces.definitions().locations.kiosk
 var item:=session.items.get_item(request.instance_id)
 var definition:=session.items.definition(StringName(item.definition_id))
 var rect:=GridPlacementRules.footprint(request.snapshot(),definition,space)
 var height:=0.025
 if request.host_id!=&"":
  height+=float(session.items.definition(StringName(session.items.get_item(request.host_id).definition_id)).get("height",0.96))
 preview=_box(runtime,GroundSpace3D.world(rect.get_center(),height),Vector3(rect.size.x,0.04,rect.size.y),Color("#429a78") if session.build.last_result.ok else Color("#d15e53"))
 preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _actor(id: String,motor: ActorMotor3D, sitting: Dictionary)->void:
 if not actors.has(id) or not is_instance_valid(actors[id]):
  var visual:=Node3D.new();motor.add_child(visual);actors[id]=visual
  var c:=Color("#d9d3b7") if id=="player" else Color("#4e7792")
  for x in [-0.1,0.1]:_box(visual,Vector3(x,0.35,0),Vector3(0.15,0.7,0.19),Color("#39424b"))
  _box(visual,Vector3(0,1.0,0),Vector3(0.38,0.6,0.26),c);_box(visual,Vector3(0,1.48,0),Vector3(0.25,0.35,0.24),Color("#b88b6d"))
 var visual: Node3D=actors[id];var facing:=motor.pose.facing
 visual.rotation.y=atan2(facing.x,facing.y)
 visual.position=Vector3.ZERO
 if not sitting.is_empty():
  visual.position=GroundSpace3D.world(sitting.anchor-motor.pose.ground,float(sitting.height)-0.7)
func _physics_process(delta: float)->void:
 if not _ready_to_play or _loading:return
 var d:=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
 if not _smoke:advance(d+touch.direction(),delta)
func advance(screen_input: Vector2,delta: float)->void:
 var service:=session.visitors
 if _blocked() or session.build.active:screen_input=Vector2.ZERO
 if _smoke:
  runtime.step_screen(screen_input.limit_length(1.0),camera,delta)
  service.seating.step(delta,service.visits,service.meetings,func(_id):return true,session.service.pending_for,service.route_reachable,func(_p,_id):return true,service.sight_clear)
 else:
  runtime.advance_simulation(GroundSpace3D.screen_direction(screen_input.limit_length(1.0),camera),delta)
 _save.boundary(session)
 _present_dialogue()
 for id in actors.keys():
  if id!="player" and not runtime.motors.has(id):actors.erase(id)
 _refresh_visuals()
 if is_instance_valid(atmosphere):atmosphere.step(session,props,delta)
 _actor("player",runtime.player,session.seat_use.player_slot())
 for id in runtime.motors:_actor(str(id),runtime.motors[id],service.seating.slot_for(StringName(id)) if service.seating.seated(StringName(id)) else {})
 roof.visible=not _roof_auto or session.spaces.building_at(&"kiosk",session.player_ground)==&""
 _status_counter+=delta
 if _status_counter>=0.15:
  _status_counter=0
  var target:=router.nearest();hint.text=target.primary if target!=null and not _blocked() else "—"
  status.text="3D qualification | Day %d %02d:%02d | rev %d | %s"%[session.clock.day,floori(session.clock.minutes/60.0),int(session.clock.minutes)%60,revision,_result]
func interact(secondary: bool)->void:
 if _blocked() or session.build.active or not _ready_to_play:return
 _dispatching=true
 var result:=await router.execute(secondary)
 _dispatch_result(result)
 _dispatching=false
 _present_dialogue()
func _dispatch_result(result: ActionResult)->void:
 if result.ok and result.details.has("show_payment"):_payment.present(StringName(result.details.show_payment))
 elif result.ok and result.details.has("show_visitor"):_visitor.present(StringName(result.details.show_visitor))
 elif result.ok and result.details.has("show_recipes"):_recipes.present(StringName(result.details.show_recipes))
 elif result.ok and result.details.get("show_inventory",false):_inventory.open()
 else:_result=text.outcome(result) if result.details.is_empty() else str(result.details)
func _touch_action(action: StringName)->void:
 match action:
  &"interact_primary":interact(false)
  &"interact_secondary":interact(true)
  &"cancel":_cancel()
func _unhandled_key_input(event: InputEvent)->void:
 if not event is InputEventKey or not event.pressed or event.echo:return
 match event.physical_keycode:
  KEY_E:interact(false)
  KEY_Q:interact(true)
  KEY_ESCAPE:_cancel()
func _input(event: InputEvent)->void:
 if not _ready_to_play or _blocked() or not session.build.active:return
 if not ((event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)):return
 if not display.get_global_rect().has_point(event.position):return
 # Touch controls have their own surface; avoid treating those presses as building input.
 if event is InputEventScreenTouch and (event.position.x<160 or event.position.x>size.x-200) and event.position.y>display.get_global_rect().end.y-150:return
 var pixel: Vector2=(event.position-display.global_position)*Vector2(viewport.size)/display.size
 var ground: Variant=GroundSpace3D.pick_ground(camera,pixel)
 if ground==null:return
 preview_ground(ground);get_viewport().set_input_as_handled()
func preview_ground(ground: Vector2)->ActionResult:
 if session.build.request==null:return session.build.select_at(ground)
 var space: Dictionary=session.spaces.definitions().locations.kiosk
 var cell:=Vector2i(((ground-Vector2(space.origin[0],space.origin[1]))/float(space.cell_size)).round())
 var r:=session.build.request
 var result:=session.build.preview(cell,r.rotation,r.host_id,r.slot_id);_result=text.outcome(result);return result
func _begin_build()->void:
 if _blocked():return
 session.build.begin(&"kiosk");choices.clear();choices.add_item("Select piece")
 for item in session.build.choices():choices.add_item(str(item.id));choices.set_item_metadata(choices.item_count-1,item.id)
func _select(index: int)->void:
 if index>0:_result=text.outcome(session.build.select(StringName(choices.get_item_metadata(index))))
func _rotate()->void:
 var r:=session.build.request
 if r!=null:_result=text.outcome(session.build.preview(r.cell,posmod(r.rotation+1,4),r.host_id,r.slot_id))
func _confirm()->void:
 _result=text.outcome(session.build.confirm())
func _store()->void:
 _result=text.outcome(session.build.store_selected())
func _cancel()->void:
 if _modals.blocking():_modals.close_active();return
 if _loading or _dispatching:return
 if session.personal.active():session.personal.leave();_present_dialogue();return
 var focused:=session.narrative.focused_session()
 if focused!=null and focused.context_extra.get("peer_participating",false):session.narrative.leave_peer(focused.id);_present_dialogue();return
 session.build.cancel();choices.clear()
func _run_smoke()->void:
 await get_tree().physics_frame
 var start:=session.player_ground
 # Exercise the actual touch-pad handler with a synthetic finger.
 var press:=InputEventScreenTouch.new();press.index=7;press.pressed=true;press.position=touch._pad.get_global_rect().get_center()+Vector2(50,0)
 touch._input(press);assert(touch.direction().x>0.5)
 for i in range(8):
  advance(touch.direction(),1.0/60.0);await get_tree().physics_frame
 press.pressed=false;touch._input(press);assert(touch.direction().is_zero_approx())
 assert(session.player_ground.distance_to(start)>0.2)
 var visitor: VisitState=session.visitors.visits.values()[0]
 var before:=visitor.pose.ground
 for i in range(8):
  advance(Vector2.ZERO,1.0/60.0);await get_tree().physics_frame
 assert(visitor.pose.ground.distance_to(before)>0.1)
 _begin_build();assert(session.build.select(&"chair_1").ok)
 var revision_before:=session.spaces.revision
 # Use the same pixel-to-ground picking handler as live mouse/touch.
 var pixel:=camera.unproject_position(GroundSpace3D.world(Vector2(-6,1)))
 var click:=InputEventMouseButton.new();click.pressed=true;click.button_index=MOUSE_BUTTON_LEFT
 click.position=display.global_position+pixel*display.size/Vector2(viewport.size)
 _input(click);assert(session.build.last_result.ok);assert(session.build.request.cell==Vector2i(-24,4));assert(session.spaces.revision==revision_before)
 assert(is_instance_valid(preview))
 _rotate();assert(session.build.last_result.ok);_confirm();assert(session.spaces.revision>revision_before);_cancel()
 for i in range(240):
  advance(Vector2.ZERO,1.0/60.0);await get_tree().physics_frame
  if session.visitors.seating.seated(visitor.id):break
 assert(session.visitors.seating.seated(visitor.id))
 assert(not session.spaces.store(&"chair_1").ok)
 locale.set_locale("en");var english:=router.nearest();assert(english!=null and not english.primary.is_empty())
 locale.set_locale("ar_EG");var arabic:=router.nearest();assert(arabic!=null and arabic.id==english.id and not arabic.primary.is_empty())
 locale.set_locale("en")
 advance(Vector2.ZERO,0.2)
 for i in range(3):await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var args:=OS.get_cmdline_user_args()
 for arg in args:
  if arg.begins_with("--capture="):assert(get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--capture="))==OK)
 print("LIVE_3D_SMOKE_PASS player=",session.player_ground," visitor=",visitor.pose.ground," target=",english.id," revision=",session.spaces.revision)
 await _smoke_sheets_and_save()
 await _smoke_dialogue_payment()
 get_tree().quit()

func _smoke_sheets_and_save()->void:
 # Stage the player within reach of a station to isolate actual modal dispatch.
 runtime.player.teleport(&"kiosk",Vector2(-0.188916,-0.811084))
 var target:=router.nearest();assert(target!=null and target.id==&"surface:counter_5")
 await interact(true);assert(_recipes.visible and _modals.active_id()=="recipes")
 var locked:=session.player_ground
 advance(Vector2.RIGHT,1.0/60.0);assert(session.player_ground==locked)
 locale.set_locale("ar_EG")
 assert(_recipes.layout_direction==Control.LAYOUT_DIRECTION_RTL)
 locale.set_locale("en");_cancel();assert(not _modals.blocking())
 runtime.player.teleport(&"kiosk",Vector2(1.2,-1.0))
 target=router.nearest();print("3D_MODAL_NEAREST ",target.id if target else "none")
 assert(target!=null and target.id==&"storage:kiosk_fridge")
 await interact(false);assert(_inventory.visible and _modals.active_id()=="inventory")
 _cancel();assert(not _modals.blocking())
 var old:=session
 var placement:=session.spaces.placement(&"chair_1").duplicate(true)
 var saved_ground:=session.player_ground
 # An absent save must not replace/reset the running session.
 assert(not _save.store.has_save());await _request_load();assert(session==old and not _loading)
 assert(session.player_ground==saved_ground)
 _request_save();assert(not _save_pending and _save.store.has_save())
 runtime.player.teleport(&"kiosk",Vector2(-0.5,-0.5))
 await _request_load();assert(session!=old and not _loading)
 assert(session.player_ground.is_equal_approx(saved_ground))
 assert(StableJson.stringify(session.spaces.placement(&"chair_1"))==StableJson.stringify(placement))
 assert(runtime.player.pose==session.player_pose)
 assert(_inventory._session==session and _recipes._session==session)
 advance(Vector2.ZERO,1.0/60.0)
 assert(runtime.motors.size()==session.visitors.visits.size())
 await interact(false);assert(_inventory.visible and _modals.active_id()=="inventory")
 for i in range(3):await get_tree().process_frame
 await RenderingServer.frame_post_draw
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture="):
   var path:=arg.trim_prefix("--capture=").get_basename()+"-inventory.png"
   assert(get_viewport().get_texture().get_image().save_png(path)==OK)
 _cancel()
 print("LIVE_3D_MODAL_SAVE_PASS pose=",session.player_ground," slot=",_save.store.root)

func _smoke_dialogue_payment()->void:
 # Stage a real visitor and order at a clear public spot; no claim of autonomous arrival.
 runtime.player.teleport(&"kiosk",Vector2(0,3))
 var visit:=session.visitors.spawn(&"farid")
 assert(visit!=null)
 visit.phase=&"staying";visit.pose.ground=Vector2(0.6,3);visit.destination=visit.pose.ground
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"tea/cup/here")
 var order:=session.service.place_order(visit.id,&"tea")
 assert(order!=null)
 visit.order_id=order.id;visit.food_id=&"tea";visit.shopping_state=&"pending";session._sync_experience(visit.id,order.id)
 advance(Vector2.ZERO,1.0/60.0)
 var target:=router.nearest();assert(target!=null and target.visit_id==visit.id)
 await interact(false)
 assert(session.personal.active() and _dialogue.visible)
 locale.set_locale("ar_EG");_present_dialogue();assert(_dialogue.layout_direction==Control.LAYOUT_DIRECTION_RTL)
 locale.set_locale("en");_present_dialogue()
 _press_topic("order_review")
 for i in range(3):await get_tree().process_frame
 assert(_payment.visible and _modals.active_id()=="payment" and not session.personal.active())
 assert(session.service.decision_visit()==visit.id)
 var money:=session.wallet.balance
 var before:=session.service.snapshot()
 _cancel();assert(not _payment.visible and session.service.decision_visit()==&"")
 assert(session.service.snapshot()==before and session.wallet.balance==money)
 await interact(false);assert(session.personal.active())
 _press_topic("order_recall")
 for i in range(120):
  await get_tree().process_frame
  if not _dispatching:break
 assert(not _dispatching)
 var conversation: ConversationSession=session.personal.view().get("conversation")
 assert(conversation!=null and conversation.encounter_id==&"orders")
 assert(is_instance_valid(_dialogue._current_line) and not _dialogue._current_line.text.is_empty())
 _cancel();assert(not session.personal.active() and not _dialogue.visible)
 # Prepare the ordered drink using the existing workflow, then route and settle it.
 runtime.player.teleport(&"kiosk",Vector2(-1.5,-0.3))
 var started:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8})
 assert(started.ok)
 var recipe: Dictionary=session.config.section("recipe_workflows").tea
 var id:=StringName(started.details.job_id)
 for index in range(2):
  var seconds:=float(recipe.steps[index].duration)/float(recipe.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  assert(session.workflow.act(id,&"add_tea" if index==0 else &"pour").ok)
 assert(session.cooking.held_item()!=null)
 runtime.player.teleport(&"kiosk",Vector2(0,3))
 await interact(false)
 assert(_payment.visible and _modals.active_id()=="payment")
 assert(session.service.decision_visit()==visit.id)
 for i in range(3):await get_tree().process_frame
 await RenderingServer.frame_post_draw
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture="):assert(get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--capture=").get_basename()+"-payment.png")==OK)
 var paid:=_payment._choices.get_child(0) as Button
 assert(paid!=null);paid.pressed.emit()
 assert(not _payment.visible and session.service.decision_visit()==&"")
 assert(order.status==&"delivered" and order.settlement==&"paid" and order.payment>0)
 assert(session.wallet.balance==money+order.payment and session.cooking.held_item()==null)
 print("LIVE_3D_DIALOGUE_PAYMENT_PASS order=",order.id," paid=",order.payment)

func _press_topic(key: String)->void:
 var label: String=""
 for topic in session.personal.view().topics:
  if topic.key==key:label=OutingText.manual_topic(topic)
 assert(not label.is_empty())
 var pager:=_dialogue._choice_pager
 assert(is_instance_valid(pager))
 for index in range(pager._controls.size()):
  var child:=pager._controls[index] as Button
  if child!=null and child.text==label:
   pager.select(index);assert(child.visible);child.pressed.emit();return
 assert(false,"Topic button missing: "+key)

func _sync_psx_resolution()->void:
 PsxPostFx.sync_resolution(_psx_material,viewport)
func _toggle_visual_panel()->void:
 if is_instance_valid(_visual_panel):_visual_panel.visible=not _visual_panel.visible
func _on_visual_config_changed(cfg: Dictionary)->void:
 _visual_cfg=PsxPostFx.sanitize_config(cfg)
 _psx_preset=str(_visual_cfg.preset)
 if _psx_material!=null:_psx_button.text=PsxPostFx.apply_config(_psx_material,_visual_cfg)
 if is_instance_valid(atmosphere):
  atmosphere.set_time_mode(str(_visual_cfg.time_mode))
  atmosphere.set_water_pixel_snap(float(_visual_cfg.water_snap))
 if not _smoke:PsxPostFx.save_config(_visual_cfg)
func _on_visual_config_reset()->Dictionary:
 var defaults:=PsxPostFx.default_config()
 _on_visual_config_changed(defaults)
 return defaults
func set_psx_preset(preset_id: String)->void:
 var next:=PsxPostFx.config_for_preset(preset_id,str(_visual_cfg.get("time_mode","auto")))
 _on_visual_config_changed(next)
 if _visual_sync.is_valid():_visual_sync.call(_visual_cfg)
func set_time_mode(mode: String)->void:
 _visual_cfg.time_mode=mode
 _on_visual_config_changed(_visual_cfg)
 if _visual_sync.is_valid():_visual_sync.call(_visual_cfg)
func _cycle_psx()->void:
 set_psx_preset(PsxPostFx.next_preset(_psx_preset))
