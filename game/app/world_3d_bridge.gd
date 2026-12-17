class_name World3DBridge
extends CanvasLayer
## Opt-in 3D world presentation bridge for Main (supports both Kiosk and Rooftop).
## Strictly presentation-only: reads authoritative GameSession state and never duplicates gameplay truth.

const CornicheVisual = preload("res://tests/qualification/corniche_visual_r1.gd")
const KioskVisual = preload("res://tests/qualification/kiosk_visual_3d.gd")
const RooftopVisual = preload("res://tests/qualification/rooftop_visual_3d.gd")
const RooftopActors = preload("res://game/world/three_d/rooftop_actors_3d.gd")
const PsxPostFx = preload("res://tests/qualification/psx_post_fx.gd")
const KioskAtmosphere = preload("res://tests/qualification/kiosk_atmosphere_3d.gd")
const FELUCCA_GLB = preload("res://assets/three_d/kiosk/nile_felucca.glb")

var display: SubViewportContainer
var viewport: SubViewport
var camera: Camera3D
var runtime: Node3D
var atmosphere: Node3D
var roof: Node3D
var rooftop_roof: Node3D
var props: Node3D
var preview: MeshInstance3D
var actors: Dictionary = {}
var revision: int = -1
var roof_auto: bool = true

var _session: GameSession
var _location_id: StringName = &""
var _kiosk_scenery: Node3D
var _rooftop_scenery: Node3D
var _rooftop_lights: Array = []
var _city_lit_mat: StandardMaterial3D
var _felucca: Node3D
var _anim_time: float = 0.0
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _psx_material: ShaderMaterial
var _visual_cfg: Dictionary = {}
var _visual_panel: Control
var _visual_sync: Callable
var _visual_toggle_btn: Button
var _ui_overlay: CanvasLayer
var _active: bool = false

func configure(session: GameSession, ui_parent: Node = null) -> void:
 _session = session
 layer = 0
 display = SubViewportContainer.new()
 display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 display.stretch = true
 display.stretch_shrink = 2
 display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 display.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(display)

 viewport = SubViewport.new()
 viewport.own_world_3d = true
 viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
 display.add_child(viewport)

 _visual_cfg = PsxPostFx.load_config(true)
 _visual_cfg.time_mode = "live"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--psx="): _visual_cfg = PsxPostFx.config_for_preset(arg.trim_prefix("--psx="), _visual_cfg)
  elif arg.begins_with("--time="): _visual_cfg.time_mode = arg.trim_prefix("--time=")
 _visual_cfg = PsxPostFx.sanitize_config(_visual_cfg)
 _psx_material = PsxPostFx.create_material(str(_visual_cfg.preset))
 PsxPostFx.apply_config(_psx_material, _visual_cfg)
 display.material = _psx_material
 viewport.size_changed.connect(func(): PsxPostFx.sync_resolution(_psx_material, viewport))
 call_deferred("_sync_psx_resolution")

 camera = Camera3D.new()
 viewport.add_child(camera)
 camera.projection = Camera3D.PROJECTION_ORTHOGONAL
 camera.size = 10.0
 camera.far = 85.0
 _frame_camera(Vector3(0.3, 0.15, 0.1), 10.0)
 camera.current = true

 _env = WorldEnvironment.new()
 _env.environment = Environment.new()
 _env.environment.background_mode = Environment.BG_COLOR
 _env.environment.background_color = Color("#234b58")
 _env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 _env.environment.ambient_light_color = Color("#c9d6d8")
 _env.environment.ambient_light_energy = 0.42
 viewport.add_child(_env)

 _sun = DirectionalLight3D.new()
 viewport.add_child(_sun)
 _sun.light_color = Color("#fff0d4")
 _sun.light_energy = 1.12
 _sun.rotation_degrees = Vector3(-46, -32, 0)
 _sun.shadow_enabled = true
 _sun.directional_shadow_max_distance = 32.0

 # Static scenery root 1: Corniche & Kiosk
 _kiosk_scenery = Node3D.new()
 viewport.add_child(_kiosk_scenery)
 CornicheVisual.build(_kiosk_scenery, session.config.section("locations").kiosk)
 KioskVisual.build_static_floor(_kiosk_scenery)
 roof = KioskVisual.build_cutaway_roof(_kiosk_scenery)
 _felucca = FELUCCA_GLB.instantiate()
 _felucca.position = Vector3(-1.5, -0.78, -6.8)
 _felucca.rotation.y = deg_to_rad(6.0)
 _kiosk_scenery.add_child(_felucca)
 _kiosk_scenery.visible = false

 # Static scenery root 2: Cairo Rooftop Home
 _rooftop_scenery = Node3D.new()
 viewport.add_child(_rooftop_scenery)
 var roof_handles := RooftopVisual.build_static_terrace(_rooftop_scenery, session.config.section("locations").rooftop)
 rooftop_roof = roof_handles.roof
 _rooftop_lights = roof_handles.lights
 _city_lit_mat = roof_handles.get("city_lit_mat")
 _rooftop_scenery.visible = false

 atmosphere = KioskAtmosphere.new()
 viewport.add_child(atmosphere)
 atmosphere.configure(_env, _sun, roof, session.config.section("atmosphere"), session.config.section("locations").kiosk)
 atmosphere.set_time_mode(str(_visual_cfg.time_mode))
 atmosphere.apply_water_config(_visual_cfg)

 var overlay_host: Node = ui_parent
 if overlay_host == null:
  _ui_overlay = CanvasLayer.new()
  _ui_overlay.layer = 12
  add_child(_ui_overlay)
  overlay_host = _ui_overlay
 var vpanel := PsxPostFx.build_settings_panel(_visual_cfg, _on_visual_config_changed, _on_visual_config_reset)
 _visual_panel = vpanel.panel
 _visual_sync = vpanel.sync
 overlay_host.add_child(_visual_panel)
 _visual_panel.visible = "--visuals-panel" in OS.get_cmdline_user_args()

 _visual_toggle_btn = Button.new()
 _visual_toggle_btn.text = "3D Visuals"
 _visual_toggle_btn.focus_mode = Control.FOCUS_NONE
 _visual_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
 _visual_toggle_btn.offset_left = -124
 _visual_toggle_btn.offset_right = -12
 _visual_toggle_btn.offset_top = -42
 _visual_toggle_btn.offset_bottom = -10
 _visual_toggle_btn.pressed.connect(toggle_visuals_panel)
 overlay_host.add_child(_visual_toggle_btn)

 visible = false
 _visual_toggle_btn.visible = false

