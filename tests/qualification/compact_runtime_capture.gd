extends SceneTree
const Candidate=preload("res://tests/qualification/compact_runtime_layout.gd")
var world: Node3D
var camera: Camera3D
var view: SubViewport
var sun: DirectionalLight3D
func _initialize()->void:
 call_deferred("capture")
func box(p: Vector3,s: Vector3,c: Color)->void:
 var node:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=s
 var mat:=StandardMaterial3D.new();mat.albedo_color=c;mat.roughness=0.9;mesh.material=mat
 node.mesh=mesh;node.position=p;world.add_child(node)
func cylinder(p: Vector3,r: float,h: float,c: Color)->void:
 var node:=MeshInstance3D.new();var mesh:=CylinderMesh.new();mesh.top_radius=r;mesh.bottom_radius=r;mesh.height=h;mesh.radial_segments=12
 var mat:=StandardMaterial3D.new();mat.albedo_color=c;mat.roughness=0.9;mesh.material=mat
 node.mesh=mesh;node.position=p;world.add_child(node)
func object(prop: Dictionary)->void:
 var g:=Vector2(prop.ground[0],prop.ground[1]);var s: Array=prop.get("size",[0.5,0.5,0.8]);var h:=float(prop.get("height_offset",0.0));var p:=Vector3(g.x,h,g.y)
 var id:=str(prop.get("instance_id",""))
 if id.begins_with("counter_"):
  box(p+Vector3.UP*0.46,Vector3(s[0],0.92,s[1]),Color("#a57548"));box(p+Vector3.UP*0.94,Vector3(s[0],0.04,s[1]),Color("#d6b181"))
  box(p+Vector3(0,0.63,s[1]/2+0.004),Vector3(s[0]*0.85,0.012,0.008),Color("#795436"))
 elif id=="kiosk_fridge":
  box(p+Vector3.UP*float(s[2])/2,Vector3(s[0],s[2],s[1]),Color("#d1d5cb"));box(p+Vector3(0,0.62,s[1]/2+0.005),Vector3(s[0]*0.96,0.012,0.01),Color("#7d8886"));box(p+Vector3(s[0]*0.36,1.03,s[1]/2+0.025),Vector3(0.045,0.38,0.045),Color("#7c8584"))
 elif id=="tea":
  cylinder(p+Vector3.UP*0.15,0.15,0.30,Color("#a47143"));cylinder(p+Vector3.UP*0.315,0.12,0.045,Color("#4d4f4b"))
 elif id=="kebda":
  box(p+Vector3.UP*0.08,Vector3(0.46,0.16,0.44),Color("#9ba5a4"));cylinder(p+Vector3.UP*0.18,0.16,0.04,Color("#383a39"))
 elif id.begins_with("chair_"):
  for x in [-1,1]:
   for z in [-1,1]:box(p+Vector3(x*0.16,0.21,z*0.16),Vector3(0.045,0.42,0.045),Color("#765339"))
  box(p+Vector3.UP*0.43,Vector3(s[0],0.06,s[1]),Color("#b68d62"))
 elif id=="table_1":
  for x in [-1,1]:
   for z in [-1,1]:box(p+Vector3(x*(s[0]/2-0.09),0.35,z*(s[1]/2-0.09)),Vector3(0.07,0.70,0.07),Color("#4b555a"))
  box(p+Vector3.UP*0.72,Vector3(s[0],0.06,s[1]),Color("#5e8190"))
 for child in prop.get("children",[]):object(child)
func actor(p: Vector2,c: Color)->void:
 var v:=Vector3(p.x,0,p.y)
 for x in [-0.1,0.1]:box(v+Vector3(x,0.35,0),Vector3(0.15,0.7,0.19),Color("#39424b"))
 box(v+Vector3.UP*1.0,Vector3(0.38,0.6,0.26),c);box(v+Vector3.UP*1.48,Vector3(0.25,0.35,0.24),Color("#b88b6d"));box(v+Vector3.UP*1.68,Vector3(0.26,0.08,0.25),Color("#40352d"))
func capture()->void:
 var args:=OS.get_cmdline_user_args();var directory:=args[0] if not args.is_empty() else "/tmp"
 var store:=ContentStore.new();assert(store.load_directory("res://content").ok)
 for mode in ["legacy","compact"]:
  var data:=Candidate.bundle(store.bundle()) if mode=="compact" else store.bundle()
  var session:=GameSession.new();root.add_child(session);assert(session.configure(SessionConfig.new(data,store.fingerprint,store.source_root)).ok)
  session.start_new();session.running=false
  var loc:=SpaceSceneAdapter.location(data.locations.kiosk,&"kiosk",session.spaces,session.items)
  var space: Dictionary=session.spaces.definitions().locations.kiosk
  view=SubViewport.new();view.size=Vector2i(640,360);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(view)
  world=Node3D.new();view.add_child(world)
  var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#4c8795");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e8ddd1");env.environment.ambient_light_energy=0.55;world.add_child(env)
  sun=DirectionalLight3D.new();world.add_child(sun);sun.rotation_degrees=Vector3(-50,-35,0);sun.light_energy=0.8;sun.shadow_enabled=true;sun.directional_shadow_max_distance=30
  box(Vector3(0,-0.11,0.6),Vector3(34,0.2,7.8),Color("#a89d8a"));box(Vector3(0,-0.13,10),Vector3(34,0.2,11),Color("#656d70"))
  for x in range(-16,17):box(Vector3(x,0.425,-3.3),Vector3(0.055,0.85,0.055),Color("#35494b"))
  box(Vector3(0,0.82,-3.3),Vector3(34,0.06,0.06),Color("#35494b"))
  var r: Array=data.locations.kiosk.floor.boards
  box(Vector3((r[0]+r[2])/2,0.005,(r[1]+r[3])/2),Vector3(r[2]-r[0],0.02,r[3]-r[1]),Color("#c2aa89"))
  for solid in GridPlacementRules.structure_solids(space,session.spaces.snapshot().door_states):
   var b: Array=solid.rect;var h:=0.85 if solid.id=="kiosk_service_sill" else 0.72
   box(Vector3((b[0]+b[2])/2,h/2,(b[1]+b[3])/2),Vector3(b[2]-b[0],h,b[3]-b[1]),Color("#447e78"))
  for prop in loc.props:
   if prop.has("instance_id"):object(prop)
  actor(Vector2(-0.5,-0.5),Color("#d9d3b7"));actor(Vector2(-1.5,2.2),Color("#4e7792"))
  camera=Camera3D.new();view.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=8.4;camera.far=40;camera.current=true
  var center:=Vector3(0.6,0.2,0.2);camera.position=center+Vector3(0.612372,0.5,0.612372)*18;camera.look_at(center)
  for i in range(12):await process_frame
  await RenderingServer.frame_post_draw
  var image:=view.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_NEAREST);assert(image.save_png(directory+"/"+mode+"-iso.png")==OK)
  sun.shadow_enabled=false;camera.position=Vector3(0.6,18,0.2);camera.look_at(Vector3(0.6,0,0.2),Vector3.FORWARD);camera.size=8.2
  for i in range(12):await process_frame
  await RenderingServer.frame_post_draw
  image=view.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_NEAREST);assert(image.save_png(directory+"/"+mode+"-top.png")==OK)
  view.queue_free();session.queue_free();await process_frame
 store.free();quit()
