class_name TitleScenery3D
extends Control
## Presentation-only live 3D Kiosk & Nile Corniche diorama backdrop for TitleScreen.
## When given a read-only saved preview GameSession, it renders the player's ACTUAL
## Kiosk furniture layout, placed 3D decor, paint color, and saved time of day.
## Zero simulation ticks, saves, commands, or visitors are ever mutated.

const CornicheVisual = preload("res://game/world/three_d/corniche_visual_3d.gd")
const KioskVisual = preload("res://game/world/three_d/kiosk_visual_3d.gd")
const KioskAtmosphere = preload("res://game/world/three_d/kiosk_atmosphere_3d.gd")
const CairoDetails = preload("res://game/world/three_d/cairo_details_3d.gd")
const InteriorGIProbes = preload("res://game/world/three_d/interior_gi_probes_3d.gd")
const PsxPostFx = preload("res://game/world/three_d/psx_post_fx_3d.gd")
const GroundSpace = preload("res://game/world/three_d/ground_space_3d.gd")
const DecorPersistence = preload("res://game/world/three_d/decor_persistence_3d.gd")
const SimsDecorDock = preload("res://game/world/three_d/sims_decor_dock_3d.gd")

const FELUCCA_GLB = preload("res://assets/three_d/kiosk/nile_felucca.glb")
const COUNTER_GLB = preload("res://assets/three_d/kiosk/counter.glb")
const TEA_GLB = preload("res://assets/three_d/kiosk/tea_station.glb")
const GRILL_GLB = preload("res://assets/three_d/kiosk/kebda_grill.glb")
const FRIDGE_GLB = preload("res://assets/three_d/kiosk/fridge.glb")
const BACK_DETAILS_GLB = preload("res://assets/three_d/kiosk/kiosk_back_details.glb")
const SODA_CRATE_GLB = preload("res://assets/three_d/kiosk/soda_crate.glb")
const CAFE_TABLE_GLB = preload("res://assets/three_d/kiosk/cafe_table.glb")
const CAFE_STOOL_GLB = preload("res://assets/three_d/kiosk/cafe_stool.glb")
const BENCH_GLB = preload("res://assets/three_d/kiosk/corniche_bench.glb")

const DUSK_MINUTES := 1065.0 # 17:45 — warm golden Nile dusk glow for fresh players

class _VignetteOverlay extends TextureRect:
	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_SCALE
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.28, 0.52, 0.80, 1.0])
		grad.colors = PackedColorArray([
			Color(0.05, 0.11, 0.16, 0.68),
			Color(0.05, 0.11, 0.16, 0.30),
			Color(0.05, 0.11, 0.16, 0.0),
			Color(0.05, 0.10, 0.14, 0.05),
			Color(0.04, 0.09, 0.13, 0.36),
		])
		var gtex := GradientTexture2D.new()
		gtex.gradient = grad
		gtex.width = 4
		gtex.height = 128
		gtex.fill = GradientTexture2D.FILL_LINEAR
		gtex.fill_from = Vector2(0.0, 0.0)
		gtex.fill_to = Vector2(0.0, 1.0)
		texture = gtex

var _config: SessionConfig
var _preview_session: GameSession
var _has_saved_state: bool = false
var _display: SubViewportContainer
var _viewport: SubViewport
var _scenery_root: Node3D
var _kiosk_props_root: Node3D
var _camera: Camera3D
var _atmosphere: Node3D
var _felucca: Node3D
var _psx_mat: ShaderMaterial
var _fallback_2d: NileLoadingScenery
var _vignette: _VignetteOverlay
var _mode_3d: bool = true
var _time: float = 0.0
var _display_minutes: float = DUSK_MINUTES
var _diorama_ready: bool = false

func configure(config: SessionConfig, enable_3d: bool = true, preview_session: GameSession = null, has_saved_state: bool = false) -> void:
	_config = config
	_preview_session = preview_session
	_has_saved_state = has_saved_state
	_mode_3d = enable_3d
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_fallback_2d = NileLoadingScenery.new()
	add_child(_fallback_2d)

	_vignette = _VignetteOverlay.new()
	add_child(_vignette)

	_sync_mode()

