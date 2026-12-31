extends SceneTree
## Main native ScreenTouch/ScreenDrag integration. No Android hardware implied.
func _initialize()->void:call_deferred("_run")
func _require(ok:bool,stage:String)->bool:
 if not ok:push_error("MOBILE_SMOKE_FAILED: "+stage);quit(1)
 return ok
func _frames(n:int=8)->void:
 for i in range(n):await process_frame
func _physics(n:int=12)->void:
 for i in range(n):await physics_frame
func _touch(index:int,point:Vector2,pressed:bool)->void:
 var event:=InputEventScreenTouch.new();event.index=index;event.position=point;event.pressed=pressed
 Input.parse_input_event(event)
func _drag(index:int,point:Vector2,relative:Vector2)->void:
 var event:=InputEventScreenDrag.new();event.index=index;event.position=point;event.relative=relative
 Input.parse_input_event(event)
func _tap(index:int,point:Vector2)->void:
 _touch(index,point,true);await _frames(2);_touch(index,point,false);await _frames(6)
func _run()->void:
 root.size=Vector2i(844,390)
 var main:=load("res://game/app/main.tscn").instantiate() as Main
 root.add_child(main);current_scene=main
 await _frames(16)
 if not _require(main._title!=null and main._touch_enabled,"touch opt-in and real title"):return
 main._title.new_requested.emit();await _frames(24)
 var pad:=main._mobile_controls
 if not _require(is_instance_valid(pad) and pad.visible,"touch controls installed"):return
 for lang in ["en","ar_EG"]:
  if not _require(main._locale.set_locale(lang).ok,"locale "+lang):return
  for extent in [Vector2i(844,390),Vector2i(640,540),Vector2i(1280,720)]:
   root.size=extent;await _frames(12)
   if not _require(root.get_visible_rect().encloses(pad._pad.get_global_rect()) and root.get_visible_rect().encloses(pad._actions.get_global_rect()),"control bounds "+lang+str(extent)):return
   print("TOUCH_BOUNDS ",lang," ",extent," root=",pad.get_global_rect()," pad=",pad._pad.get_global_rect()," actions=",pad._actions.get_global_rect())
   if not _require(pad._pad.get_global_rect().position.x<pad._actions.get_global_rect().position.x,"physical left/right "+lang+str(extent)):return
 root.size=Vector2i(844,390);await _frames(12)
 var session:=main._session
 var start:=session.player_ground
 var center:=pad._pad.get_global_rect().get_center()
 var point:=center+Vector2(48,0)
 _touch(0,point,true);await _physics(18)
 if not _require(pad.direction().x>0.5 and session.player_ground.distance_to(start)>0.1,"real motor from touch"):return
 _drag(0,center+Vector2(0,48),Vector2(-48,48));await _physics(10)
 if not _require(pad.direction().y>0.5,"drag direction"):return
 # Second finger canceled outside the action surface must not trigger or stop movement.
 var action:=pad._actions.get_global_rect().position+Vector2(30,30)
 _touch(1,action,true);await _frames(2);_touch(1,action-Vector2(0,100),false);await _frames(4)
 if not _require(pad.direction().y>0.5 and not main._modals.blocking(),"independent finger canceled"):return
 _touch(0,center+Vector2(0,48),false);await _physics(5)
 var stopped:=session.player_ground;await _physics(12)
 if not _require(pad.direction().is_zero_approx() and stopped.distance_to(session.player_ground)<0.01,"release stops motor"):return
 # A controlled position near the actual bed tests the existing interaction router,
 # without changing the preceding movement result or inventing a second command.
 var bed: InteractionTarget
 for target in main._rooms.rooftop.interaction_targets(false):
  if target.id==&"bed":bed=target;break
 if not _require(bed!=null,"bed target"):return
 var found:=false
 for offset in [Vector2(0,0.9),Vector2(0,-0.9),Vector2(0.9,0),Vector2(-0.9,0)]:
  var candidate: Vector2=bed.ground+offset
  if FootprintGeometry.blocked(candidate,session.spaces.solids(&"rooftop"),0.18):continue
  if main._is_3d_active() and is_instance_valid(main._world_3d) and is_instance_valid(main._world_3d.runtime):main._world_3d.runtime.player.teleport(&"rooftop",candidate)
  else:main._motor.teleport(&"rooftop",candidate)
  await _frames(4)
  var nearest:=main._router.nearest()
  if nearest!=null and nearest.id==&"bed":found=true;break
 if not _require(found,"bed reachable"):return
 if not _require(not main._hud._prompt_panel.get_global_rect().intersects(pad._pad.get_global_rect()) and not main._hud._prompt_panel.get_global_rect().intersects(pad._actions.get_global_rect()),"prompt clear of touch controls"):return
 var out:=OS.get_environment("MOBILE_CAPTURE_DIR")
 if not out.is_empty():
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(out.path_join("touch-world-ar_EG.png"))
 await _tap(0,pad._actions.get_global_rect().position+Vector2(30,30))
 if not _require(main._hud.sleep_panel.visible and not pad.visible,"primary routed to actual sleep panel"):return
 var at_modal:=session.player_ground
 _touch(0,center+Vector2(48,0),true);await _physics(10);_touch(0,center+Vector2(48,0),false);await _frames(4)
 if not _require(pad.direction().is_zero_approx() and session.player_ground.distance_to(at_modal)<0.01,"modal blocks touch movement"):return
 main._modals.close_active();await _frames(8)
 if not _require(pad.visible and pad.direction().is_zero_approx(),"modal exit no stuck movement"):return
 # Secondary button uses the same existing cleaning action.
 var nearest:=main._router.nearest()
 if not _require(nearest!=null and nearest.id==&"bed" and not nearest.secondary.is_empty(),"secondary bed target"):return
 await _tap(0,pad._actions.get_global_rect().position+Vector2(92,30))
 if not _require(session.hygiene.is_cleaning(&"bed"),"secondary routed to real cleaning"):return
 # Losing application focus drops the captured finger immediately.
 _touch(0,center+Vector2(48,0),true);await _frames(2)
 main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT);await _frames(4)
 if not _require(pad.direction().is_zero_approx(),"focus loss releases touch"):return
 _touch(0,center+Vector2(48,0),false)
 main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);await _frames(6)
 if not _require(pad.visible and pad.direction().is_zero_approx(),"focus restoration"):return
 _touch(0,center+Vector2(48,0),true);await _frames(2)
 main._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 var paused_clock:=session.clock.simulation_seconds;var paused_ground:=session.player_ground
 await _physics(12)
 if not _require(pad.direction().is_zero_approx() and session.player_ground.is_equal_approx(paused_ground) and is_equal_approx(session.clock.simulation_seconds,paused_clock),"pause clears touch and freezes simulation"):return
 _touch(0,center+Vector2(48,0),false);main._notification(Node.NOTIFICATION_APPLICATION_RESUMED);await _frames(6)
 if not _require(pad.direction().is_zero_approx(),"resume no stuck movement"):return
 print("MOBILE_SMOKE_PASS");quit(0)
