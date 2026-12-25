class_name World3DBridge
extends CanvasLayer
## Opt-in 3D world presentation bridge for Main (supports Kiosk, Rooftop, and Cairo Market Alley).
## Strictly presentation-only: reads authoritative GameSession state and never duplicates gameplay truth.

const CornicheVisual = preload("res://game/world/three_d/corniche_visual_3d.gd")
const KioskVisual = preload("res://game/world/three_d/kiosk_visual_3d.gd")
const RooftopVisual = preload("res://game/world/three_d/rooftop_visual_3d.gd")
const RooftopActors = preload("res://game/world/three_d/rooftop_actors_3d.gd")
const InteriorGIProbes = preload("res://game/world/three_d/interior_gi_probes_3d.gd")
const SimsDecorDock = preload("res://game/world/three_d/sims_decor_dock_3d.gd")
const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")
const ApartmentFloorVisual = preload("res://game/world/three_d/apartment_floor_visual_3d.gd")
const PsxPostFx = preload("res://game/world/three_d/psx_post_fx_3d.gd")
const KioskAtmosphere = preload("res://game/world/three_d/kiosk_atmosphere_3d.gd")
const BuildPreview = preload("res://game/world/three_d/build_preview_3d.gd")
const MarketVisual = preload("res://game/world/three_d/market_visual_3d.gd")
const CairoDetails = preload("res://game/world/three_d/cairo_details_3d.gd")
const QualityProfile = preload("res://game/world/three_d/quality_profile_3d.gd")
const FELUCCA_GLB = preload("res://assets/three_d/kiosk/nile_felucca.glb")

const MARKET_SHOP_X := {
 &"market": -6.4,
 &"attar": -3.8,
 &"cookware": -1.3,
 &"homewares": 1.3,
 &"appliances": 3.8,
 &"second_hand": 6.4,
}

var display: SubViewportContainer
var viewport: SubViewport
var camera: Camera3D
var runtime: Node3D
var atmosphere: Node3D
var roof: Node3D
var rooftop_roof: Node3D
var props: Node3D
var preview: Node3D
var actors: Dictionary = {}
var revision: int = -1
var roof_auto: bool = true

var _session: GameSession
var _location_id: StringName = &""
var _kiosk_scenery: Node3D
var _rooftop_scenery: Node3D
var _rooftop_upper_level: Node3D
var _apartment_interior_level: Node3D
var _apartment_lights: Array = []
var _apartment_bounce_lights: Array = []
var _apartment_cutaway_upper: Node3D
var _apartment_occlusion: WallOcclusionCutaway3D
var _apt_occlusion_target := Vector3.ZERO
var _apt_occlusion_has_target := false
var _viewing_lower_floor: bool = false
var _floor_toggle_btn: Button
var _decor_toggle_btn: Button
var _decor_dock: SimsDecorDock3D
var _decor_placed_root: Node3D
var _surface_catalog: CairoSurfaceCatalog3D
var _apt_ownership_nodes: Dictionary = {}
var _market_scenery: Node3D
var _market_handles: Dictionary = {}
var _market_mode: bool = false
var _market_cam_x: float = 0.0
var _rooftop_lights: Array = []
var _rooftop_indoor_lights: Array = []
var _rooftop_outdoor_lights: Array = []
var _kiosk_gi_probes: InteriorGIProbes3D
var _rooftop_gi_probes: InteriorGIProbes3D
var _city_lit_mat: StandardMaterial3D
var _rooftop_clothesline: Node3D
var _felucca: Node3D
var _anim_time: float = 0.0
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _psx_material: ShaderMaterial
var _visual_cfg: Dictionary = {}
var _visual_panel: Control
var _visual_sync: Callable
var _visual_toggle_btn: Button
var _roof_toggle_btn: Button
var _roof_view_mode: String = "auto"
var _ui_overlay: CanvasLayer
var _active: bool = false
var _quality_tier: String = "balanced"