func _frame_camera(target: Vector3, ortho_size: float) -> void:
 camera.size = ortho_size
 camera.position = target + GroundSpace3D.camera_direction() * 18.0
 camera.look_at(target)

func is_active() -> bool:
 return _active and is_instance_valid(runtime)

func geometry() -> LocationGeometry3D:
 return runtime.geometry if is_instance_valid(runtime) else null

func activate(session: GameSession) -> ActionResult:
 _session = session
 var loc := session.location_id
 if not (loc in [&"kiosk", &"rooftop"]):
  return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"invalid_destination")
 if is_instance_valid(runtime):
  deactivate()
 _location_id = loc
 session.motion_step = Callable()
 if loc == &"kiosk":
  runtime = KioskActors3D.new()
  _kiosk_scenery.visible = true
  _rooftop_scenery.visible = false
  if is_instance_valid(atmosphere): atmosphere.visible = true
  _frame_camera(Vector3(0.3, 0.15, 0.1), 10.0)
 else:
  runtime = RooftopActors.new()
  _kiosk_scenery.visible = false
  _rooftop_scenery.visible = true
  if is_instance_valid(atmosphere): atmosphere.visible = false
  _frame_camera(Vector3(0.0, 0.15, 0.55), 11.2)
 viewport.add_child(runtime)
 var res: ActionResult = runtime.configure(session)
 if not res.ok:
  runtime.queue_free()
  runtime = null
  return res
 actors.clear()
 props = null
 preview = null
 revision = -1
 if not session.build.changed.is_connected(refresh_preview):
  session.build.changed.connect(refresh_preview)
 _active = true
 visible = true
 viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
 if is_instance_valid(_visual_toggle_btn): _visual_toggle_btn.visible = true
 _refresh_visuals()
 call_deferred("_sync_psx_resolution")
 return ActionResult.success()

