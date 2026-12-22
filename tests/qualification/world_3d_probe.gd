extends Control
## Developer-only scene: diagnostic meshes from actual kiosk layout, not final art.
var _store := ContentStore.new()
var _session := GameSession.new()
var _world := LocationGeometry3D.new()
var _camera := Camera3D.new()
var _motor := ActorMotor3D.new()
var _source: LocationDefinition
var _viewport := SubViewport.new()
var _display := SubViewportContainer.new()
var _meshes := Node3D.new()
var _roof := Node3D.new()
var _status := Label.new()
var _path := PackedVector2Array()
var _goal := Vector2.ZERO
var _auto := true
func _ready() -> void:
 if not _store.load_directory("res://content").ok: push_error("content load failed");return
 add_child(_session)
 if not _session.configure(SessionConfig.new(_store.bundle(),_store.fingerprint,_store.source_root)).ok: push_error("session configure failed");return
 _session.start_new();_session.running=false
 _source=LocationDefinition.new(&"kiosk",_store.section("locations").kiosk)
 add_child(_display);_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _display.offset_bottom=-64;_display.stretch=true;_display.stretch_shrink=2
 _display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 _display.add_child(_viewport);_viewport.own_world_3d=true
 _viewport.add_child(_world);_viewport.add_child(_meshes);_viewport.add_child(_roof)
 _viewport.add_child(_camera);_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 _camera.size=10.5;_camera.far=40.0;_camera.current=true
 _camera.position=GroundSpace3D.camera_direction()*18.0;_camera.look_at(Vector3.ZERO)
 var environment := WorldEnvironment.new();environment.environment=Environment.new()
 environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color("#153a50")
 environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color("#e1ddcf");environment.environment.ambient_light_energy=0.42
 _viewport.add_child(environment)
 var sun := DirectionalLight3D.new();_viewport.add_child(sun);sun.rotation_degrees=Vector3(-48,-35,0);sun.shadow_enabled=true;sun.directional_shadow_max_distance=32.0
 _viewport.add_child(_motor);_motor.configure(4.5,0.15,1)
 _motor.teleport(&"kiosk",Vector2(-7.0,2.8))
 _box(_motor,Vector3(0,0.76,0),Vector3(0.36,1.52,0.32),Color("#d2c7a8"))
 _box(_motor,Vector3(0,1.62,0),Vector3(0.26,0.25,0.25),Color("#9e6d49"))
 _refresh()
 var bar := HBoxContainer.new();add_child(bar);bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);bar.offset_top=-62;bar.offset_bottom=-28
 _button(bar,"Counter / الكاونتر",func():_route(_world.definition.marker(&"counter_1")))
 _button(bar,"Inside / الداخل",func():_route(_world.definition.marker(&"spawn") if _world.definition.data.markers.has("spawn") else Vector2(-0.2,-0.2)))
 _button(bar,"Door / الباب",_toggle_door)
 _button(bar,"Roof / السقف",func():_auto=not _auto)
 add_child(_status);_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);_status.offset_top=-28
 _display.gui_input.connect(_pick)
 _route(_world.definition.marker(&"counter_1"))
func _button(bar: HBoxContainer, caption: String, action: Callable) -> void:
 var button := Button.new();button.text=caption;button.custom_minimum_size.y=34;bar.add_child(button);button.pressed.connect(action)
func _box(parent: Node3D, point: Vector3, size: Vector3, color: Color) -> void:
 var node := MeshInstance3D.new();var mesh := BoxMesh.new();mesh.size=size
 var material := StandardMaterial3D.new();material.albedo_color=color;material.roughness=0.9;mesh.material=material
 node.mesh=mesh;node.position=point;parent.add_child(node)
func _refresh() -> void:
 _world.refresh(_source,_session)
 for parent in [_meshes,_roof]:
  for node in parent.get_children():parent.remove_child(node);node.free()
 var floor_data: Dictionary=_world.definition.data.floor
 var p: Array=floor_data.pavement
 _box(_meshes,Vector3((p[0]+p[2])/2.0,-0.08,(p[1]+p[3])/2.0),Vector3(p[2]-p[0],0.16,p[3]-p[1]),Color("#b3a58c"))
 _box(_meshes,Vector3(0,-0.2,-13.3),Vector3(60,0.15,20),Color("#326b78"))
 for prop in _world.definition.data.props:_prop(prop)
 var space: Dictionary=_session.spaces.definitions().locations.kiosk
 # Current building is rectangular. Exact cell bounds, never collision geometry.
 for building in space.buildings:
  var bounds := Rect2();var first := true;var cell_size := float(space.cell_size)
  for cell in BuildingGeometry.cell_map(space):
   if BuildingGeometry.cell_map(space)[cell]!=building.id:continue
   var cell_rect := Rect2(Vector2(cell)*cell_size+Vector2(space.origin[0],space.origin[1]),Vector2.ONE*cell_size)
   bounds=cell_rect if first else bounds.merge(cell_rect);first=false
  if not first:_box(_roof,GroundSpace3D.world(bounds.get_center(),float(building.roof.height)+0.06),Vector3(bounds.size.x,0.12,bounds.size.y),Color(building.roof.color))
func _prop(prop: Dictionary) -> void:
 var g: Array=prop.ground;var size: Array=prop.get("size",[])
 if size.size()==3:
  _box(_meshes,GroundSpace3D.world(Vector2(g[0],g[1]),float(prop.get("height_offset",0))+float(size[2])/2.0),Vector3(size[0],size[2],size[1]),Color(prop.get("top","#9c8c79")))
 elif prop.kind=="railing":
  _box(_meshes,GroundSpace3D.world(Vector2(g[0],g[1]),float(prop.height)),Vector3(float(prop.length),0.08,0.1),Color("#414d4e"))
 for child in prop.get("children",[]):_prop(child)
func _route(goal: Vector2) -> void:
 _goal=goal;_path=_world.navigation.path(_motor.pose.ground,goal);_motor.reset_path()
func _toggle_door() -> void:
 var opened: bool=_session.spaces.snapshot().door_states.get("kiosk_door",true)
 if _session.spaces.set_door_open(&"kiosk_door",not opened).ok:
  _refresh();_route(_goal)
func _pick(event: InputEvent) -> void:
 if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
  var point: Variant=GroundSpace3D.pick_ground(_camera,event.position/float(_display.stretch_shrink))
  if point is Vector2:_route(point)
func _physics_process(delta: float) -> void:
 if _world.definition==null:return
 _motor.step_path(_path,delta,0.04,_world.navigation.walkable_segment)
 _roof.visible=not _auto or _session.spaces.building_at(&"kiosk",_motor.pose.ground).is_empty()
 _status.text="3D-01 geometry probe | %s | %d fps | route %d | roof %s" % [_motor.pose.ground,Engine.get_frames_per_second(),_path.size(),_roof.visible]
func _exit_tree() -> void:
 _store.free()