func configure(session: GameSession, ui_parent: Node = null) -> void:
 _session = session
 if is_instance_valid(_decor_dock): _decor_dock.set_session(_session)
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
 _kiosk_gi_probes = InteriorGIProbes.build_rig(_kiosk_scenery, "KioskGIProbes", [
  {"pos": Vector3(0.0, 1.1, -0.5), "radius": 2.6, "indoor": 1.0, "tag": "kiosk_center"},
  {"pos": Vector3(-1.6, 1.1, -0.5), "radius": 2.0, "indoor": 0.9, "tag": "kiosk_left"},
  {"pos": Vector3(1.5, 1.1, -0.5), "radius": 2.0, "indoor": 0.95, "tag": "kiosk_right"},
  {"pos": Vector3(-2.6, 1.1, -0.5), "radius": 1.6, "indoor": 0.45, "tag": "kiosk_door"},
  {"pos": Vector3(0.0, 1.1, 2.6), "radius": 3.5, "indoor": 0.0, "tag": "corniche_front"},
  {"pos": Vector3(3.8, 1.1, 1.6), "radius": 3.5, "indoor": 0.0, "tag": "corniche_cafe"},
 ])
 CairoDetails.add_kiosk_details(_kiosk_scenery)
 _kiosk_scenery.visible = false

 # Static scenery root 2: Cairo Rooftop Home
 _rooftop_scenery = Node3D.new()
 viewport.add_child(_rooftop_scenery)
 var roof_handles := RooftopVisual.build_static_terrace(_rooftop_scenery, session.config.section("locations").rooftop)
 rooftop_roof = roof_handles.roof
 _rooftop_lights = roof_handles.lights
 _rooftop_indoor_lights = roof_handles.get("indoor_lights", [])
 _rooftop_outdoor_lights = roof_handles.get("outdoor_lights", [])
 _city_lit_mat = roof_handles.get("city_lit_mat")
 _rooftop_clothesline = roof_handles.get("clothesline")
 _rooftop_upper_level = roof_handles.get("rooftop_upper")
 _apartment_interior_level = roof_handles.get("apt_interior")
 _apartment_lights = roof_handles.get("apt_lights", [])
 _apartment_bounce_lights = roof_handles.get("apt_bounce_lights", [])
 _apartment_cutaway_upper = roof_handles.get("apt_cutaway_upper")
 _apartment_occlusion = roof_handles.get("apt_occlusion")
 _surface_catalog = roof_handles.get("surface_catalog")
 _apt_ownership_nodes = roof_handles.get("apt_ownership_nodes", {})
 if is_instance_valid(_rooftop_clothesline) and _rooftop_clothesline.has_method("sync_day"):
  _rooftop_clothesline.sync_day(session.clock.day)
 _rooftop_gi_probes = InteriorGIProbes.build_rig(_rooftop_scenery, "RooftopGIProbes", [
  {"pos": Vector3(0.0, 1.1, 0.0), "radius": 3.1, "indoor": 1.0, "tag": "room_center"},
  {"pos": Vector3(-1.8, 1.1, -0.9), "radius": 2.2, "indoor": 1.0, "tag": "room_bed"},
  {"pos": Vector3(1.8, 1.1, 0.7), "radius": 2.2, "indoor": 0.95, "tag": "room_desk"},
  {"pos": Vector3(0.0, 1.1, 2.3), "radius": 1.5, "indoor": 0.45, "tag": "room_door"},
  {"pos": Vector3(0.0, 1.1, 4.4), "radius": 3.4, "indoor": 0.0, "tag": "terrace_stairs"},
  {"pos": Vector3(-5.2, 1.1, 2.2), "radius": 3.8, "indoor": 0.0, "tag": "terrace_west"},
 ])
 CairoDetails.add_rooftop_details(_rooftop_upper_level if is_instance_valid(_rooftop_upper_level) else _rooftop_scenery)
 _rooftop_scenery.visible = false

 # Static scenery root 3: Cairo Market Alley (#77)
 _market_scenery = Node3D.new()
 viewport.add_child(_market_scenery)
 _market_handles = MarketVisual.build_static_alley(_market_scenery)
 CairoDetails.add_market_details(_market_scenery)
 _market_scenery.visible = false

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
 _visual_toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 _visual_toggle_btn.offset_left = -124
 _visual_toggle_btn.offset_right = -12
 _visual_toggle_btn.offset_top = 128
 _visual_toggle_btn.offset_bottom = 158
 _visual_toggle_btn.pressed.connect(toggle_visuals_panel)
 overlay_host.add_child(_visual_toggle_btn)

 _roof_toggle_btn = Button.new()
 _roof_toggle_btn.text = "Walls: Auto"
 _roof_toggle_btn.focus_mode = Control.FOCUS_NONE
 _roof_toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 _roof_toggle_btn.offset_left = -124
 _roof_toggle_btn.offset_right = -12
 _roof_toggle_btn.offset_top = 164
 _roof_toggle_btn.offset_bottom = 194
 _roof_toggle_btn.pressed.connect(cycle_roof_view_mode)
 overlay_host.add_child(_roof_toggle_btn)

 _floor_toggle_btn = Button.new()
 _floor_toggle_btn.text = "Floor: Roof"
 _floor_toggle_btn.focus_mode = Control.FOCUS_NONE
 _floor_toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 _floor_toggle_btn.offset_left = -124
 _floor_toggle_btn.offset_right = -12
 _floor_toggle_btn.offset_top = 200
 _floor_toggle_btn.offset_bottom = 230
 _floor_toggle_btn.pressed.connect(toggle_rooftop_floor)
 overlay_host.add_child(_floor_toggle_btn)

 _decor_toggle_btn = Button.new()
 _decor_toggle_btn.text = "Decor / فرش"
 _decor_toggle_btn.focus_mode = Control.FOCUS_NONE
 _decor_toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 _decor_toggle_btn.offset_left = -124
 _decor_toggle_btn.offset_right = -12
 _decor_toggle_btn.offset_top = 236
 _decor_toggle_btn.offset_bottom = 266
 _decor_toggle_btn.pressed.connect(toggle_decor_dock)
 overlay_host.add_child(_decor_toggle_btn)

 _decor_placed_root = Node3D.new()
 _decor_placed_root.name = "DecorPlacedFurniture"
 _rooftop_scenery.add_child(_decor_placed_root)
 _decor_dock = SimsDecorDock.new()
 _decor_dock.configure(_surface_catalog, _decor_placed_root, _session)
 _decor_dock.apartment_ownership_toggled.connect(set_apartment_owned)
 overlay_host.add_child(_decor_dock)

 _quality_tier = QualityProfile.detect_default_tier()
 QualityProfile.apply(_quality_tier, display, _sun)
 visible = false
 _visual_toggle_btn.visible = false
 _roof_toggle_btn.visible = false
 _floor_toggle_btn.visible = false
 _decor_toggle_btn.visible = false

