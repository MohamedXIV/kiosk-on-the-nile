extends RefCounted
## Cozy early-2000s Cairo rooftop home (أوضة السطح — البيت) 3D presentation.
## Grounded atop a 4-story Cairo apartment building surrounded by neighboring Cairo city blocks.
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
const ASPHALT_TEX = preload("res://assets/three_d/textures/asphalt_road.png")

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

static func _add_batched_boxes(parent: Node3D, boxes: Array, mat: StandardMaterial3D, cast_shadows: bool = false) -> MultiMeshInstance3D:
 if boxes.is_empty(): return null
 var mm := MultiMesh.new()
 mm.transform_format = MultiMesh.TRANSFORM_3D
 mm.use_colors = true
 var mesh := BoxMesh.new()
 mesh.size = Vector3.ONE
 mesh.material = mat
 mm.mesh = mesh
 mm.instance_count = boxes.size()
 for i in range(boxes.size()):
  var item: Dictionary = boxes[i]
  var basis := Basis.from_scale(item.size)
  mm.set_instance_transform(i, Transform3D(basis, item.pos))
  mm.set_instance_color(i, item.color)
 var inst := MultiMeshInstance3D.new()
 inst.multimesh = mm
 if not cast_shadows:
  inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(inst)
 return inst

static func _instance_glb(parent: Node3D, scene: PackedScene, pos: Vector3, rot_y: float = 0.0, scale_v: Vector3 = Vector3.ONE) -> Node3D:
 var inst: Node3D = scene.instantiate()
 inst.position = pos
 inst.rotation.y = rot_y
 inst.scale = scale_v
 parent.add_child(inst)
 return inst

