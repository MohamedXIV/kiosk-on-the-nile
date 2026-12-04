extends RefCounted
func run(check,tree) -> void:
 check.case("actual_taste_affinity_is_independent_of_payment_and_rebuilds_from_receipts")
 var store:=ContentStore.new();check.is_true(store.load_directory("res://content").ok)
 var config:=SessionConfig.new(store.bundle(),store.fingerprint,store.source_root)
 var authored:=store.section("customer_experience")
 var invalid:=authored.duplicate(true);invalid.unfulfilled_purchase_factor=0.1
 check.is_true(not CustomerExperienceValidation.validate(invalid,store.bundle()).ok)
 var comparisons: Array[Dictionary]=[]
 for mode in ["paid","discount","gift"]:
  var session:=_session(check,tree,config)
  var visit:=_visit(session,&"amgad");check.is_true(visit!=null)
  var order:=_order(session,visit,&"tea");check.is_true(order!=null)
  check.is_true(session.relationships.adjust(&"player",&"amgad",&"familiarity",100).ok)
  var relationship:=session.relationships.snapshot()
  var held:=_tea(check,session,store)
  if held==null or order==null:session.queue_free();continue
  var service:=session.complete_service(order.id,&"gift" if mode=="gift" else &"paid",held.id,false,mode=="discount")
  check.is_true(service.ok)
  session.clock.elapse_minutes(float(authored.taste_delay_minutes))
  var experience:=session.customer_experience
  var result:=experience.confirm_taste(order,session.character_life,session.foods,session.menu)
  check.is_true(result.ok and result.details.get("tasted",false))
  var tastes:=experience.taste_sources(&"amgad");check.equal(tastes.size(),1)
  if tastes.is_empty():session.queue_free();continue
  var taste:=tastes[0];var memory:=experience.expected(&"amgad")
  var affinity:=float(memory.tea.score)
  check.near(affinity,(float(taste.present_quality)*0.65+float(taste.fit)*0.25)/0.90)
  check.near(experience.comment_source("taste",taste.id).score,affinity)
  check.equal(session.relationships.snapshot(),relationship)
  check.is_true(experience.validate_tastes(session).ok)
  var snapshot:=experience.snapshot()
  check.is_true(experience.restore(snapshot).ok);check.equal(experience.expected(&"amgad"),memory)
  comparisons.append({"affinity":affinity,"return":experience.return_factor(&"amgad"),"payment":taste.payment,"score":taste.score})
  session.queue_free();await tree.process_frame
 check.equal(comparisons.size(),3)
 if comparisons.size()==3:
  for comparison in comparisons:
   check.near(comparison.affinity,comparisons[0].affinity);check.near(comparison.return,comparisons[0].return)
  check.is_true(comparisons[0].payment>comparisons[1].payment and comparisons[1].payment>comparisons[2].payment)
 check.case("unfulfilled_order_memory_has_a_real_source_and_does_not_end_future_visits")
 var session:=_session(check,tree,config)
 var experience:=session.customer_experience
 var visit:=_visit(session,&"farid");check.is_true(visit!=null)
 var order:=_order(session,visit,&"kebda");check.is_true(order!=null)
 var social:=session.relationships.snapshot();var funds:=session.wallet.balance;var inventory:=session.items.snapshot()
 session.clock.elapse_minutes(10)
 # Actual visitor timeout path, not a fabricated taste or closed summary.
 session.visitors._cooldown=999
 visit.elapsed=visit.maximum_wait
 session.visitors.tick(0,0)
 check.equal(visit.phase,&"leaving");check.equal(order.status,&"cancelled");check.equal(order.settlement,&"pending")
 check.equal(session.wallet.balance,funds);check.equal(session.items.snapshot(),inventory);check.equal(session.relationships.snapshot(),social)
 var memory:=experience.expected(&"farid")
 check.is_true(memory.has("kebda"))
 if memory.has("kebda"):
  check.near(memory.kebda.unfulfilled_factor,float(authored.unfulfilled_purchase_factor));check.is_true(not memory.kebda.has("score"))
  var profile:=session.character_life.profile(&"farid");var needs: Dictionary=session.character_life.state(&"farid").needs;var food:=session.foods.definition(&"kebda")
  var neutral:=session.character_life._factors(profile,needs,food,"kebda",int(food.price_minor),{})
  var hesitant:=session.character_life._factors(profile,needs,food,"kebda",int(food.price_minor),memory.kebda)
  check.near(hesitant.memory,neutral.memory*float(authored.unfulfilled_purchase_factor))
 check.is_true(not memory.has("tea"));check.equal(experience.taste_sources(&"farid").size(),0)
 check.is_true(experience.return_factor(&"farid")>=1.0)
 check.is_true(experience.validate_tastes(session).ok)
 var codec:=SaveCodec.new();tree.root.add_child(codec)
 var envelope:=codec.encode(session)
 var restored:=await codec.create_candidate(envelope,config,tree.root)
 if not restored.ok:print("MEMORY_SAVE_REJECTED ",restored.message_key," ",restored.details)
 check.is_true(restored.ok)
 if restored.ok:
  var candidate: GameSession=restored.details.session
  check.equal(candidate.customer_experience.expected(&"farid"),memory)
  candidate.queue_free()
 var forged:=envelope.duplicate(true);forged.state.customer_experience.customers.farid.last_visit.wait.order_id="order_999"
 forged.erase("checksum");forged.checksum=StableJson.stringify(forged).sha256_text()
 var rejected:=await codec.create_candidate(forged,config,tree.root);check.is_true(not rejected.ok)
 check.case("quiet_visit_clears_hesitation_without_inventing_a_taste")
 session.visitors.clear_visits();var next:=_visit(session,&"farid");check.is_true(next!=null)
 if next!=null:
  check.equal(next.shopping_state,&"undecided")
  check.equal(experience.expected(&"farid"),memory)
  session.visitors.clear_visits()
  check.is_true(experience.expected(&"farid").is_empty());check.equal(experience.taste_sources(&"farid").size(),0)
  check.equal(session.relationships.snapshot(),social);check.equal(session.wallet.balance,funds)
 codec.queue_free();session.queue_free();store.free();await tree.process_frame
