class_name CairoSurfaceCatalog3D
extends RefCounted
## Mini Sims 4 Surface Customization Catalog & State Store for Kiosk on the Nile.
## Provides:
## - 8 authentic early-2000s Cairo wall paints & ceramic wall finishes.
## - 6 crisp procedural/textured floor patterns (Baladi, Checkerboard Ceramic, Diamond Ceramic,
##   Mosaic Terrazzo, Wood Parquet, Raw Concrete) cached as nearest-filtered ImageTextures.
## - Per-wall (حائط حائط) AND per-room (غرفة كاملة) wall painting, plus per-room floor pattern swapping.
## - Optional JSON-safe snapshot serialization (to_dict / from_dict) for save integration.

const BALADI_TILE_TEX = preload("res://assets/three_d/textures/baladi_tile_white.png")
const CONCRETE_TEX = preload("res://assets/three_d/textures/rooftop_concrete_cement.png")
const PLASTER_INT_TEX = preload("res://assets/three_d/textures/cairo_plaster_interior.png")

const WALL_STYLES := {
	&"cream_limestone": {"label_ar": "كريمي جيري", "label_en": "Cream Limestone", "color": Color("#ead6c2"), "roughness": 0.93, "tiled": false},
	&"pistachio_mint":  {"label_ar": "فسدقي هادي", "label_en": "Pistachio Mint",  "color": Color("#d4dfd0"), "roughness": 0.93, "tiled": false},
	&"warm_apricot":    {"label_ar": "مشمشي دافي", "label_en": "Warm Apricot",    "color": Color("#e5c4a6"), "roughness": 0.93, "tiled": false},
	&"nile_blue":       {"label_ar": "لبني نيلي",  "label_en": "Dusty Nile Blue", "color": Color("#c8dbe4"), "roughness": 0.92, "tiled": false},
	&"aged_ochre":      {"label_ar": "بيج رملي",   "label_en": "Aged Ochre",      "color": Color("#dfd0b4"), "roughness": 0.94, "tiled": false},
	&"soft_lavender":   {"label_ar": "لافندر هادي","label_en": "Soft Lavender",   "color": Color("#dcd4e2"), "roughness": 0.92, "tiled": false},
	&"terracotta_wall": {"label_ar": "طوبي دافي",  "label_en": "Terracotta",      "color": Color("#c9886b"), "roughness": 0.91, "tiled": false},
	&"ceramic_white":   {"label_ar": "سيراميك حائط","label_en": "Wall Ceramic",   "color": Color("#dce7e8"), "roughness": 0.45, "tiled": true},
}

const FLOOR_STYLES := {
	&"baladi_white":    {"label_ar": "بلاط بلدي",     "label_en": "Baladi Tile",      "color": Color("#ede8de"), "roughness": 0.88, "uv_scale": 1.0},
	&"ceramic_checker": {"label_ar": "سيراميك شطرنج", "label_en": "Checker Ceramic",  "color": Color("#f4f0e8"), "roughness": 0.52, "uv_scale": 1.0},
	&"ceramic_diamond": {"label_ar": "سيراميك معيّن", "label_en": "Diamond Ceramic",  "color": Color("#f2ebe0"), "roughness": 0.56, "uv_scale": 1.0},
	&"mosaic_terrazzo": {"label_ar": "بلاط موزايكو",  "label_en": "Cairo Terrazzo",   "color": Color("#e8e2d6"), "roughness": 0.72, "uv_scale": 1.0},
	&"wood_parquet":    {"label_ar": "باركيه خشب",    "label_en": "Wood Parquet",     "color": Color("#d8b892"), "roughness": 0.66, "uv_scale": 1.0},
	&"concrete_screed": {"label_ar": "أسمنت خام",     "label_en": "Raw Concrete",     "color": Color("#d4cec2"), "roughness": 0.96, "uv_scale": 0.25},
}

static var _tex_cache: Dictionary = {}
static var _wall_tile_tex: Texture2D

var room_walls: Dictionary = {}       # room_id -> wall_style_id
var wall_overrides: Dictionary = {}   # wall_id -> wall_style_id (takes precedence over room_walls!)
var room_floors: Dictionary = {}      # room_id -> floor_style_id