static func build_static_terrace(parent: Node3D, _loc_data: Dictionary) -> Dictionary:
 # 1. Grounded Cairo Street & Surrounding Neighborhood Blocks (no floating terrace!)
 _box(parent, Vector3(0.0, -12.4, 0.0), Vector3(72.0, 0.5, 72.0), Color("#3b3e42"), 0.98, ASPHALT_TEX, Vector3(0.18, 0.18, 0.18))

 # Our own 4-story Cairo apartment building extending downward beneath the rooftop terrace (y = -12.2 to -0.18)
 _box(parent, Vector3(0.0, -6.2, 0.0), Vector3(18.2, 12.0, 12.2), Color("#9e8b74"), 0.95)
 # Horizontal floor-slab cornice ledges every 3.0m along the building exterior
 for floor_y in [-3.0, -6.0, -9.0]:
  _box(parent, Vector3(0.0, floor_y, 0.0), Vector3(18.55, 0.22, 12.55), Color("#b9a892"), 0.94)

 # Batched shuttered windows & balconies (dark wood/shish) + warm glowing night windows
 var shutter_boxes: Array = []
 var lit_boxes: Array = []

 # Windows on our own building's camera-facing +Z (front) and +X (right) facades
 for fy_idx in range(3):
  var wy := -1.75 - fy_idx * 3.0
  # Front facade (+Z = 6.14)
  for wx in [-6.8, -3.4, 0.0, 3.4, 6.8]:
   shutter_boxes.append({"pos": Vector3(wx, wy, 6.14), "size": Vector3(1.15, 1.45, 0.12), "color": Color("#2d4741")})
   if (int(abs(wx)) + fy_idx) % 2 == 0:
    lit_boxes.append({"pos": Vector3(wx, wy, 6.19), "size": Vector3(0.76, 1.05, 0.06), "color": Color("#ffcf7a")})
   # Small Cairo concrete balcony slab under alternating windows
   if wx in [-3.4, 3.4]:
    shutter_boxes.append({"pos": Vector3(wx, wy - 0.82, 6.45), "size": Vector3(1.75, 0.14, 0.65), "color": Color("#b4a38c")})
    shutter_boxes.append({"pos": Vector3(wx, wy - 0.42, 6.74), "size": Vector3(1.75, 0.68, 0.08), "color": Color("#2b3336")})
  # Right facade (+X = 9.14)
  for wz in [-3.8, 0.0, 3.8]:
   shutter_boxes.append({"pos": Vector3(9.14, wy, wz), "size": Vector3(0.12, 1.45, 1.15), "color": Color("#4f3928")})
   if (int(abs(wz)) + fy_idx) % 2 == 1:
    lit_boxes.append({"pos": Vector3(9.19, wy, wz), "size": Vector3(0.06, 1.05, 0.76), "color": Color("#ffd68a")})

 # Surrounding Cairo neighborhood apartment blocks encircling all 4 sides across narrow streets
 var city_blocks := [
  # Back-left & back-right (behind the rooftop, taller & varied Cairo skyline)
  {"pos": Vector3(-13.5, -5.0, -14.5), "size": Vector3(11.0, 14.4, 9.0), "color": Color("#a88e74"), "parapet": true},
  {"pos": Vector3(0.5, -5.8, -15.5),   "size": Vector3(13.0, 12.8, 9.5), "color": Color("#8f7c6b"), "parapet": true},
  {"pos": Vector3(14.5, -4.6, -13.5),  "size": Vector3(11.0, 15.2, 10.0), "color": Color("#9c7b67"), "parapet": true},
  # Left alley neighbor (slightly lower so sunlight hits our terrace cleanly)
  {"pos": Vector3(-17.8, -6.6, -1.5),  "size": Vector3(10.5, 11.2, 13.0), "color": Color("#948371"), "parapet": true},
  {"pos": Vector3(-17.2, -7.2, 12.0),  "size": Vector3(11.0, 10.0, 9.5),  "color": Color("#847568"), "parapet": true},
  # Right & front across the street (lower rooftops so camera never gets occluded!)
  {"pos": Vector3(18.2, -7.4, 1.5),    "size": Vector3(10.5, 9.6, 12.5),  "color": Color("#a18c76"), "parapet": true},
  {"pos": Vector3(15.5, -7.8, 15.0),   "size": Vector3(12.0, 8.8, 9.5),   "color": Color("#8a7766"), "parapet": true},
  {"pos": Vector3(-1.5, -7.9, 15.8),   "size": Vector3(14.5, 8.6, 9.2),   "color": Color("#99846e"), "parapet": true},
 ]
 var city_wall_boxes: Array = []
 for b_idx in range(city_blocks.size()):
  var blk: Dictionary = city_blocks[b_idx]
  var bp: Vector3 = blk.pos
  var bs: Vector3 = blk.size
  var bc: Color = blk.color
  city_wall_boxes.append({"pos": bp, "size": bs, "color": bc})
  var top_y := bp.y + bs.y * 0.5
  # Rooftop parapet rim & recessed concrete roof on neighboring buildings
  if blk.parapet:
   city_wall_boxes.append({"pos": Vector3(bp.x, top_y + 0.35, bp.z - bs.z * 0.48), "size": Vector3(bs.x, 0.7, 0.25), "color": bc.lightened(0.08)})
   city_wall_boxes.append({"pos": Vector3(bp.x, top_y + 0.35, bp.z + bs.z * 0.48), "size": Vector3(bs.x, 0.7, 0.25), "color": bc.lightened(0.08)})
   city_wall_boxes.append({"pos": Vector3(bp.x - bs.x * 0.48, top_y + 0.35, bp.z), "size": Vector3(0.25, 0.7, bs.z), "color": bc.lightened(0.08)})
   city_wall_boxes.append({"pos": Vector3(bp.x + bs.x * 0.48, top_y + 0.35, bp.z), "size": Vector3(0.25, 0.7, bs.z), "color": bc.lightened(0.08)})
   # Occasional blue water tank silhouette on neighboring Cairo rooftops
   if b_idx % 2 == 0:
    shutter_boxes.append({"pos": Vector3(bp.x - bs.x * 0.22, top_y + 0.75, bp.z - bs.z * 0.15), "size": Vector3(0.95, 1.2, 0.95), "color": Color("#346485")})
  # Shuttered + lit windows on camera-facing +Z and +X walls of each neighbor
  var floors := maxi(2, int(bs.y / 3.0) - 1)
  for fl in range(floors):
   var wy := top_y - 1.65 - fl * 2.9
   for col_i in range(-1, 2):
    var wx := bp.x + col_i * (bs.x * 0.28)
    shutter_boxes.append({"pos": Vector3(wx, wy, bp.z + bs.z * 0.5 + 0.04), "size": Vector3(1.05, 1.35, 0.10), "color": Color("#2d3c3a")})
    if (b_idx + fl + col_i) % 3 == 0:
     lit_boxes.append({"pos": Vector3(wx, wy, bp.z + bs.z * 0.5 + 0.08), "size": Vector3(0.72, 0.95, 0.06), "color": Color("#ffcb70")})
   for row_i in range(-1, 2):
    var wz := bp.z + row_i * (bs.z * 0.28)
    shutter_boxes.append({"pos": Vector3(bp.x + bs.x * 0.5 + 0.04, wy, wz), "size": Vector3(0.10, 1.35, 1.05), "color": Color("#3b3029")})
    if (b_idx + fl + row_i) % 3 == 1:
     lit_boxes.append({"pos": Vector3(bp.x + bs.x * 0.5 + 0.08, wy, wz), "size": Vector3(0.06, 0.95, 0.72), "color": Color("#ffd580")})

 var city_mat := StandardMaterial3D.new()
 city_mat.vertex_color_use_as_albedo = true
 city_mat.roughness = 0.96
 _add_batched_boxes(parent, city_wall_boxes, city_mat, false)

 var shutter_mat := StandardMaterial3D.new()
 shutter_mat.vertex_color_use_as_albedo = true
 shutter_mat.roughness = 0.92
 _add_batched_boxes(parent, shutter_boxes, shutter_mat, false)

 var city_lit_mat := StandardMaterial3D.new()
 city_lit_mat.vertex_color_use_as_albedo = false
 city_lit_mat.albedo_color = Color("#24333a")
 city_lit_mat.roughness = 0.6
 city_lit_mat.emission_enabled = true
 city_lit_mat.emission = Color("#ffbe5c")
 city_lit_mat.emission_energy_multiplier = 0.0
 _add_batched_boxes(parent, lit_boxes, city_lit_mat, false)

 # 2. Outer Cairo rooftop concrete/mosaic terrace (-9..9, -6..6)
 _box(parent, Vector3(0.0, -0.18, 0.0), Vector3(18.4, 0.36, 12.4), Color("#8c8376"), 0.95, PAVEMENT_TEX, Vector3(0.5, 0.5, 0.5))

 # Low Cairo brick/plaster parapet walls around terrace perimeter
 _box(parent, Vector3(0.0, 0.475, -6.1), Vector3(18.4, 0.95, 0.24), Color("#9d8a74"), 0.94)
 _box(parent, Vector3(0.0, 0.97, -6.1), Vector3(18.52, 0.06, 0.30), Color("#bfb29c"), 0.92)
 _box(parent, Vector3(-9.1, 0.475, 0.0), Vector3(0.24, 0.95, 12.4), Color("#94816c"), 0.94)
 _box(parent, Vector3(-9.1, 0.97, 0.0), Vector3(0.30, 0.06, 12.52), Color("#bfb29c"), 0.92)
 _box(parent, Vector3(0.0, 0.17, 6.1), Vector3(18.4, 0.34, 0.22), Color("#94816c"), 0.94)
 _box(parent, Vector3(9.1, 0.17, 0.0), Vector3(0.22, 0.34, 12.4), Color("#94816c"), 0.94)

 # 3. Cozy room wooden floorboards (-3..3, -2.25..2.25) + crimson Egyptian kilim rug
 _box(parent, Vector3(0.0, 0.012, 0.0), Vector3(6.0, 0.024, 4.5), Color("#917051"), 0.88, WOOD_TEX, Vector3(0.5, 0.5, 0.5))
 _box(parent, Vector3(0.0, 0.028, 0.25), Vector3(2.4, 0.012, 1.9), Color("#7c352b"), 0.96)
 _box(parent, Vector3(0.0, 0.032, 0.25), Vector3(2.05, 0.010, 1.55), Color("#a8653b"), 0.96)
 _box(parent, Vector3(0.0, 0.036, 0.25), Vector3(1.75, 0.010, 1.25), Color("#85392f"), 0.96)

 # 4. Stairwell landing down to the corniche at [0, 4.25]
 _box(parent, Vector3(0.0, 0.04, 4.25), Vector3(2.1, 0.08, 1.4), Color("#6f675c"), 0.94)
 _box(parent, Vector3(0.0, 0.06, 3.60), Vector3(2.1, 0.12, 0.16), Color("#b5a790"), 0.92)
 _box(parent, Vector3(-1.02, 0.38, 4.25), Vector3(0.14, 0.76, 1.4), Color("#9a8872"), 0.94)
 _box(parent, Vector3(1.02, 0.38, 4.25), Vector3(0.14, 0.76, 1.4), Color("#9a8872"), 0.94)
 for step_i in range(3):
  _box(parent, Vector3(0.0, 0.015 - step_i * 0.025, 4.05 + step_i * 0.32), Vector3(1.78, 0.04, 0.28), Color("#47423c"), 0.96)

 # 5. Scenic Cairo rooftop props (outside walkable room/exits, zero collision impact)
 _instance_glb(parent, TANK_GLB, Vector3(-7.3, 0.0, -4.4), 0.3)
 _instance_glb(parent, POT_GLB, Vector3(4.1, 0.0, -1.6), 0.2)
 _instance_glb(parent, POT_GLB, Vector3(4.1, 0.0, 2.1), 1.4)
 _instance_glb(parent, POT_GLB, Vector3(-4.1, 0.0, 2.7), 2.5)
 _instance_glb(parent, POT_GLB, Vector3(1.85, 0.0, 4.1), 0.8)

 # 6. Automatic cutaway concrete roof slab for home_room
 var roof_node := Node3D.new()
 roof_node.name = "RooftopRoomRoof"
 parent.add_child(roof_node)
 _box(roof_node, Vector3(0.0, 2.66, 0.0), Vector3(6.36, 0.18, 4.86), Color("#8c7e6c"), 0.94)
 _box(roof_node, Vector3(0.0, 2.82, -2.35), Vector3(6.40, 0.16, 0.18), Color("#a89882"), 0.93)
 _box(roof_node, Vector3(0.0, 2.82, 2.35), Vector3(6.40, 0.16, 0.18), Color("#a89882"), 0.93)
 _box(roof_node, Vector3(-3.11, 2.82, 0.0), Vector3(0.18, 0.16, 4.86), Color("#a89882"), 0.93)
 _box(roof_node, Vector3(3.11, 2.82, 0.0), Vector3(0.18, 0.16, 4.86), Color("#a89882"), 0.93)

 # 7. Warm indoor ceiling bulb + warm terracotta/kilim bounce fill (always on inside shaded room) + outdoor stairwell sconce
 var room_light := OmniLight3D.new()
 room_light.name = "RooftopRoomBulb"
 room_light.position = Vector3(0.0, 2.32, -0.15)
 room_light.light_color = Color("#ffcf84")
 room_light.light_energy = 1.05
 room_light.omni_range = 6.2
 room_light.omni_attenuation = 1.35
 room_light.shadow_enabled = false
 parent.add_child(room_light)

 var room_bounce := OmniLight3D.new()
 room_bounce.name = "RooftopRoomBounceGI"
 room_bounce.position = Vector3(0.0, 0.72, 0.15)
 room_bounce.light_color = Color("#ffaa64")
 room_bounce.light_energy = 0.48
 room_bounce.omni_range = 4.6
 room_bounce.omni_attenuation = 1.65
 room_bounce.shadow_enabled = false
 parent.add_child(room_bounce)

 var stair_light := OmniLight3D.new()
 stair_light.name = "RooftopStairSconce"
 stair_light.position = Vector3(1.4, 1.8, 3.8)
 stair_light.light_color = Color("#ffbf70")
 stair_light.light_energy = 0.0
 stair_light.omni_range = 7.0
 stair_light.omni_attenuation = 1.5
 stair_light.shadow_enabled = false
 parent.add_child(stair_light)

 return {
  "roof": roof_node,
  "lights": [room_light, stair_light],
  "indoor_lights": [room_light, room_bounce],
  "outdoor_lights": [stair_light],
  "city_lit_mat": city_lit_mat,
 }

