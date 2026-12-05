class_name StraightCutGesture
extends RefCounted
## A continuous stroke through one ingredient strip. No timing requirement.
var active:=false
var _lane:=Rect2()
var _from_top:=true
func begin(point: Vector2,lane: Rect2) -> bool:
 reset()
 if not lane.has_point(point):return false
 var y:float=(point.y-lane.position.y)/lane.size.y
 if y>0.25 and y<0.75:return false
 _lane=lane;_from_top=y<=0.25;active=true
 return true
func feed(point: Vector2) -> bool:
 if not active:return false
 if not _lane.has_point(point):reset();return false
 var y:float=(point.y-_lane.position.y)/_lane.size.y
 if (_from_top and y>=0.75) or (not _from_top and y<=0.25):
  reset();return true
 return false
func reset() -> void:
 active=false
