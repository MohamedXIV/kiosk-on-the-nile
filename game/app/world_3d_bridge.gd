class_name World3DBridge
extends CanvasLayer
## Opt-in 3D world presentation bridge for Main (supports Kiosk, Rooftop/Apartments, and Cairo Market Alley).
## Strictly presentation-only: reads authoritative GameSession state and never duplicates gameplay truth.

const CornicheVisual = preload("res://game/world/three_d/corniche_visual_3d.gd")
const KioskVisual = preload("res://game/world/three_d/kiosk_visual_3d.gd")
const RooftopVisual = preload("res://game/world/three_d/rooftop_visual_3d.gd")
const RooftopActors = preload("res://game/world/three_d/rooftop_actors_3d.gd")
const InteriorGIProbes = preload("res://game/world/three_d/interior_gi_probes_3d.gd")
const UnifiedBuildDock = preload("res://game/world/three_d/unified_build_dock_3d.gd")
const CameraRigScript = preload("res://game/world/three_d/camera_rig_3d.gd")
const KioskStationHudScript = preload("res://game/world/three_d/kiosk_station_hud_3d.gd")
const CameraHudScript = preload("res://game/ui/camera_hud_bar.gd")
const BuildFloatingBarScript = preload("res://game/ui/build_floating_bar.gd")
const DecorPersistence = preload("res://game/world/three_d/decor_persistence_3d.gd")
const SurfaceCatalog = preload("res://game/world/three_d/cairo_surface_catalog_3d.gd")
const ApartmentFloorVisual = preload("res://game/world/three_d/apartment_floor_visual_3d.gd")
const PsxPostFx = preload("res://game/world/three_d/psx_post_fx_3d.gd")
const KioskAtmosphere = preload("res://game/world/three_d/kiosk_atmosphere_3d.gd")
const BuildPreview = preload("res://game/world/three_d/build_preview_3d.gd")
const MarketVisual = preload("res://game/world/three_d/market_visual_3d.gd")
const CairoDetails = preload("res://game/world/three_d/cairo_details_3d.gd")
const QualityProfile = preload("res://game/world/three_d/quality_profile_3d.gd")
const CharacterVisual = preload("res://game/world/three_d/character_visual_3d.gd")
const WorldTween = preload("res://game/world/three_d/world_tween_3d.gd")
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
var camera_rig: CameraRig3D
var _station_hud_3d: KioskStationHud3D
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
var _kiosk_placed_root: Node3D
var _kiosk_paint_id: StringName = &"classic_green"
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
var _apt_player_node: Node3D
var _apt_player_pos: Vector2 = Vector2(0.0, 2.35)
var _apt_player_facing: Vector2 = Vector2(0.0, -1.0)
var _apt_player_seated: bool = false
var _smoothed_move_input: Vector2 = Vector2.ZERO
var _apt_yaw: float = 0.0
var _actor_yaws: Dictionary = {}
var _context_key_hint: String = "E"
var _last_door_yaws: Dictionary = {}
var _fan_spin_speed: float = 0.0
var _surface_items_root: Node3D
var _surface_items_sig: String = ""
var _camera_hud: CameraHudBar
var _floating_bar: BuildFloatingBar
var _market_decor_shop_btn: Button
var _stair_action_btn: Button
var _interact_btn: Button
var _interact_toast_lbl: Label
var _interact_toast_timer: float = 0.0
var _active_interaction: Dictionary = {}
var _near_stairs: bool = false
var _decor_dock: UnifiedBuildDock3D
var _decor_placed_root: Node3D
var _decor_save_path: String = DecorPersistence.DEFAULT_SAVE_PATH
var _surface_catalog: CairoSurfaceCatalog3D
var _apt_ownership_nodes: Dictionary = {}
var _market_scenery: Node3D
var _market_handles: Dictionary = {}
var _market_mode: bool = false
var _market_user_panned: bool = false
var _last_market_shop: StringName = &""
var _mid_dragging: bool = false
var _right_down: bool = false
var _right_dragged: bool = false
var _right_press_pos: Vector2 = Vector2.ZERO
var _left_build_down: bool = false
var _touch_points: Dictionary = {}
var _last_pinch_dist: float = -1.0
var _last_pinch_mid: Vector2 = Vector2.ZERO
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
var toast_callback: Callable
var prompt_callback: Callable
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
	camera.near = 1.0
	camera.far = 95.0
	camera_rig = CameraRigScript.new()
	camera_rig.set_location(&"kiosk", true)
	camera_rig.step_camera(camera, 0.0)
	camera.current = true
	_station_hud_3d = KioskStationHudScript.new()
	_station_hud_3d.name = "KioskStationHud3D"
	viewport.add_child(_station_hud_3d)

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
	_sun.shadow_bias = 0.025
	_sun.shadow_normal_bias = 0.35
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
	_kiosk_placed_root = Node3D.new()
	_kiosk_placed_root.name = "KioskDecorPlacedFurniture"
	_kiosk_scenery.add_child(_kiosk_placed_root)
	_kiosk_scenery.visible = false

	# Static scenery root 2: Cairo Rooftop Home & Embedded Lower Apartments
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
	_build_apartment_player_avatar()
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

	var ui_theme := CozyTheme.make()
	_camera_hud = CameraHudScript.new()
	overlay_host.add_child(_camera_hud)
	_camera_hud.configure()
	_camera_hud.build_toggled.connect(toggle_decor_dock)
	_camera_hud.anchor_cycled.connect(func():
		var next_anchor := cycle_camera_anchor()
		_camera_hud.set_anchor_state(next_anchor)
	)
	_camera_hud.recenter_pressed.connect(recenter_camera)
	_camera_hud.walls_cycled.connect(cycle_roof_view_mode)
	_camera_hud.floor_toggled.connect(toggle_rooftop_floor)
	_camera_hud.zoom_in_pressed.connect(func():
		if camera_rig != null:
			camera_rig.zoom_by(-1.1)
	)
	_camera_hud.zoom_out_pressed.connect(func():
		if camera_rig != null:
			camera_rig.zoom_by(1.1)
	)
	_camera_hud.set_suppressed(true)

	_market_decor_shop_btn = Button.new()
	_market_decor_shop_btn.theme = ui_theme
	_market_decor_shop_btn.theme_type_variation = "PrimaryButton"
	_market_decor_shop_btn.text = _w3d_loc("world3d.decor_shop", "سوق الأثاث والدهانات", "Furniture & Paint Shop")
	_market_decor_shop_btn.icon = CozyTheme.icon_texture("bag")
	_market_decor_shop_btn.expand_icon = true
	_market_decor_shop_btn.add_theme_constant_override("icon_max_width", 18)
	_market_decor_shop_btn.focus_mode = Control.FOCUS_ALL
	_market_decor_shop_btn.custom_minimum_size = Vector2(180, 48)
	_market_decor_shop_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_market_decor_shop_btn.offset_left = -212
	_market_decor_shop_btn.offset_right = -12
	_market_decor_shop_btn.offset_top = 128
	_market_decor_shop_btn.offset_bottom = 176
	_market_decor_shop_btn.pressed.connect(open_market_decor_shop)
	UiJuice.attach_button(_market_decor_shop_btn, &"primary")
	overlay_host.add_child(_market_decor_shop_btn)

	# Stairwell transition & Interactive Furniture / Bath HUD buttons (Stitch Dusk/Amber StyleBoxFlat)
	_stair_action_btn = Button.new()
	_stair_action_btn.theme = ui_theme
	_stair_action_btn.theme_type_variation = "PrimaryButton"
	_stair_action_btn.text = "%s (%s)" % [_w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇"), _context_key_hint]
	_stair_action_btn.focus_mode = Control.FOCUS_NONE
	_stair_action_btn.custom_minimum_size = Vector2(176, 48)
	_stair_action_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stair_action_btn.offset_left = -96
	_stair_action_btn.offset_right = 96
	_stair_action_btn.offset_top = 56
	_stair_action_btn.offset_bottom = 104
	_stair_action_btn.pressed.connect(_use_stairs_transition)
	_stair_action_btn.visible = false
	UiJuice.attach_button(_stair_action_btn, &"primary")
	overlay_host.add_child(_stair_action_btn)

	_interact_btn = Button.new()
	_interact_btn.theme = ui_theme
	_interact_btn.theme_type_variation = "NileButton"
	_interact_btn.text = "%s (%s)" % [_w3d_loc("world3d.interact", "تفاعل", "Interact"), _context_key_hint]
	_interact_btn.focus_mode = Control.FOCUS_NONE
	_interact_btn.custom_minimum_size = Vector2(216, 48)
	_interact_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_interact_btn.offset_left = -114
	_interact_btn.offset_right = 114
	_interact_btn.offset_top = 110
	_interact_btn.offset_bottom = 158
	_interact_btn.pressed.connect(trigger_nearby_interaction)
	_interact_btn.visible = false
	UiJuice.attach_button(_interact_btn, &"primary")
	overlay_host.add_child(_interact_btn)

	_interact_toast_lbl = Label.new()
	_interact_toast_lbl.theme = ui_theme
	_interact_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_interact_toast_lbl.offset_left = -220
	_interact_toast_lbl.offset_right = 220
	_interact_toast_lbl.offset_top = 164
	_interact_toast_lbl.offset_bottom = 200
	_interact_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_interact_toast_lbl.text_direction = Control.TEXT_DIRECTION_AUTO
	_interact_toast_lbl.add_theme_font_override("font", CozyTheme.display_font())
	_interact_toast_lbl.add_theme_font_size_override("font_size", 14)
	_interact_toast_lbl.add_theme_color_override("font_color", CozyTheme.DUSK_TEXT)
	_interact_toast_lbl.add_theme_stylebox_override("normal", CozyTheme.flat_box(Color(CozyTheme.DUSK_SURFACE.r, CozyTheme.DUSK_SURFACE.g, CozyTheme.DUSK_SURFACE.b, 0.95), 4, CozyTheme.RADIUS_PILL, 14, 6, CozyTheme.AMBER, 2))
	_interact_toast_lbl.visible = false
	overlay_host.add_child(_interact_toast_lbl)
	if LocaleService.current != null and not LocaleService.current.changed.is_connected(_refresh_overlay_locale):
		LocaleService.current.changed.connect(_refresh_overlay_locale)

	_decor_placed_root = Node3D.new()
	_decor_placed_root.name = "DecorPlacedFurniture"
	_rooftop_scenery.add_child(_decor_placed_root)
	_floating_bar = BuildFloatingBarScript.new()
	overlay_host.add_child(_floating_bar)
	_floating_bar.configure()
	_decor_dock = UnifiedBuildDock.new()
	overlay_host.add_child(_decor_dock)
	_decor_dock.configure(_surface_catalog, _decor_placed_root, _session, _kiosk_placed_root, _floating_bar)
	_decor_dock.apartment_ownership_toggled.connect(set_apartment_owned)
	_decor_dock.kiosk_paint_selected.connect(set_kiosk_paint)
	_decor_dock.gameplay_preview_changed.connect(refresh_preview)
	_decor_dock.closed.connect(func():
		if is_instance_valid(_camera_hud):
			_camera_hud.set_build_active(false)
		refresh_preview()
	)
	_decor_dock.state_changed.connect(func():
		if is_instance_valid(_session) and _session.visitors != null and _session.visitors.seat_catalog != null:
			_session.visitors.seat_catalog.invalidate_extra()
		save_decor_state()
	)

	load_decor_state()

	_quality_tier = QualityProfile.detect_default_tier()
	QualityProfile.apply(_quality_tier, display, _sun)
	visible = false
	_market_decor_shop_btn.visible = false


# --- Phase A: Companion JSON Persistence ---
func set_decor_save_path(path: String) -> void:
	_decor_save_path = path


func save_decor_state() -> bool:
	if _surface_catalog == null or not is_instance_valid(_decor_dock):
		return false
	var payload := {
		"surface_catalog": _surface_catalog.to_dict(),
		"placed_rooftop": _decor_dock.export_placed_items(&"rooftop"),
		"placed_kiosk": _decor_dock.export_placed_items(&"kiosk"),
		"leases": {"apt2": _surface_catalog.is_apartment_owned(&"apt2")},
		"kiosk_paint_id": str(_kiosk_paint_id),
	}
	return DecorPersistence.save_state(payload, _decor_save_path)


func load_decor_state() -> bool:
	var data := DecorPersistence.load_state(_decor_save_path)
	if data.is_empty():
		return false
	if _surface_catalog != null and data.has("surface_catalog"):
		_surface_catalog.from_dict(data.surface_catalog)
		for apt_id in [&"apt1", &"apt2"]:
			ApartmentFloorVisual.apply_apartment_ownership(_apt_ownership_nodes, _surface_catalog, apt_id, _surface_catalog.is_apartment_owned(apt_id))
	if is_instance_valid(_decor_dock):
		if data.has("placed_rooftop"):
			_decor_dock.restore_placed_items(data.placed_rooftop, &"rooftop", _decor_placed_root)
		if data.has("placed_kiosk"):
			_decor_dock.restore_placed_items(data.placed_kiosk, &"kiosk", _kiosk_placed_root)
		_decor_dock.sync_ownership_ui()
	_kiosk_paint_id = StringName(str(data.get("kiosk_paint_id", "classic_green")))
	if _location_id == &"kiosk" and is_instance_valid(props):
		KioskVisual.apply_kiosk_paint(props, _kiosk_paint_id)
	return true


# --- Phase B: Live Lower-Floor Apartment Player Avatar & Stairwell Navigation ---
func _build_apartment_player_avatar() -> void:
	if not is_instance_valid(_apartment_interior_level):
		return
	var av: CharacterVisual3D = CharacterVisual.new()
	av.name = "ApartmentPlayerAvatar"
	av.setup(&"player")
	# _apartment_interior_level is already at y = -2.88; avatar local y = 0.0 stands flush on the floor!
	av.position = Vector3(_apt_player_pos.x, 0.0, _apt_player_pos.y)
	_apt_player_node = av
	_apartment_interior_level.add_child(_apt_player_node)


func set_apartment_player_position(xz: Vector2) -> void:
	_apt_player_pos = xz
	_apt_player_seated = false
	if is_instance_valid(_apt_player_node):
		_apt_player_node.position = Vector3(xz.x, 0.0, xz.y)


func get_apartment_player_position() -> Vector2:
	return _apt_player_pos


func _is_apt_walkable(xz: Vector2) -> bool:
	# Stairwell terrazzo landing corridor (full landing z in [0.35, 3.45], spans Apt 1 & Apt 2 doors)
	if xz.x >= -1.35 and xz.x <= 1.35 and xz.y >= 0.35 and xz.y <= 3.45:
		return true
	# Apt 1 (West — always owned: reception + bedroom + wet kitchen/bathroom)
	if xz.x >= -8.70 and xz.x <= -1.20 and xz.y >= -5.75 and xz.y <= 5.75:
		return true
	# Apt 2 (East — walkable ONLY if leased/owned!)
	if _surface_catalog != null and _surface_catalog.is_apartment_owned(&"apt2"):
		if xz.x >= 1.20 and xz.x <= 8.70 and xz.y >= -5.75 and xz.y <= 5.75:
			return true
	return false


func _is_inside_bathroom_trigger(p_xz: Vector2, is_lower_floor: bool) -> bool:
	if is_lower_floor:
		# Lower-floor Apt 1 bathroom (West wet room: x in [-4.60, -1.25], z in [-5.95, -3.00])
		if p_xz.x >= -4.60 and p_xz.x <= -1.25 and p_xz.y >= -5.95 and p_xz.y <= -3.05:
			return p_xz.distance_to(Vector2(-3.25, -5.15)) <= 1.75
		# Lower-floor Apt 2 bathroom (East wet room: x in [1.25, 4.60], z in [-5.95, -3.00])
		if _surface_catalog != null and _surface_catalog.is_apartment_owned(&"apt2"):
			if p_xz.x >= 1.25 and p_xz.x <= 4.60 and p_xz.y >= -5.95 and p_xz.y <= -3.05:
				return p_xz.distance_to(Vector2(3.25, -5.15)) <= 1.75
		return false
	# Rooftop NW shared bathroom interior (exact slab: x in [-8.25, -6.25], z in [-5.25, -3.25];
	# toilet at (-7.68, -4.76), sink at (-6.82, -4.96)). Never fires outside walls or behind bedroom!
	if p_xz.x < -8.25 or p_xz.x > -6.25 or p_xz.y < -5.25 or p_xz.y > -3.25:
		return false
	var fixture_center := Vector2(-7.25, -4.65)
	return p_xz.distance_to(fixture_center) <= 1.65 and _has_clear_rooftop_los(p_xz, fixture_center, false)


func _step_apartment_player(screen_input: Vector2, delta: float) -> void:
	if not is_instance_valid(_apt_player_node):
		return
	var rate := 7.5 if screen_input.length_squared() > 0.01 else 11.0
	_smoothed_move_input = _smoothed_move_input.move_toward(screen_input, delta * rate)
	if _smoothed_move_input.length_squared() < 0.0004:
		if _apt_player_node is CharacterVisual3D:
			(_apt_player_node as CharacterVisual3D).set_turn_rate(0.0)
		return
	_apt_player_seated = false
	var cam_fwd := -camera.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	var cam_right := camera.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	var world_dir := (cam_right * _smoothed_move_input.x - cam_fwd * _smoothed_move_input.y)
	var move_2d := Vector2(world_dir.x, world_dir.z)
	if move_2d.length_squared() > 0.0004:
		var mag := minf(1.0, move_2d.length())
		var dir_norm := move_2d / maxf(0.0001, move_2d.length())
		_apt_player_facing = dir_norm
		var rm_factor := (_apt_player_node as CharacterVisual3D).get_root_motion_stride_factor(delta) if _apt_player_node is CharacterVisual3D else 1.0
		var walk_spd := _resolve_player_walk_speed() * mag * rm_factor
		var step_vec := dir_norm * (walk_spd * delta)
		var cand := _apt_player_pos + step_vec
		if _is_apt_walkable(cand):
			_apt_player_pos = cand
		elif _is_apt_walkable(Vector2(_apt_player_pos.x + step_vec.x, _apt_player_pos.y)):
			_apt_player_pos.x += step_vec.x
		elif _is_apt_walkable(Vector2(_apt_player_pos.x, _apt_player_pos.y + step_vec.y)):
			_apt_player_pos.y += step_vec.y
	_apt_player_node.position = Vector3(_apt_player_pos.x, 0.0, _apt_player_pos.y)
	var target_yaw := atan2(_apt_player_facing.x, _apt_player_facing.y)
	var prev_yaw := _apt_yaw
	_apt_yaw = lerp_angle(_apt_yaw, target_yaw, 1.0 - exp(-10.5 * delta))
	_apt_player_node.rotation.y = _apt_yaw
	if _apt_player_node is CharacterVisual3D:
		(_apt_player_node as CharacterVisual3D).set_turn_rate(angle_difference(prev_yaw, _apt_yaw) / maxf(delta, 0.001))


func _w3d_loc(key: String, fallback_ar: String, fallback_en: String) -> String:
	var rtl := LocaleService.current == null or LocaleService.current.rtl()
	return UiText.localized(key, {}, fallback_ar if rtl else fallback_en)


func _refresh_overlay_locale() -> void:
	if is_instance_valid(_market_decor_shop_btn):
		_market_decor_shop_btn.text = _w3d_loc("world3d.decor_shop", "سوق الأثاث والدهانات", "Furniture & Paint Shop")
	if is_instance_valid(_stair_action_btn):
		var stair_base := _w3d_loc("world3d.stairs_up", "اطلع السطوح ⬆", "Go to Rooftop ⬆") if _viewing_lower_floor else _w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇")
		_stair_action_btn.text = "%s (%s)" % [stair_base, _context_key_hint]


func _use_stairs_transition() -> void:
	if _location_id != &"rooftop":
		return
	if _viewing_lower_floor:
		set_rooftop_floor(false)
		_show_toast(_w3d_loc("world3d.toast_rooftop", "طلعت للسطوح — هواء القاهرة العليل!", "Back on the rooftop — fresh Cairo air!"))
	else:
		set_apartment_player_position(Vector2(0.0, 2.35))
		set_rooftop_floor(true)
		_show_toast(_w3d_loc("world3d.toast_apartment", "نزلت للدور الأرضي للشقق — استكشف المكان!", "Downstairs in the apartments."))


func _update_proximity_prompts(delta: float) -> void:
	if _interact_toast_timer > 0.0:
		_interact_toast_timer = maxf(0.0, _interact_toast_timer - delta)
		if _interact_toast_timer <= 0.0 and is_instance_valid(_interact_toast_lbl):
			_interact_toast_lbl.visible = false

	if _location_id != &"rooftop" or (is_instance_valid(_decor_dock) and _decor_dock.visible):
		if is_instance_valid(_stair_action_btn): _stair_action_btn.visible = false
		if is_instance_valid(_interact_btn): _interact_btn.visible = false
		_active_interaction = {}
		_near_stairs = false
		if prompt_callback.is_valid():
			prompt_callback.call({})
		return

	var p_xz := _apt_player_pos if _viewing_lower_floor else (_session.player_ground if is_instance_valid(_session) else Vector2.ZERO)
	var fy := -2.88 if _viewing_lower_floor else 0.0

	# 1. Stairwell proximity prompt (strictly outside bedroom wall + clear wall LOS)
	var near_stairs := false
	if _viewing_lower_floor:
		near_stairs = (p_xz.x >= -1.25 and p_xz.x <= 1.25 and p_xz.y >= 1.85 and p_xz.y <= 3.35)
	else:
		near_stairs = (
			p_xz.x >= -1.25 and p_xz.x <= 1.25 and p_xz.y >= 3.10 and p_xz.y <= 4.35
			and _has_clear_rooftop_los(p_xz, Vector2(0.0, 3.65), false)
		)
	_near_stairs = near_stairs
	if is_instance_valid(_stair_action_btn):
		_stair_action_btn.visible = near_stairs and not prompt_callback.is_valid()
		var stair_base := _w3d_loc("world3d.stairs_up", "اطلع السطوح ⬆", "Go to Rooftop ⬆") if _viewing_lower_floor else _w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇")
		_stair_action_btn.text = "%s (%s)" % [stair_base, _context_key_hint]

	# 2. Interactive Bath & Placed Furniture proximity prompt (strictly inside actual bathroom room + wall LOS)
	_active_interaction = {}
	if _is_inside_bathroom_trigger(p_xz, _viewing_lower_floor):
		_active_interaction = {"kind": &"bath", "label": _w3d_loc("world3d.use_bath", "استخدام الحمام", "Use Bathroom")}
	elif is_instance_valid(_decor_dock):
		var best_d := 1.35
		for rec in _decor_dock.get_placed_items():
			if StringName(rec.get("loc", &"rooftop")) != &"rooftop":
				continue
			if absf(float(rec.floor_y) - fy) > 1.0:
				continue
			var cid: StringName = rec.catalog_id
			var rpos: Vector2 = rec.pos as Vector2
			var d := p_xz.distance_to(rpos)
			if d < best_d and _has_clear_rooftop_los(p_xz, rpos, _viewing_lower_floor):
				if cid == &"tv_crt":
					best_d = d
					var is_on := bool((rec.node as Node3D).get_meta(&"tv_on", false))
					var tv_lbl := _w3d_loc("world3d.tv_off", "إطفاء التلفزيون", "Turn Off TV") if is_on else _w3d_loc("world3d.tv_on", "تشغيل التلفزيون", "Turn On TV")
					_active_interaction = {"kind": &"tv", "node": rec.node, "label": tv_lbl}
				elif cid in [&"salon_sofa", &"armchair", &"kanaba", &"bed"]:
					best_d = d
					_active_interaction = {"kind": &"seat", "node": rec.node, "pos": rec.pos, "label": _w3d_loc("world3d.sit_rest", "جلوس / راحة", "Sit / Rest")}

	if is_instance_valid(_interact_btn):
		_interact_btn.visible = not _active_interaction.is_empty() and not prompt_callback.is_valid()
		if _interact_btn.visible:
			_interact_btn.text = "%s (%s)" % [str(_active_interaction.label), _context_key_hint]
	if prompt_callback.is_valid():
		if not _active_interaction.is_empty():
			prompt_callback.call({"key": _context_key_hint, "label": str(_active_interaction.label)})
		elif near_stairs:
			var stair_base := _w3d_loc("world3d.stairs_up", "اطلع السطوح ⬆", "Go to Rooftop ⬆") if _viewing_lower_floor else _w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇")
			prompt_callback.call({"key": _context_key_hint, "label": stair_base})
		else:
			prompt_callback.call({})


func get_context_action() -> Dictionary:
	if not _active or _location_id != &"rooftop" or (is_instance_valid(_decor_dock) and _decor_dock.visible):
		return {}
	if not _active_interaction.is_empty():
		return _active_interaction
	if _near_stairs:
		var stair_base := _w3d_loc("world3d.stairs_up", "اطلع السطوح ⬆", "Go to Rooftop ⬆") if _viewing_lower_floor else _w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇")
		return {"kind": &"stairs", "label": stair_base}
	return {}


func set_context_action_key_hint(key_label: String) -> void:
	_context_key_hint = key_label if not key_label.is_empty() else "E"
	if is_instance_valid(_interact_btn) and _interact_btn.visible and not _active_interaction.is_empty():
		_interact_btn.text = "%s (%s)" % [str(_active_interaction.label), _context_key_hint]
	if is_instance_valid(_stair_action_btn) and _stair_action_btn.visible:
		var stair_base := _w3d_loc("world3d.stairs_up", "اطلع السطوح ⬆", "Go to Rooftop ⬆") if _viewing_lower_floor else _w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇")
		_stair_action_btn.text = "%s (%s)" % [stair_base, _context_key_hint]
	if prompt_callback.is_valid():
		if not _active_interaction.is_empty():
			prompt_callback.call({"key": _context_key_hint, "label": str(_active_interaction.label)})
		elif _near_stairs:
			var stair_base := _w3d_loc("world3d.stairs_up", "اطلع السطوح ⬆", "Go to Rooftop ⬆") if _viewing_lower_floor else _w3d_loc("world3d.stairs_down", "انزل السلم ⬇", "Go Downstairs ⬇")
			prompt_callback.call({"key": _context_key_hint, "label": stair_base})


func trigger_nearby_interaction() -> bool:
	if _active_interaction.is_empty():
		if _near_stairs:
			_use_stairs_transition()
			return true
		return false
	var kind: StringName = _active_interaction.kind
	if kind == &"bath":
		trigger_player_pick_pulse()
		_show_toast(_w3d_loc("world3d.toast_bath", "انتعشت في الحمام — طاقة متجددة وجاهز لليوم!", "Refreshed and ready for the day!"))
		return true
	elif kind == &"tv":
		var tv_node: Node3D = _active_interaction.node
		if is_instance_valid(tv_node):
			trigger_player_pick_pulse()
			var next_on := not bool(tv_node.get_meta(&"tv_on", false))
			set_crt_tv_power(tv_node, next_on)
			WorldTween.bump(tv_node)
			_show_toast(_w3d_loc("world3d.toast_tv_on", "التلفزيون شغال — سهرة قاهرية!", "TV is on — cozy Cairo evening!") if next_on else _w3d_loc("world3d.toast_tv_off", "تم إطفاء التلفزيون.", "TV turned off."))
			return true
	elif kind == &"seat":
		_apt_player_seated = not _apt_player_seated
		if _viewing_lower_floor and is_instance_valid(_apt_player_node):
			_apt_player_node.position.y = -0.26 if _apt_player_seated else 0.0
		_show_toast(_w3d_loc("world3d.toast_seated", "استراحة هادية على الأثاث…", "Taking a quiet rest…") if _apt_player_seated else _w3d_loc("world3d.toast_stood", "قمت من الاستراحة.", "Stood up."))
		return true
	return false


func set_crt_tv_power(tv_node: Node3D, power_on: bool) -> void:
	if not is_instance_valid(tv_node):
		return
	tv_node.set_meta(&"tv_on", power_on)
	var glow_root := tv_node.get_node_or_null("TvGlowRig")
	if glow_root == null:
		glow_root = Node3D.new()
		glow_root.name = "TvGlowRig"
		var scr := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 0.30)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#9be3ff")
		mat.emission_enabled = true
		mat.emission = Color("#7bd6ff")
		mat.emission_energy_multiplier = 2.2
		q.material = mat
		scr.mesh = q
		scr.position = Vector3(0.0, 0.86, 0.24)
		scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_root.add_child(scr)
		var light := OmniLight3D.new()
		light.light_color = Color("#88d8ff")
		light.light_energy = 1.35
		light.omni_range = 3.2
		light.shadow_enabled = false
		light.position = Vector3(0.0, 0.88, 0.48)
		glow_root.add_child(light)
		tv_node.add_child(glow_root)
	glow_root.visible = power_on


