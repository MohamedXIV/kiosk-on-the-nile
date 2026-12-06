class_name HumanPilotMesh
extends RefCounted
## Original procedural pilot mesh. All vertices are in skeleton rest space.
const SIDES := 12
var _surface := SurfaceTool.new()
var _scale := Vector3.ONE
func begin(body_scale: Vector3) -> void:
 _scale=body_scale
 _surface.begin(Mesh.PRIMITIVE_TRIANGLES)
func _vertex(p: Vector3, n: Vector3, color: Color, bone: int, other: int, mix_weight: float) -> void:
 _surface.set_color(color)
 _surface.set_normal((n/_scale).normalized())
 _surface.set_bones(PackedInt32Array([bone,other,0,0]))
 _surface.set_weights(PackedFloat32Array([1.0-mix_weight,mix_weight,0,0]))
 _surface.add_vertex(p*_scale)
## Ring entries: [height, x radius, z radius, bone, other bone, blend].
func tube(center: Vector2, rings: Array, color: Color) -> void:
 for j in range(rings.size()-1):
  for i in range(SIDES):
   # Godot front faces use clockwise winding.
   for corner in [[j,i],[j+1,i+1],[j+1,i],[j,i],[j,i+1],[j+1,i+1]]:
    var r: Array=rings[corner[0]]
    var a:=TAU*float(corner[1])/SIDES
    var n:=Vector3(cos(a),0,sin(a))
    var p:=Vector3(center.x+n.x*float(r[1]),float(r[0]),center.y+n.z*float(r[2]))
    _vertex(p,n,color,int(r[3]),int(r[4]),float(r[5]))
func oval(center: Vector3, radii: Vector3, color: Color, bone: int) -> void:
 var sphere:=SphereMesh.new();sphere.radial_segments=12;sphere.rings=6
 var a:=sphere.get_mesh_arrays()
 var vertices: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var normals: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
 for i in a[Mesh.ARRAY_INDEX]:
  _vertex(center+vertices[i]*radii*2.0,(normals[i]/radii).normalized(),color,bone,bone,0.0)
func finish() -> ArrayMesh:
 var material:=StandardMaterial3D.new()
 material.vertex_color_use_as_albedo=true
 material.vertex_color_is_srgb=true
 material.roughness=0.92
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 _surface.set_material(material)
 _surface.index()
 return _surface.commit()
