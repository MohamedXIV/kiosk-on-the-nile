class_name CairoSurfaceCatalog3D
extends RefCounted
## Mini Sims 4 Surface Customization Catalog, Purchase-Gated Unlocks & Build-Mode Inventory.
## Provides:
## - 8 authentic early-2000s Cairo wall paints + 5 classic wallpapers (Damask, Vintage Stripes,
##   Floral Rose, Nile Arabesque, Decorative Brick) via flush WallpaperOverlay quads.
## - 8 crisp procedural/textured floor patterns (Baladi, Checkerboard, Diamond, Andalusi,
##   Terrazzo, Parquet, Herringbone, Concrete).
## - Purchase-gated Build-Mode Household Inventory (separate from personal bag):
##   * Furniture pieces have exact owned counts (buy 3 -> place only 3; pack back -> +1 in build inventory).
##   * Wallpapers/paints & floor styles start locked behind EGP purchase (except starter plaster & baladi tile).
## - Per-wall (حائط حائط) AND per-room (غرفة كاملة) customization + apartment ownership lock.

const BALADI_TILE_TEX = preload("res://assets/three_d/textures/baladi_tile_white.png")
const CONCRETE_TEX = preload("res://assets/three_d/textures/rooftop_concrete_cement.png")
const PLASTER_INT_TEX = preload("res://assets/three_d/textures/cairo_plaster_interior.png")

const WALL_STYLES := {
	&"cream_limestone":    {"label_ar": "كريمي جيري",   "color": Color("#ead6c2"), "roughness": 0.93, "pattern": false, "price_minor": 0},
	&"pistachio_mint":     {"label_ar": "فسدقي هادي",   "color": Color("#d4dfd0"), "roughness": 0.93, "pattern": false, "price_minor": 2500},
	&"warm_apricot":       {"label_ar": "مشمشي دافي",   "color": Color("#e5c4a6"), "roughness": 0.93, "pattern": false, "price_minor": 2500},
	&"nile_blue":          {"label_ar": "لبني نيلي",    "color": Color("#c8dbe4"), "roughness": 0.92, "pattern": false, "price_minor": 2500},
	&"aged_ochre":         {"label_ar": "بيج رملي",     "color": Color("#dfd0b4"), "roughness": 0.94, "pattern": false, "price_minor": 2500},
	&"soft_lavender":      {"label_ar": "لافندر هادي",  "color": Color("#dcd4e2"), "roughness": 0.92, "pattern": false, "price_minor": 3000},
	&"terracotta_wall":    {"label_ar": "طوبي دافي",    "color": Color("#c9886b"), "roughness": 0.91, "pattern": false, "price_minor": 3000},
	&"ceramic_white":      {"label_ar": "سيراميك حائط", "color": Color("#dce7e8"), "roughness": 0.45, "pattern": true,  "price_minor": 4500},
	&"wp_damask_gold":     {"label_ar": "ورق داماسك",   "color": Color("#eadab8"), "roughness": 0.85, "pattern": true,  "price_minor": 5500},
	&"wp_vintage_stripes": {"label_ar": "ورق مقلّم",    "color": Color("#e3d8c3"), "roughness": 0.88, "pattern": true,  "price_minor": 4500},
	&"wp_floral_rose":     {"label_ar": "ورق ورد",      "color": Color("#ebd8d2"), "roughness": 0.88, "pattern": true,  "price_minor": 5000},
	&"wp_arabesque_blue":  {"label_ar": "أرابيسك نيلي", "color": Color("#cfe0e5"), "roughness": 0.84, "pattern": true,  "price_minor": 6000},
	&"wp_brick_warm":      {"label_ar": "طوب ديكور",    "color": Color("#c87f62"), "roughness": 0.94, "pattern": true,  "price_minor": 5500},
}

