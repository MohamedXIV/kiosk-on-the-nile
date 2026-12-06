extends SceneTree
## Uses the opt-in kiosk and real motion owners; never writes a save.
const SCENE=preload("res://tests/qualification/kiosk_live_3d.tscn")
const DT:=1.0/60.0
func _initialize()->void:
 call_deferred("_run")
func _run()->void:
 var scene=SCENE.instantiate();root.add_child(scene);scene.set_physics_process(false);scene._smoke=true;scene.session.running=false
 scene.locale.set_locale("en")
 var visitor: VisitState=scene.session.visitors.spawn(&"mahmoud")
 visitor.phase=&"staying";visitor.pose.ground=Vector2(-7,2.8)
 var slot: Dictionary=scene.session.visitors.seat_catalog.lookup("chair_1:seat")
 visitor.destination=slot.access
 var claims: Dictionary={str(visitor.id):{"seat":"chair_1:seat","seated":false,"decided":true,"willing":true,"tries":1,"remaining":0.0}}
 assert(scene.session.visitors.seating.restore(claims,scene.session.visitors.visits).ok)
 await physics_frame
 scene.advance(Vector2.ZERO,DT)
 var player_rig:=HumanPilotRig.new();scene.runtime.player.add_child(player_rig);player_rig.configure("a")
 var motor: ActorMotor3D=scene.runtime.motors[str(visitor.id)]
 var npc_rig:=HumanPilotRig.new();motor.add_child(npc_rig);npc_rig.configure("b")
 scene.actors["player"].hide();scene.actors[str(visitor.id)].hide()
 var walking_seen:=false
 var time:=0.0
 for i in range(300):
  await physics_frame
  scene.advance(Vector2.ZERO,DT);time+=DT
  player_rig.follow(scene.runtime.player,scene.session.seat_use.player_slot(),time)
  var sitting: Dictionary=scene.session.visitors.seating.slot_for(visitor.id) if scene.session.visitors.seating.seated(visitor.id) else {}
  npc_rig.follow(motor,sitting,time)
  walking_seen=walking_seen or npc_rig.clip==&"walk"
  if not sitting.is_empty():break
 assert(walking_seen and scene.session.visitors.seating.seated(visitor.id))
 assert(npc_rig.clip==&"sit" and motor.pose==visitor.pose)
 assert(not scene.session.spaces.store(&"chair_1").ok)
 var out:="/mnt/data/kiosk-character-pilot"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 assert(DirAccess.make_dir_recursive_absolute(out)==OK)
 for i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join("kiosk-pilot.png"))==OK)
 print("HUMAN_PILOT_KIOSK_PASS viewport=",scene.viewport.size," visitor=",visitor.pose.ground," clip=",npc_rig.clip)
 scene.queue_free();await process_frame
 quit()