func _show_toast(msg: String) -> void:
	if toast_callback.is_valid():
		toast_callback.call(msg)
		return
	if is_instance_valid(_interact_toast_lbl):
		_interact_toast_lbl.text = msg
		_interact_toast_lbl.visible = true
		_interact_toast_timer = 3.0


func _frame_camera(target: Vector3, ortho_size: float, smooth: bool = false) -> void:
	var dest_pos := target + (camera_rig.camera_direction() if camera_rig != null else GroundSpace3D.camera_direction()) * 22.0
	if smooth and is_instance_valid(camera) and camera.is_inside_tree():
		WorldTween.animate(camera, &"camera_focus", {"position": dest_pos, "size": ortho_size})
	else:
		camera.size = ortho_size
		camera.position = dest_pos
		camera.look_at(target)


func set_cooking_focus(active: bool) -> void:
	if _station_hud_3d != null and camera_rig != null and is_active() and not is_market_active():
		_station_hud_3d.set_camera_focus(camera_rig, active)


func station_hud_3d() -> KioskStationHud3D:
	return _station_hud_3d


func is_active() -> bool:
	return _active and is_instance_valid(runtime)


func is_market_active() -> bool:
	return _market_mode


func geometry() -> LocationGeometry3D:
	return runtime.geometry if is_instance_valid(runtime) else null


