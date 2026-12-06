class_name CompactMetricLayout
extends RefCounted
## Isolated candidate: never writes production content, placement or saves.
const FIXTURE := "res://tests/fixtures/compact_metric_kiosk.json"
var data: Dictionary
var space: Dictionary
var catalog: Dictionary
var layout: Dictionary
var definition: LocationDefinition
var physical: Array = []
var visuals: Array = []
func configure() -> void:
 data=JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
 var items: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://content/items.json"))
 var starter: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://content/initial_layout.json"))
 var cell := float(data.cell_size)
 var r: Array=data.room
 var lo := Vector2i(roundi(r[0]/cell),roundi(r[1]/cell))
 var hi := Vector2i(roundi(r[2]/cell),roundi(r[3]/cell))
 var d := Vector2i(int(data.door.cell[0]),int(data.door.cell[1]))
 var cells: Array=[]
 for x in range(lo.x,hi.x):
  for y in range(lo.y,hi.y):cells.append([x,y])
 space={"cell_size":cell,"origin":[0,0],"build_bounds":data.pavement,"navigation_bounds":[-15,-3,15,4],"exits":[[-8,2],[8,2]],"rooms":[{"id":"kiosk_room","cells":cells}],"buildings":[{"id":"kiosk_building","room_ids":["kiosk_room"],"roof":{"height":data.wall_height}}],"walls":[edge("back",lo,"x",hi.x-lo.x),edge("right",Vector2i(hi.x,lo.y),"y",hi.y-lo.y),edge("left_back",lo,"y",d.y-lo.y),edge("left_front",Vector2i(lo.x,d.y+int(data.door.length)),"y",hi.y-d.y-int(data.door.length)),edge("service_sill",Vector2i(lo.x,hi.y),"x",hi.x-lo.x)],"doors":[edge("kiosk_door",d,"y",int(data.door.length))]}
 space.doors[0].merge({"open":true,"usable":true})
 var defs: Dictionary={}
 for key in data.dimensions:
  defs[key]=items[key].duplicate(true)
  var size: Array=data.dimensions[key]
  defs[key].footprint=[ceili(float(size[0])/cell),ceili(float(size[1])/cell)]
  defs[key].height=size[2]
 catalog={"items":defs,"spaces":{"kiosk":space},"base_solids":{"kiosk":[]}}
 layout={"placements":{},"instances":{},"door_states":{"kiosk_door":true}}
 for record in starter.instances:
  var id: String=record.id
  if not data.placements.has(id):continue
  layout.instances[id]=record
  var p: Dictionary=starter.placements[id].duplicate(true)
  p.cell=data.placements[id]
  layout.placements[id]=p
 refresh()
func edge(id: String, cell: Vector2i, axis: String, length: int) -> Dictionary:
 return {"id":id,"cell":[cell.x,cell.y],"axis":axis,"length":length}
func reservation(id: String) -> Rect2:
 return GridPlacementRules.footprint(layout.placements[id],catalog.items[layout.instances[id].definition_id],space)
func refresh() -> void:
 physical=GridPlacementRules.structure_solids(space,layout.door_states)
 visuals=[]
 for id in layout.placements:
  var p: Dictionary=layout.placements[id]
  var key: String=layout.instances[id].definition_id
  var size: Array=data.dimensions[key]
  var center := reservation(id).get_center()
  var extent := Vector2(size[0],size[1])
  if int(p.rotation)%2==1:extent=Vector2(extent.y,extent.x)
  var box := Rect2(center-extent/2,extent)
  var height := float(data.dimensions[layout.instances[p.host_id].definition_id][2]) if p.host_id!="" else 0.0
  if p.host_id=="":physical.append(GridPlacementRules.solid(box,id))
  visuals.append({"id":id,"key":key,"rect":box,"height":height,"size_y":size[2]})
 definition=LocationDefinition.new(&"kiosk",{"solids":physical,"navigation_bounds":space.navigation_bounds,"navigation_cell":data.navigation_cell,"navigation_clearance":data.clearance})
func validate() -> Array:
 var failures: Array=[]
 for id in layout.placements:
  var result := GridPlacementRules.validate(layout,PlacementRequest.from_dict(layout.placements[id]),catalog,[])
  if not result.ok:failures.append([id,result.message_key])
 return failures
func point(key: String) -> Vector2:
 return Vector2(data[key][0],data[key][1])