func deactivate() -> void:
 _active = false
 _location_id = &""
 visible = false
 if is_instance_valid(_kiosk_scenery): _kiosk_scenery.visible = false
 if is_instance_valid(_rooftop_scenery): _rooftop_scenery.visible = false
 if is_instance_valid(_visual_panel): _visual_panel.visible = false
 if is_instance_valid(_visual_toggle_btn): _visual_toggle_btn.visible = false
 if is_instance_valid(viewport):
  viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
 if is_instance_valid(_session) and _session.build.changed.is_connected(refresh_preview):
  _session.build.changed.disconnect(refresh_preview)
 if is_instance_valid(runtime):
  runtime.free()
 runtime = null
 actors.clear()
 props = null
 preview = null
 revision = -1

func toggle_visuals_panel() -> void:
 if not _active or not is_instance_valid(_visual_panel): return
 _visual_panel.visible = not _visual_panel.visible
 if _visual_panel.visible and _visual_sync.is_valid():
  _visual_sync.call(_visual_cfg)

func step(screen_input: Vector2, delta: float) -> void:
 if not is_active(): return
 runtime.step_screen(screen_input.limit_length(1.0), camera, delta)

func present(session: GameSession, delta: float) -> void:
 if not is_active(): return
 for id in actors.keys():
  if id != "player" and not runtime.motors.has(id): actors.erase(id)
 _refresh_visuals()
 if is_instance_valid(atmosphere):
  atmosphere.step(session, props, delta)
 _anim_time += delta
 if _location_id == &"kiosk" and is_instance_valid(_felucca):
  var fx := fposmod(_anim_time * 0.42 + 16.5, 32.0) - 16.0
  _felucca.position.x = fx
  _felucca.position.y = -0.78 + sin(_anim_time * 1.9) * 0.035
  _felucca.rotation.z = sin(_anim_time * 1.4) * 0.025
 if _location_id == &"rooftop":
  var warm := _rooftop_warm_energy(session)
  for light in _rooftop_lights:
   if is_instance_valid(light): light.light_energy = warm
  if is_instance_valid(_city_lit_mat):
   _city_lit_mat.emission_energy_multiplier = 1.65 if warm > 0.5 else 0.0
   _city_lit_mat.albedo_color = Color("#ffcf7a") if warm > 0.5 else Color("#24333a")
  if is_instance_valid(props):
   for child in props.get_children():
    var blades := child.get_node_or_null("FanBlades")
    if blades != null: blades.rotation.z += delta * 14.0
 _actor("player", runtime.player, session.seat_use.player_slot())
 if _location_id == &"kiosk":
  var service := session.visitors
  for id in runtime.motors:
   _actor(str(id), runtime.motors[id], service.seating.slot_for(StringName(id)) if service.seating.seated(StringName(id)) else {})
  if is_instance_valid(roof):
   roof.visible = not roof_auto or session.spaces.building_at(&"kiosk", session.player_ground) == &""
 else:
  for id in runtime.motors:
   var gid := StringName(id)
   _actor(str(id), runtime.motors[id], session.seat_use.guest_slot() if session.seat_use.guest_seated(gid) else {})
  if is_instance_valid(rooftop_roof):
   rooftop_roof.visible = not roof_auto or session.spaces.building_at(&"rooftop", session.player_ground) == &""

func _rooftop_warm_energy(session: GameSession) -> float:
 var mode := str(_visual_cfg.get("time_mode", "live"))
 if mode == "night": return 1.85
 if mode == "dusk": return 1.15
 if mode == "day": return 0.15
 var h := float(session.clock.minutes) / 60.0
 if h >= 18.5 or h < 6.0: return 1.85
 if h >= 16.5 or h < 7.0: return 1.05
 return 0.15

func project_ground(ground: Vector2, height: float = 1.8) -> Vector2:
 if not is_active() or not is_instance_valid(camera) or not is_instance_valid(display):
  return Vector2.ZERO
 var vp_pos := camera.unproject_position(GroundSpace3D.world(ground, height))
 var vp_size := Vector2(viewport.size)
 if vp_size.x <= 0.0 or vp_size.y <= 0.0: return vp_pos
 return display.global_position + Vector2(vp_pos.x * display.size.x / vp_size.x, vp_pos.y * display.size.y / vp_size.y)