func _session(check,tree,config: SessionConfig) -> GameSession:
 var session:=GameSession.new();tree.root.add_child(session);check.is_true(session.configure(config).ok);session.start_new();session.location_id=&"kiosk"
 var ground:=session.spaces.ground(&"tea")
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;break
 return session
func _visit(session: GameSession, actor: StringName) -> VisitState:
 var visit:=session.visitors.spawn(actor)
 if visit!=null:
  visit.pose.ground=session.player_ground;visit.destination=visit.pose.ground;session.visitors._arrived(visit)
 return visit
func _order(session: GameSession,visit: VisitState,food: StringName) -> OrderState:
 session.service.quote_provider=func(_visit,_food):return session.menu.quote(&"tea/cup/here" if food==&"tea" else &"kebda/sandwich/here")
 var order:=session.service.place_order(visit.id,food)
 if order!=null:
  visit.order_id=order.id;visit.food_id=food;visit.shopping_state=&"pending"
  session._sync_experience(visit.id,order.id)
 return order
func _tea(check,session: GameSession,store: ContentStore) -> PreparedItem:
 var started:=session.workflow.start(&"tea",&"kiosk",PackedStringArray(["tea"]),false,{}, {"tea":4,"sugar":8})
 check.is_true(started.ok)
 if not started.ok:return null
 var recipe: Dictionary=store.section("recipe_workflows").tea
 var id:=StringName(started.details.job_id)
 for index in range(2):
  var seconds:=float(recipe.steps[index].duration)/float(recipe.presentation_minutes_per_second)
  session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
  check.is_true(session.workflow.act(id,&"add_tea" if index==0 else &"pour").ok)
 var held:=session.cooking.held_item();check.is_true(held!=null);return held