func activate(session: GameSession) -> ActionResult:
	_session = session
	if is_instance_valid(_decor_dock): _decor_dock.set_session(_session)
	if is_instance_valid(_session) and _session.visitors != null and _session.visitors.seat_catalog != null:
		_session.visitors.seat_catalog.extra_seat_provider = func(): return _decor_dock.get_seat_entries() if is_instance_valid(_decor_dock) else []
		_session.visitors.seat_catalog.invalidate_extra()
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
		if camera_rig != null:
			camera_rig.set_location(&"kiosk", true)
			camera_rig.step_camera(camera, 0.0)
	else:
		runtime = RooftopActors.new()
		_kiosk_scenery.visible = false
		_rooftop_scenery.visible = true
		if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = true
		if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = false
		_viewing_lower_floor = false
		_market_scenery.visible = false
		if is_instance_valid(atmosphere): atmosphere.visible = false
		if camera_rig != null:
			camera_rig.set_location(&"rooftop", true)
			camera_rig.step_camera(camera, 0.0)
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
	if is_instance_valid(_camera_hud):
		_camera_hud.set_location_mode(loc, false)
		_camera_hud.set_anchor_state(camera_rig.current_anchor() if camera_rig != null else &"iso")
		_camera_hud.set_walls_mode(_roof_view_mode)
		_camera_hud.set_floor_lower(false)
		_camera_hud.set_build_active(false)
		_camera_hud.set_suppressed(_overlay_suppressed)
	if is_instance_valid(_market_decor_shop_btn):
		_market_decor_shop_btn.visible = false
	if loc == &"kiosk" and prompt_callback.is_valid():
		prompt_callback.call({})
	_refresh_visuals()
	call_deferred("_sync_psx_resolution")
	return ActionResult.success()


