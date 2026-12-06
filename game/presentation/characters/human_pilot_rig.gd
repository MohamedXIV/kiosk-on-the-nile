class_name HumanPilotRig
extends Node3D
## Presentation-only pilot: +Z forward, metres, origin at sole plane.
## All motion is in-place; ActorMotor3D remains authoritative.
const PROFILES := {
 "a":{"scale":Vector3(1,1,1),"skin":Color("#b7825d"),"shirt":Color("#637a83"),"pants":Color("#3d4654"),"hair":Color("#292727"),"shoes":Color("#393633")},
 "b":{"scale":Vector3(0.91,0.95,0.95),"skin":Color("#c69a78"),"shirt":Color("#a58263"),"pants":Color("#55564c"),"hair":Color("#3e2e27"),"shoes":Color("#594539")}
}
const REST_HEIGHT := 1.74
const HIP_HEIGHT := 0.88
const CLIPS := [&"idle",&"walk",&"sit",&"drink"]
var skeleton: Skeleton3D
var body: MeshInstance3D
var cup_socket: BoneAttachment3D
var cup: MeshInstance3D
var bones: Dictionary={}
var profile: Dictionary={}
var phase: float=0
var clip: StringName=&"idle"
func configure(id: String = "a") -> void:
 assert(skeleton==null and PROFILES.has(id))
 profile=PROFILES[id].duplicate(true)
 skeleton=Skeleton3D.new();skeleton.name="Skeleton";add_child(skeleton)
 _bone("hips","",Vector3(0,HIP_HEIGHT,0))
 _bone("spine","hips",Vector3(0,1.12,0))
 _bone("neck","spine",Vector3(0,1.44,0))
 _bone("head","neck",Vector3(0,1.50,0))
 for side in [-1,1]:
  var suffix: String="_l" if side==-1 else "_r"
  _bone("upper_arm"+suffix,"spine",Vector3(side*0.225,1.39,0))
  _bone("forearm"+suffix,"upper_arm"+suffix,Vector3(side*0.225,1.09,0))
  _bone("hand"+suffix,"forearm"+suffix,Vector3(side*0.225,0.84,0))
  _bone("thigh"+suffix,"hips",Vector3(side*0.105,0.88,0))
  _bone("shin"+suffix,"thigh"+suffix,Vector3(side*0.105,0.47,0))
  _bone("foot"+suffix,"shin"+suffix,Vector3(side*0.105,0.08,0))
 skeleton.reset_bone_poses()
 body=MeshInstance3D.new();body.name="Body";add_child(body)
 body.mesh=_mesh();body.skin=skeleton.create_skin_from_rest_transforms();body.skeleton=body.get_path_to(skeleton)
 cup_socket=BoneAttachment3D.new();cup_socket.bone_name="hand_r";skeleton.add_child(cup_socket)
 cup=MeshInstance3D.new();var glass:=CylinderMesh.new();glass.top_radius=0.036;glass.bottom_radius=0.029;glass.height=0.09;glass.radial_segments=12
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#a65a2c");glass.material=mat;cup.mesh=glass;cup.position=Vector3(0,-0.045,0.055);cup_socket.add_child(cup);cup.hide()
 sample(&"idle",0)
func _bone(id: String, parent: String, point: Vector3) -> void:
 var index:=skeleton.add_bone(id);bones[id]=index
 var local:=point*Vector3(profile.scale)
 if not parent.is_empty():
  var p: int=bones[parent];skeleton.set_bone_parent(index,p)
  local-=skeleton.get_bone_global_rest(p).origin
 skeleton.set_bone_rest(index,Transform3D(Basis.IDENTITY,local))
