extends SceneTree
## Native Godot capture, no production scene or save change.
func _initialize() -> void:
 call_deferred("_run")
func _run() -> void:
 var world:=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#60767a");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e8ddd1");env.environment.ambient_light_energy=0.65;world.add_child(env)
 var sun:=DirectionalLight3D.new();world.add_child(sun);sun.rotation_degrees=Vector3(-50,-35,0);sun.shadow_enabled=true;sun.directional_shadow_max_distance=25
 var ground:=MeshInstance3D.new();var floor_mesh:=BoxMesh.new();floor_mesh.size=Vector3(16,0.15,16);var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#b6a58d");floor_mesh.material=mat;ground.mesh=floor_mesh;ground.position.y=-0.075;world.add_child(ground)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=3.6;camera.far=40;camera.position=Vector3(0,0.8,0)+GroundSpace3D.camera_direction()*18;camera.look_at(Vector3(0,0.8,0));camera.current=true
 var right:=GroundSpace3D.ground(camera.global_basis.x).normalized()
 var names: Array[StringName]=[&"idle",&"walk",&"sit",&"drink"]
 var rigs: Array[HumanPilotRig]=[]
 for i in range(4):
  var rig:=HumanPilotRig.new();world.add_child(rig);rig.configure("a" if i%2==0 else "b");rig.position=GroundSpace3D.world(right*(float(i)-1.5)*1.25);rig.rotation.y=0.25;rig.sample(names[i],0.14 if i==1 else 1.0);rigs.append(rig)
  if i==2:
   var stool:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(0.38,0.44,0.38);stool.mesh=box;stool.position=rig.position+Vector3(0,0.22,0);world.add_child(stool)
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 var out:="/mnt/data/kiosk-character-pilot"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 assert(DirAccess.make_dir_recursive_absolute(out)==OK)
 assert(root.get_texture().get_image().save_png(out.path_join("rig-study.png"))==OK)
 camera.size=10.0
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join("game-scale.png"))==OK)
 print("HUMAN_PILOT_CAPTURE_PASS bones=",rigs[0].skeleton.get_bone_count()," vertices=",rigs[0].body.mesh.surface_get_array_len(0)," triangles=",rigs[0].body.mesh.surface_get_array_index_len(0)/3)
 quit()