func _frame_camera(target: Vector3, ortho_size: float) -> void:
 camera.size = ortho_size
 camera.position = target + GroundSpace3D.camera_direction() * 18.0
 camera.look_at(target)

func is_active() -> bool:
 return _active and is_instance_valid(runtime)

func is_market_active() -> bool:
 return _market_mode

func geometry() -> LocationGeometry3D:
 return runtime.geometry if is_instance_valid(runtime) else null

func activate(session: GameSession) -> ActionResult:
 _session = session
 var loc := session.location_id
 if not (loc in [&"kiosk", &"rooftop"]):
  return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE, &"invalid_destination")
 if is_instance_valid(runtime) or _market_mode:
  deactivate()
 _location_id = loc
 _market_mode = false
 session.motion_step = Callable()
 if loc == &"kiosk":
  runtime = KioskActors3D.new()
  _kiosk_scenery.visible = true
  _rooftop_scenery.visible = false
  if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = true
  if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = false
  _viewing_lower_floor = false
  _market_scenery.visible = false
  if is_instance_valid(atmosphere): atmosphere.visible = true
  _frame_camera(Vector3(0.3, 0.15, 0.1), 10.0)
 else:
  runtime = RooftopActors.new()
  _kiosk_scenery.visible = false
  _rooftop_scenery.visible = true
  if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = true
  if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = false
  _viewing_lower_floor = false
  _market_scenery.visible = false
  if is_instance_valid(atmosphere): atmosphere.visible = false
  _frame_camera(Vector3(0.0, 0.15, 0.55), 11.2)
  if is_instance_valid(_decor_dock): _decor_dock.set_floor_y(0.0)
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
 if is_instance_valid(_roof_toggle_btn): _roof_toggle_btn.visible = not _market_mode
 if is_instance_valid(_floor_toggle_btn):
  _floor_toggle_btn.visible = (loc == &"rooftop" and not _market_mode)
  _floor_toggle_btn.text = "Floor: Roof"
 if is_instance_valid(_decor_toggle_btn): _decor_toggle_btn.visible = (loc == &"rooftop" and not _market_mode)
 _refresh_visuals()
 call_deferred("_sync_psx_resolution")
 return ActionResult.success()

