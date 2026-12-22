class_name GroundSpace3D
extends RefCounted
## World axes: logical x -> X; logical y -> Z. Y is height.
const YAW := 45.0
const ELEVATION := 30.0
static func world(ground: Vector2, height: float = 0.0) -> Vector3:
 return Vector3(ground.x,height,ground.y)
static func ground(point: Vector3) -> Vector2:
 return Vector2(point.x,point.z)
static func camera_direction() -> Vector3:
 var yaw := deg_to_rad(YAW)
 var elevation := deg_to_rad(ELEVATION)
 return Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
static func screen_direction(input: Vector2, camera: Camera3D) -> Vector2:
 var right := ground(camera.global_basis.x).normalized()
 var down := ground(-camera.global_basis.y).normalized()
 return (right*input.x+down*input.y).limit_length(1.0)
static func pick_ground(camera: Camera3D, pixel: Vector2, height: float = 0.0) -> Variant:
 var origin := camera.project_ray_origin(pixel)
 var direction := camera.project_ray_normal(pixel)
 if is_zero_approx(direction.y): return null
 var distance := (height-origin.y)/direction.y
 if distance<0.0: return null
 return ground(origin+direction*distance)
