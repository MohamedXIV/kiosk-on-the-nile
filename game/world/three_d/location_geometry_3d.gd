class_name LocationGeometry3D
extends Node3D
## Experimental bridge. The same SpaceSceneAdapter supplies 2D and 3D.
var definition: LocationDefinition
var navigation := KioskNavigation.new()
var _colliders: Node3D
func refresh(source: LocationDefinition, session: GameSession) -> void:
 definition=LocationDefinition.new(source.id,SpaceSceneAdapter.location(source.data,source.id,session.spaces,session.items))
 if _colliders!=null:
  remove_child(_colliders);_colliders.free()
 _colliders=Node3D.new();add_child(_colliders)
 for solid in definition.data.solids:
  var body := Footprints3D.body(solid)
  if body!=null: _colliders.add_child(body)
 var b: Array=definition.data.player_bounds
 for rect in [[b[0]-1,b[1]-1,b[0],b[3]+1],[b[2],b[1]-1,b[2]+1,b[3]+1],[b[0],b[1]-1,b[2],b[1]],[b[0],b[3],b[2],b[3]+1]]:
  _colliders.add_child(Footprints3D.body({"kind":"rect","rect":rect},4))
 navigation.configure(definition,SpatialMapping.new(session.config.section("spatial")))
func interaction_targets(session: GameSession, nearby_only: bool = false) -> Array[InteractionTarget]:
 var targets: Array[InteractionTarget]=[]
 var authored: Dictionary=session.config.section("locations").get(str(definition.id),{})
 var labels: Dictionary=session.spaces.definitions().labels
 var surface_text: Dictionary=session.config.section("ui")
 for record in definition.data.interactions:
  var anchor := Vector2(record.ground[0],record.ground[1])
  if nearby_only and session.player_ground.distance_squared_to(anchor)>float(record.radius)*float(record.radius):continue
  if not session.conditions.permits(record.get("requires",{})):continue
  var target:=InteractionTarget.new(StringName(record.id),anchor,float(record.radius))
  target.primary=WorldText.interaction(session,str(definition.id),record,"primary",authored,labels)
  if record.get("action")=="surface":
   var slots:=session.items.items_in(StringName(record.slot_id))
   var key:="surface_put" if not session.inventory.held_id().is_empty() else "surface_take" if not slots.is_empty() else "surface_empty"
   target.primary=ItemText.source("ui."+key,str(surface_text.get(key,key)))
  if session.conditions.permits(record.get("secondary_requires",{})):target.secondary=WorldText.interaction(session,str(definition.id),record,"secondary",authored,labels)
  targets.append(target)
 return targets
