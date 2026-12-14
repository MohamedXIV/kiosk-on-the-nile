extends Control
const Layout=preload("res://tests/qualification/compact_metric_layout.gd")
var trial := Layout.new()
var nav := KioskNavigation.new()
var viewport := SubViewport.new()
var display := SubViewportContainer.new()
var world := Node3D.new()
var roof := Node3D.new()
var camera := Camera3D.new()
var worker := ActorMotor3D.new()
var customer := ActorMotor3D.new()
var status := Label.new()
var worker_path := PackedVector2Array()
var customer_path := PackedVector2Array()
var goals: Array[Vector2]=[]
var goal_index:=0
var roof_on:=false
var top:=false
var frame:=0
var capture_dir:=""
var sun:=DirectionalLight3D.new()
func _ready() -> void:
 trial.configure()
 var args:=OS.get_cmdline_user_args()
 if "--capture-dir" in args:capture_dir=args[args.find("--capture-dir")+1]
 add_child(display);display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);display.offset_bottom=-70
 display.stretch=true;display.stretch_shrink=2;display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 display.add_child(viewport);viewport.own_world_3d=true;viewport.add_child(world);world.add_child(roof)
 viewport.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.far=40;camera.current=true
 set_camera(false)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#346d80");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#eee0cc");env.environment.ambient_light_energy=0.32;world.add_child(env)
 world.add_child(sun);sun.light_energy=0.65;sun.rotation_degrees=Vector3(-48,-35,0);sun.shadow_enabled=true;sun.directional_shadow_max_distance=32
 var p:Array=trial.data.pavement
 box(world,Vector3(0,-0.11,(p[1]+p[3])/2.0),Vector3(p[2]-p[0],0.2,p[3]-p[1]),Color("#a99b83"))
 box(world,Vector3(0,-0.21,-13.3),Vector3(45,0.15,20),Color("#478496"))
 box(world,Vector3(0,-0.13,14.5),Vector3(45,0.18,20),Color("#62686b"))
 for x in range(-17,18):
  box(world,Vector3(x,0.002,-3.3),Vector3(0.07,0.85,0.07),Color("#364b4d"),0.425)
 for h in [0.42,0.82]:box(world,Vector3(0,h,-3.3),Vector3(34,0.06,0.06),Color("#364b4d"))
 var r:Array=trial.data.room
 box(world,Vector3(0,0.003,(r[1]+r[3])/2.0),Vector3(r[2]-r[0],0.015,r[3]-r[1]),Color("#b39b77"))
 # 0.5 m grid only inside the room, explicitly diagnostic.
 for i in range(roundi(r[0]/trial.data.cell_size),roundi(r[2]/trial.data.cell_size)+1):
  box(world,Vector3(i*trial.data.cell_size,0.014,(r[1]+r[3])/2.0),Vector3(0.012,0.005,r[3]-r[1]),Color("#8f7e63"))
 for i in range(roundi(r[1]/trial.data.cell_size),roundi(r[3]/trial.data.cell_size)+1):
  box(world,Vector3(0,0.014,i*trial.data.cell_size),Vector3(r[2]-r[0],0.005,0.012),Color("#8f7e63"))
 for obstacle in trial.physical:
  world.add_child(Footprints3D.body(obstacle))
 for wall in GridPlacementRules.structure_solids(trial.space,trial.layout.door_states):
  var b:Array=wall.rect;var h:=0.9 if wall.id=="service_sill" else float(trial.data.wall_height)
  var c:=Vector3((b[0]+b[2])/2.0,0,(b[1]+b[3])/2.0);var s:=Vector3(b[2]-b[0],h,b[3]-b[1])
  box(world,c+Vector3.UP*minf(h,0.9)/2.0,Vector3(s.x,minf(h,0.9),s.z),Color("#45817d"))
  if h>0.9:box(roof,c+Vector3.UP*(0.9+(h-0.9)/2.0),Vector3(s.x,h-0.9,s.z),Color("#d7c4a4"))
 box(roof,Vector3(0,trial.data.wall_height+0.06,(r[1]+r[3])/2.0),Vector3(r[2]-r[0]+0.16,0.12,r[3]-r[1]+0.16),Color("#60716d"))
 for item in trial.visuals: furniture(item)
 roof.visible=false
 nav.configure(trial.definition,SpatialMapping.new())
 spawn(worker,trial.point("worker_start"),Color("#e1d7af"));spawn(customer,trial.point("customer_start"),Color("#426b83"))
 for pnt in trial.data.work_points:goals.append(Vector2(pnt[0],pnt[1]))
 goals.append(trial.point("worker_start"));worker_path=nav.path(worker.pose.ground,goals[0]);customer_path=nav.path(customer.pose.ground,trial.point("customer_goal"))
 var bar:=HBoxContainer.new();add_child(bar);bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);bar.offset_top=-68;bar.offset_bottom=-34
 button(bar,"Isometric",func():set_camera(false));button(bar,"Top-down",func():set_camera(true));button(bar,"Roof / Cutaway",func():roof_on=not roof_on;roof.visible=roof_on)
 button(bar,"Restart routes",restart)
 add_child(status);status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);status.offset_top=-32
