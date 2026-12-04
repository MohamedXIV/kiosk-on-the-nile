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
 var bad_state := session.workflow.snapshot();bad_state.jobs[str(id)].definition.measurement_workspace.tea_doses=[2,4,6,8,10]
 check.is_true(not session.workflow.restore(bad_state).ok)
 bad_state=session.workflow.snapshot();bad_state.jobs[str(id)].definition.erase("measurement_workspace");bad_state.jobs[str(id)].definition.erase("measured_doses")
 check.is_true(not session.workflow.restore(bad_state).ok)
 bad_state=session.workflow.snapshot();bad_state.jobs[str(id)].definition.measured_doses.tea=4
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
  var unstirred_quality:=food.initial_quality
  check.is_true(resumed.cooking.take_held(food.id)!=null)
  check.case("no_sugar_needs_no_stirring")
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
    check.is_true(food.initial_quality>unstirred_quality)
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
 check.case("all_authored_strengths_share_technique_and_real_timing_still_matters")
 var reference_quality := -1.0
 for trial in [{"grams":2,"late":false},{"grams":4,"late":false},{"grams":6,"late":false},{"grams":8,"late":false},{"grams":8,"late":true}]:
  var tasting:=GameSession.new();tree.root.add_child(tasting);check.is_true(tasting.configure(config).ok);tasting.start_new();_approach(tasting)
  var measured:=tasting.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":trial.grams,"sugar":8})
  check.is_true(measured.ok)
  if not measured.ok:tasting.queue_free();continue
  var job_id:=StringName(measured.details.job_id)
  var stock_before:=_quantity(tasting,&"tea_portion")
  _advance(tasting,float(recipe.steps[0].duration)/speed);check.is_true(tasting.workflow.act(job_id,&"add_tea").ok)
  check.equal(_quantity(tasting,&"tea_portion"),stock_before-int(trial.grams))
  for turn in range(int(recipe.measurement_workspace.stir_turns)):check.is_true(tasting.workflow.act(job_id,&"stir").ok)
  var brew_minutes:=float(recipe.steps[1].good_until)+1.0 if trial.late else float(recipe.steps[1].duration)
  _advance(tasting,brew_minutes/speed);check.is_true(tasting.workflow.act(job_id,&"pour").ok)
  var cup:=tasting.cooking.held_item();check.is_true(cup!=null)
  if cup!=null:
   var attributes: Dictionary=tasting.items.get_item(cup.id).attributes
   check.equal(attributes.technique_grade,2 if trial.late else 3)
   if trial.late:check.is_true(cup.initial_quality<reference_quality)
   elif reference_quality<0:reference_quality=cup.initial_quality
   else:check.near(cup.initial_quality,reference_quality)
   if trial.grams==8 and not trial.late:
    var envelope:=codec.encode(tasting)
    var decoded:=SaveCodec.decode_text(StableJson.stringify(envelope))
    check.is_true(decoded.ok)
    var current:=await codec.create_candidate(decoded.details.get("data",{}),config,tree.root)
    check.is_true(current.ok)
    if current.ok:
     var candidate: GameSession=current.details.session
     check.equal(candidate.cooking.held_item().snapshot(),cup.snapshot())
     check.equal(int(candidate.workflow.job(job_id).definition.measured_doses.tea),8)
     check.equal(int(candidate.workflow.job(job_id).definition.measured_doses.sugar),8)
     candidate.queue_free()
    var old:=envelope.duplicate(true);old.schema_revision=24;old.erase("checksum");old.checksum=StableJson.stringify(old).sha256_text()
    var rejected:=await codec.create_candidate(old,config,tree.root);check.is_true(not rejected.ok);check.equal(rejected.message_key,&"complete_preview_requires_new_game")
    var altered:=tasting.workflow.snapshot();altered.jobs[str(job_id)].result_snapshot.technique_grade=1
    check.is_true(not tasting.workflow.restore(altered).ok)
    altered=tasting.workflow.snapshot();altered.jobs[str(job_id)].step_results[-1].grade=1
    check.is_true(not tasting.workflow.restore(altered).ok)
    altered=tasting.workflow.snapshot();altered.jobs[str(job_id)].step_results[-1].hygiene_evidence="bad"
    check.is_true(not tasting.workflow.restore(altered).ok)
  tasting.queue_free();await tree.process_frame
 check.case("invalid_authored_strength_ranges_are_rejected")
 for invalid_doses in [[],[2,2,6,8],[2,4,7,8],[2,4,6.5,8],[0,2,4,6],[2,4,6,"8"]]:
  var altered:=recipe.duplicate(true);altered.measurement_workspace.tea_doses=invalid_doses
  check.is_true(not TeaMeasurement.valid_spec(altered.measurement_workspace,altered))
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