func activate_market(session: GameSession) -> void:
 _session = session
 if is_instance_valid(runtime) or _active:
  deactivate()
 _market_mode = true
 _location_id = &"market"
 _kiosk_scenery.visible = false
 _rooftop_scenery.visible = false
 if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = true
 if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = false
 _viewing_lower_floor = false
 _market_scenery.visible = true
 if is_instance_valid(atmosphere): atmosphere.visible = false
 _market_cam_x = 0.0
 _frame_camera(Vector3(0.0, 1.15, -1.0), 9.6)
 visible = true
 viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
 if is_instance_valid(_visual_toggle_btn): _visual_toggle_btn.visible = true
 if is_instance_valid(_roof_toggle_btn): _roof_toggle_btn.visible = not _market_mode
 if is_instance_valid(_floor_toggle_btn): _floor_toggle_btn.visible = false
 if is_instance_valid(_decor_toggle_btn): _decor_toggle_btn.visible = false
 if is_instance_valid(_decor_dock): _decor_dock.close_dock()
 call_deferred("_sync_psx_resolution")

func present_market(session: GameSession, selected_shop: StringName, delta: float) -> void:
 if not _market_mode: return
 _anim_time += delta
 if is_instance_valid(atmosphere):
  atmosphere.update_lighting(atmosphere.effective_minutes(session.clock.minutes), false)
 var w: Dictionary = atmosphere.get_time_weights() if is_instance_valid(atmosphere) else {"day": 1.0, "dusk": 0.0, "night": 0.0}
 MarketVisual.update_atmosphere(_market_handles, float(w.day), float(w.dusk), float(w.night))
 var target_x: float = float(MARKET_SHOP_X.get(selected_shop, sin(_anim_time * 0.22) * 1.6))
 _market_cam_x = lerpf(_market_cam_x, target_x, clampf(delta * 3.5, 0.0, 1.0))
 _frame_camera(Vector3(_market_cam_x, 1.15, -1.0), 9.6 if selected_shop.is_empty() else 8.2)

func deactivate() -> void:
 _active = false
 _market_mode = false
 _location_id = &""
 visible = false
 if is_instance_valid(_kiosk_scenery): _kiosk_scenery.visible = false
 if is_instance_valid(_rooftop_scenery): _rooftop_scenery.visible = false
 if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = true
 if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = false
 _viewing_lower_floor = false
 if is_instance_valid(_market_scenery): _market_scenery.visible = false
 if is_instance_valid(_visual_panel): _visual_panel.visible = false
 if is_instance_valid(_visual_toggle_btn): _visual_toggle_btn.visible = false
 if is_instance_valid(_roof_toggle_btn): _roof_toggle_btn.visible = false
 if is_instance_valid(_floor_toggle_btn): _floor_toggle_btn.visible = false
 if is_instance_valid(_decor_toggle_btn): _decor_toggle_btn.visible = false
 if is_instance_valid(_decor_dock): _decor_dock.close_dock()
 if is_instance_valid(viewport):
  viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
 if is_instance_valid(_session) and _session.build.changed.is_connected(refresh_preview):
  _session.build.changed.disconnect(refresh_preview)
 if is_instance_valid(preview):
  preview.queue_free()
 if is_instance_valid(runtime):
  runtime.free()
 runtime = null
 actors.clear()
 props = null
 preview = null
 revision = -1

func cycle_roof_view_mode() -> void:
 if _roof_view_mode == "auto":
  _roof_view_mode = "full"
 elif _roof_view_mode == "full":
  _roof_view_mode = "cut"
 else:
  _roof_view_mode = "auto"
 if is_instance_valid(_roof_toggle_btn):
  _roof_toggle_btn.text = "Walls: Auto" if _roof_view_mode == "auto" else ("Walls: Full" if _roof_view_mode == "full" else "Walls: Cut")

func set_roof_view_mode(mode: String) -> void:
 _roof_view_mode = mode if mode in ["auto", "full", "cut"] else "auto"
 if is_instance_valid(_roof_toggle_btn):
  _roof_toggle_btn.text = "Walls: Auto" if _roof_view_mode == "auto" else ("Walls: Full" if _roof_view_mode == "full" else "Walls: Cut")

func set_apartment_occlusion_target(world_pos: Vector3, active: bool = true) -> void:
 _apt_occlusion_target = world_pos
 _apt_occlusion_has_target = active

func set_apartment_owned(apt_id: StringName, owned: bool) -> void:
 ApartmentFloorVisual.apply_apartment_ownership(_apt_ownership_nodes, _surface_catalog, apt_id, owned)
 if is_instance_valid(_decor_dock):
  _decor_dock.sync_ownership_ui()

