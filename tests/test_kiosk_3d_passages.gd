extends RefCounted
const Candidate=preload("res://tests/qualification/compact_runtime_layout.gd")
const DT:=1.0/60.0
const ARRIVAL:=0.12
const MAX_STEPS:=900
func run(check,tree) -> void:
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(Candidate.bundle(store.bundle()),store.fingerprint,store.source_root)
 check.case("3d_passage_idle_visitor_yields_and_returns")
 await _scenario(check,tree,config,Vector2(1.5,-2.5),Vector2(5,-2.5),Vector2(2.5,-2.5),Vector2(2.5,-2.5),true)
 check.case("3d_opposing_visitors_keep_original_goals")
 await _scenario(check,tree,config,Vector2(-1.5,-2.5),Vector2(5,-2.5),Vector2(2.5,-2.5),Vector2(-5,-2.5),false)
 store.free()
func _scenario(check,tree,config: SessionConfig,a_start: Vector2,a_goal: Vector2,b_start: Vector2,b_goal: Vector2,expect_retreat: bool) -> void:
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(config).ok)
 session.start_new();session.running=false
 session.location_id=&"kiosk";session.player_ground=Vector2(-0.5,-0.5)
 var player_start:=session.player_ground
 var runtime:=KioskActors3D.new();tree.root.add_child(runtime);check.is_true(runtime.configure(session).ok)
 # Deterministic authored-intent fixture; movement and coordination are real.
 var a:=session.visitors.spawn(&"mahmoud");var b:=session.visitors.spawn(&"samir")
 a.phase=&"staying";b.phase=&"staying"
 a.pose.ground=a_start;a.destination=a_goal
 b.pose.ground=b_start;b.destination=b_goal
 check.is_true(runtime.geometry.navigation.reachable(a_start,a_goal))
 check.is_true(runtime.geometry.navigation.reachable(b_start,b_goal))
 var max_step:=0.0;var min_sep:=INF;var max_retreat:=0.0
 var goals_unchanged:=true;var player_unchanged:=true
 var steps:=0
 for i in range(MAX_STEPS):
  await tree.physics_frame
  var ap:=a.pose.ground;var bp:=b.pose.ground
  runtime.step(Vector2.ZERO,DT)
  steps=i+1
  max_step=maxf(max_step,maxf(ap.distance_to(a.pose.ground),bp.distance_to(b.pose.ground)))
  min_sep=minf(min_sep,a.pose.ground.distance_to(b.pose.ground))
  max_retreat=maxf(max_retreat,b_start.distance_to(b.pose.ground))
  goals_unchanged=goals_unchanged and a.destination==a_goal and b.destination==b_goal
  player_unchanged=player_unchanged and session.player_ground==player_start
  if a.pose.ground.distance_to(a_goal)<=ARRIVAL and b.pose.ground.distance_to(b_goal)<=ARRIVAL:break
 var stats:=runtime.avoidance.status()
 check.is_true(a.pose.ground.distance_to(a_goal)<=ARRIVAL)
 check.is_true(b.pose.ground.distance_to(b_goal)<=ARRIVAL)
 check.is_true(goals_unchanged)
 check.is_true(player_unchanged)
 check.is_true(max_step<=float(config.section("spatial").npc_speed)*DT+0.002)
 check.equal(stats.agents,3)
 check.equal(runtime.motors[str(a.id)].pose,a.pose)
 check.equal(runtime.motors[str(b.id)].pose,b.pose)
 check.equal(stats.passages.active,0)
 if expect_retreat:
  check.is_true(stats.passages.acquisitions>=1)
  check.is_true(max_retreat>0.5)
 # RVO is approximate; report measured separation, not a hard safety guarantee.
 print("3D_PASSAGE_OBSERVATION retreat=",expect_retreat," steps=",steps," acquisitions=",stats.passages.acquisitions," searches=",stats.passages.searches," min_sep_m=",min_sep," max_step_m=",max_step)
 runtime.queue_free();session.queue_free();await tree.process_frame
