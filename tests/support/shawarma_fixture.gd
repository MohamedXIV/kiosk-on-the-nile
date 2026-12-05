extends RefCounted
## Fixture-only learning seed and physical equipment. Production learning is unchanged.
const COUNTER:=&"counter_2"
const FRIDGE:=&"kiosk_fridge"
const SPIT:=&"test_spit"
static func known_bundle(bundle: Dictionary) -> Dictionary:
 var data:=bundle.duplicate(true)
 data.narrative_knowledge.initial.append({"id":"test_player_shawarma","knower":"player","fact":{"type":"recipe_basics","args":{"recipe":"shawarma"}}})
 return data
static func equip(session: GameSession) -> ActionResult:
 var result:=session.items.prepare_grants([{"id":str(SPIT),"definition_id":"rotisserie","quantity":1,"container_id":"kiosk_furniture","attributes":{}},{"definition_id":"chicken","quantity":300,"container_id":"kiosk_fridge:cold","attributes":{"acquisition":{"source_kind":"starter","cost_known":true}}},{"definition_id":"marinade","quantity":50,"container_id":"kiosk_fridge:cold","attributes":{"acquisition":{"source_kind":"starter","cost_known":true}}},{"definition_id":"garlic_sauce","quantity":60,"container_id":"kiosk_fridge:cold","attributes":{"acquisition":{"source_kind":"starter","cost_known":true}}}])
 if not result.ok:return result
 result=session.items.commit(result.details.change)
 if not result.ok:return result
 var host:=session.spaces.placement(&"counter_4")
 result=session.spaces.place(PlacementRequest.from_dict({"instance_id":str(SPIT),"location_id":"kiosk","cell":host.cell,"rotation":0,"host_id":"counter_4","slot_id":"top"}))
 if not result.ok:return result
 return session.inventory.restock_legacy({"oil":30,"bread":3,"takeaway_wrap":3,"chili_sauce":30,"cheese":30},"starter")
static func approach(session: GameSession,id: StringName) -> void:
 var ground:=session.spaces.ground(id)
 for direction in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var point: Vector2=ground+direction
  if not FootprintGeometry.blocked(point,session.spaces.solids(&"kiosk"),0.18):session.player_ground=point;return
static func advance(session: GameSession,seconds: float) -> void:
 session.clock.advance(seconds);session.workflow.tick(session.clock.frame(seconds))
