extends RefCounted
const OVEN:=&"test_oven"
static func equip(session: GameSession,definition_id: String="oven") -> ActionResult:
 var recipe: Dictionary=session.config.section("recipe_workflows").potato_baked
 var grants: Array[Dictionary]=[{"id":str(OVEN),"definition_id":definition_id,"quantity":1,"container_id":"kiosk_furniture","attributes":{}}]
 var prepared:=session.items.prepare_grants(grants)
 if not prepared.ok:return prepared
 var result:=session.items.commit(prepared.details.change)
 if not result.ok:return result
 var placed:=false
 for y in range(-12,12):
  for x in range(-12,12):
   var request:=PlacementRequest.from_dict({"instance_id":str(OVEN),"location_id":"kiosk","cell":[x,y],"rotation":0,"host_id":"","slot_id":""})
   if session.spaces.can_place(request).ok:
    result=session.spaces.place(request)
    if not result.ok:return result
    placed=true;break
  if placed:break
 if not placed:return ActionResult.failure(ActionResult.Code.NOT_AVAILABLE,&"missing_equipment")
 var dry: Dictionary={}
 for input in recipe.inputs:dry[input.definition_id]=int(input.quantity)
 var plan:=session.menu.plan(&"potato_baked")
 if not plan.ok:return plan
 for input in plan.details.plan.inputs:dry[input.definition_id]=int(dry.get(input.definition_id,0))+int(input.quantity)*int(recipe.portions)
 return session.inventory.restock_legacy(dry,"starter")
static func approach(session: GameSession) -> void:
 var ground:=session.spaces.ground(OVEN)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
static func advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