const FLOOR_STYLES := {
	&"baladi_white":      {"label_ar": "بلاط بلدي",       "color": Color("#ede8de"), "roughness": 0.88, "uv_scale": 1.0,  "price_minor": 0},
	&"ceramic_checker":   {"label_ar": "سيراميك شطرنج",   "color": Color("#f4f0e8"), "roughness": 0.52, "uv_scale": 1.0,  "price_minor": 4500},
	&"ceramic_diamond":   {"label_ar": "سيراميك معيّن",   "color": Color("#f2ebe0"), "roughness": 0.56, "uv_scale": 1.0,  "price_minor": 5000},
	&"floor_andalusi":    {"label_ar": "سيراميك أندلسي",  "color": Color("#f0ece2"), "roughness": 0.54, "uv_scale": 0.9,  "price_minor": 6500},
	&"mosaic_terrazzo":   {"label_ar": "بلاط موزايكو",    "color": Color("#e8e2d6"), "roughness": 0.72, "uv_scale": 1.0,  "price_minor": 3500},
	&"wood_parquet":      {"label_ar": "باركيه خشب",      "color": Color("#d8b892"), "roughness": 0.66, "uv_scale": 1.0,  "price_minor": 7000},
	&"floor_herringbone": {"label_ar": "باركيه سمكة",     "color": Color("#d6b286"), "roughness": 0.64, "uv_scale": 1.0,  "price_minor": 8000},
	&"concrete_screed":   {"label_ar": "أسمنت خام",       "color": Color("#d4cec2"), "roughness": 0.96, "uv_scale": 0.25, "price_minor": 1500},
}

static var _tex_cache: Dictionary = {}
static var _wall_tex_cache: Dictionary = {}
static var _wall_mat_cache: Dictionary = {}

var room_walls: Dictionary = {}       # room_id -> wall_style_id
var wall_overrides: Dictionary = {}   # wall_id -> wall_style_id (takes precedence over room_walls)
var room_floors: Dictionary = {}      # room_id -> floor_style_id
var owned_apartments: Dictionary = {&"apt1": true, &"apt2": false}

# Sims 4 Build-Mode Household Inventory (separate from player pocket/bag!)
# Furniture counts: catalog_id -> int (starts empty at 0; must be bought from market/shop first!)
var build_inventory: Dictionary = {}
# Unlocked wall & floor finishes (only starter cream_limestone & baladi_white unlocked by default!)
var unlocked_walls: Dictionary = {&"cream_limestone": true}
var unlocked_floors: Dictionary = {&"baladi_white": true}

func _init() -> void:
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

# --- Build-Mode Household Inventory & Purchase Unlock API ---
func get_furniture_count(catalog_id: StringName) -> int:
	return maxi(0, int(build_inventory.get(catalog_id, 0)))

func add_furniture_to_inventory(catalog_id: StringName, count: int = 1) -> int:
	var next_v := get_furniture_count(catalog_id) + maxi(0, count)
	build_inventory[catalog_id] = next_v
	return next_v

func consume_furniture_from_inventory(catalog_id: StringName) -> bool:
	var cur := get_furniture_count(catalog_id)
	if cur <= 0:
		return false
	build_inventory[catalog_id] = cur - 1
	return true

func is_wall_unlocked(style_id: StringName) -> bool:
	if not WALL_STYLES.has(style_id):
		return false
	if int(WALL_STYLES[style_id].get("price_minor", 0)) <= 0:
		return true
	return bool(unlocked_walls.get(style_id, false))

func unlock_wall_style(style_id: StringName) -> void:
	if WALL_STYLES.has(style_id):
		unlocked_walls[style_id] = true

func is_floor_unlocked(floor_id: StringName) -> bool:
	if not FLOOR_STYLES.has(floor_id):
		return false
	if int(FLOOR_STYLES[floor_id].get("price_minor", 0)) <= 0:
		return true
	return bool(unlocked_floors.get(floor_id, false))

func unlock_floor_style(floor_id: StringName) -> void:
	if FLOOR_STYLES.has(floor_id):
		unlocked_floors[floor_id] = true