func screen_to_ground(screen_pos: Vector2) -> Vector2:
 if not is_active() or not is_instance_valid(camera) or not is_instance_valid(display):
  return Vector2.ZERO
 var vp_size := Vector2(viewport.size)
 if display.size.x <= 0.0 or display.size.y <= 0.0: return Vector2.ZERO
 var local := screen_pos - display.global_position
 var vp_pos := Vector2(local.x * vp_size.x / display.size.x, local.y * vp_size.y / display.size.y)
 var origin := camera.project_ray_origin(vp_pos)
 var normal := camera.project_ray_normal(vp_pos)
 var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, normal)
 if hit == null: return _session.player_ground if is_instance_valid(_session) else Vector2.ZERO
 var p: Vector3 = hit
 return Vector2(p.x, p.z)

func refresh_preview() -> void:
 if is_instance_valid(preview):
  preview.queue_free()
  preview = null
 if not is_active() or not _session.build.active or _session.build.request == null: return
 var request := _session.build.request
 var space: Dictionary = _session.spaces.definitions().locations[str(_location_id)]
 var item := _session.items.get_item(request.instance_id)
 var definition := _session.items.definition(StringName(item.definition_id))
 var rect := GridPlacementRules.footprint(request.snapshot(), definition, space)
 var height := 0.025
 if request.host_id != &"":
  height += float(_session.items.definition(StringName(_session.items.get_item(request.host_id).definition_id)).get("height", 0.96))
 preview = _box(runtime, GroundSpace3D.world(rect.get_center(), height), Vector3(rect.size.x, 0.04, rect.size.y), Color("#429a78") if _session.build.last_result.ok else Color("#d15e53"))
 preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _refresh_visuals() -> void:
 if not is_active() or revision == _session.spaces.revision: return
 revision = _session.spaces.revision
 if is_instance_valid(props):
  runtime.remove_child(props)
  props.queue_free()
 props = Node3D.new()
 runtime.add_child(props)
 if _location_id == &"kiosk":
  KioskVisual.build_dynamic_kiosk(props, _session, runtime.geometry)
 else:
  RooftopVisual.build_dynamic_rooftop(props, _session, runtime.geometry)

func _actor(id: String, motor: ActorMotor3D, sitting: Dictionary) -> void:
 if not actors.has(id) or not is_instance_valid(actors[id]):
  var visual := Node3D.new()
  motor.add_child(visual)
  actors[id] = visual
  var c := Color("#d9d3b7") if id == "player" else Color("#4e7792")
  for x in [-0.1, 0.1]: _box(visual, Vector3(x, 0.35, 0), Vector3(0.15, 0.7, 0.19), Color("#39424b"))
  _box(visual, Vector3(0, 1.0, 0), Vector3(0.38, 0.6, 0.26), c)
  _box(visual, Vector3(0, 1.48, 0), Vector3(0.25, 0.35, 0.24), Color("#b88b6d"))
 var visual: Node3D = actors[id]
 var facing := motor.pose.facing
 visual.rotation.y = atan2(facing.x, facing.y)
 visual.position = Vector3.ZERO
 if not sitting.is_empty():
  visual.position = GroundSpace3D.world(sitting.anchor - motor.pose.ground, float(sitting.height) - 0.7)

func _box(parent: Node3D, p: Vector3, s: Vector3, color: Color) -> MeshInstance3D:
 var node := MeshInstance3D.new()
 var mesh := BoxMesh.new()
 mesh.size = s
 var mat := StandardMaterial3D.new()
 mat.albedo_color = color
 mat.roughness = 0.9
 mesh.material = mat
 node.mesh = mesh
 node.position = p
 parent.add_child(node)
 return node

func _sync_psx_resolution() -> void:
 if is_instance_valid(_psx_material) and is_instance_valid(viewport):
  PsxPostFx.sync_resolution(_psx_material, viewport)

func _on_visual_config_changed(next_cfg: Dictionary) -> void:
 _visual_cfg = PsxPostFx.sanitize_config(next_cfg)
 PsxPostFx.apply_config(_psx_material, _visual_cfg)
 if is_instance_valid(atmosphere):
  atmosphere.set_time_mode(str(_visual_cfg.time_mode))
  atmosphere.apply_water_config(_visual_cfg)
 PsxPostFx.save_config(_visual_cfg)

func _on_visual_config_reset() -> void:
 _visual_cfg = PsxPostFx.default_config()
 PsxPostFx.apply_config(_psx_material, _visual_cfg)
 if is_instance_valid(atmosphere):
  atmosphere.set_time_mode(str(_visual_cfg.time_mode))
  atmosphere.apply_water_config(_visual_cfg)
 if _visual_sync.is_valid(): _visual_sync.call(_visual_cfg)