func _init() -> void:
	# Sensible authentic Cairo defaults
	room_walls = {
		&"home_room": &"cream_limestone",
		&"rooftop_bath": &"ceramic_white",
		&"apt1_reception": &"pistachio_mint",
		&"apt1_bedroom": &"aged_ochre",
		&"apt1_wet": &"ceramic_white",
		&"apt2_reception": &"cream_limestone",
		&"apt2_bedroom": &"nile_blue",
		&"apt2_wet": &"ceramic_white",
	}
	room_floors = {
		&"home_room": &"baladi_white",
		&"rooftop_bath": &"baladi_white",
		&"apt1_reception": &"baladi_white",
		&"apt1_bedroom": &"baladi_white",
		&"apt1_wet": &"mosaic_terrazzo",
		&"apt2_reception": &"baladi_white",
		&"apt2_bedroom": &"wood_parquet",
		&"apt2_wet": &"mosaic_terrazzo",
	}

func paint_wall(wall_id: StringName, style_id: StringName) -> void:
	if not WALL_STYLES.has(style_id):
		return
	wall_overrides[wall_id] = style_id

func paint_room(room_id: StringName, style_id: StringName, wall_ids_in_room: Array = []) -> void:
	if not WALL_STYLES.has(style_id):
		return
	room_walls[room_id] = style_id
	# Clear per-wall overrides in this room so whole-room paint applies uniformly!
	for wid in wall_ids_in_room:
		wall_overrides.erase(StringName(wid))

func set_room_floor(room_id: StringName, floor_id: StringName) -> void:
	if not FLOOR_STYLES.has(floor_id):
		return
	room_floors[room_id] = floor_id

func resolve_wall_style(wall_id: StringName, room_id: StringName) -> Dictionary:
	var sid: StringName = wall_overrides.get(wall_id, room_walls.get(room_id, &"cream_limestone"))
	return WALL_STYLES.get(sid, WALL_STYLES[&"cream_limestone"])

func resolve_wall_color(wall_id: StringName, room_id: StringName) -> Color:
	return resolve_wall_style(wall_id, room_id).color

func resolve_floor_id(room_id: StringName) -> StringName:
	return room_floors.get(room_id, &"baladi_white")

func to_dict() -> Dictionary:
	var rw := {}
	for k in room_walls.keys(): rw[str(k)] = str(room_walls[k])
	var wo := {}
	for k in wall_overrides.keys(): wo[str(k)] = str(wall_overrides[k])
	var rf := {}
	for k in room_floors.keys(): rf[str(k)] = str(room_floors[k])
	return {"room_walls": rw, "wall_overrides": wo, "room_floors": rf}

func from_dict(data: Dictionary) -> void:
	for k in data.get("room_walls", {}).keys():
		var sid := StringName(str(data.room_walls[k]))
		if WALL_STYLES.has(sid): room_walls[StringName(str(k))] = sid
	wall_overrides.clear()
	for k in data.get("wall_overrides", {}).keys():
		var sid := StringName(str(data.wall_overrides[k]))
		if WALL_STYLES.has(sid): wall_overrides[StringName(str(k))] = sid
	for k in data.get("room_floors", {}).keys():
		var fid := StringName(str(data.room_floors[k]))
		if FLOOR_STYLES.has(fid): room_floors[StringName(str(k))] = fid

