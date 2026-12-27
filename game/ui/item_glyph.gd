class_name ItemGlyph
extends Control
## Crisp Aseprite true-pixel-art item & dish glyph loader backed by
## assets/ui/pixel/items_pixel_atlas.png and pixel_atlas_manifest.json.
## Fixes the prepared_food blank-plate bug by reading attributes.food_id.
const ITEMS_ATLAS = preload("res://assets/ui/pixel/items_pixel_atlas.png")
const MANIFEST_PATH := "res://assets/ui/pixel/pixel_atlas_manifest.json"
static var _regions_items: Dictionary = {}
static var _regions_foods: Dictionary = {}
static var _manifest_loaded: bool = false

var _definition: Dictionary = {}
var _identity: String = ""
var _food_id: String = ""
var _is_prepared: bool = false

static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var text := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var items_dict: Dictionary = parsed.get("items", {})
	for key in items_dict:
		var arr: Array = items_dict[key]
		if arr.size() == 4:
			_regions_items[str(key)] = Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	var foods_dict: Dictionary = parsed.get("foods", {})
	for key in foods_dict:
		var arr: Array = foods_dict[key]
		if arr.size() == 4:
			_regions_foods[str(key)] = Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))

static func atlas_region_for(identity: String, is_prepared: bool = false, food_id: String = "") -> Rect2:
	_ensure_manifest()
	if is_prepared and not food_id.is_empty() and _regions_foods.has(food_id):
		return _regions_foods[food_id]
	if _regions_foods.has(food_id) and not food_id.is_empty():
		return _regions_foods[food_id]
	if _regions_items.has(identity):
		return _regions_items[identity]
	if _regions_foods.has(identity):
		return _regions_foods[identity]
	return Rect2()

static func texture_for(identity: String, is_prepared: bool = false, food_id: String = "") -> Texture2D:
	var region := atlas_region_for(identity, is_prepared, food_id)
	if region.size.x <= 0.0:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = ITEMS_ATLAS
	atlas.region = region
	atlas.filter_clip = true
	return atlas

func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func configure(definition: Dictionary, identity: String = "") -> void:
	_definition = definition
	_identity = identity if not identity.is_empty() else str(definition.get("id", ""))
	_is_prepared = str(definition.get("kind", "")) == "prepared"
	_food_id = str(definition.get("food_id", ""))
	if _food_id.is_empty() and _is_prepared and _regions_foods.has(_identity):
		_food_id = _identity
	tooltip_text = str(definition.get("label", ""))
	queue_redraw()

func configure_item(definition: Dictionary, item: Dictionary) -> void:
	_definition = definition
	_identity = str(item.get("definition_id", definition.get("id", "")))
	_is_prepared = str(item.get("kind", definition.get("kind", ""))) == "prepared"
	var attrs: Variant = item.get("attributes", {})
	_food_id = str(attrs.get("food_id", "")) if attrs is Dictionary else ""
	tooltip_text = str(definition.get("label", ""))
	queue_redraw()

func _draw() -> void:
	_ensure_manifest()
	var region := atlas_region_for(_identity, _is_prepared, _food_id)
	if region.size.x <= 0.0:
		var family := str(_definition.get("material", {}).get("family", ""))
		region = atlas_region_for(family, _is_prepared, _food_id)
	if region.size.x > 0.0:
		var side := minf(size.x, size.y)
		var aspect := region.size.x / maxf(1.0, region.size.y)
		var draw_size := Vector2(side, side / aspect) if aspect >= 1.0 else Vector2(side * aspect, side)
		var offset := (size - draw_size) * 0.5
		draw_texture_rect_region(ITEMS_ATLAS, Rect2(offset, draw_size), region)
		return
	# Clean fallback only for unknown/custom runtime items
	var side := minf(size.x, size.y) * 0.72
	var box_rect := Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)
	draw_style_box(CozyTheme.box(Color(_definition.get("color", "#d8c29e")), CozyTheme.INK, 6, 0), box_rect)
	draw_circle(box_rect.get_center(), side * 0.18, CozyTheme.INK)