static func build_dynamic_rooftop(parent: Node3D, session: GameSession, geometry: LocationGeometry3D) -> void:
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
  if id == "home_back":
   # Back wall with real open Cairo wooden-shuttered window centered at x=0.20 (sill 0.94..2.06)
   _build_windowed_wall_x(parent, float(b[0]), float(b[2]), center.y, maxf(sz.y, 0.14), h, col, 0.20, 1.32, 0.94, 2.06)
  elif id == "home_left":
   # Left wall with real open Cairo wooden-shuttered window centered at z=0.55 (sill 0.96..2.04)
   _build_windowed_wall_z(parent, float(b[1]), float(b[3]), center.x, maxf(sz.x, 0.14), h, col, 0.55, 1.12, 0.96, 2.04)
  else:
   _box(parent, GroundSpace3D.world(center, h * 0.5), Vector3(maxf(sz.x, 0.14), h, maxf(sz.y, 0.14)), col, 0.92)
   # Shadow-only upper wall enclosure so cutaway walls stay invisible to camera while blocking sun cleanly!
   var upper_h := 2.6 - h
   var sh_wall := _box(parent, GroundSpace3D.world(center, h + upper_h * 0.5), Vector3(maxf(sz.x, 0.14), upper_h, maxf(sz.y, 0.14)), col, 0.92)
   sh_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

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
  var fan_root := _instance_glb(parent, FAN_GLB, pos, deg_to_rad(-rot_deg))
  var blades := Node3D.new()
  blades.name = "FanBlades"
  blades.position = Vector3(0.0, 0.95, 0.085)
  fan_root.add_child(blades)
  _box(blades, Vector3.ZERO, Vector3(0.28, 0.055, 0.015), Color("#2c635f"), 0.7)
  _box(blades, Vector3.ZERO, Vector3(0.055, 0.28, 0.015), Color("#2c635f"), 0.7)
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

