class_name CircularCookingGesture
extends RefCounted
## Geometry only: one continuous revolution produces one operation. No speed test.
var active := false
var _last_angle := 0.0
var _travel := 0.0
var _center := Vector2.ZERO
var _inner := 0.0
var _outer := 0.0

func begin(point: Vector2, center: Vector2, inner: float, outer: float) -> bool:
 reset()
 _center=center;_inner=inner;_outer=outer
 if not _in_ring(point):return false
 active=true;_last_angle=(point-center).angle()
 return true

func feed(point: Vector2) -> bool:
 if not active:return false
 if not _in_ring(point):
  reset();return false
 var angle := (point-_center).angle()
 var delta := wrapf(angle-_last_angle,-PI,PI)
 _last_angle=angle
 # Discontinuous jumps are not turns; small reversals subtract their travel.
 if absf(delta)>PI/2.0:
  _travel=0.0;return false
 _travel+=delta
 if absf(_travel)+0.0001<TAU:return false
 _travel-=signf(_travel)*TAU
 return true

func reset() -> void:
 active=false;_travel=0.0

func _in_ring(point: Vector2) -> bool:
 var radius := point.distance_to(_center)
 return radius>=_inner and radius<=_outer
