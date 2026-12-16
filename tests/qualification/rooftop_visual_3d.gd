extends RefCounted
## Cozy early-2000s Cairo rooftop home (أوضة السطح — البيت) 3D presentation.
## Strictly presentation-only: reads authoritative spaces, walls, doors, and prop records.

const BED_GLB = preload("res://assets/three_d/kiosk/rooftop_bed.glb")
const DESK_GLB = preload("res://assets/three_d/kiosk/rooftop_desk.glb")
const FAN_GLB = preload("res://assets/three_d/kiosk/rooftop_fan.glb")
const CHAIR_GLB = preload("res://assets/three_d/kiosk/home_chair.glb")
const TANK_GLB = preload("res://assets/three_d/kiosk/rooftop_water_tank.glb")
const POT_GLB = preload("res://assets/three_d/kiosk/rooftop_plant_pot.glb")
const DOOR_GLB = preload("res://assets/three_d/kiosk/kiosk_door.glb")
const TABLE_GLB = preload("res://assets/three_d/kiosk/cafe_table.glb")
const STOOL_GLB = preload("res://assets/three_d/kiosk/cafe_stool.glb")
const FRIDGE_GLB = preload("res://assets/three_d/kiosk/fridge.glb")
const PAVEMENT_TEX = preload("res://assets/three_d/textures/pavement_limestone.png")
const WOOD_TEX = preload("res://assets/three_d/textures/kiosk_floor_tiles.png")