func activate_market(session: GameSession) -> void:
	_session = session
	if is_instance_valid(_decor_dock): _decor_dock.set_session(_session)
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
	_market_user_panned = false
	_last_market_shop = &""
	if camera_rig != null:
		camera_rig.set_location(&"market", true)
		camera_rig.step_camera(camera, 0.0)
	visible = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if is_instance_valid(_camera_hud):
		_camera_hud.set_location_mode(&"market", true)
		_camera_hud.set_anchor_state(camera_rig.current_anchor() if camera_rig != null else &"iso")
		_camera_hud.set_build_active(false)
		_camera_hud.set_suppressed(_overlay_suppressed)
	if is_instance_valid(_market_decor_shop_btn): _market_decor_shop_btn.visible = false
	_near_stairs = false
	_active_interaction = {}
	if prompt_callback.is_valid():
		prompt_callback.call({})
	if is_instance_valid(_stair_action_btn): _stair_action_btn.visible = false
	if is_instance_valid(_interact_btn): _interact_btn.visible = false
	if is_instance_valid(_interact_toast_lbl): _interact_toast_lbl.visible = false
	_interact_toast_timer = 0.0
	_near_stairs = false
	_active_interaction = {}
	if prompt_callback.is_valid():
		prompt_callback.call({})
	if is_instance_valid(_decor_dock): _decor_dock.close_dock()
	call_deferred("_sync_psx_resolution")


