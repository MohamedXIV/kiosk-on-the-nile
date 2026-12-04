extends RefCounted
func run(check,tree) -> void:
 check.case("personal_taste_uses_real_tea_dose_and_does_not_change_food_quality_or_order_match")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new()
 session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 var experience:=session.customer_experience
 var authored:=store.section("customer_experience")
 var bad:=authored.duplicate(true);bad.personal_tastes.amgad.tea_grams=[3,6]
 check.is_true(not CustomerExperienceValidation.validate(bad,store.bundle()).ok)
 bad=authored.duplicate(true);bad.personal_tastes.farid.filling_units=3
 check.is_true(not CustomerExperienceValidation.validate(bad,store.bundle()).ok)
 bad=authored.duplicate(true);bad.personal_tastes["unknown"]={"tea_grams":[2,4]}
 check.is_true(not CustomerExperienceValidation.validate(bad,store.bundle()).ok)
 var recipe: Dictionary=store.section("recipe_workflows").tea
 var comparison: Dictionary={}
 var intrinsic: Dictionary={}
 for grams in [2,6]:
  var start:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":grams,"sugar":0})
  check.is_true(start.ok)
  if not start.ok:break
  var id:=StringName(start.details.job_id)
  _advance(session,float(recipe.steps[0].duration)/float(recipe.presentation_minutes_per_second));check.is_true(session.workflow.act(id,&"add_tea").ok)
  _advance(session,float(recipe.steps[1].duration)/float(recipe.presentation_minutes_per_second));check.is_true(session.workflow.act(id,&"pour").ok)
  var held:=session.cooking.held_item()
  check.is_true(held!=null)
  if held==null:break
  var quote: Dictionary=session.menu.quote(&"tea/cup/here").details.quote
  var probe:=OrderState.new();probe.food_id=&"tea";probe.delivered_item_id=held.id;probe.served_item=held.snapshot();probe.source_item=session.items.get_item(held.id).attributes;probe.quote=quote;probe.settlement=&"paid";probe.payment=int(quote.price_minor)
  check.is_true(session.menu.matches(held,quote))
  check.equal(probe.source_item.technique_grade,3)
  intrinsic[grams]=held.initial_quality
  var values: Dictionary={}
  for actor in [&"amgad",&"mahmoud",&"nadia"]:
   probe.character_id=actor
   values[str(actor)]=experience._taste_scores(probe,held.initial_quality,session.character_life,session.foods,session.menu)
  comparison[grams]=values
  check.equal(experience._personal_fit(probe),-1.0)
  probe.character_id=&"amgad";check.near(experience._personal_fit(probe),1.0 if grams==2 else float(authored.personal_taste_mismatch))
  # The score projection cannot mutate the prepared item or consume any stock.
  check.equal(session.cooking.held_item().snapshot(),held.snapshot())
  if grams==6:
   var visit:=session.visitors.spawn(&"amgad");check.is_true(visit!=null)
   if visit!=null:
    visit.phase=&"staying";visit.pose.ground=session.player_ground
    session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"tea/cup/here")
    var served:=session.service.place_order(visit.id,&"tea");check.is_true(served!=null)
    if served!=null:
     visit.order_id=served.id;check.is_true(session.service.complete(served.id,&"paid").ok)
     session.clock.elapse_minutes(float(authored.taste_delay_minutes))
     var confirmed:=experience.confirm_taste(served,session.character_life,session.foods,session.menu);check.is_true(confirmed.ok and confirmed.details.get("tasted",false))
     var source:=experience.comment_source("taste","taste/"+str(served.id));check.equal(source.get("preference_reaction"),"tea_lighter")
     check.is_true(experience.validate_tastes(session).ok)
     var saved:=experience.snapshot();check.is_true(experience.restore(saved).ok);check.is_true(experience.validate_tastes(session).ok)
     check.is_true(experience.confirm_taste(served,session.character_life,session.foods,session.menu).details.get("duplicate",false))
     var locale:=LocaleService.new();check.is_true(locale.configure(store.bundle()).ok)
     var args: Dictionary={"comment_food":{"text_ref":"comment.food.tea"},"comment_preference":{"text_ref":"comment.preference."+str(source.preference_reaction)}}
     for language in ["ar_EG","en"]:
      locale.set_locale(language)
      var line:=LocalizedNarrative.resolve("story.experience_comments.taste_adjust",args,"")
      check.is_true(line.contains("أخف شوية") if language=="ar_EG" else line.contains("a little lighter"))
  else:check.is_true(session.cooking.take_held(held.id)!=null)
 if comparison.size()==2:
  check.near(intrinsic[2],intrinsic[6])
  check.is_true(comparison[2].amgad.score>comparison[6].amgad.score)
  check.is_true(comparison[6].mahmoud.score>comparison[2].mahmoud.score)
  check.near(comparison[2].nadia.score,comparison[6].nadia.score)
  check.near(comparison[2].amgad.value,comparison[6].amgad.value)
 check.case("optional_extra_filling_is_personal_not_a_strict_order_requirement")
 var order:=OrderState.new();order.food_id=&"kebda";order.quote=session.menu.quote(&"kebda/sandwich/here").details.quote;order.payment=int(order.quote.price_minor);order.settlement=&"paid"
 var item:=PreparedItem.new();item.food_id=&"kebda";item.variant_id=&"kebda/sandwich/here";item.serving_format=&"sandwich";item.consumption_mode=&"here"
 for actor in [&"nadia",&"farid"]:
  order.character_id=actor
  item.filling_units=1;order.served_item=item.snapshot();check.is_true(session.menu.matches(item,order.quote))
  var normal:=experience._taste_scores(order,80,session.character_life,session.foods,session.menu)
  item.filling_units=2;order.served_item=item.snapshot();check.is_true(session.menu.matches(item,order.quote))
  var double:=experience._taste_scores(order,80,session.character_life,session.foods,session.menu)
  check.is_true(normal.score>double.score if actor==&"nadia" else double.score>normal.score)
  check.near(normal.value,double.value)
  order.served_item.serving_format="plate";check.near(experience._personal_fit(order),-1)
 session.queue_free();store.free();await tree.process_frame
func _advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
