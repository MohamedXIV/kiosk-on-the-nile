extends RefCounted
## Opt-in candidate; no edits to the production content bundle or saves.
static func bundle(source: Dictionary) -> Dictionary:
 var data:=source.duplicate(true)
 var space: Dictionary=data.spaces.locations.kiosk
 space.placement_stride=2
 var cells: Array=[]
 for x in range(-10,10):
  for y in range(-8,4):cells.append([x,y])
 space.rooms[0].cells=cells
 for wall in space.walls:
  match wall.id:
   "kiosk_back":wall.cell=[-10,-8];wall.length=20
   "kiosk_right":wall.cell=[10,-8];wall.length=12
   "kiosk_left_back":wall.cell=[-10,-8];wall.length=4
   "kiosk_left_front":wall.cell=[-10,0];wall.length=4
   "kiosk_front_left":wall.cell=[-10,4];wall.length=2
   "kiosk_service_sill":wall.cell=[-8,4];wall.length=16
   "kiosk_front_right":wall.cell=[8,4];wall.length=2
 space.doors[0].cell=[-10,-4]
 var positions: Dictionary={"counter_1":[-8,0],"counter_2":[-4,0],"counter_3":[0,0],"counter_4":[4,0],"counter_5":[-4,-8],"counter_6":[0,-8],"kiosk_fridge":[4,-8],"tea":[-7,1],"kebda":[1,1],"table_1":[18,0],"chair_1":[18,-4],"chair_2":[20,-4]}
 for id in positions:data.initial_layout.placements[id].cell=positions[id]
 data.items.counter.dimensions_m=[1.0,0.75]
 data.items.fridge.dimensions_m=[0.75,0.75]
 data.items.chair.dimensions_m=[0.45,0.45]
 data.items.table.dimensions_m=[0.8,0.8]
 data.items.fridge.height=1.75
 data.initial_layout.placements.kiosk_fridge.rotation=0
 var loc: Dictionary=data.locations.kiosk
 loc.spawn=[-0.2,-0.5]
 loc.floor.boards=[-2.5,-2,2.5,1]
 loc.markers.counter_1=[-1.5,1.5];loc.markers.counter_2=[0.5,1.5];loc.markers.takeaway=[0,1.5]
 loc.markers.tea=[-1.5,-0.3];loc.markers.kebda=[0.5,-0.3];loc.markers.phone=[-1.95,-0.5]
 for target in loc.interactions:
  if target.id=="phone":target.ground=loc.markers.phone
  if target.id=="sign":target.ground=[1.75,-0.5]
 for prop in loc.props:
  if prop.kind=="sign":prop.ground=[1.75,-1.95]
  if prop.kind=="box" and not prop.get("owned",false):prop.ground=[0,-1.95]
 return data