func open_market_decor_shop() -> void:
	if not _market_mode or not is_instance_valid(_decor_dock):
		return
	if _decor_dock.visible:
		_decor_dock.close_dock()
		if is_instance_valid(_camera_hud):
			_camera_hud.set_build_active(false)
	else:
		_decor_dock.open_shop_only()
		if is_instance_valid(_camera_hud):
			_camera_hud.set_build_active(true)


func present_market(session: GameSession, selected_shop: StringName, delta: float) -> void:
	if not _market_mode: return
	_anim_time += delta
	if is_instance_valid(atmosphere):
		atmosphere.update_lighting(atmosphere.effective_minutes(session.clock.minutes), false)
	var w: Dictionary = atmosphere.get_time_weights() if is_instance_valid(atmosphere) else {"day": 1.0, "dusk": 0.0, "night": 0.0}
	MarketVisual.update_atmosphere(_market_handles, float(w.day), float(w.dusk), float(w.night))
	if camera_rig != null:
		if selected_shop != _last_market_shop:
			_last_market_shop = selected_shop
			_market_user_panned = false
		if not selected_shop.is_empty():
			if not _market_user_panned:
				camera_rig.set_focus_x(float(MARKET_SHOP_X.get(selected_shop, 0.0)))
				camera_rig.set_target_size(8.2)
		elif not _market_user_panned:
			camera_rig.set_focus_x(sin(_anim_time * 0.22) * 1.6)
			camera_rig.set_target_size(9.6)
		camera_rig.step_camera(camera, delta)


func deactivate() -> void:
	_active = false
	_market_mode = false
	_location_id = &""
	Soundscape.set_apartment_view(false)
	_mid_dragging = false
	_right_down = false
	_right_dragged = false
	_left_build_down = false
	_touch_points.clear()
	_last_pinch_dist = -1.0
	visible = false
	if is_instance_valid(_kiosk_scenery): _kiosk_scenery.visible = false
	if is_instance_valid(_rooftop_scenery): _rooftop_scenery.visible = false
	if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = true
	if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = false
	_viewing_lower_floor = false
	if is_instance_valid(_market_scenery): _market_scenery.visible = false
	if is_instance_valid(_visual_panel): _visual_panel.visible = false
	if is_instance_valid(_camera_hud):
		_camera_hud.set_build_active(false)
		_camera_hud.set_suppressed(true)
	if is_instance_valid(_market_decor_shop_btn): _market_decor_shop_btn.visible = false
	if is_instance_valid(_stair_action_btn): _stair_action_btn.visible = false
	if is_instance_valid(_interact_btn): _interact_btn.visible = false
	if is_instance_valid(_interact_toast_lbl): _interact_toast_lbl.visible = false
	_interact_toast_timer = 0.0
	_near_stairs = false
	_active_interaction = {}
	if prompt_callback.is_valid():
		prompt_callback.call({})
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
	if is_instance_valid(_camera_hud):
		_camera_hud.set_walls_mode(_roof_view_mode)


func set_roof_view_mode(mode: String) -> void:
	_roof_view_mode = mode if mode in ["auto", "full", "cut"] else "auto"
	if is_instance_valid(_camera_hud):
		_camera_hud.set_walls_mode(_roof_view_mode)


func set_apartment_occlusion_target(world_pos: Vector3, active: bool = true) -> void:
	_apt_occlusion_target = world_pos
	_apt_occlusion_has_target = active


func set_apartment_owned(apt_id: StringName, owned: bool) -> void:
	ApartmentFloorVisual.apply_apartment_ownership(_apt_ownership_nodes, _surface_catalog, apt_id, owned)
	if is_instance_valid(_decor_dock):
		_decor_dock.sync_ownership_ui()


func set_kiosk_paint(paint_id: StringName) -> void:
	_kiosk_paint_id = paint_id
	if _location_id == &"kiosk" and is_instance_valid(props):
		KioskVisual.apply_kiosk_paint(props, _kiosk_paint_id)


func decor_dock() -> Control:
	return _decor_dock

func close_decor_dock() -> void:
	if is_instance_valid(_decor_dock):
		_decor_dock.close_dock()

var _overlay_suppressed: bool = false

func set_overlay_buttons_suppressed(suppressed: bool) -> void:
	if _overlay_suppressed == suppressed:
		return
	_overlay_suppressed = suppressed
	if is_instance_valid(_camera_hud):
		_camera_hud.set_suppressed(suppressed or (not _active and not _market_mode))
	if is_instance_valid(_market_decor_shop_btn):
		# MarketHub now integrates the Furniture & Paint Shop as its 7th storefront card
		_market_decor_shop_btn.visible = false

func build_embedded_visuals_controls() -> Control:
	return PsxPostFx.build_embedded_controls(_visual_cfg, _on_visual_config_changed, _on_visual_config_reset)

func open_unified_build() -> void:
	if not is_instance_valid(_decor_dock) or not (_location_id in [&"rooftop", &"kiosk"]):
		return
	if _session != null and _session.build != null and _session.location_id == _location_id:
		if not _session.build.active or _session.build.location_id != _location_id:
			_session.build.begin(_location_id)
	if _location_id == &"kiosk":
		_decor_dock.open_for_kiosk(_kiosk_paint_id)
	else:
		_decor_dock.open_for_floor(-2.88 if _viewing_lower_floor else 0.0)
	if is_instance_valid(_camera_hud):
		_camera_hud.set_build_active(true)
	refresh_preview()


func is_build_mode_active() -> bool:
	return is_instance_valid(_decor_dock) and _decor_dock.visible


func handle_build_cancel() -> bool:
	if not is_build_mode_active():
		return false
	if _decor_dock.has_active_selection():
		_decor_dock.cancel_active()
	else:
		_decor_dock.close_dock()
	return true


func step_build_camera_pan(screen_input: Vector2, delta: float) -> void:
	if camera_rig == null or screen_input.length_squared() < 0.0004 or delta <= 0.0:
		return
	var clamped := screen_input.limit_length(1.0)
	camera_rig.pan_screen(-clamped * (0.85 * delta), camera)
	if _market_mode:
		_market_user_panned = true


func cycle_camera_anchor() -> StringName:
	if camera_rig == null:
		return &"iso"
	var next_anchor := camera_rig.cycle_anchor()
	if is_instance_valid(_camera_hud):
		_camera_hud.set_anchor_state(next_anchor)
	return next_anchor


func recenter_camera() -> void:
	if camera_rig == null:
		return
	_market_user_panned = false
	var focus := Vector2.ZERO
	if _active and not _market_mode:
		var target_pos := Vector3.ZERO
		if _location_id == &"rooftop" and _viewing_lower_floor and is_instance_valid(_apt_player_node):
			target_pos = _apt_player_node.global_position
		elif is_instance_valid(runtime) and is_instance_valid(runtime.player):
			target_pos = runtime.player.global_position
		var state := camera_rig.get_state()
		var base: Vector3 = state.get("base", Vector3.ZERO)
		focus = Vector2(target_pos.x - base.x, target_pos.z - base.z)
	camera_rig.recenter(focus)


