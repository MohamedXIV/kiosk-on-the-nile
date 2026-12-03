extends RefCounted

func run(check,_tree) -> void:
 var gesture := CircularCookingGesture.new()
 var center := Vector2(30,50)
 check.case("continuous_turns_in_either_direction")
 for direction in [-1,1]:
  check.is_true(gesture.begin(center+Vector2(20,0),center,12,29))
  var turns := 0
  for i in range(1,65):
   if gesture.feed(center+Vector2.from_angle(direction*TAU*i/32.0)*20):turns+=1
  check.equal(turns,2)
 check.case("invalid_motion_does_not_accumulate_turns")
 check.is_true(not gesture.begin(center,center,12,29))
 check.is_true(gesture.begin(center+Vector2(20,0),center,12,29))
 for i in range(10):
  check.is_true(not gesture.feed(center+Vector2.from_angle(PI/4)*20))
  check.is_true(not gesture.feed(center+Vector2(20,0)))
 check.is_true(not gesture.feed(center-Vector2(20,0)))
 check.is_true(not gesture.feed(center))
 check.is_true(not gesture.active)
 check.is_true(not gesture.feed(center+Vector2(20,0)))
 gesture.reset()
 check.is_true(not gesture.active)
