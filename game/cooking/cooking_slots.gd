class_name CookingSlots
extends RefCounted
## Logical cooking stations share a single owned appliance. They are not items.
const SEPARATOR := "@"
static func parent_id(id: String) -> String:
 return id.get_slice(SEPARATOR,0)
static func slot_id(id: String) -> String:
 return id.get_slice(SEPARATOR,1) if id.contains(SEPARATOR) else ""
static func resolve(id: String, records: Dictionary, definitions: Dictionary) -> Dictionary:
 if not id.contains(SEPARATOR):return records.get(id,{})
 var parent: Dictionary=records.get(parent_id(id),{})
 var slots: Dictionary=definitions.get(parent.get("definition_id",""),{}).get("cooking_slots",{})
 if not slots.has(slot_id(id)) or id!=parent_id(id)+SEPARATOR+slot_id(id):return {}
 return parent
static func capability(id: String, definition: Dictionary) -> String:
 return str(definition.get("cooking_slots",{}).get(slot_id(id),""))
static func stations(id: String, definition: Dictionary) -> PackedStringArray:
 var result := PackedStringArray()
 for slot in definition.get("cooking_slots",{}):result.append(id+SEPARATOR+slot)
 if result.is_empty():result.append(id)
 return result