func project_world(world_pos: Vector3) -> Vector2:
	if (not _active and not _market_mode) or not is_instance_valid(camera) or not is_instance_valid(display):
		return Vector2.ZERO
	var vp_pos := camera.unproject_position(world_pos)
	var vp_size := Vector2(viewport.size)
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return display.global_position + vp_pos
	return display.global_position + Vector2(vp_pos.x * display.size.x / vp_size.x, vp_pos.y * display.size.y / vp_size.y)


func toggle_decor_dock() -> void:
	if not is_instance_valid(_decor_dock):
		return
	if _market_mode:
		open_market_decor_shop()
		return
	if not (_location_id in [&"rooftop", &"kiosk"]):
		return
	if _decor_dock.visible:
		_decor_dock.close_dock()
	else:
		open_unified_build()


func _is_point_over_build_ui(screen_pos: Vector2) -> bool:
	if _overlay_suppressed:
		return true
	var vp := get_viewport()
	if vp != null:
		var hovered := vp.gui_get_hovered_control()
		if is_instance_valid(hovered) and hovered.visible and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			return true
	if is_instance_valid(_decor_dock) and _decor_dock.visible and _decor_dock.get_global_rect().has_point(screen_pos):
		return true
	if is_instance_valid(_floating_bar) and _floating_bar.visible and _floating_bar.get_global_rect().has_point(screen_pos):
		return true
	if is_instance_valid(_camera_hud) and _camera_hud.visible:
		if _camera_hud.get_global_rect().has_point(screen_pos):
			return true
		for child in _camera_hud.get_children():
			if child is Control and (child as Control).visible and (child as Control).get_global_rect().has_point(screen_pos):
				return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not _active and not _market_mode:
		return
	var build_active := is_build_mode_active() and (_location_id in [&"rooftop", &"kiosk"])
	var disp_size := display.size if (is_instance_valid(display) and display.size.x > 1.0 and display.size.y > 1.0) else Vector2(1280.0, 720.0)

	# Mobile pinch-to-zoom & 2-finger pan
	if event is InputEventScreenTouch:
		if event.pressed:
			if not _is_point_over_build_ui(event.position):
				_touch_points[event.index] = event.position
				if _touch_points.size() == 2:
					var pts := _touch_points.values()
					_last_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
					_last_pinch_mid = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
		else:
			_touch_points.erase(event.index)
			if _touch_points.size() < 2:
				_last_pinch_dist = -1.0
		return
	elif event is InputEventScreenDrag:
		if _touch_points.has(event.index):
			_touch_points[event.index] = event.position
		if _touch_points.size() == 2 and camera_rig != null:
			var pts2 := _touch_points.values()
			var p0: Vector2 = pts2[0]
			var p1: Vector2 = pts2[1]
			var dist := p0.distance_to(p1)
			var mid := (p0 + p1) * 0.5
			if _last_pinch_dist > 0.0:
				var dd := dist - _last_pinch_dist
				if absf(dd) > 0.1:
					camera_rig.zoom_by(-dd * 0.015)
				var dm := mid - _last_pinch_mid
				if dm.length_squared() > 0.01:
					camera_rig.pan_screen(dm / disp_size, camera)
					if _market_mode:
						_market_user_panned = true
			_last_pinch_dist = dist
			_last_pinch_mid = mid
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMagnifyGesture:
		if camera_rig != null and not _is_point_over_build_ui(event.position):
			camera_rig.zoom_by((1.0 - event.factor) * 6.0)
			get_viewport().set_input_as_handled()
			return

	# Keyboard shortcuts
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_HOME:
			recenter_camera()
			get_viewport().set_input_as_handled()
			return
		if build_active:
			if event.keycode == KEY_ESCAPE:
				handle_build_cancel()
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_R:
				if _decor_dock.rotate_selected():
					get_viewport().set_input_as_handled()
					return
			elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				if _decor_dock.confirm_active():
					get_viewport().set_input_as_handled()
					return
			elif event.keycode == KEY_Z and event.ctrl_pressed:
				if _decor_dock.undo():
					get_viewport().set_input_as_handled()
					return

	# Mouse buttons (wheel zoom, middle orbit/pan, right tap-rotate vs drag-orbit/pan, left build click)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if camera_rig != null and not _is_point_over_build_ui(event.position):
				camera_rig.zoom_by(-0.85)
				get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if camera_rig != null and not _is_point_over_build_ui(event.position):
				camera_rig.zoom_by(0.85)
				get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				if not _is_point_over_build_ui(event.position):
					_mid_dragging = true
					get_viewport().set_input_as_handled()
			else:
				_mid_dragging = false
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if not _is_point_over_build_ui(event.position):
					_right_down = true
					_right_dragged = false
					_right_press_pos = event.position
					get_viewport().set_input_as_handled()
			else:
				var was_down := _right_down
				var was_dragged := _right_dragged
				_right_down = false
				_right_dragged = false
				if was_down and not was_dragged and build_active:
					if _decor_dock.rotate_selected():
						get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if build_active and not _is_point_over_build_ui(event.position):
					_left_build_down = true
					var fy := -2.88 if (_location_id == &"rooftop" and _viewing_lower_floor) else 0.0
					var xz := _screen_to_plane(event.position, fy)
					if _decor_dock.handle_world_click(xz, fy):
						get_viewport().set_input_as_handled()
			else:
				_left_build_down = false
			return

	# Mouse motion (camera orbit/pan or build hover/drag)
	if event is InputEventMouseMotion:
		if _mid_dragging or _right_down:
			if _right_down and not _right_dragged and event.position.distance_to(_right_press_pos) >= 6.0:
				_right_dragged = true
			if (_mid_dragging or _right_dragged) and camera_rig != null:
				if event.shift_pressed:
					camera_rig.pan_screen(event.relative / disp_size, camera)
				else:
					camera_rig.orbit(-event.relative.x * 0.25, event.relative.y * 0.22)
				if _market_mode:
					_market_user_panned = true
				get_viewport().set_input_as_handled()
				return
		elif build_active and not _is_point_over_build_ui(event.position):
			var fy_m := -2.88 if (_location_id == &"rooftop" and _viewing_lower_floor) else 0.0
			var xz_m := _screen_to_plane(event.position, fy_m)
			if _left_build_down:
				_decor_dock.handle_world_drag(xz_m, fy_m)
			else:
				_decor_dock.handle_world_hover(xz_m, fy_m)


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
	Soundscape.set_apartment_view(lower)
	Soundscape.play_ui(&"floor_switch")
	if is_instance_valid(_rooftop_upper_level): _rooftop_upper_level.visible = not lower
	if is_instance_valid(_apartment_interior_level): _apartment_interior_level.visible = lower
	if is_instance_valid(props): props.visible = not lower
	for a in actors.values():
		if is_instance_valid(a): a.visible = not lower
	if is_instance_valid(_camera_hud):
		_camera_hud.set_floor_lower(lower)
	if lower:
		if camera_rig != null:
			camera_rig.set_location(&"apartments", false)
		if is_instance_valid(_decor_dock): _decor_dock.set_floor_y(-2.88)
	else:
		if camera_rig != null:
			camera_rig.set_location(&"rooftop", false)
		if is_instance_valid(_decor_dock): _decor_dock.set_floor_y(0.0)


func toggle_visuals_panel() -> void:
	if (not _active and not _market_mode) or not is_instance_valid(_visual_panel): return
	_visual_panel.visible = not _visual_panel.visible
	if _visual_panel.visible and _visual_sync.is_valid():
		_visual_sync.call(_visual_cfg)


func _has_clear_rooftop_los(from_xz: Vector2, to_xz: Vector2, lower_floor: bool) -> bool:
	if not lower_floor:
		if is_instance_valid(_session) and _session.spaces != null:
			return _session.spaces.interaction_line_clear(&"rooftop", from_xz, to_xz)
		return true
	# Lower floor: prevent interacting across the central stairwell dividing wall (x = ±1.15)
	if (from_xz.x < -1.15 and to_xz.x > -1.15) or (from_xz.x > -1.15 and to_xz.x < -1.15):
		return false
	if (from_xz.x < 1.15 and to_xz.x > 1.15) or (from_xz.x > 1.15 and to_xz.x < 1.15):
		if not (from_xz.y >= 1.55 and to_xz.y >= 1.55):
			return false
	return true