func _mesh() -> ArrayMesh:
 var m:=HumanPilotMesh.new();m.begin(profile.scale)
 var h: int=bones.hips;var s: int=bones.spine;var n: int=bones.neck;var hd: int=bones.head
 m.tube(Vector2.ZERO,[[0.86,0.13,0.095,h,h,0],[0.94,0.17,0.105,h,h,0],[1.08,0.15,0.10,h,s,0.5],[1.28,0.19,0.12,s,s,0],[1.39,0.22,0.105,s,s,0],[1.45,0.065,0.06,s,n,0.5]],profile.shirt)
 m.oval(Vector3(0,0.91,0),Vector3(0.17,0.12,0.105),profile.pants,h)
 m.oval(Vector3(0,1.47,0),Vector3(0.055,0.075,0.05),profile.skin,n)
 m.oval(Vector3(0,1.61,0),Vector3(0.104,0.13,0.105),profile.skin,hd)
 m.oval(Vector3(0,1.675,-0.022),Vector3(0.109,0.067,0.10),profile.hair,hd)
 m.oval(Vector3(0,1.615,0.102),Vector3(0.023,0.031,0.023),profile.skin,hd)
 for side in [-1,1]:
  var suffix: String="_l" if side==-1 else "_r"
  var ua: int=bones["upper_arm"+suffix];var fa: int=bones["forearm"+suffix];var hand: int=bones["hand"+suffix]
  var th: int=bones["thigh"+suffix];var sh: int=bones["shin"+suffix];var foot: int=bones["foot"+suffix]
  m.oval(Vector3(side*0.106,1.61,0),Vector3(0.018,0.034,0.025),profile.skin,hd)
  m.oval(Vector3(side*0.042,1.641,0.096),Vector3(0.012,0.009,0.006),Color("#493b33"),hd)
  m.oval(Vector3(side*0.205,1.37,0),Vector3(0.068,0.074,0.068),profile.shirt,ua)
  m.tube(Vector2(side*0.225,0),[[1.20,0.067,0.06,ua,ua,0],[1.35,0.071,0.068,ua,ua,0],[1.42,0.049,0.048,ua,ua,0]],profile.shirt)
  m.tube(Vector2(side*0.225,0),[[0.84,0.032,0.037,fa,hand,0.2],[0.96,0.045,0.045,fa,fa,0],[1.09,0.051,0.05,ua,fa,0.5],[1.20,0.056,0.053,ua,ua,0]],profile.skin)
  m.oval(Vector3(side*0.225,0.79,0.007),Vector3(0.035,0.064,0.039),profile.skin,hand)
  m.tube(Vector2(side*0.105,0),[[0.085,0.047,0.055,sh,sh,0],[0.26,0.065,0.066,sh,sh,0],[0.47,0.069,0.071,th,sh,0.5],[0.65,0.087,0.084,th,th,0],[0.89,0.091,0.092,th,th,0]],profile.pants)
  m.oval(Vector3(side*0.105,0.055,0.051),Vector3(0.057,0.055,0.12),profile.shoes,foot)
 return m.finish()
func _rot(id: String, degrees: Vector3) -> void:
 skeleton.set_bone_pose_rotation(bones[id],Quaternion.from_euler(degrees*PI/180.0))
## Named, seekable procedural motion samples; not production animation clips.
func sample(name: StringName, seconds: float, seat_height: float = 0.45, holding: bool = false) -> void:
 assert(name in CLIPS)
 clip=name;phase=seconds
 skeleton.reset_bone_poses()
 var walk:=sin(seconds*TAU*1.8)
 var breathe:=sin(seconds*TAU*0.35)
 _rot("spine",Vector3(breathe*1.2,0,0))
 if name==&"walk":
  for side in [-1,1]:
   var suffix: String="_l" if side==-1 else "_r"
   var swing: float=walk*side
   _rot("thigh"+suffix,Vector3(swing*22,0,0))
   _rot("shin"+suffix,Vector3(maxf(0,swing)*24,0,0))
   _rot("upper_arm"+suffix,Vector3(-swing*18,0,side*3))
   _rot("forearm"+suffix,Vector3(-8,0,0))
   _rot("foot"+suffix,Vector3(-swing*22-maxf(0,swing)*24,0,0))
  skeleton.force_update_all_bone_transforms()
  var hip: int=bones.hips
  var p:=skeleton.get_bone_rest(hip).origin
  var low:=minf(skeleton.get_bone_global_pose(bones.foot_l).origin.y,skeleton.get_bone_global_pose(bones.foot_r).origin.y)
  p.y+=0.08*float(profile.scale.y)-low
  skeleton.set_bone_pose_position(hip,p)
 elif name==&"sit":
  var hip: int=bones.hips
  var p:=skeleton.get_bone_rest(hip).origin
  p.y=seat_height+0.045*float(profile.scale.y)
  skeleton.set_bone_pose_position(hip,p)
  for suffix in ["_l","_r"]:
   _rot("thigh"+suffix,Vector3(-90,0,0))
   _rot("shin"+suffix,Vector3(90,0,0))
   _rot("upper_arm"+suffix,Vector3(-18,0,0))
   _rot("forearm"+suffix,Vector3(-65,0,0))
 if name==&"drink" or holding:
  var lift:=smoothstep(0.0,0.6,fposmod(seconds,2.4)) if name==&"drink" else 0.0
  if name==&"drink":lift*=1.0-smoothstep(1.6,2.3,fposmod(seconds,2.4))
  _rot("upper_arm_r",Vector3(-25-43*lift,0,-10))
  _rot("forearm_r",Vector3(-65-32*lift,0,0))
  _rot("head",Vector3(-5*lift,0,0))
 cup.visible=name==&"drink" or holding

## Transform the visual only; never write the motor's pose or occupancy.
func follow(motor: ActorMotor3D, slot: Dictionary, seconds: float, holding: bool = false) -> void:
 var facing:=motor.pose.facing
 rotation.y=atan2(facing.x,facing.y)
 position=Vector3.ZERO
 if not slot.is_empty():
  position=GroundSpace3D.world(slot.anchor-motor.pose.ground)
  sample(&"sit",seconds,float(slot.height),holding)
 elif motor.pose.walk_phase>0:
  sample(&"walk",seconds,0.45,holding)
 else:
  sample(&"idle",seconds,0.45,holding)