func toggle_decor_dock() -> void:
 if not is_instance_valid(_decor_dock) or _location_id != &"rooftop": return
 if _decor_dock.visible:
  _decor_dock.close_dock()
 else:
  _decor_dock.open_for_floor(-2.88 if _viewing_lower_floor else 0.0)

func _unhandled_input(event: InputEvent) -> void:
 if not _active or _location_id != &"rooftop" or not is_instance_valid(_decor_dock) or not _decor_dock.visible:
  return
 if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
  if _decor_dock.rotate_selected():
   get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.pressed:
  if event.button_index == MOUSE_BUTTON_RIGHT:
   if _decor_dock.rotate_selected():
    get_viewport().set_input_as_handled()
  elif event.button_index == MOUSE_BUTTON_LEFT:
   if not _decor_dock.get_global_rect().has_point(event.position):
    var fy := -2.88 if _viewing_lower_floor else 0.0
    var xz := _screen_to_plane(event.position, fy)
    if _decor_dock.handle_world_click(xz, fy):
     get_viewport().set_input_as_handled()

func _screen_to_plane(screen_pos: Vector2, plane_y: float) -> Vector2:
 var vp_size := Vector2(viewport.size)
 if display.size.x <= 0.0 or display.size.y <= 0.0: return Vector2.ZERO
 var local := screen_pos - display.global_position
 var vp_pos := Vector2(local.x * vp_size.x / display.size.x, local.y * vp_size.y / display.size.y)
 var origin := camera.project_ray_origin(vp_pos)
 var normal := camera.project_ray_normal(vp_pos)
 var hit: Variant = Plane(Vector3.UP, plane_y).intersects_ray(origin, normal)
 if hit == null: return Vector2.ZERO
 var p: Vector3 = hit
 return Vector2(p.x, p.z)

func toggle_rooftop_floor() -> void:
 set_rooftop_floor(not _viewing_lower_floor)

func set_rooftop_floor(lower: bool) -> void:
 if _location_id != &"rooftop": return
 _viewing_lower_floor = lower
 # True 3D vertical floor slice INSIDE the exact same building:
 # Peel away rooftop upper level & drop camera 3.0m down to reveal the physical apartments at y = -2.88m!
 if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = not lower
 if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = lower
 if is_instance_valid(props): props.visible = not lower
 for a in actors.values():
  if is_instance_valid(a): a.visible = not lower
 if is_instance_valid(_floor_toggle_btn):
  _floor_toggle_btn.text = "Floor: Apts" if lower else "Floor: Roof"
 if lower:
  _frame_camera(Vector3(0.0, -2.65, 0.55), 12.8)
  if is_instance_valid(_decor_dock): _decor_dock.set_floor_y(-2.88)
 else:
  _frame_camera(Vector3(0.0, 0.15, 0.55), 11.2)
  if is_instance_valid(_decor_dock): _decor_dock.set_floor_y(0.0)

