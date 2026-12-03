extends RefCounted

func run(check,tree) -> void:
 var store := ContentStore.new()
 check.is_true(store.load_directory("res://content").ok)
 var config := SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session := GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 _approach(session)
 var tea_before := _quantity(session,&"tea_portion")
 var sugar_before := _quantity(session,&"sugar")
 var recipe: Dictionary=store.section("recipe_workflows").tea
 var speed := float(recipe.presentation_minutes_per_second)
 check.case("measured_doses_reserve_and_consume_real_ingredients")
 var before := session.items.snapshot()
 for bad in [{"tea":0,"sugar":8},{"tea":3,"sugar":8},{"tea":4,"sugar":5},{"tea":4,"sugar":-4},{"tea":4,"sugar":8,"extra":1}]:
  check.is_true(not session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{},bad).ok)
  check.equal(session.items.snapshot(),before)
 var start := session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":6,"sugar":12})
 check.is_true(start.ok)
 if not start.ok:print(start.message_key,start.details);session.queue_free();store.free();return
 var id := StringName(start.details.job_id)
 var job := session.workflow.job(id)
 check.equal(job.definition.measured_doses,{"tea":6,"sugar":12})
 check.equal(job.sugar_id,"extra")
 check.equal(_quantity(session,&"tea_portion"),tea_before)
 check.equal(_quantity(session,&"sugar"),sugar_before)
 check.equal(session.workflow.act(id,&"add_tea").code,ActionResult.Code.TOO_EARLY)
 check.equal(session.workflow.job(id),job)
 var bad_state := session.workflow.snapshot();bad_state.jobs[str(id)].definition.measured_doses.tea=4
 check.is_true(not session.workflow.restore(bad_state).ok)
 check.equal(session.workflow.job(id),job)
 var codec := SaveCodec.new();tree.root.add_child(codec)
 var restored := await codec.create_candidate(codec.encode(session),config,tree.root)
 check.is_true(restored.ok)
 if not restored.ok:print(restored.message_key,restored.details);session.queue_free();codec.queue_free();store.free();return
 var resumed: GameSession=restored.details.session
 check.equal(resumed.workflow.job(id),job)
 _advance(resumed,float(recipe.steps[0].duration)/speed)
 check.is_true(resumed.workflow.act(id,&"add_tea").ok)
 check.equal(_quantity(resumed,&"tea_portion"),tea_before-6)
 check.equal(_quantity(resumed,&"sugar"),sugar_before-12)
 check.is_true(not resumed.workflow.act(id,&"add_tea").ok)
 check.equal(_quantity(resumed,&"tea_portion"),tea_before-6)
 _advance(resumed,float(recipe.steps[1].duration)/speed)
 check.is_true(resumed.workflow.act(id,&"pour").ok)
 var food := resumed.cooking.held_item()
 check.is_true(food!=null)
 if food!=null:
  check.equal(food.sugar_id,&"extra")
  check.equal(resumed.items.get_item(food.id).attributes.technique_grade,2)
  var strong_quality:=food.initial_quality
  check.is_true(resumed.cooking.take_held(food.id)!=null)
  check.case("balanced_dose_and_no_sugar_are_reflected_in_output")
  start=resumed.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),true,{}, {"tea":4,"sugar":0})
  check.is_true(start.ok)
  if start.ok:
   id=StringName(start.details.job_id)
   _advance(resumed,float(recipe.steps[0].duration)/speed);check.is_true(resumed.workflow.act(id,&"add_tea").ok)
   _advance(resumed,float(recipe.steps[1].duration)/speed);check.is_true(resumed.workflow.act(id,&"pour").ok)
   food=resumed.cooking.held_item();check.is_true(food!=null)
   if food!=null:
    check.equal(food.sugar_id,&"none")
    check.equal(resumed.items.get_item(food.id).attributes.technique_grade,3)
    check.is_true(food.initial_quality>strong_quality)
    check.equal(resumed.items.get_item(food.id).attributes.personal_use,true)
  check.equal(_quantity(resumed,&"tea_portion"),tea_before-10)
  check.equal(_quantity(resumed,&"sugar"),sugar_before-12)
 check.case("stirring_is_optional_and_affects_actual_quality")
 if resumed.cooking.held_item()!=null:check.is_true(resumed.cooking.take_held(resumed.cooking.held_item().id)!=null)
 var qualities: Array[float]=[]
 for stirred in [false,true]:
  start=resumed.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8})
  check.is_true(start.ok)
  if not start.ok:break
  id=StringName(start.details.job_id)
  check.is_true(not resumed.workflow.act(id,&"stir").ok)
  _advance(resumed,float(recipe.steps[0].duration)/speed);check.is_true(resumed.workflow.act(id,&"add_tea").ok)
  var before_stir := resumed.items.snapshot()
  if stirred:
   check.is_true(not resumed.workflow.act(id,&"stir",{"turns":999}).ok)
   check.is_true(resumed.workflow.act(id,&"stir").ok)
   check.equal(resumed.workflow.progress_view(id).stir_turns,1)
   var invalid := resumed.workflow.snapshot();invalid.jobs[str(id)].stir_turns=999
   check.is_true(not resumed.workflow.restore(invalid).ok)
   invalid=resumed.workflow.snapshot();invalid.jobs[str(id)].stir_turns=0.5
   check.is_true(not resumed.workflow.restore(invalid).ok)
   var carried := await codec.create_candidate(codec.encode(resumed),config,tree.root)
   check.is_true(carried.ok)
   if carried.ok:
    resumed.queue_free();resumed=carried.details.session
    check.equal(resumed.workflow.progress_view(id).stir_turns,1)
   check.is_true(resumed.workflow.act(id,&"stir").ok)
   check.equal(resumed.workflow.progress_view(id).stir_turns,2)
   check.is_true(not resumed.workflow.act(id,&"stir").ok)
  check.equal(resumed.items.snapshot(),before_stir)
  _advance(resumed,float(recipe.steps[1].duration)/speed)
  check.is_true(resumed.workflow.act(id,&"pour").ok)
  food=resumed.cooking.held_item();check.is_true(food!=null)
  if food!=null:
   var attrs: Dictionary=resumed.items.get_item(food.id).attributes
   check.equal(attrs.technique_grade,3 if stirred else 2)
   check.equal(attrs.step_evidence[-1].stir_turns,2 if stirred else 0)
   qualities.append(food.initial_quality)
   var invalid := resumed.workflow.snapshot();invalid.jobs[str(id)].stir_turns=1
   check.is_true(not resumed.workflow.restore(invalid).ok)
   check.is_true(not resumed.workflow.act(id,&"stir").ok)
   check.is_true(resumed.cooking.take_held(food.id)!=null)
 if qualities.size()==2:check.is_true(qualities[1]>qualities[0])
 check.case("cancel_before_add_releases_measured_stock")
 start=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":4})
 check.is_true(not start.ok) # previous job still owns kettle
 check.is_true(session.workflow.act(StringName(job.id),&"cancel").ok)
 check.equal(_quantity(session,&"tea_portion"),tea_before)
 check.equal(_quantity(session,&"sugar"),sugar_before)
 start=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":4})
 check.is_true(start.ok)
 if start.ok:
  check.equal(session.workflow.job(StringName(start.details.job_id)).sugar_id,"regular")
  check.is_true(session.workflow.act(StringName(start.details.job_id),&"cancel").ok)
 check.equal(_quantity(session,&"sugar"),sugar_before)
 session.queue_free();resumed.queue_free();codec.queue_free();store.free();await tree.process_frame

func _approach(session: GameSession) -> void:
 session.location_id=&"kiosk"
 var ground := session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
func _quantity(session: GameSession,definition: StringName) -> int:
 var quantity:=0
 for item in session.items.instances(definition):quantity+=int(item.quantity)
 return quantity
func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
