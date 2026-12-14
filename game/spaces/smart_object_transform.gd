class_name SmartObjectTransform
extends RefCounted
## Local X/Z offsets follow the same quarter-turn convention as grid placement.
static func turn(point: Vector2, rotation: int) -> Vector2:
 var result := point
 for i in range(posmod(rotation,4)): result=Vector2(-result.y,result.x)
 return result
static func point(center: Vector2, offset: Vector2, rotation: int) -> Vector2:
 return center+turn(offset,rotation)
static func anchor(center: Vector2, offset: Vector2, height: float, rotation: int) -> Vector3:
 var ground := point(center,offset,rotation)
 return Vector3(ground.x,height,ground.y)
static func slot_id(instance_id: String, local_id: String) -> String:
 return instance_id+":"+local_id