func _resolve_player_walk_speed() -> float:
	var base_spd := 1.65
	var brisk_spd := 2.35
	if is_instance_valid(_session) and _session.config != null:
		var sp: Dictionary = _session.config.section("spatial")
		base_spd = float(sp.get("player_speed", 1.65))
		brisk_spd = float(sp.get("player_brisk_speed", base_spd * 1.42))
	return brisk_spd if Input.is_key_pressed(KEY_SHIFT) else base_spd


func trigger_player_pick_pulse() -> void:
	if _location_id == &"rooftop" and _viewing_lower_floor and _apt_player_node is CharacterVisual3D:
		(_apt_player_node as CharacterVisual3D).trigger_pick_pulse()
	elif actors.has("player") and is_instance_valid(actors["player"]):
		(actors["player"] as CharacterVisual3D).trigger_pick_pulse()


func step(screen_input: Vector2, delta: float) -> void:
	if not is_active(): return
	if _location_id == &"rooftop" and _viewing_lower_floor:
		_step_apartment_player(screen_input.limit_length(1.0), delta)
	else:
		var clamped := screen_input.limit_length(1.0)
		var ramp := 7.5 if clamped.length_squared() > 0.01 else 11.0
		_smoothed_move_input = _smoothed_move_input.move_toward(clamped, delta * ramp)
		var rm_factor := 1.0
		if actors.has("player") and is_instance_valid(actors["player"]):
			rm_factor = (actors["player"] as CharacterVisual3D).get_root_motion_stride_factor(delta)
		if is_instance_valid(runtime) and is_instance_valid(runtime.player):
			runtime.player._speed = _resolve_player_walk_speed() * rm_factor
		runtime.step_screen(_smoothed_move_input, camera, delta)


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
		var target_fan_spd := 14.0 if (session.home != null and session.home.fan_on) else 0.0
		_fan_spin_speed = lerpf(_fan_spin_speed, target_fan_spd, clampf(delta * 3.2, 0.0, 1.0))
		if _fan_spin_speed > 0.05 and is_instance_valid(props):
			for child in props.get_children():
				var blades := child.get_node_or_null("FanBlades")
				if blades != null: blades.rotation.z += delta * _fan_spin_speed
	var player_moving := _smoothed_move_input.length_squared() > 0.02
	var player_world_pos := Vector3.ZERO
	if _location_id == &"rooftop" and _viewing_lower_floor and is_instance_valid(_apt_player_node):
		player_world_pos = _apt_player_node.global_position
	elif is_instance_valid(runtime) and is_instance_valid(runtime.player):
		player_world_pos = runtime.player.global_position
	if camera_rig != null:
		camera_rig.update_follow(player_world_pos, player_moving, is_build_mode_active(), delta)
		camera_rig.step_camera(camera, delta)
	_actor("player", runtime.player, session.seat_use.player_slot(), delta, &"player")
	var building_open_for_build := session.build.active
	if _location_id == &"kiosk":
		var service := session.visitors
		for id in runtime.motors:
			var visit: VisitState = service.visits.get(StringName(id))
			var char_id: StringName = visit.character_id if visit != null else StringName(id)
			_actor(str(id), runtime.motors[id], service.seating.slot_for(StringName(id)) if service.seating.seated(StringName(id)) else {}, delta, char_id)
		if is_instance_valid(roof):
			var is_cutaway := _resolve_cutaway(building_open_for_build, session.spaces.building_at(&"kiosk", session.player_ground) != &"")
			InteriorGIProbes.set_cutaway_shadow_only(roof, is_cutaway)
	else:
		for id in runtime.motors:
			var gid := StringName(id)
			var res_rec := session.residential.current
			var r_char_id: StringName = res_rec.character_id if (res_rec != null and res_rec.id == gid) else gid
			_actor(str(id), runtime.motors[id], session.seat_use.guest_slot() if session.seat_use.guest_seated(gid) else {}, delta, r_char_id)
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
			if not has_occ and is_instance_valid(_apt_player_node):
				occ_pos = _apt_player_node.global_position
				has_occ = true
			var cam_dir := camera_rig.camera_direction() if camera_rig != null else GroundSpace3D.camera_direction()
			_apartment_occlusion.update(occ_pos, has_occ, cam_dir, occ_mode)
		if is_instance_valid(props):
			var upper_walls := props.get_node_or_null("CutawayUpperWalls")
			if upper_walls != null:
				InteriorGIProbes.set_cutaway_shadow_only(upper_walls, rt_cutaway)
	if _location_id == &"rooftop" and _viewing_lower_floor and _apt_player_node is CharacterVisual3D:
		(_apt_player_node as CharacterVisual3D).update_from_world_motion(delta, _apt_player_node.global_position, _apt_player_seated)
	_sync_surface_items_3d(session)
	_update_proximity_prompts(delta)
	if is_instance_valid(_decor_dock) and _decor_dock.visible and _decor_dock.has_active_selection() and is_instance_valid(_floating_bar):
		var anchor: Variant = _decor_dock.active_anchor_world_pos()
		if anchor is Vector3:
			_floating_bar.set_screen_anchor(project_world(anchor as Vector3), _decor_dock.global_position.y)


func _resolve_cutaway(building_open_for_build: bool, player_inside: bool) -> bool:
	if _roof_view_mode == "full":
		return false
	if _roof_view_mode == "cut":
		return true
	var zoom_cut := camera_rig != null and camera_rig.wants_interior_cutaway()
	return roof_auto and (building_open_for_build or player_inside or zoom_cut)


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
		KioskVisual.apply_kiosk_paint(props, _kiosk_paint_id)
	else:
		RooftopVisual.build_dynamic_rooftop(props, _session, runtime.geometry)
	_tween_changed_doors(props)
	_surface_items_sig = ""


func _sync_surface_items_3d(session: GameSession) -> void:
	if not is_instance_valid(runtime) or not is_instance_valid(session) or session.items == null or session.spaces == null:
		return
	var placements: Dictionary = session.spaces.snapshot().get("placements", {})
	var sig_parts: PackedStringArray = [str(_location_id), str(revision)]
	var entries: Array[Dictionary] = []
	for host_id in placements:
		var p: Dictionary = placements[host_id]
		if StringName(str(p.get("location_id", ""))) != _location_id:
			continue
		var slot_id := StringName(str(host_id) + ":top")
		var on_top: Array = session.items.items_in(slot_id)
		if on_top.is_empty():
			continue
		var host_item: Dictionary = session.items.get_item(StringName(str(host_id)))
		var host_def: Dictionary = session.items.definition(StringName(str(host_item.get("definition_id", ""))))
		var g: Vector2 = session.spaces.ground(StringName(str(host_id)))
		var surface_y := 0.90 if str(host_id).begins_with("counter_") else (0.74 if str(host_id).begins_with("table_") else float(host_def.get("height", 0.76)))
		for item in on_top:
			var iid := str(item.get("id", ""))
			var did := str(item.get("definition_id", ""))
			sig_parts.append(str(host_id) + ":" + iid + ":" + did)
			entries.append({"id": iid, "def": did, "ground": g, "top_y": surface_y})
	var next_sig := "|".join(sig_parts)
	if next_sig == _surface_items_sig and is_instance_valid(_surface_items_root):
		return
	_surface_items_sig = next_sig
	if is_instance_valid(_surface_items_root):
		_surface_items_root.queue_free()
	_surface_items_root = Node3D.new()
	_surface_items_root.name = "SurfaceItems3D"
	runtime.add_child(_surface_items_root)
	for e in entries:
		var prop := _build_surface_item_prop(str(e.def))
		var g2: Vector2 = e.ground
		prop.position = Vector3(g2.x, float(e.top_y), g2.y)
		_surface_items_root.add_child(prop)
		WorldTween.pop_in(prop)


