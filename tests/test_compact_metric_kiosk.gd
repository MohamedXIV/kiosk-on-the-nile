extends RefCounted
const Layout=preload("res://tests/qualification/compact_metric_layout.gd")
func run(check, tree) -> void:
 var trial := Layout.new();trial.configure()
 check.case("metric_reservations_and_real_dimensions")
 check.equal(trial.validate(),[])
 check.equal(trial.catalog.items.counter.footprint,[2,1])
 check.equal(trial.catalog.items.oven.footprint,[2,1])
 check.equal(trial.catalog.items.fridge.footprint,[2,2])
 check.equal(trial.catalog.items.chair.footprint,[1,1])
 check.equal(trial.catalog.items.table.footprint,[2,2])
 check.equal(trial.catalog.items.kettle.footprint,[1,1])
 for item in trial.visuals:
  check.is_true(trial.reservation(item.id).encloses(item.rect.grow(-0.00001)))
 var example := GridPlacementRules.footprint({"rotation":0,"cell":[0,0]},{"footprint":[ceili(1.5/0.5),ceili(1.8/0.5)]},trial.space)
 check.equal(example.size,Vector2(1.5,2))
 var overlap := PlacementRequest.from_dict(trial.layout.placements.counter_2)
 overlap.cell=Vector2i(-5,0)
 check.is_true(not GridPlacementRules.validate(trial.layout,overlap,trial.catalog,[]).ok)
 var rotated := GridPlacementRules.footprint({"rotation":1,"cell":[0,0]},trial.catalog.items.counter,trial.space)
 check.equal(rotated.size,Vector2(0.5,1.0))
 check.case("compact_layout_routes_and_3d_physics")
 var nav := KioskNavigation.new();nav.configure(trial.definition,SpatialMapping.new())
 var viewport := SubViewport.new();viewport.own_world_3d=true;tree.root.add_child(viewport)
 for obstacle in trial.physical:viewport.add_child(Footprints3D.body(obstacle))
 var actor := ActorMotor3D.new();viewport.add_child(actor);actor.configure(trial.data.actor_speed,trial.data.actor_radius,1)
 var start := trial.point("worker_start");actor.teleport(&"kiosk",start)
 await tree.physics_frame
 var goals: Array=[]
 for p in trial.data.work_points:goals.append(Vector2(p[0],p[1]))
 goals.append(start)
 for goal in goals:
  var path := nav.path(actor.pose.ground,goal)
  check.is_true(not path.is_empty())
  actor.reset_path()
  for frame in range(1800):
   actor.step_path(path,1.0/60.0,0.04,nav.walkable_segment)
   if actor.pose.ground.distance_to(goal)<0.1:break
  check.near(actor.pose.ground.distance_to(goal),0.0,0.12)
 for x in range(-32,33):
  check.is_true(not nav.blocked(Vector2(x*0.25,2.75)))
 actor.teleport(&"kiosk",trial.point("customer_start"))
 for goal in [trial.point("customer_goal"),trial.point("walkthrough_goal")]:
  var path := nav.path(actor.pose.ground,goal)
  check.is_true(not path.is_empty())
  actor.reset_path()
  for frame in range(1800):
   actor.step_path(path,1.0/60.0,0.04,nav.walkable_segment)
   if actor.pose.ground.distance_to(goal)<0.1:break
  check.near(actor.pose.ground.distance_to(goal),0.0,0.12)
 viewport.queue_free();await tree.process_frame
