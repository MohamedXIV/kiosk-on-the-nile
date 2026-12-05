extends RefCounted

func run(check,tree) -> void:
 check.case("feedback_lifetime_and_visibility_are_presentation_only")
 var host:=Control.new();tree.root.add_child(host)
 var surface:=CookingFeedbackSurface.new();host.add_child(surface)
 check.is_true(not surface.is_processing())
 surface.pulse("cut","onion")
 check.equal(surface.feedback_kind,"cut");check.equal(surface.feedback_subject,"onion")
 check.near(surface.pulse_fraction("cut"),1.0);check.is_true(surface.is_processing())
 surface._process(0.1);check.is_true(surface.pulse_fraction("cut")<1.0)
 surface._process(0.32);check.equal(surface.feedback_kind,"");check.is_true(not surface.is_processing())
 surface.set_ambient_heat(true);check.is_true(surface.is_processing())
 surface._process(0.1);check.is_true(surface.ambient_phase>0.0)
 surface.set_ambient_heat(true);check.is_true(surface.ambient_phase>0.0)
 surface.pulse("stir");host.hide()
 check.is_true(not surface.is_processing());check.equal(surface.feedback_kind,"");check.near(surface.ambient_phase,0.0)
 surface.pulse("cut");check.equal(surface.feedback_kind,"")
 host.show();check.is_true(surface.is_processing());check.equal(surface.feedback_kind,"")
 surface.set_ambient_heat(false);check.is_true(not surface.is_processing())
 check.near(surface.ambient_phase,0.0);host.queue_free()

 check.case("tea_feedback_follows_changed_dose_and_accepted_stir_only")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
 var session:=GameSession.new();tree.root.add_child(session)
 check.is_true(session.configure(SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var recipe: Dictionary=store.section("recipe_workflows").tea
 var draft:=TeaWorkspace.new();tree.root.add_child(draft)
 var notifications: Array=[]
 var events: Array=[]
 draft.cooking_feedback.connect(func(kind):events.append(kind))
 draft.configure_draft(session,"tea",recipe,{"tea":6,"sugar":8},func(doses):notifications.append(doses),func(_doses,_personal):pass)
 var stock:=session.items.snapshot()
 draft._adjust("tea",1);check.equal(draft._art.feedback_subject,"tea");check.near(draft._art.pulse_fraction("measure"),1.0)
 draft._art._process(0.1);var fraction:=draft._art.pulse_fraction("measure")
 draft._adjust("tea",1);check.near(draft._art.pulse_fraction("measure"),fraction);check.equal(notifications.size(),1)
 draft._refresh_draft();check.near(draft._art.pulse_fraction("measure"),fraction)
 check.equal(session.items.snapshot(),stock)
 tree.root.remove_child(draft);draft._adjust("sugar",1)
 check.equal(notifications.size(),1);check.equal(events,["measure"]);draft.free()
 var start:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8})
 check.is_true(start.ok)
 if start.ok:
  var id:=StringName(start.details.job_id)
  var heater:=TeaWorkspace.new();tree.root.add_child(heater);heater.configure_active(session,session.workflow.job(id),func():pass)
  check.is_true(heater._art.ambient_heat);check.equal(heater._art.feedback_kind,"")
  var seconds:=float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  check.is_true(session.workflow.act(id,&"add_tea").ok);heater.queue_free()
  var brew:=TeaWorkspace.new();tree.root.add_child(brew);brew.configure_active(session,session.workflow.job(id),func():pass)
  events.clear();brew.cooking_feedback.connect(func(kind):events.append(kind))
  check.is_true(not brew._art.ambient_heat);check.equal(brew._art.feedback_kind,"")
  stock=session.items.snapshot()
  brew._stir_action.call();check.equal(session.workflow.progress_view(id).stir_turns,1);check.near(brew._art.pulse_fraction("stir"),1.0)
  tree.root.remove_child(brew);brew._stir_action.call();check.equal(session.workflow.progress_view(id).stir_turns,1)
  tree.root.add_child(brew);check.equal(brew._art.feedback_kind,"")
  brew._stir_action.call();check.equal(session.workflow.progress_view(id).stir_turns,2)
  brew._art._process(0.1);fraction=brew._art.pulse_fraction("stir")
  brew._stir_action.call();brew.update_active(session.workflow.progress_view(id))
  check.near(brew._art.pulse_fraction("stir"),fraction);check.equal(session.workflow.progress_view(id).stir_turns,2)
  check.equal(session.items.snapshot(),stock);check.equal(events,["stir","stir"]);brew.queue_free()
 session.queue_free();store.free();await tree.process_frame
