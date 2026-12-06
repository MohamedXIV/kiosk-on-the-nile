class_name ServiceSlotCatalog
extends RefCounted
## Derived standing slots; rebuilt by the location adapter on layout changes.
static func resolve(source: Dictionary, space: Dictionary, location_id: StringName, spaces: SpaceService) -> Dictionary:
 var result: Dictionary={}
 var markers: Dictionary=source.get("markers",{})
 var bindings: Dictionary=space.get("marker_bindings",{})
 for key in markers:
  var marker: Array=markers[key]
  var access:=Vector2(marker[0],marker[1])
  var slot: Dictionary={"id":SmartObjectTransform.slot_id(str(location_id),str(key)),"marker_id":str(key),"location_id":str(location_id),"item_id":"","access":access,"kind":"fixed","available":true}
  if bindings.has(key):
   var binding: Dictionary=bindings[key]
   var item_id:=str(binding.instance_id)
   var placed:=spaces.placement(StringName(item_id))
   slot.id=SmartObjectTransform.slot_id(item_id,str(key))
   slot.item_id=item_id
   if not placed.is_empty() and placed.location_id==str(location_id):
    slot.kind="furniture"
    slot.access=SmartObjectTransform.point(spaces.ground(StringName(item_id)),Vector2(binding.offset[0],binding.offset[1]),int(placed.rotation))
   else:
    var fallback:=str(binding.get("fallback_marker",""))
    slot.available=false
    slot.kind="missing"
    if markers.has(fallback) and not bindings.has(fallback):
     slot.fallback_id=SmartObjectTransform.slot_id(str(location_id),fallback)
     slot.access=Vector2(markers[fallback][0],markers[fallback][1])
  result[key]=slot
 return result