static func _box(parent: Node3D, p: Vector3, s: Vector3, color: Color, roughness: float = 0.92, tex: Texture2D = null, uv_scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
 var node := MeshInstance3D.new()
 var mesh := BoxMesh.new()
 mesh.size = s
 var mat := StandardMaterial3D.new()
 mat.albedo_color = color
 mat.roughness = roughness
 if tex != null:
  mat.albedo_texture = tex
  mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
  mat.uv1_triplanar = true
  mat.uv1_scale = uv_scale
 mesh.material = mat
 node.mesh = mesh
 node.position = p
 parent.add_child(node)
 return node

static func _instance_glb(parent: Node3D, scene: PackedScene, pos: Vector3, rot_y: float = 0.0, scale_v: Vector3 = Vector3.ONE) -> Node3D:
 var inst: Node3D = scene.instantiate()
 inst.position = pos
 inst.rotation.y = rot_y
 inst.scale = scale_v
 parent.add_child(inst)
 return inst

static func build_static_terrace(parent: Node3D, _loc_data: Dictionary) -> Dictionary:
 # Outer Cairo rooftop concrete/mosaic terrace (-9..9, -6..6)
 var terrace := _box(parent, Vector3(0.0, -0.18, 0.0), Vector3(18.4, 0.36, 12.4), Color("#8c8376"), 0.95, PAVEMENT_TEX, Vector3(0.5, 0.5, 0.5))

 # Low Cairo brick/plaster parapet walls around terrace perimeter
 # Full height (0.95m) on back (-Z) and left (-X), low cutaway (0.34m) on front (+Z) and right (+X)
 _box(parent, Vector3(0.0, 0.475, -6.1), Vector3(18.4, 0.95, 0.24), Color("#9d8a74"), 0.94)
 _box(parent, Vector3(0.0, 0.97, -6.1), Vector3(18.52, 0.06, 0.30), Color("#bfb29c"), 0.92)
 _box(parent, Vector3(-9.1, 0.475, 0.0), Vector3(0.24, 0.95, 12.4), Color("#94816c"), 0.94)
 _box(parent, Vector3(-9.1, 0.97, 0.0), Vector3(0.30, 0.06, 12.52), Color("#bfb29c"), 0.92)
 # Camera-facing low parapet lips
 _box(parent, Vector3(0.0, 0.17, 6.1), Vector3(18.4, 0.34, 0.22), Color("#94816c"), 0.94)
 _box(parent, Vector3(9.1, 0.17, 0.0), Vector3(0.22, 0.34, 12.4), Color("#94816c"), 0.94)

 # Cozy room wooden floorboards (-3..3, -2.25..2.25)
 _box(parent, Vector3(0.0, 0.012, 0.0), Vector3(6.0, 0.024, 4.5), Color("#917051"), 0.88, WOOD_TEX, Vector3(0.5, 0.5, 0.5))

 # Traditional Egyptian crimson kilim rug (-1.2..1.2, -0.7..1.2)
 _box(parent, Vector3(0.0, 0.028, 0.25), Vector3(2.4, 0.012, 1.9), Color("#7c352b"), 0.96)
 _box(parent, Vector3(0.0, 0.032, 0.25), Vector3(2.05, 0.010, 1.55), Color("#a8653b"), 0.96)
 _box(parent, Vector3(0.0, 0.036, 0.25), Vector3(1.75, 0.010, 1.25), Color("#85392f"), 0.96)

 # Stairwell landing down to the corniche at [0, 4.25]
 _box(parent, Vector3(0.0, 0.04, 4.25), Vector3(2.1, 0.08, 1.4), Color("#6f675c"), 0.94)
 _box(parent, Vector3(0.0, 0.06, 3.60), Vector3(2.1, 0.12, 0.16), Color("#b5a790"), 0.92)
 _box(parent, Vector3(-1.02, 0.38, 4.25), Vector3(0.14, 0.76, 1.4), Color("#9a8872"), 0.94)
 _box(parent, Vector3(1.02, 0.38, 4.25), Vector3(0.14, 0.76, 1.4), Color("#9a8872"), 0.94)
 for step_i in range(3):
  _box(parent, Vector3(0.0, 0.015 - step_i * 0.025, 4.05 + step_i * 0.32), Vector3(1.78, 0.04, 0.28), Color("#47423c"), 0.96)

 # Scenic Cairo rooftop props (outside walkable room/exits, zero collision impact)
 _instance_glb(parent, TANK_GLB, Vector3(-7.3, 0.0, -4.4), 0.3)
 _instance_glb(parent, POT_GLB, Vector3(4.1, 0.0, -1.6), 0.2)
 _instance_glb(parent, POT_GLB, Vector3(4.1, 0.0, 2.1), 1.4)
 _instance_glb(parent, POT_GLB, Vector3(-4.1, 0.0, 2.7), 2.5)
 _instance_glb(parent, POT_GLB, Vector3(1.85, 0.0, 4.1), 0.8)

 # Automatic cutaway concrete roof slab for home_room
 var roof_node := Node3D.new()
 roof_node.name = "RooftopRoomRoof"
 parent.add_child(roof_node)
 _box(roof_node, Vector3(0.0, 2.66, 0.0), Vector3(6.36, 0.18, 4.86), Color("#8c7e6c"), 0.94)
 _box(roof_node, Vector3(0.0, 2.82, -2.35), Vector3(6.40, 0.16, 0.18), Color("#a89882"), 0.93)
 _box(roof_node, Vector3(0.0, 2.82, 2.35), Vector3(6.40, 0.16, 0.18), Color("#a89882"), 0.93)
 _box(roof_node, Vector3(-3.11, 2.82, 0.0), Vector3(0.18, 0.16, 4.86), Color("#a89882"), 0.93)
 _box(roof_node, Vector3(3.11, 2.82, 0.0), Vector3(0.18, 0.16, 4.86), Color("#a89882"), 0.93)

 # Warm shadowless lights (room ceiling bulb + stairwell warm sconce) for dusk/night
 var room_light := OmniLight3D.new()
 room_light.position = Vector3(0.0, 2.3, -0.2)
 room_light.light_color = Color("#ffce82")
 room_light.light_energy = 0.0
 room_light.omni_range = 8.5
 room_light.omni_attenuation = 1.4
 room_light.shadow_enabled = false
 parent.add_child(room_light)

 var stair_light := OmniLight3D.new()
 stair_light.position = Vector3(1.4, 1.8, 3.8)
 stair_light.light_color = Color("#ffbf70")
 stair_light.light_energy = 0.0
 stair_light.omni_range = 7.0
 stair_light.omni_attenuation = 1.5
 stair_light.shadow_enabled = false
 parent.add_child(stair_light)

 return {"roof": roof_node, "lights": [room_light, stair_light]}

static func build_dynamic_rooftop(parent: Node3D, session: GameSession, geometry: LocationGeometry3D) -> void:
 # 1. Authoritative walls & pivoted home_door from GridPlacementRules.structure_solids
 var door_states: Dictionary = session.spaces.snapshot().get("door_states", {})
 var solids := GridPlacementRules.structure_solids(session.spaces.definitions().locations.rooftop, door_states)
 for solid in solids:
  var id := str(solid.get("id", ""))
  var b: Array = solid.rect
  var center := Vector2((float(b[0]) + float(b[2])) * 0.5, (float(b[1]) + float(b[3])) * 0.5)
  var sz := Vector2(absf(float(b[2]) - float(b[0])), absf(float(b[3]) - float(b[1])))
  if id == "home_door":
   var open_state := bool(door_states.get("home_door", true))
   var pivot := Node3D.new()
   pivot.position = GroundSpace3D.world(Vector2(center.x, float(b[1])), 0.0)
   pivot.rotation.y = deg_to_rad(-82.0) if open_state else 0.0
   parent.add_child(pivot)
   _instance_glb(pivot, DOOR_GLB, Vector3(0.0, 0.0, sz.y * 0.5), PI * 0.5, Vector3(sz.y, 1.0, 1.0))
   continue
  var full_height := id in ["home_back", "home_left"]
  var h := 2.6 if full_height else 0.42
  var col := Color("#cfc1a5") if full_height else Color("#b5a489")
  _box(parent, GroundSpace3D.world(center, h * 0.5), Vector3(maxf(sz.x, 0.14), h, maxf(sz.y, 0.14)), col, 0.92)
  # Warm terracotta lower wainscot band on full interior walls
  if full_height:
   _box(parent, GroundSpace3D.world(center, 0.44), Vector3(maxf(sz.x, 0.155), 0.88, maxf(sz.y, 0.155)), Color("#8f674b"), 0.92)

 # 2. Authoritative furniture & props from geometry.definition.data.props
 for rec in geometry.definition.data.props:
  _build_prop(parent, session, rec)

static func _build_prop(parent: Node3D, session: GameSession, record: Dictionary) -> void:
 var id := str(record.get("instance_id", record.get("id", "")))
 var g: Array = record.get("ground", [0.0, 0.0])
 var h := float(record.get("height_offset", 0.0))
 var rot_deg := float(record.get("rotation", 0.0))
 var pos := GroundSpace3D.world(Vector2(float(g[0]), float(g[1])), h)
 var def_id := ""
 if not id.is_empty() and session.items.get_item(StringName(id)) != null:
  def_id = str(session.items.get_item(StringName(id)).definition_id)
 var kind := str(record.get("kind", ""))

 if id == "bed" or def_id == "bed":
  _instance_glb(parent, BED_GLB, pos, deg_to_rad(-rot_deg))
 elif id == "desk" or def_id == "desk":
  _instance_glb(parent, DESK_GLB, pos, deg_to_rad(-rot_deg))
 elif kind == "fan" or def_id == "fan" or id.begins_with("fan"):
  _instance_glb(parent, FAN_GLB, pos, deg_to_rad(-rot_deg))
 elif def_id == "chair" or id.begins_with("home_chair") or id.begins_with("chair"):
  _instance_glb(parent, CHAIR_GLB, pos, deg_to_rad(-rot_deg))
 elif def_id == "table" or id.begins_with("table"):
  _instance_glb(parent, TABLE_GLB, pos, deg_to_rad(-rot_deg))
 elif def_id == "fridge" or id.begins_with("fridge"):
  _instance_glb(parent, FRIDGE_GLB, pos, deg_to_rad(-rot_deg))
 elif not id.is_empty():
  var s: Array = record.get("size", [0.5, 0.5, 0.6])
  _box(parent, pos + Vector3(0.0, float(s[2]) * 0.5, 0.0), Vector3(float(s[0]), float(s[2]), float(s[1])), Color("#8c6239"))

 for child in record.get("children", []):
  _build_prop(parent, session, child)