func set_preview_session(session: GameSession, has_saved_state: bool = false) -> void:
	if is_instance_valid(_preview_session) and _preview_session != session:
		_preview_session.queue_free()
	_preview_session = session
	_has_saved_state = has_saved_state
	if _diorama_ready and is_instance_valid(_kiosk_props_root):
		_rebuild_kiosk_contents()
		_update_display_minutes()

func set_mode_3d(enabled: bool) -> void:
	if _mode_3d == enabled:
		return
	_mode_3d = enabled
	_sync_mode()

func _exit_tree() -> void:
	if is_instance_valid(_preview_session):
		_preview_session.queue_free()
		_preview_session = null

func _update_display_minutes() -> void:
	if _has_saved_state and is_instance_valid(_preview_session):
		_display_minutes = fposmod(_preview_session.clock.minutes, 1440.0)
	else:
		_display_minutes = DUSK_MINUTES
	if is_instance_valid(_atmosphere):
		_atmosphere.set_time_mode("live" if _has_saved_state else "dusk")
		_atmosphere.update_lighting(_display_minutes, false)

func _sync_mode() -> void:
	var can_render_3d := (
		_mode_3d
		and DisplayServer.get_name() != "headless"
		and _config != null
		and _config.section("locations").has("kiosk")
	)
	if can_render_3d and not _diorama_ready:
		_build_diorama()
	if is_instance_valid(_display):
		_display.visible = can_render_3d
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if can_render_3d else SubViewport.UPDATE_DISABLED
	if is_instance_valid(_fallback_2d):
		_fallback_2d.visible = not can_render_3d
		_fallback_2d.set_active(not can_render_3d)
	if is_instance_valid(_vignette):
		_vignette.visible = can_render_3d
	set_process(can_render_3d and is_visible_in_tree())

func _ready() -> void:
	visibility_changed.connect(func():
		set_process(_mode_3d and _diorama_ready and is_visible_in_tree()))

