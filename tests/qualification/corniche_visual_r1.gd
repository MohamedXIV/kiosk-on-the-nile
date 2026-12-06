extends RefCounted
## Experimental presentation only. Reads the existing location's visual anchors;
## never registers obstacles, interaction slots, objects or game state.
const ROAD_DEPTH_M := 11.0
const WATER_DEPTH_M := 40.0
const WATER_LEVEL_M := -0.38
const PAVEMENT_TILE_M := 0.75
const JOINT_M := 0.025
const RAIL_BALUSTER_SPACING_M := 0.25
const WATER_SEED := 7601

static func build(parent: Node3D, location: Dictionary) -> void:
 var pavement: Array = location.floor.pavement
 var left := float(pavement[0])
 var river_edge := float(pavement[1])
 var right := float(pavement[2])
 var street_edge := float(pavement[3])
 var width := right - left
 var depth := street_edge - river_edge
 var center := (left + right) * 0.5
 var mid := (river_edge + street_edge) * 0.5

 # Existing ground surface and extent, with a low stone retaining face.
 _box(parent, "Pavement", Vector3(center,-0.11,mid), Vector3(width,0.2,depth), Color("#a29a86"))
 _box(parent, "RiverRetainingFace", Vector3(center,-0.24,river_edge-0.09), Vector3(width,0.44,0.18), Color("#777b76"))
 _box(parent, "StoneCoping", Vector3(center,0.0,river_edge+0.025), Vector3(width,0.10,0.18), Color("#b4ab94"))
 _box(parent, "Road", Vector3(center,-0.16,street_edge+ROAD_DEPTH_M*0.5), Vector3(width,0.20,ROAD_DEPTH_M), Color("#4c5254"))
 _box(parent, "RoadCurb", Vector3(center,-0.015,street_edge), Vector3(width,0.13,0.16), Color("#8d8b81"))

 # One batch of shallow stone joints, not hundreds of tile nodes.
 var joints: Array = []
 var rows := ceili(depth/PAVEMENT_TILE_M)
 var columns := ceili(width/PAVEMENT_TILE_M)
 for row in range(1,rows):
  var z := river_edge+float(row)*PAVEMENT_TILE_M
  joints.append([Vector3(center,-0.004,z),Vector3(width,0.006,JOINT_M)])
 for row in range(rows):
  var a := river_edge+float(row)*PAVEMENT_TILE_M
  var b := minf(a+PAVEMENT_TILE_M,street_edge)
  for column in range(columns):
   var x := left+(float(column)+0.5*float(row%2))*PAVEMENT_TILE_M
   if x<=left or x>=right:continue
   joints.append([Vector3(x,-0.003,(a+b)*0.5),Vector3(JOINT_M,0.006,b-a)])
 _batch(parent,"PavementJoints",joints,Color("#928a78"),false)

 # Actual water surface below the promenade. Small, deterministic, muted
 # ripples are geometry for the first still-water study, not a shader.
 _box(parent,"NileSurface",Vector3(center,WATER_LEVEL_M-0.06,river_edge-WATER_DEPTH_M*0.5),Vector3(width+20.0,0.12,WATER_DEPTH_M),Color("#426d76"),false)
 var rng := RandomNumberGenerator.new()
 rng.seed=WATER_SEED
 var ripples: Array=[]
 for i in range(96):
  var x:=rng.randf_range(left-5.0,right+5.0)
  var z:=river_edge-rng.randf_range(0.35,24.0)
  ripples.append([Vector3(x,WATER_LEVEL_M+0.003,z),Vector3(rng.randf_range(0.35,2.4),0.006,rng.randf_range(0.035,0.075))])
 _batch(parent,"WaterRipples",ripples,Color("#527d85"),false)

 # Authored rail position, length, height and post spacing are retained.
 for prop in location.props:
  if prop.get("kind")=="railing":
   _railing(parent,prop)
   break
 var marks: Array=[]
 for i in range(ceili(width/4.0)):
  var x:=left+2.0+float(i)*4.0
  if x+1.0>right:break
  marks.append([Vector3(x,-0.057,street_edge+ROAD_DEPTH_M*0.5),Vector3(2.0,0.005,0.10)])
 _batch(parent,"RoadMarkings",marks,Color("#929087"),false)

static func _railing(parent: Node3D, prop: Dictionary) -> void:
 var center:=float(prop.ground[0])
 var z:=float(prop.ground[1])
 var length:=float(prop.length)
 var height:=float(prop.height)
 var spacing:=float(prop.spacing)
 var start:=center-length*0.5
 var end:=center+length*0.5
 var iron:=Color("#37494b")
 _box(parent,"RailTop",Vector3(center,height,z),Vector3(length,0.065,0.085),iron)
 _box(parent,"RailLower",Vector3(center,0.20,z),Vector3(length,0.035,0.045),iron)
 var posts: Array=[]
 for i in range(ceili(length/spacing)+1):
  var x:=minf(start+float(i)*spacing,end)
  posts.append([Vector3(x,height*0.5,z),Vector3(0.075,height,0.075)])
  posts.append([Vector3(x,height+0.025,z),Vector3(0.105,0.05,0.105)])
 _batch(parent,"RailPosts",posts,iron,true)
 var bars: Array=[]
 for i in range(1,ceili(length/RAIL_BALUSTER_SPACING_M)):
  var x:=start+float(i)*RAIL_BALUSTER_SPACING_M
  # Avoid coincident geometry where a baluster meets a main post.
  if absf(x-start-roundf((x-start)/spacing)*spacing)<0.06:continue
  bars.append([Vector3(x,(height+0.20)*0.5,z),Vector3(0.025,height-0.20,0.025)])
 _batch(parent,"RailBalusters",bars,iron,true)

static func _material(color: Color) -> StandardMaterial3D:
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=color
 mat.roughness=0.95
 return mat

static func _box(parent: Node3D, label: String, position: Vector3, dimensions: Vector3, color: Color, shadows: bool=true) -> void:
 var mesh:=BoxMesh.new()
 mesh.size=dimensions
 mesh.material=_material(color)
 var node:=MeshInstance3D.new()
 node.name=label
 node.mesh=mesh
 node.position=position
 if not shadows:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)

static func _batch(parent: Node3D, label: String, entries: Array, color: Color, shadows: bool) -> void:
 if entries.is_empty():return
 var mesh:=BoxMesh.new()
 mesh.size=Vector3.ONE
 mesh.material=_material(color)
 var multi:=MultiMesh.new()
 multi.transform_format=MultiMesh.TRANSFORM_3D
 multi.mesh=mesh
 multi.instance_count=entries.size()
 for i in range(entries.size()):
  var position: Vector3=entries[i][0]
  var dimensions: Vector3=entries[i][1]
  multi.set_instance_transform(i,Transform3D(Basis.from_scale(dimensions),position))
 var node:=MultiMeshInstance3D.new()
 node.name=label
 node.multimesh=multi
 if not shadows:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