static func make_floor_material(floor_id: StringName) -> StandardMaterial3D:
	var spec: Dictionary = FLOOR_STYLES.get(floor_id, FLOOR_STYLES[&"baladi_white"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = spec.color
	mat.roughness = float(spec.roughness)
	mat.albedo_texture = get_floor_texture(floor_id)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	var s := float(spec.uv_scale)
	mat.uv1_scale = Vector3(s, s, s)
	return mat

static func get_floor_texture(floor_id: StringName) -> Texture2D:
	if floor_id == &"baladi_white":
		return BALADI_TILE_TEX
	if floor_id == &"concrete_screed":
		return CONCRETE_TEX
	if _tex_cache.has(floor_id):
		return _tex_cache[floor_id]
	var tex := _generate_floor_texture(floor_id)
	_tex_cache[floor_id] = tex
	return tex

static func _generate_floor_texture(floor_id: StringName) -> Texture2D:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var grout := Color("#8c8478")

	if floor_id == &"ceramic_checker":
		# Classic Egyptian black/charcoal & cream checkerboard ceramic tiles (2x2 tiles per 1m)
		var c_light := Color("#efe9dc")
		var c_dark := Color("#464d52")
		for y in range(sz):
			for x in range(sz):
				var tx := (x * 2) / sz
				var ty := (y * 2) / sz
				var lx := x % (sz / 2)
				var ly := y % (sz / 2)
				if lx < 2 or ly < 2:
					img.set_pixel(x, y, grout)
				else:
					var base := c_light if ((tx + ty) % 2 == 0) else c_dark
					var speck := (((x * 17 + y * 31) % 13) - 6) * 0.004
					img.set_pixel(x, y, Color(clampf(base.r + speck, 0.0, 1.0), clampf(base.g + speck, 0.0, 1.0), clampf(base.b + speck, 0.0, 1.0), 1.0))

	elif floor_id == &"ceramic_diamond":
		# Classic Cairo beige ceramic with warm brown diagonal corner diamonds
		var c_body := Color("#ede2cf")
		var c_acc := Color("#8f5c3e")
		var half := sz / 2
		for y in range(sz):
			for x in range(sz):
				var lx := x % half
				var ly := y % half
				if lx < 2 or ly < 2:
					img.set_pixel(x, y, grout)
				else:
					var dx := mini(lx, half - lx)
					var dy := mini(ly, half - ly)
					if dx + dy < 15:
						img.set_pixel(x, y, c_acc)
					elif dx + dy < 17:
						img.set_pixel(x, y, grout)
					else:
						var speck := (((x * 13 + y * 29) % 11) - 5) * 0.004
						img.set_pixel(x, y, Color(c_body.r + speck, c_body.g + speck, c_body.b + speck, 1.0))

	elif floor_id == &"mosaic_terrazzo":
		# Egyptian baladi mosaic terrazzo (كسر رخام) with warm stone & teal chips
		var c_base := Color("#dcd6c8")
		var half := sz / 2
		for y in range(sz):
			for x in range(sz):
				var lx := x % half
				var ly := y % half
				if lx < 2 or ly < 2:
					img.set_pixel(x, y, Color("#968e82"))
				else:
					var h := ((x / 3) * 73856093) ^ ((y / 3) * 19349663)
					var m := absi(h) % 19
					var col := c_base
					if m == 0 or m == 1: col = Color("#a88b6a")
					elif m == 2: col = Color("#6c7a78")
					elif m == 3: col = Color("#f0ebe0")
					elif m == 4: col = Color("#887464")
					img.set_pixel(x, y, col)

	elif floor_id == &"wood_parquet":
		# Classic warm Egyptian hardwood parquet planks (باركيه مسمار)
		var c1 := Color("#b8824e")
		var c2 := Color("#a57242")
		var c3 := Color("#c48e58")
		var seam := Color("#6b4628")
		for y in range(sz):
			for x in range(sz):
				var row := y / 16
				var ly := y % 16
				var x_off := (row % 2) * 32
				var lx := (x + x_off) % 64
				if ly == 0 or lx == 0:
					img.set_pixel(x, y, seam)
				else:
					var plank_id := (row * 7 + ((x + x_off) / 64) * 3) % 3
					var base := c1 if plank_id == 0 else (c2 if plank_id == 1 else c3)
					var grain := sin(float(x) * 0.15 + float(row) * 2.1) * 0.025 + (((x * 11 + y * 5) % 9) - 4) * 0.005
					img.set_pixel(x, y, Color(clampf(base.r + grain, 0.0, 1.0), clampf(base.g + grain, 0.0, 1.0), clampf(base.b + grain, 0.0, 1.0), 1.0))

	return ImageTexture.create_from_image(img)


# --- Live 3D Scene Bindings (0 extra draw calls for per-wall & per-room repainting!) ---
var _wall_bindings: Array[Dictionary] = []   # {wall_id, room_id, mm: MultiMesh, idx: int}
var _floor_bindings: Dictionary = {}         # room_id -> Array[MeshInstance3D]
var _room_rects: Dictionary = {}             # room_id -> {floor_y: float, rect: Rect2, label_ar: String}
var _wall_segments: Dictionary = {}          # wall_id -> {room_id: StringName, floor_y: float, a: Vector2, b: Vector2, label_ar: String}

func register_wall_binding(wall_id: StringName, room_id: StringName, mm: MultiMesh, idx: int) -> void:
	_wall_bindings.append({"wall_id": wall_id, "room_id": room_id, "mm": mm, "idx": idx})

func register_wall_segment(wall_id: StringName, room_id: StringName, floor_y: float, a: Vector2, b: Vector2, label_ar: String) -> void:
	_wall_segments[wall_id] = {"room_id": room_id, "floor_y": floor_y, "a": a, "b": b, "label_ar": label_ar}

func register_floor_mesh(room_id: StringName, mesh_inst: MeshInstance3D, floor_y: float, rect: Rect2, label_ar: String) -> void:
	if not _floor_bindings.has(room_id):
		_floor_bindings[room_id] = []
	_floor_bindings[room_id].append(mesh_inst)
	_room_rects[room_id] = {"floor_y": floor_y, "rect": rect, "label_ar": label_ar}

func room_ids_for_floor(floor_y: float) -> Array[StringName]:
	var out: Array[StringName] = []
	for rid in _room_rects.keys():
		if absf(float(_room_rects[rid].floor_y) - floor_y) < 1.2:
			out.append(rid)
	return out

func wall_ids_for_floor(floor_y: float) -> Array[StringName]:
	var out: Array[StringName] = []
	for wid in _wall_segments.keys():
		if absf(float(_wall_segments[wid].floor_y) - floor_y) < 1.2:
			out.append(wid)
	return out

func room_label(room_id: StringName) -> String:
	return str(_room_rects.get(room_id, {}).get("label_ar", str(room_id)))

func wall_label(wall_id: StringName) -> String:
	return str(_wall_segments.get(wall_id, {}).get("label_ar", str(wall_id)))

func room_at_point(xz: Vector2, floor_y: float) -> StringName:
	for rid in _room_rects.keys():
		var rec: Dictionary = _room_rects[rid]
		if absf(float(rec.floor_y) - floor_y) < 1.2 and (rec.rect as Rect2).has_point(xz):
			return rid
	return &""

func wall_at_point(xz: Vector2, floor_y: float, max_dist: float = 0.85) -> StringName:
	var best_id := &""
	var best_d := max_dist
	for wid in _wall_segments.keys():
		var seg: Dictionary = _wall_segments[wid]
		if absf(float(seg.floor_y) - floor_y) >= 1.2:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(xz, seg.a, seg.b)
		var d := xz.distance_to(closest)
		if d < best_d:
			best_d = d
			best_id = wid
	return best_id

func apply_wall_paint(wall_id: StringName, style_id: StringName) -> void:
	paint_wall(wall_id, style_id)
	apply_all_walls()

func apply_room_paint(room_id: StringName, style_id: StringName) -> void:
	var wids: Array = []
	for wid in _wall_segments.keys():
		if _wall_segments[wid].room_id == room_id:
			wids.append(wid)
	paint_room(room_id, style_id, wids)
	apply_all_walls()

func apply_room_floor(room_id: StringName, floor_id: StringName) -> void:
	set_room_floor(room_id, floor_id)
	if not _floor_bindings.has(room_id):
		return
	var mat := make_floor_material(floor_id)
	for mi in _floor_bindings[room_id]:
		if is_instance_valid(mi):
			mi.material_override = mat

func apply_all_walls() -> void:
	for b in _wall_bindings:
		var mm: MultiMesh = b.mm
		if is_instance_valid(mm):
			var col := resolve_wall_color(b.wall_id, b.room_id)
			mm.set_instance_color(int(b.idx), col)

func apply_all_floors() -> void:
	for rid in _floor_bindings.keys():
		apply_room_floor(rid, resolve_floor_id(rid))