func set_apartment_owned(apt_id: StringName, owned: bool) -> void:
	owned_apartments[apt_id] = owned

func is_apartment_owned(apt_id: StringName) -> bool:
	return bool(owned_apartments.get(apt_id, true))

func is_room_editable(room_id: StringName) -> bool:
	var s := str(room_id)
	if s.begins_with("apt1_"):
		return is_apartment_owned(&"apt1")
	if s.begins_with("apt2_"):
		return is_apartment_owned(&"apt2")
	return true

func is_point_editable(xz: Vector2, floor_y: float) -> bool:
	if floor_y > -1.0:
		return true
	if xz.x < -1.15:
		return is_apartment_owned(&"apt1")
	if xz.x > 1.15:
		return is_apartment_owned(&"apt2")
	return true

func paint_wall(wall_id: StringName, style_id: StringName) -> void:
	if not WALL_STYLES.has(style_id):
		return
	wall_overrides[wall_id] = style_id

func paint_room(room_id: StringName, style_id: StringName, wall_ids_in_room: Array = []) -> void:
	if not WALL_STYLES.has(style_id):
		return
	room_walls[room_id] = style_id
	for wid in wall_ids_in_room:
		wall_overrides.erase(StringName(wid))

func set_room_floor(room_id: StringName, floor_id: StringName) -> void:
	if not FLOOR_STYLES.has(floor_id):
		return
	room_floors[room_id] = floor_id

func resolve_wall_style_id(wall_id: StringName, room_id: StringName) -> StringName:
	return wall_overrides.get(wall_id, room_walls.get(room_id, &"cream_limestone"))

func resolve_wall_style(wall_id: StringName, room_id: StringName) -> Dictionary:
	var sid := resolve_wall_style_id(wall_id, room_id)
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
	var oa := {}
	for k in owned_apartments.keys(): oa[str(k)] = bool(owned_apartments[k])
	var bi := {}
	for k in build_inventory.keys(): bi[str(k)] = int(build_inventory[k])
	var uw: Array = []
	for k in unlocked_walls.keys():
		if bool(unlocked_walls[k]): uw.append(str(k))
	var uf: Array = []
	for k in unlocked_floors.keys():
		if bool(unlocked_floors[k]): uf.append(str(k))
	return {
		"room_walls": rw, "wall_overrides": wo, "room_floors": rf,
		"owned_apartments": oa, "build_inventory": bi,
		"unlocked_walls": uw, "unlocked_floors": uf,
	}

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
	for k in data.get("owned_apartments", {}).keys():
		owned_apartments[StringName(str(k))] = bool(data.owned_apartments[k])
	build_inventory.clear()
	for k in data.get("build_inventory", {}).keys():
		build_inventory[StringName(str(k))] = maxi(0, int(data.build_inventory[k]))
	unlocked_walls = {&"cream_limestone": true}
	for s in data.get("unlocked_walls", []):
		var sid := StringName(str(s))
		if WALL_STYLES.has(sid): unlocked_walls[sid] = true
	unlocked_floors = {&"baladi_white": true}
	for s in data.get("unlocked_floors", []):
		var fid := StringName(str(s))
		if FLOOR_STYLES.has(fid): unlocked_floors[fid] = true