func button(bar:HBoxContainer,title:String,action:Callable)->void:
 var b:=Button.new();b.text=title;bar.add_child(b);b.pressed.connect(action)
func box(parent:Node3D,pos:Vector3,size:Vector3,color:Color,offset_y:float=0.0)->void:
 var n:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=size;var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.roughness=0.9;mesh.material=mat;n.mesh=mesh;n.position=pos+Vector3.UP*offset_y;parent.add_child(n)
func furniture(item:Dictionary)->void:
 var r:Rect2=item.rect;var c:=GroundSpace3D.world(r.get_center(),float(item.height));var h:=float(item.size_y)
 if item.key in ["chair","table"]:
  box(world,c+Vector3.UP*(h-0.035),Vector3(r.size.x,0.07,r.size.y),Color("#a47947"))
  for x in [-1,1]:
   for z in [-1,1]:box(world,c+Vector3(x*(r.size.x/2-0.045),h/2,z*(r.size.y/2-0.045)),Vector3(0.055,h,0.055),Color("#715335"))
  if item.key=="chair":box(world,c+Vector3(0,0.72,-r.size.y/2),Vector3(r.size.x,0.45,0.065),Color("#a47947"))
 else:
  var color:=Color("#b78b53") if item.key=="counter" else Color("#d3d6c8") if item.key=="fridge" else Color("#777d7a")
  box(world,c+Vector3.UP*h/2,Vector3(r.size.x,h,r.size.y),color)
  if item.key=="counter":box(world,c+Vector3.UP*(h-0.025),Vector3(r.size.x,0.05,r.size.y),Color("#d3ab71"))
func spawn(actor:ActorMotor3D,ground:Vector2,color:Color)->void:
 world.add_child(actor);actor.configure(trial.data.actor_speed,trial.data.actor_radius,1);actor.teleport(&"kiosk",ground)
 box(actor,Vector3(0,0.99,0),Vector3(0.36,0.62,0.24),color)
 for x in [-0.1,0.1]:box(actor,Vector3(x,0.35,0),Vector3(0.15,0.7,0.18),Color("#37424b"))
 box(actor,Vector3(0,1.52,0),Vector3(0.24,0.36,0.23),Color("#b98460"));box(actor,Vector3(0,1.7,0),Vector3(0.25,0.08,0.24),Color("#42362f"))
func set_camera(overhead:bool)->void:
 top=overhead;sun.shadow_enabled=not overhead;camera.size=9.5 if overhead else 8.4
 if overhead:camera.position=Vector3(0,18,0.5);camera.look_at(Vector3(0,0,0.5),Vector3.FORWARD)
 else:
  var center:=Vector3(0,0.35,0.4);camera.position=center+GroundSpace3D.camera_direction()*18;camera.look_at(center)
func restart()->void:
 goal_index=0;worker.teleport(&"kiosk",trial.point("worker_start"));customer.teleport(&"kiosk",trial.point("customer_start"));worker.reset_path();customer.reset_path();worker_path=nav.path(worker.pose.ground,goals[0]);customer_path=nav.path(customer.pose.ground,trial.point("customer_goal"))
func _physics_process(delta:float)->void:
 if goals.is_empty():return
 worker.step_path(worker_path,delta,0.04,nav.walkable_segment);customer.step_path(customer_path,delta,0.04,nav.walkable_segment)
 if goal_index<goals.size()-1 and worker.pose.ground.distance_to(goals[goal_index])<0.12:
  goal_index+=1;worker.reset_path();worker_path=nav.path(worker.pose.ground,goals[goal_index])
 status.text="6 x 3 m | 0.5 m placement | 0.25 m navigation | worker %d/%d | %s" % [goal_index+1,goals.size(),"Top-down" if top else "2:1 Dimetric"]
func _process(_delta:float)->void:
 if capture_dir.is_empty():return
 frame+=1
 if frame==40:
  worker.teleport(&"kiosk",Vector2(-0.5,-0.5));worker_path=PackedVector2Array();customer.teleport(&"kiosk",trial.point("customer_goal"));customer_path=PackedVector2Array()
 if frame==42:get_viewport().get_texture().get_image().save_png(capture_dir+"/iso.png");set_camera(true)
 if frame==50:get_viewport().get_texture().get_image().save_png(capture_dir+"/top.png");set_camera(false);roof_on=true;roof.visible=true
 if frame==58:get_viewport().get_texture().get_image().save_png(capture_dir+"/roof.png");get_tree().quit()
