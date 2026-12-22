class_name Footprints3D
extends RefCounted
## Colliders follow authoritative ground footprints, not visible mesh extents.
const COLLISION_HEIGHT := 2.0
static func body(solid: Dictionary, layer: int = 1) -> StaticBody3D:
 var result := StaticBody3D.new()
 result.collision_layer=layer
 result.collision_mask=0
 var collider := CollisionShape3D.new()
 if solid.kind=="rect":
  var b: Array=solid.rect
  var shape := BoxShape3D.new()
  shape.size=Vector3(b[2]-b[0],COLLISION_HEIGHT,b[3]-b[1])
  collider.shape=shape
  result.position=GroundSpace3D.world(Vector2((b[0]+b[2])/2.0,(b[1]+b[3])/2.0),COLLISION_HEIGHT/2.0)
 elif solid.kind=="circle":
  var shape := CylinderShape3D.new()
  shape.radius=float(solid.radius)
  shape.height=COLLISION_HEIGHT
  collider.shape=shape
  result.position=GroundSpace3D.world(Vector2(solid.center[0],solid.center[1]),COLLISION_HEIGHT/2.0)
 else:
  result.free();collider.free();return null
 result.add_child(collider)
 return result