static func make_wall_pattern_material(style_id: StringName) -> StandardMaterial3D:
	if _wall_mat_cache.has(style_id):
		return _wall_mat_cache[style_id]
	var spec: Dictionary = WALL_STYLES.get(style_id, WALL_STYLES[&"wp_damask_gold"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = float(spec.roughness)
	mat.albedo_texture = get_wall_texture(style_id)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.65, 0.65, 0.65)
	_wall_mat_cache[style_id] = mat
	return mat

static func get_wall_texture(style_id: StringName) -> Texture2D:
	if _wall_tex_cache.has(style_id):
		return _wall_tex_cache[style_id]
	var tex := _generate_wall_texture(style_id)
	_wall_tex_cache[style_id] = tex
	return tex

static func _generate_wall_texture(style_id: StringName) -> Texture2D:
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var spec: Dictionary = WALL_STYLES.get(style_id, WALL_STYLES[&"cream_limestone"])
	var base: Color = spec.color

	if not bool(spec.get("pattern", false)):
		for y in range(sz):
			for x in range(sz):
				var n := (((x * 19 + y * 37) % 15) - 7) * 0.005
				var band := 0.012 if (y > sz - 12) else 0.0
				img.set_pixel(x, y, Color(clampf(base.r + n - band, 0.0, 1.0), clampf(base.g + n - band, 0.0, 1.0), clampf(base.b + n - band, 0.0, 1.0), 1.0))
		return ImageTexture.create_from_image(img)

	if style_id == &"ceramic_white":
		var grout := Color("#9fb0b2")
		for y in range(sz):
			for x in range(sz):
				var lx := x % 24
				var ly := y % 16
				if lx == 0 or ly == 0:
					img.set_pixel(x, y, grout)
				else:
					var sheen := 0.03 if (ly < 4) else -0.015
					img.set_pixel(x, y, Color(clampf(base.r + sheen, 0.0, 1.0), clampf(base.g + sheen, 0.0, 1.0), clampf(base.b + sheen, 0.0, 1.0), 1.0))

	elif style_id == &"wp_damask_gold":
		var bg := Color("#efe3c8")
		var gold := Color("#c69d52")
		var gold_hi := Color("#d8b670")
		var half := sz / 2
		for y in range(sz):
			for x in range(sz):
				var cx := (x % half) - half / 2
				var cy := (y % half) - half / 2
				var ax := absi(cx)
				var ay := absi(cy)
				var d := ax + ay
				var col := bg
				if (d >= 11 and d <= 15) or (ax * ax + ay * ay <= 42 and ax * ax + ay * ay >= 16):
					col = gold
				elif (ax <= 3 and ay <= 16) or (ay <= 3 and ax <= 10):
					col = gold_hi
				elif ax == half / 2 - 1 or ay == half / 2 - 1:
					col = Color("#dfd0b0")
				img.set_pixel(x, y, col)

	elif style_id == &"wp_vintage_stripes":
		for y in range(sz):
			for x in range(sz):
				var m := x % 24
				var col := Color("#efe6d4")
				if m < 8:
					col = Color("#c8d3be")
				elif m == 8 or m == 23:
					col = Color("#c29b58")
				elif m >= 14 and m <= 16:
					col = Color("#dfd2bc")
				var weave := 0.015 if ((x + y) % 4 == 0) else 0.0
				img.set_pixel(x, y, Color(clampf(col.r + weave, 0.0, 1.0), clampf(col.g + weave, 0.0, 1.0), clampf(col.b + weave, 0.0, 1.0), 1.0))

	elif style_id == &"wp_floral_rose":
		var bg := Color("#f2e4dc")
		var rose := Color("#c86b6e")
		var rose_lt := Color("#e09996")
		var leaf := Color("#6a8762")
		var cell := 32
		for y in range(sz):
			for x in range(sz):
				var row := y / cell
				var lx := ((x + (row % 2) * 16) % cell) - 16
				var ly := (y % cell) - 16
				var r2 := lx * lx + ly * ly
				var col := bg
				if r2 <= 9:
					col = Color("#e8c87a")
				elif r2 <= 38 and (absi(lx) + absi(ly) <= 8):
					col = rose
				elif r2 <= 52 and (absi(lx) <= 5 or absi(ly) <= 5):
					col = rose_lt
				elif (lx >= 5 and lx <= 12 and ly >= 3 and ly <= 9) or (lx <= -5 and lx >= -12 and ly <= -3 and ly >= -9):
					col = leaf
				img.set_pixel(x, y, col)

	elif style_id == &"wp_arabesque_blue":
		var bg := Color("#e7efe9")
		var teal := Color("#3f7a85")
		var gold := Color("#c59a50")
		var half := 32
		for y in range(sz):
			for x in range(sz):
				var lx := (x % half) - 16
				var ly := (y % half) - 16
				var ax := absi(lx)
				var ay := absi(ly)
				var col := bg
				if absi(ax + ay - 14) <= 1 or absi(maxi(ax, ay) - 10) <= 1:
					col = teal
				elif ax + ay <= 5:
					col = gold
				img.set_pixel(x, y, col)

	elif style_id == &"wp_brick_warm":
		var mortar := Color("#cbbda8")
		var b1 := Color("#b8694b")
		var b2 := Color("#a85c42")
		var b3 := Color("#c67858")
		for y in range(sz):
			for x in range(sz):
				var row := y / 12
				var ly := y % 12
				var lx := (x + (row % 2) * 16) % 32
				if ly < 2 or lx < 2:
					img.set_pixel(x, y, mortar)
				else:
					var bid := (row * 5 + ((x + (row % 2) * 16) / 32) * 3) % 3
					var bc := b1 if bid == 0 else (b2 if bid == 1 else b3)
					var g := (((x * 13 + y * 23) % 11) - 5) * 0.008
					img.set_pixel(x, y, Color(clampf(bc.r + g, 0.0, 1.0), clampf(bc.g + g, 0.0, 1.0), clampf(bc.b + g, 0.0, 1.0), 1.0))

	return ImageTexture.create_from_image(img)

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

	elif floor_id == &"floor_andalusi":
		var c_bg := Color("#f2eadb")
		var c_blue := Color("#36667a")
		var c_ochre := Color("#c68b44")
		var half := sz / 2
		for y in range(sz):
			for x in range(sz):
				var lx := (x % half) - half / 2
				var ly := (y % half) - half / 2
				var ax := absi(lx)
				var ay := absi(ly)
				if x % half < 2 or y % half < 2:
					img.set_pixel(x, y, grout)
				elif ax + ay <= 11:
					img.set_pixel(x, y, c_ochre if (ax + ay <= 6) else c_blue)
				elif absi(ax - ay) <= 3 and ax <= 20:
					img.set_pixel(x, y, c_blue)
				elif ax >= 24 and ay >= 24:
					img.set_pixel(x, y, c_ochre)
				else:
					img.set_pixel(x, y, c_bg)

	elif floor_id == &"mosaic_terrazzo":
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

	elif floor_id == &"floor_herringbone":
		var c1 := Color("#be8650")
		var c2 := Color("#9d6a3c")
		var seam := Color("#633e22")
		for y in range(sz):
			for x in range(sz):
				var col_idx := x / 16
				var lx := x % 16
				var diag := (y + (lx if (col_idx % 2 == 0) else (15 - lx))) % 24
				if lx == 0 or diag == 0:
					img.set_pixel(x, y, seam)
				else:
					var base := c1 if (col_idx % 2 == 0) else c2
					var grain := (((x * 7 + y * 13) % 9) - 4) * 0.006
					img.set_pixel(x, y, Color(clampf(base.r + grain, 0.0, 1.0), clampf(base.g + grain, 0.0, 1.0), clampf(base.b + grain, 0.0, 1.0), 1.0))

	return ImageTexture.create_from_image(img)


# --- Live 3D Scene Bindings ---
var _wall_bindings: Array[Dictionary] = []
var _wall_overlays: Array[Dictionary] = []
var _floor_bindings: Dictionary = {}
var _room_rects: Dictionary = {}
var _wall_segments: Dictionary = {}

func register_wall_binding(wall_id: StringName, room_id: StringName, mm: MultiMesh, idx: int) -> void:
	_wall_bindings.append({"wall_id": wall_id, "room_id": room_id, "mm": mm, "idx": idx})

func register_wallpaper_overlay(wall_id: StringName, room_id: StringName, mesh_inst: MeshInstance3D) -> void:
	_wall_overlays.append({"wall_id": wall_id, "room_id": room_id, "mesh": mesh_inst})

func register_wall_segment(wall_id: StringName, room_id: StringName, floor_y: float, a: Vector2, b: Vector2, label_ar: String) -> void:
	_wall_segments[wall_id] = {"room_id": room_id, "floor_y": floor_y, "a": a, "b": b, "label_ar": label_ar}

func register_floor_mesh(room_id: StringName, mesh_inst: MeshInstance3D, floor_y: float, rect: Rect2, label_ar: String) -> void:
	if not _floor_bindings.has(room_id):
		_floor_bindings[room_id] = []
	_floor_bindings[room_id].append(mesh_inst)
	_room_rects[room_id] = {"floor_y": floor_y, "rect": rect, "label_ar": label_ar}

func room_ids_for_floor(floor_y: float, only_editable: bool = true) -> Array[StringName]:
	var out: Array[StringName] = []
	for rid in _room_rects.keys():
		if absf(float(_room_rects[rid].floor_y) - floor_y) < 1.2:
			if not only_editable or is_room_editable(rid):
				out.append(rid)
	return out

func wall_ids_for_floor(floor_y: float, only_editable: bool = true) -> Array[StringName]:
	var out: Array[StringName] = []
	for wid in _wall_segments.keys():
		if absf(float(_wall_segments[wid].floor_y) - floor_y) < 1.2:
			if not only_editable or is_room_editable(_wall_segments[wid].room_id):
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

func apply_wall_paint(wall_id: StringName, style_id: StringName, enforce_unlock: bool = true) -> bool:
	if enforce_unlock and not is_wall_unlocked(style_id):
		return false
	if _wall_segments.has(wall_id) and not is_room_editable(_wall_segments[wall_id].room_id):
		return false
	paint_wall(wall_id, style_id)
	apply_all_walls()
	return true

func apply_room_paint(room_id: StringName, style_id: StringName, enforce_unlock: bool = true) -> bool:
	if enforce_unlock and not is_wall_unlocked(style_id):
		return false
	if not is_room_editable(room_id):
		return false
	var wids: Array = []
	for wid in _wall_segments.keys():
		if _wall_segments[wid].room_id == room_id:
			wids.append(wid)
	paint_room(room_id, style_id, wids)
	apply_all_walls()
	return true

func apply_room_floor(room_id: StringName, floor_id: StringName, enforce_unlock: bool = true) -> bool:
	if enforce_unlock and not is_floor_unlocked(floor_id):
		return false
	if not is_room_editable(room_id):
		return false
	set_room_floor(room_id, floor_id)
	if not _floor_bindings.has(room_id):
		return true
	var mat := make_floor_material(floor_id)
	for mi in _floor_bindings[room_id]:
		if is_instance_valid(mi):
			mi.material_override = mat
	return true

func apply_all_walls() -> void:
	for b in _wall_bindings:
		var mm: MultiMesh = b.mm
		if is_instance_valid(mm):
			var col := resolve_wall_color(b.wall_id, b.room_id)
			mm.set_instance_color(int(b.idx), col)
	for ov in _wall_overlays:
		var mi: MeshInstance3D = ov.mesh
		if not is_instance_valid(mi):
			continue
		var sid := resolve_wall_style_id(ov.wall_id, ov.room_id)
		var spec: Dictionary = WALL_STYLES.get(sid, WALL_STYLES[&"cream_limestone"])
		if bool(spec.get("pattern", false)) and is_room_editable(ov.room_id):
			mi.material_override = make_wall_pattern_material(sid)
			mi.visible = true
		else:
			mi.visible = false

func apply_all_floors() -> void:
	for rid in _floor_bindings.keys():
		apply_room_floor(rid, resolve_floor_id(rid), false)