func _build_surface_item_prop(def_id: String) -> Node3D:
	var root_n := Node3D.new()
	var lower := def_id.to_lower()
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.65
	if lower.contains("tea") or lower.contains("drink") or lower.contains("soda"):
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.042
		cyl.bottom_radius = 0.034
		cyl.height = 0.105
		mat.albedo_color = Color("#b86b28") if lower.contains("tea") else Color("#2f7e5b")
		mat.roughness = 0.35
		cyl.material = mat
		mi.mesh = cyl
		mi.position.y = 0.0525
	elif lower.contains("kebda") or lower.contains("sandwich") or lower.contains("kofta") or lower.contains("hawawshi") or lower.contains("shawarma") or lower.contains("potato") or lower.contains("sausage"):
		var plate := CylinderMesh.new()
		plate.top_radius = 0.115
		plate.bottom_radius = 0.095
		plate.height = 0.022
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color("#e8e2d5")
		pmat.roughness = 0.55
		plate.material = pmat
		mi.mesh = plate
		mi.position.y = 0.011
		var food := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.14, 0.048, 0.085)
		mat.albedo_color = Color("#c28a46")
		fm.material = mat
		food.mesh = fm
		food.position.y = 0.044
		root_n.add_child(food)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.16, 0.11, 0.14)
		mat.albedo_color = Color("#9b7c54")
		box.material = mat
		mi.mesh = box
		mi.position.y = 0.055
	root_n.add_child(mi)
	return root_n


func _tween_changed_doors(root_node: Node3D) -> void:
	if not is_instance_valid(root_node):
		return
	for door_name: String in ["HomeDoorPivot", "BathDoorPivot", "KioskDoorLeaf"]:
		var door := root_node.get_node_or_null(door_name) as Node3D
		if door == null:
			continue
		var key: String = str(_location_id) + ":" + door_name
		var target_yaw := door.rotation.y
		if _last_door_yaws.has(key):
			var prev_yaw := float(_last_door_yaws[key])
			if absf(target_yaw - prev_yaw) > 0.05:
				WorldTween.swing_door(door, prev_yaw, target_yaw)
		_last_door_yaws[key] = target_yaw


func _active_speech_key(visit_id: StringName, character_id: StringName) -> String:
	if not is_instance_valid(_session) or _session.narrative == null:
		return ""
	var vid_str := str(visit_id)
	var focused := _session.narrative.focused_session()
	var is_personal := _session.personal != null and _session.personal.holds_visit(visit_id)
	for conv: ConversationSession in _session.narrative.sessions.values():
		if conv == null or conv.finished or not (vid_str in conv.participants):
			continue
		# Only animate gestures for real 2-person conversations (never solo thoughts/passing remarks)
		var is_real_conv := is_personal or (conv == focused) or conv.context_extra.has("peer_id")
		if not is_real_conv:
			continue
		if conv.current == null or conv.current.text.is_empty():
			continue
		# Only animate the character who is ACTUALLY delivering the current spoken line
		if conv.current.speaker_id == character_id or conv.current.speaker_id == visit_id:
			return str(conv.id) + ":" + str(conv.current.text.hash())
	return ""


func _conversation_partner_node(actor_id: String) -> Node3D:
	if not is_instance_valid(_session) or not is_instance_valid(runtime):
		return null
	if actor_id == "player":
		if _session.personal != null and _session.personal.active():
			var vid := str(_session.personal._hub.get("visit_id", ""))
			if runtime.motors.has(vid) and is_instance_valid(runtime.motors[vid]):
				return runtime.motors[vid] as Node3D
		if _session.narrative != null:
			var focused := _session.narrative.focused_session()
			if focused != null and not focused.finished:
				for p in focused.participants:
					var ps := str(p)
					if runtime.motors.has(ps) and is_instance_valid(runtime.motors[ps]):
						return runtime.motors[ps] as Node3D
		return null
	var vid_sn := StringName(actor_id)
	# Visitor talking with player -> face player!
	if _session.personal != null and _session.personal.holds_visit(vid_sn):
		return runtime.player as Node3D if is_instance_valid(runtime.player) else null
	if _session.narrative != null:
		var focused := _session.narrative.focused_session()
		if focused != null and not focused.finished and actor_id in focused.participants:
			if focused.context_extra.get("peer_participating", false) or not focused.context_extra.has("peer_id"):
				return runtime.player as Node3D if is_instance_valid(runtime.player) else null
	# Visitor talking face-to-face with another visitor -> face peer partner!
	if _session.visitors != null and _session.visitors.peers.active(vid_sn):
		var partner := str(_session.visitors.peers.partner_of(vid_sn))
		if runtime.motors.has(partner) and is_instance_valid(runtime.motors[partner]):
			return runtime.motors[partner] as Node3D
	return null


func _actor(id: String, motor: ActorMotor3D, sitting: Dictionary, delta: float = 0.016, character_id: StringName = &"") -> void:
	var resolved_profile: StringName = character_id if not character_id.is_empty() else (&"player" if id == "player" else StringName(id))
	if not actors.has(id) or not is_instance_valid(actors[id]):
		var cv: CharacterVisual3D = CharacterVisual.new()
		cv.name = "CharVisual_" + id
		var day_seed := int(_session.clock.day) if (_session != null and _session.clock != null) else 0
		var visit_seed := day_seed if id == "player" else (day_seed * 97 + absi(id.hash()))
		cv.setup(resolved_profile, visit_seed)
		cv.apply_graphics_lod_bias(str(_visual_cfg.get("quality", "balanced")))
		motor.add_child(cv)
		actors[id] = cv
	var visual: CharacterVisual3D = actors[id] as CharacterVisual3D
	var is_seated := not sitting.is_empty()
	var speech_key := "" if id == "player" else _active_speech_key(StringName(id), resolved_profile)
	var is_talking := not speech_key.is_empty()
	var talk_partner := _conversation_partner_node(id)
	var facing := motor.pose.facing
	var target_yaw := atan2(facing.x, facing.y)
	# Always turn body directly toward conversation partner when standing and talking (never talk with back turned!)
	if not is_seated and is_instance_valid(talk_partner):
		var to_partner := talk_partner.global_position - motor.global_position
		if Vector2(to_partner.x, to_partner.z).length_squared() > 0.04:
			target_yaw = atan2(to_partner.x, to_partner.z)
	var prev_yaw: float = float(_actor_yaws.get(id, target_yaw))
	var smooth_yaw := lerp_angle(prev_yaw, target_yaw, 1.0 - exp(-10.5 * delta))
	_actor_yaws[id] = smooth_yaw
	visual.rotation.y = smooth_yaw
	visual.set_turn_rate(angle_difference(prev_yaw, smooth_yaw) / maxf(delta, 0.001))
	visual.position = Vector3.ZERO
	if is_seated:
		visual.position = GroundSpace3D.world(sitting.anchor - motor.pose.ground, float(sitting.height) - 0.45)
	var is_carrying := (id == "player" and is_instance_valid(_session) and _session.cooking != null and _session.cooking.held_item() != null)
	visual.update_from_world_motion(delta, motor.global_position, is_seated, is_seated and id != "player", is_carrying, is_talking, speech_key)
	if is_instance_valid(talk_partner):
		visual.set_look_target(talk_partner.global_position + Vector3(0.0, 1.52, 0.0), 0.90)
	elif id != "player" and is_instance_valid(runtime) and is_instance_valid(runtime.player):
		var player_node: Node3D = runtime.player as Node3D
		var p_pos: Vector3 = player_node.global_position + Vector3(0.0, 1.52, 0.0)
		if motor.global_position.distance_to(player_node.global_position) <= 2.4:
			visual.set_look_target(p_pos, 0.40)
		else:
			visual.clear_look_target()
	else:
		visual.clear_look_target()
	var rig := _kiosk_gi_probes if _location_id == &"kiosk" else _rooftop_gi_probes
	if is_instance_valid(rig) and is_instance_valid(atmosphere):
		var tw: Dictionary = atmosphere.get_time_weights()
		var probe_tint := rig.sample_actor_tint(motor.global_position + Vector3(0.0, 1.0, 0.0), tw.day, tw.dusk, tw.night)
		visual.apply_probe_tint(probe_tint)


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


func _exit_tree() -> void:
	if LocaleService.current != null and LocaleService.current.changed.is_connected(_refresh_overlay_locale):
		LocaleService.current.changed.disconnect(_refresh_overlay_locale)
	Soundscape.set_apartment_view(false)
