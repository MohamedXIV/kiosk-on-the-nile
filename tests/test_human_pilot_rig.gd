extends RefCounted
func run(check,tree) -> void:
 check.case("human_pilot_metric_rest_skin_and_clips")
 var rig:=HumanPilotRig.new();tree.root.add_child(rig);rig.configure("a")
 var other:=HumanPilotRig.new();tree.root.add_child(other);other.configure("b")
 check.equal(rig.skeleton.get_bone_count(),16)
 check.equal(rig.body.skin.get_bind_count(),16)
 check.equal(other.skeleton.get_bone_count(),16)
 check.equal(rig.body.get_node(rig.body.skeleton),rig.skeleton)
 check.near(rig.body.mesh.get_aabb().position.y,0.0,0.002)
 check.near(rig.body.mesh.get_aabb().end.y,HumanPilotRig.REST_HEIGHT,0.01)
 check.is_true(other.body.mesh.get_aabb().size.y<rig.body.mesh.get_aabb().size.y)
 var arrays:=rig.body.mesh.surface_get_arrays(0)
 var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
 var ids: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
 var count: int=rig.body.mesh.surface_get_array_len(0)
 check.equal(weights.size(),count*4)
 check.equal(ids.size(),count*4)
 var valid:=true;var blended:=false
 for i in range(count):
  var sum:=0.0
  for j in range(4):
   var index:=i*4+j;sum+=weights[index]
   valid=valid and ids[index]>=0 and ids[index]<16 and weights[index]>=0.0
   blended=blended or (weights[index]>0.01 and weights[index]<0.99)
  valid=valid and absf(sum-1.0)<0.001
 check.is_true(valid);check.is_true(blended)
 rig.sample(&"walk",0.14)
 check.is_true(not rig.skeleton.get_bone_pose_rotation(rig.bones.thigh_l).is_equal_approx(Quaternion.IDENTITY))
 rig.sample(&"sit",0,0.48)
 check.near(rig.skeleton.get_bone_pose_position(rig.bones.hips).y,0.525)
 rig.sample(&"drink",0.7);check.is_true(rig.cup.visible)
 check.equal(rig.cup_socket.bone_name,"hand_r")
 rig.sample(&"idle",0);check.is_true(not rig.cup.visible)
 check.case("pilot_visual_follows_motor_and_seat_without_mutating_pose")
 var motor:=ActorMotor3D.new();tree.root.add_child(motor);motor.pose.ground=Vector2(2,3);motor.configure(2.6)
 motor.add_child(Node3D.new())
 rig.reparent(motor,false)
 motor.pose.facing=Vector2.RIGHT;motor.pose.walk_phase=0.5
 var before:=motor.pose.snapshot()
 rig.follow(motor,{},0.14,true)
 check.equal(rig.clip,&"walk");check.near(rig.rotation.y,PI/2.0);check.equal(motor.pose.snapshot(),before);check.is_true(rig.cup.visible)
 rig.follow(motor,{"anchor":Vector2(2.4,3.2),"height":0.45},1.0)
 check.equal(rig.clip,&"sit");check.is_true(rig.position.is_equal_approx(Vector3(0.4,0,0.2)));check.equal(motor.pose.snapshot(),before)
 rig.follow(motor,{},0.0);check.equal(rig.position,Vector3.ZERO)
 motor.queue_free();other.queue_free();await tree.process_frame
