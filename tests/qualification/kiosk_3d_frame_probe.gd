extends SceneTree
## Opt-in, short software-renderer comparison; no save writes or FPS gate.
const SCENE = preload("res://tests/qualification/kiosk_live_3d.tscn")
const WARMUP_FRAMES := 20
const SAMPLE_FRAMES := 60
const DT := 1.0 / 60.0
const PEOPLE := [&"mahmoud", &"samir", &"farid"]
const STARTS := [Vector2(-7, 2.8), Vector2(4, 2.8), Vector2(7, -2.5)]
const GOALS := [Vector2(7, 2.8), Vector2(-7, 2.8), Vector2(-7, -2.5)]
func _initialize() -> void:
 call_deferred("_run")
func _run() -> void:
 Engine.max_fps = 0
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 for count in [0, 1, 3]:
  var scene = SCENE.instantiate()
  root.add_child(scene)
  scene.set_physics_process(false)
  scene._smoke = true # deterministic motion only, not the smoke CLI flag
  scene.session.running = false
  scene.locale.set_locale("en")
  for i in range(count):
   var visit: VisitState = scene.session.visitors.spawn(PEOPLE[i])
   assert(visit != null)
   visit.phase = &"staying"
   visit.pose.ground = STARTS[i]
   visit.destination = GOALS[i]
  for i in range(WARMUP_FRAMES):
   await process_frame
   scene.advance(Vector2.ZERO, DT)
   await RenderingServer.frame_post_draw
  assert(scene.runtime.motors.size() == count)
  var samples := PackedFloat64Array()
  var draw_calls := PackedFloat64Array()
  var frame_start := Time.get_ticks_usec()
  for i in range(SAMPLE_FRAMES):
   await process_frame
   scene.advance(Vector2.ZERO, DT)
   await RenderingServer.frame_post_draw
   var now := Time.get_ticks_usec()
   samples.append(float(now-frame_start)/1000.0)
   frame_start = now
   draw_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
  samples.sort(); draw_calls.sort()
  print("FRAME_PROBE ", JSON.stringify({"npc_count":count,"actor_count":count+1,"viewport":[scene.viewport.size.x,scene.viewport.size.y],"window":[root.size.x,root.size.y],"samples":samples.size(),"p50_ms":_percentile(samples,0.5),"p95_ms":_percentile(samples,0.95),"draw_calls_p50":_percentile(draw_calls,0.5)}))
  scene.queue_free()
  await process_frame
 if "--verify-door" in OS.get_cmdline_user_args():
  await _verify_door()
 quit()
func _verify_door() -> void:
 var scene = SCENE.instantiate()
 root.add_child(scene)
 scene.set_physics_process(false)
 scene._smoke = true
 scene.session.running = false
 await physics_frame
 scene.advance(Vector2.ZERO, DT)
 assert(not scene.roof.visible)
 var right := GroundSpace3D.ground(scene.camera.global_basis.x).normalized()
 var down := GroundSpace3D.ground(-scene.camera.global_basis.y).normalized()
 var left := Vector2(right.dot(Vector2.LEFT), down.dot(Vector2.LEFT))
 for i in range(90):
  await physics_frame
  scene.advance(left, DT)
  if scene.session.player_ground.x < -3.0: break
 assert(scene.session.player_ground.x < -3.0 and scene.roof.visible)
 var outside: Vector2 = scene.session.player_ground
 assert(scene.session.spaces.set_door_open(&"kiosk_door", false).ok)
 for i in range(90):
  await physics_frame
  scene.advance(-left, DT)
 assert(scene.session.player_ground.x < -2.5 and scene.roof.visible)
 var stopped: Vector2 = scene.session.player_ground
 assert(scene.session.spaces.set_door_open(&"kiosk_door", true).ok)
 for i in range(90):
  await physics_frame
  scene.advance(-left, DT)
  if scene.session.player_ground.x > -1.0: break
 assert(scene.session.player_ground.x > -1.0 and not scene.roof.visible)
 print("DOOR_CUTAWAY_PASS outside=",outside," blocked=",stopped," inside=",scene.session.player_ground)
 scene.queue_free()
 await process_frame
func _percentile(sorted: PackedFloat64Array, fraction: float) -> float:
 return sorted[clampi(ceili(sorted.size()*fraction)-1,0,sorted.size()-1)]