static func _build_windowed_wall_x(parent: Node3D, x0: float, x1: float, z: float, thick: float, h: float, col: Color, wx: float, ww: float, wy0: float, wy1: float) -> void:
 var a0 := wx - ww * 0.5
 var a1 := wx + ww * 0.5
 var wain_col := Color("#8f674b")
 # Left & right full wall piers + wainscoting
 if a0 > x0:
  var lw := a0 - x0
  _box(parent, Vector3(x0 + lw * 0.5, h * 0.5, z), Vector3(lw, h, thick), col, 0.92)
  _box(parent, Vector3(x0 + lw * 0.5, 0.44, z), Vector3(lw, 0.88, thick + 0.015), wain_col, 0.92)
 if x1 > a1:
  var rw := x1 - a1
  _box(parent, Vector3(a1 + rw * 0.5, h * 0.5, z), Vector3(rw, h, thick), col, 0.92)
  _box(parent, Vector3(a1 + rw * 0.5, 0.44, z), Vector3(rw, 0.88, thick + 0.015), wain_col, 0.92)
 # Wall below sill & above lintel
 _box(parent, Vector3(wx, wy0 * 0.5, z), Vector3(ww, wy0, thick), col, 0.92)
 _box(parent, Vector3(wx, 0.44, z), Vector3(ww, 0.88, thick + 0.015), wain_col, 0.92)
 var top_h := h - wy1
 _box(parent, Vector3(wx, wy1 + top_h * 0.5, z), Vector3(ww, top_h, thick), col, 0.92)
 # Limestone sill + wooden Cairo window frame & center mullion
 var frame_col := Color("#5c3f28")
 var shutter_col := Color("#2f5a52")
 _box(parent, Vector3(wx, wy0 + 0.02, z + 0.03), Vector3(ww + 0.14, 0.06, thick + 0.14), Color("#c2b39c"), 0.90)
 _box(parent, Vector3(wx, wy1 - 0.03, z), Vector3(ww + 0.08, 0.06, thick + 0.05), frame_col, 0.86)
 _box(parent, Vector3(a0 + 0.03, (wy0 + wy1) * 0.5, z), Vector3(0.06, wy1 - wy0, thick + 0.05), frame_col, 0.86)
 _box(parent, Vector3(a1 - 0.03, (wy0 + wy1) * 0.5, z), Vector3(0.06, wy1 - wy0, thick + 0.05), frame_col, 0.86)
 _box(parent, Vector3(wx, (wy0 + wy1) * 0.5, z), Vector3(0.04, wy1 - wy0 - 0.08, 0.05), frame_col, 0.86)
 _box(parent, Vector3(wx, wy0 + (wy1 - wy0) * 0.52, z), Vector3(ww - 0.08, 0.035, 0.04), frame_col, 0.86)
 # Open green Cairo wooden shutters swung outward on both sides
 for side in [-1.0, 1.0]:
  var sh := _box(parent, Vector3(wx + side * (ww * 0.5 + 0.19), (wy0 + wy1) * 0.5, z - 0.14), Vector3(0.36, wy1 - wy0 - 0.06, 0.045), shutter_col, 0.88)
  sh.rotation.y = deg_to_rad(side * 28.0)