func _build_diorama() -> void:
	_diorama_ready = true
	_display = SubViewportContainer.new()
	_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_display.stretch = true
	_display.stretch_shrink = 2
	_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_display)
	move_child(_display, 0)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.gui_disable_input = true
	_display.add_child(_viewport)

	var vcfg := PsxPostFx.load_config(true)
	vcfg.time_mode = "live" if _has_saved_state else "dusk"
	vcfg = PsxPostFx.sanitize_config(vcfg)
	_psx_mat = PsxPostFx.create_material(str(vcfg.preset))
	PsxPostFx.apply_config(_psx_mat, vcfg)
	_display.material = _psx_mat
	_viewport.size_changed.connect(func(): PsxPostFx.sync_resolution(_psx_mat, _viewport))
	call_deferred("_sync_psx")

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 10.6
	_camera.near = 1.0
	_camera.far = 85.0
	_viewport.add_child(_camera)
	_aim_camera(0.0)
	_camera.current = true

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#1e3d4c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#c9d6d8")
	env.environment.ambient_light_energy = 0.45
	_viewport.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffd59c")
	sun.light_energy = 0.95
	sun.rotation_degrees = Vector3(-28, -42, 0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.35
	sun.directional_shadow_max_distance = 32.0
	_viewport.add_child(sun)

	_scenery_root = Node3D.new()
	_viewport.add_child(_scenery_root)

	var kiosk_loc: Dictionary = _config.section("locations").kiosk
	CornicheVisual.build(_scenery_root, kiosk_loc)
	KioskVisual.build_static_floor(_scenery_root)
	var roof: Node3D = KioskVisual.build_cutaway_roof(_scenery_root)
	roof.visible = false # Keep interior warmly visible on the title postcard

	InteriorGIProbes.build_rig(_scenery_root, "TitleKioskGIProbes", [
		{"pos": Vector3(0.0, 1.1, -0.5), "radius": 2.6, "indoor": 1.0, "tag": "kiosk_center"},
		{"pos": Vector3(0.0, 1.1, 2.6), "radius": 3.5, "indoor": 0.0, "tag": "corniche_front"},
	])
	CairoDetails.add_kiosk_details(_scenery_root)

	_kiosk_props_root = Node3D.new()
	_kiosk_props_root.name = "TitleKioskLiveRoot"
	_scenery_root.add_child(_kiosk_props_root)
	_rebuild_kiosk_contents()

	_felucca = FELUCCA_GLB.instantiate()
	_felucca.position = Vector3(-1.5, -0.78, -6.8)
	_felucca.rotation.y = deg_to_rad(8.0)
	_scenery_root.add_child(_felucca)

	_atmosphere = KioskAtmosphere.new()
	_viewport.add_child(_atmosphere)
	_atmosphere.configure(env, sun, roof, _config.section("atmosphere"), kiosk_loc)
	_atmosphere.apply_water_config(vcfg)
	_update_display_minutes()

func _rebuild_kiosk_contents() -> void:
	for c in _kiosk_props_root.get_children():
		_kiosk_props_root.remove_child(c)
		c.queue_free()

	if is_instance_valid(_preview_session):
		var dynamic_root := Node3D.new()
		dynamic_root.name = "LiveSavedKiosk"
		_kiosk_props_root.add_child(dynamic_root)
		var kiosk_loc: Dictionary = _config.section("locations").kiosk
		var geom := LocationGeometry3D.new()
		geom.refresh(LocationDefinition.new(&"kiosk", kiosk_loc), _preview_session)
		KioskVisual.build_dynamic_kiosk(dynamic_root, _preview_session, geom)
		geom.free()

		# Apply saved 3D kiosk paint & placed furniture read-only
		var decor := DecorPersistence.load_state()
		if not decor.is_empty():
			var paint_id := StringName(str(decor.get("kiosk_paint_id", "classic_green")))
			KioskVisual.apply_kiosk_paint(dynamic_root, paint_id)
			var catalog_map := {}
			for entry in SimsDecorDock.CATALOG_ITEMS:
				catalog_map[str(entry.id)] = str(entry.path)
			for rec in decor.get("placed_kiosk", []):
				if not (rec is Dictionary):
					continue
				var cid := str(rec.get("catalog_id", ""))
				if not catalog_map.has(cid):
					continue
				var packed := load(str(catalog_map[cid])) as PackedScene
				if packed == null:
					continue
				var prop := packed.instantiate() as Node3D
				if prop == null:
					continue
				prop.position = Vector3(float(rec.get("x", 0.0)), float(rec.get("floor_y", 0.0)), float(rec.get("z", 0.0)))
				prop.rotation.y = -float(int(rec.get("rot_steps", 0))) * PI * 0.5
				dynamic_root.add_child(prop)

		_add_warm_lights(dynamic_root)
		return

	_build_showcase_kiosk(_kiosk_props_root)

func _add_warm_lights(parent: Node3D) -> void:
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("#ffcf87")
	bulb.light_energy = 2.6
	bulb.omni_range = 7.5
	bulb.position = Vector3(0.2, 2.35, -0.35)
	bulb.shadow_enabled = false
	parent.add_child(bulb)

	var porch_glow := OmniLight3D.new()
	porch_glow.light_color = Color("#ffd598")
	porch_glow.light_energy = 1.4
	porch_glow.omni_range = 6.5
	porch_glow.position = Vector3(2.8, 2.2, 1.6)
	porch_glow.shadow_enabled = false
	parent.add_child(porch_glow)

func _build_showcase_kiosk(parent: Node3D) -> void:
	var walls := Node3D.new()
	walls.name = "TitleKioskShowcase"
	parent.add_child(walls)

	var teal_mat := StandardMaterial3D.new()
	teal_mat.albedo_color = Color("#245c63")
	teal_mat.roughness = 0.85
	var plaster_mat := StandardMaterial3D.new()
	plaster_mat.albedo_color = Color("#edd7b0")
	plaster_mat.roughness = 0.92
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#4a3322")
	trim_mat.roughness = 0.82

	var add_wall := func(pos: Vector3, sz: Vector3, mat: StandardMaterial3D):
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = sz
		b.material = mat
		m.mesh = b
		m.position = pos
		walls.add_child(m)

	add_wall.call(Vector3(0.0, 0.55, -2.05), Vector3(4.92, 1.1, 0.18), teal_mat)
	add_wall.call(Vector3(0.0, 1.745, -2.05), Vector3(4.92, 1.29, 0.18), plaster_mat)
	add_wall.call(Vector3(0.0, 2.43, -2.05), Vector3(4.92, 0.08, 0.24), trim_mat)
	add_wall.call(Vector3(-2.55, 0.55, -0.75), Vector3(0.18, 1.1, 2.42), teal_mat)
	add_wall.call(Vector3(-2.55, 1.745, -0.75), Vector3(0.18, 1.29, 2.42), plaster_mat)
	add_wall.call(Vector3(-2.55, 2.43, -0.75), Vector3(0.24, 0.08, 2.42), trim_mat)
	add_wall.call(Vector3(2.55, 0.45, -0.5), Vector3(0.18, 0.9, 2.92), teal_mat)
	add_wall.call(Vector3(0.45, 0.45, 1.05), Vector3(4.02, 0.9, 0.18), teal_mat)
	add_wall.call(Vector3(0.45, 0.935, 1.05), Vector3(4.02, 0.07, 0.28), trim_mat)

	_place_glb(walls, BACK_DETAILS_GLB, Vector3(0.0, 0.0, -1.92), 0.0)
	_place_glb(walls, COUNTER_GLB, Vector3(-0.35, 0.0, -0.35), 0.0)
	_place_glb(walls, TEA_GLB, Vector3(-1.05, 0.90, -0.35), 0.0)
	_place_glb(walls, GRILL_GLB, Vector3(0.35, 0.90, -0.35), 0.0)
	_place_glb(walls, FRIDGE_GLB, Vector3(1.92, 0.0, -1.42), 0.0)
	_place_glb(walls, SODA_CRATE_GLB, Vector3(1.95, 0.0, -0.35), 14.0)
	_place_glb(walls, CAFE_TABLE_GLB, Vector3(3.65, 0.0, 1.55), 0.0)
	_place_glb(walls, CAFE_STOOL_GLB, Vector3(3.0, 0.0, 1.75), 12.0)
	_place_glb(walls, CAFE_STOOL_GLB, Vector3(4.25, 0.0, 1.35), -20.0)
	_place_glb(walls, BENCH_GLB, Vector3(-3.9, 0.0, -3.1), 0.0)
	_add_warm_lights(walls)

func _place_glb(parent: Node3D, scene: PackedScene, pos: Vector3, yaw_deg: float) -> void:
	if scene == null:
		return
	var node := scene.instantiate() as Node3D
	if node == null:
		return
	node.position = pos
	node.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(node)

func _aim_camera(sway: float) -> void:
	if not is_instance_valid(_camera):
		return
	var target := Vector3(0.25 + sway, 1.55, -1.25)
	_camera.position = target + GroundSpace.camera_direction() * 18.0
	_camera.look_at(target)

func _sync_psx() -> void:
	if is_instance_valid(_viewport) and _psx_mat != null:
		PsxPostFx.sync_resolution(_psx_mat, _viewport)

func _process(delta: float) -> void:
	if not _diorama_ready or not _mode_3d:
		return
	_time = fmod(_time + delta, 120.0)
	_aim_camera(sin(_time * 0.22) * 0.50)
	if is_instance_valid(_felucca):
		_felucca.position.x = fposmod(_time * 0.42 + 6.5, 22.0) - 11.0
		_felucca.position.y = -0.78 + sin(_time * 1.6) * 0.045
		_felucca.rotation.z = sin(_time * 1.1) * 0.025
	if is_instance_valid(_atmosphere):
		_atmosphere.update_lighting(_display_minutes, false)