func toggle_visuals_panel() -> void:
 if (not _active and not _market_mode) or not is_instance_valid(_visual_panel): return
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
  if is_instance_valid(_rooftop_clothesline) and _rooftop_clothesline.has_method("sync_day"):
   _rooftop_clothesline.sync_day(session.clock.day)
  var w: Dictionary = atmosphere.get_time_weights() if is_instance_valid(atmosphere) else {"day": 1.0, "dusk": 0.0, "night": 0.0}
  var day_w: float = w.day
  var dusk_w: float = w.dusk
  var night_w: float = w.night
  var bulb_e := day_w * 1.05 + dusk_w * 1.50 + night_w * 1.95
  var bounce_e := day_w * 0.48 + dusk_w * 0.62 + night_w * 0.78
  var outdoor_e := dusk_w * 1.10 + night_w * 1.75
  if _rooftop_indoor_lights.size() >= 1 and is_instance_valid(_rooftop_indoor_lights[0]):
   _rooftop_indoor_lights[0].light_energy = bulb_e
  if _rooftop_indoor_lights.size() >= 2 and is_instance_valid(_rooftop_indoor_lights[1]):
   _rooftop_indoor_lights[1].light_energy = bounce_e
  for light in _rooftop_outdoor_lights:
   if is_instance_valid(light):
    light.light_energy = outdoor_e
    light.visible = outdoor_e > 0.03
  var apt_bulb_e := day_w * 0.95 + dusk_w * 1.45 + night_w * 1.90
  var apt_bounce_e := day_w * 0.45 + dusk_w * 0.62 + night_w * 0.78
  for al in _apartment_lights:
   if is_instance_valid(al):
    al.light_energy = apt_bulb_e
  for bl in _apartment_bounce_lights:
   if is_instance_valid(bl):
    bl.light_energy = apt_bounce_e
  var city_lit := dusk_w * 0.65 + night_w * 1.65
  if is_instance_valid(_city_lit_mat):
   _city_lit_mat.emission_energy_multiplier = city_lit
   _city_lit_mat.albedo_color = Color("#24333a").lerp(Color("#ffcf7a"), clampf(dusk_w * 0.6 + night_w, 0.0, 1.0))
  if is_instance_valid(props):
   for child in props.get_children():
    var blades := child.get_node_or_null("FanBlades")
    if blades != null: blades.rotation.z += delta * 14.0
 _actor("player", runtime.player, session.seat_use.player_slot())
 var building_open_for_build := session.build.active
 if _location_id == &"kiosk":
  var service := session.visitors
  for id in runtime.motors:
   _actor(str(id), runtime.motors[id], service.seating.slot_for(StringName(id)) if service.seating.seated(StringName(id)) else {})
  if is_instance_valid(roof):
   var is_cutaway := _resolve_cutaway(building_open_for_build, session.spaces.building_at(&"kiosk", session.player_ground) != &"")
   InteriorGIProbes.set_cutaway_shadow_only(roof, is_cutaway)
 else:
  for id in runtime.motors:
   var gid := StringName(id)
   _actor(str(id), runtime.motors[id], session.seat_use.guest_slot() if session.seat_use.guest_seated(gid) else {})
  var rt_cutaway := _resolve_cutaway(building_open_for_build, session.spaces.building_at(&"rooftop", session.player_ground) != &"")
  if is_instance_valid(rooftop_roof):
   InteriorGIProbes.set_cutaway_shadow_only(rooftop_roof, rt_cutaway)
  if is_instance_valid(_apartment_cutaway_upper):
   var apt_cut := (_roof_view_mode != "full")
   InteriorGIProbes.set_cutaway_shadow_only(_apartment_cutaway_upper, apt_cut)
  if _apartment_occlusion != null and _viewing_lower_floor:
   var occ_mode := "cut" if (building_open_for_build or _roof_view_mode == "cut") else _roof_view_mode
   var occ_pos := _apt_occlusion_target
   var has_occ := _apt_occlusion_has_target
   if not has_occ and actors.has("player") and is_instance_valid(actors["player"]) and actors["player"].visible:
    occ_pos = (actors["player"] as Node3D).global_position
    has_occ = true
   _apartment_occlusion.update(occ_pos, has_occ, GroundSpace3D.camera_direction(), occ_mode)
  if is_instance_valid(props):
   var upper_walls := props.get_node_or_null("CutawayUpperWalls")
   if upper_walls != null:
    InteriorGIProbes.set_cutaway_shadow_only(upper_walls, rt_cutaway)

func _resolve_cutaway(building_open_for_build: bool, player_inside: bool) -> bool:
 if _roof_view_mode == "full":
  return false
 if _roof_view_mode == "cut":
  return true
 return roof_auto and (building_open_for_build or player_inside)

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
 preview = BuildPreview.build_preview(runtime, _session, _location_id)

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
 var rig := _kiosk_gi_probes if _location_id == &"kiosk" else _rooftop_gi_probes
 if is_instance_valid(rig) and is_instance_valid(atmosphere):
  var tw: Dictionary = atmosphere.get_time_weights()
  var probe_tint := rig.sample_actor_tint(motor.global_position + Vector3(0.0, 1.0, 0.0), tw.day, tw.dusk, tw.night)
  for part in visual.get_children():
   if part is MeshInstance3D and part.mesh != null and part.mesh.material is StandardMaterial3D:
    var base_c: Color = part.get_meta(&"base_albedo", part.mesh.material.albedo_color)
    if not part.has_meta(&"base_albedo"):
     part.set_meta(&"base_albedo", base_c)
    (part.mesh.material as StandardMaterial3D).albedo_color = base_c * probe_tint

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

func set_quality_tier(tier_name: String) -> Dictionary:
 _quality_tier = tier_name if QualityProfile.TIERS.has(tier_name) else "balanced"
 var cfg := QualityProfile.apply(_quality_tier, display, _sun)
 call_deferred("_sync_psx_resolution")
 return cfg

func get_quality_tier() -> String:
 return _quality_tier

func sample_render_metrics() -> Dictionary:
 return QualityProfile.sample_render_metrics(viewport)