static func _build_windowed_wall_z(parent: Node3D, z0: float, z1: float, x: float, thick: float, h: float, col: Color, wz: float, ww: float, wy0: float, wy1: float) -> void:
 var a0 := wz - ww * 0.5
 var a1 := wz + ww * 0.5
 var wain_col := Color("#8f674b")
 if a0 > z0:
  var lw := a0 - z0
  _box(parent, Vector3(x, h * 0.5, z0 + lw * 0.5), Vector3(thick, h, lw), col, 0.92)
  _box(parent, Vector3(x, 0.44, z0 + lw * 0.5), Vector3(thick + 0.015, 0.88, lw), wain_col, 0.92)
 if z1 > a1:
  var rw := z1 - a1
  _box(parent, Vector3(x, h * 0.5, a1 + rw * 0.5), Vector3(thick, h, rw), col, 0.92)
  _box(parent, Vector3(x, 0.44, a1 + rw * 0.5), Vector3(thick + 0.015, 0.88, rw), wain_col, 0.92)
 _box(parent, Vector3(x, wy0 * 0.5, wz), Vector3(thick, wy0, ww), col, 0.92)
 _box(parent, Vector3(x, 0.44, wz), Vector3(thick + 0.015, 0.88, ww), wain_col, 0.92)
 var top_h := h - wy1
 _box(parent, Vector3(x, wy1 + top_h * 0.5, wz), Vector3(thick, top_h, ww), col, 0.92)
 var frame_col := Color("#5c3f28")
 var shutter_col := Color("#2f5a52")
 _box(parent, Vector3(x + 0.03, wy0 + 0.02, wz), Vector3(thick + 0.14, 0.06, ww + 0.14), Color("#c2b39c"), 0.90)
 _box(parent, Vector3(x, wy1 - 0.03, wz), Vector3(thick + 0.05, 0.06, ww + 0.08), frame_col, 0.86)
 _box(parent, Vector3(x, (wy0 + wy1) * 0.5, a0 + 0.03), Vector3(thick + 0.05, wy1 - wy0, 0.06), frame_col, 0.86)
 _box(parent, Vector3(x, (wy0 + wy1) * 0.5, a1 - 0.03), Vector3(thick + 0.05, wy1 - wy0, 0.06), frame_col, 0.86)
 _box(parent, Vector3(x, (wy0 + wy1) * 0.5, wz), Vector3(0.05, wy1 - wy0 - 0.08, 0.04), frame_col, 0.86)
 _box(parent, Vector3(x, wy0 + (wy1 - wy0) * 0.52, wz), Vector3(0.04, 0.035, ww - 0.08), frame_col, 0.86)
 for side in [-1.0, 1.0]:
  var sh := _box(parent, Vector3(x - 0.14, (wy0 + wy1) * 0.5, wz + side * (ww * 0.5 + 0.17)), Vector3(0.045, wy1 - wy0 - 0.06, 0.32), shutter_col, 0.88)
  sh.rotation.y = deg_to_rad(-side * 28.0)
