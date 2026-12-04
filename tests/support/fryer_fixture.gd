extends RefCounted
const COUNTER:=&"counter_2"
const FRYER:=&"test_fryer"
static func equip(session: GameSession,recipe_id: String) -> ActionResult:
 var recipe: Dictionary=session.config.section("recipe_workflows")[recipe_id]
 var grants: Array[Dictionary]=[{"id":str(FRYER),"definition_id":"fryer","quantity":1,"container_id":"kiosk_furniture","attributes":{}}]
 var dry: Dictionary={}
 for input in recipe.inputs:
  if input.required_storage=="cold":grants.append({"definition_id":input.definition_id,"quantity":input.quantity,"container_id":"kiosk_fridge:cold","attributes":{"acquisition":{"source_kind":"starter","cost_known":true}}})
  else:dry[input.definition_id]=int(input.quantity)
 var plan:=session.menu.plan(StringName(recipe.output.food_id))
 if not plan.ok:return plan
 for input in plan.details.plan.inputs:dry[input.definition_id]=int(dry.get(input.definition_id,0))+int(input.quantity)*int(recipe.portions)
 var prepared:=session.items.prepare_grants(grants)
 if not prepared.ok:return prepared
 var result:=session.items.commit(prepared.details.change)
 if not result.ok:return result
 var host:=session.spaces.placement(&"counter_4")
 result=session.spaces.place(PlacementRequest.from_dict({"instance_id":str(FRYER),"location_id":"kiosk","cell":host.cell,"rotation":0,"host_id":"counter_4","slot_id":"top"}))
 if not result.ok:return result
 return session.inventory.restock_legacy(dry,"starter")
static func approach(session: GameSession,id: StringName) -> void:
 var ground:=session.spaces.ground(id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
static func advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
