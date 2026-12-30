class_name WorkbenchBinRail
extends Control
## Reusable 1:1 Inventory-Driven Modular Ingredient Bin Rail for Top-Down Pixel Workbenches.
## - Locked/unowned ingredients: omitted completely (counter stays clean!).
## - Unlocked with stock == 0: renders empty wooden bin (frame 0) + red 0 badge (click disabled).
## - Unlocked with stock > 0: renders filled pixel-art bin + live stock pill + dose pill.
## - More than 4 ingredients: Smart-Pins order-needed bins to page 0 and enables ◀ / ▶ paging + swipe!

signal bin_clicked(bin_id: String)

const BINS_SHEET := "res://assets/ui/workbench/shared/ingredient_bins_sheet.png"
const BINS_NORMAL := "res://assets/ui/workbench/shared/ingredient_bins_sheet_normal.png"
const BINS_MASK := "res://assets/ui/workbench/shared/ingredient_bins_sheet_mask.png"
const BIN_PX := 48
const SLOTS_PER_PAGE := 4

const FRAME_INDEX := {
	"empty": 0,
	"tea": 1,
	"sugar": 2,
	"mint": 3,
	"lemon": 4,
	"karkadeh": 5,
	"milk": 6,
	"spice": 7,
	"oil": 8,
	"onion": 9,
	"pepper": 10,
	"beans": 11,
}

var _bins: Array[Dictionary] = []
var _page := 0
var _slot_rects: Array[TextureRect] = []
var _slot_atlases: Array[AtlasTexture] = []
var _slot_bounds: Array[Rect2] = []
var _prev_rect := Rect2()
var _next_rect := Rect2()
var _shared_mat: ShaderMaterial
var _overlay: Control
var _swipe_start_x := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_slots()


func _build_slots() -> void:
	var sheet_tex := load(BINS_SHEET) as Texture2D if ResourceLoader.exists(BINS_SHEET) else null
	var shader := load(TeaWorkspaceArt.RELIGHT_SHADER_PATH) as Shader if ResourceLoader.exists(TeaWorkspaceArt.RELIGHT_SHADER_PATH) else null
	if shader != null:
		_shared_mat = ShaderMaterial.new()
		_shared_mat.shader = shader
		if ResourceLoader.exists(BINS_NORMAL):
			_shared_mat.set_shader_parameter("normal_tex", load(BINS_NORMAL))
		if ResourceLoader.exists(BINS_MASK):
			_shared_mat.set_shader_parameter("mask_tex", load(BINS_MASK))
		_shared_mat.set_shader_parameter("normal_strength", 0.36)
		_shared_mat.set_shader_parameter("ao_strength", 0.22)
		_shared_mat.set_shader_parameter("specular_strength", 0.16)

	for _i in range(SLOTS_PER_PAGE):
		var atl := AtlasTexture.new()
		atl.atlas = sheet_tex
		atl.region = Rect2(0, 0, BIN_PX, BIN_PX)
		var tr := TextureRect.new()
		tr.texture = atl
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.material = _shared_mat
		tr.visible = false
		add_child(tr)
		_slot_rects.append(tr)
		_slot_atlases.append(atl)
		_slot_bounds.append(Rect2())

	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_badges)
	add_child(_overlay)
	resized.connect(_layout_slots)


func set_bins(entries: Array[Dictionary]) -> void:
	var pinned: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for raw in entries:
		if not bool(raw.get("unlocked", true)):
			continue
		if bool(raw.get("pinned", false)):
			pinned.append(raw.duplicate(true))
		else:
			others.append(raw.duplicate(true))
	_bins = pinned
	_bins.append_array(others)
	_page = clampi(_page, 0, maxi(0, page_count() - 1))
	_refresh_slots()


func page_count() -> int:
	if _bins.is_empty():
		return 1
	return int(ceil(float(_bins.size()) / float(SLOTS_PER_PAGE)))


func current_page() -> int:
	return _page


func set_page(page_idx: int) -> void:
	var clamped := clampi(page_idx, 0, maxi(0, page_count() - 1))
	if clamped == _page:
		return
	_page = clamped
	_refresh_slots()


func visible_count() -> int:
	return _bins.size()


func apply_lighting(sun_dir: Vector3, sun_color: Vector3, sun_int: float, ambient: Vector3, lamp_int: float, flame_int: float) -> void:
	if _shared_mat == null:
		return
	_shared_mat.set_shader_parameter("sun_dir", sun_dir)
	_shared_mat.set_shader_parameter("sun_color", sun_color)
	_shared_mat.set_shader_parameter("sun_intensity", sun_int)
	_shared_mat.set_shader_parameter("ambient_color", ambient)
	_shared_mat.set_shader_parameter("lamp_intensity", lamp_int)
	_shared_mat.set_shader_parameter("flame_intensity", flame_int)


func _layout_slots() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	var has_pages := page_count() > 1
	var arrow_w := 24.0 if has_pages else 0.0
	var inner_w := maxf(32.0, size.x - arrow_w * 2.0)
	var gap := 6.0
	var slot_w := minf((inner_w - gap * float(SLOTS_PER_PAGE - 1)) / float(SLOTS_PER_PAGE), size.y - 16.0)
	var total_w := slot_w * float(SLOTS_PER_PAGE) + gap * float(SLOTS_PER_PAGE - 1)
	var start_x := arrow_w + (inner_w - total_w) * 0.5
	var top_y := 2.0

	for i in range(SLOTS_PER_PAGE):
		var r := Rect2(start_x + float(i) * (slot_w + gap), top_y, slot_w, slot_w)
		_slot_bounds[i] = r
		if is_instance_valid(_slot_rects[i]):
			_slot_rects[i].position = r.position
			_slot_rects[i].size = r.size

	var arrow_h := minf(34.0, slot_w * 0.55)
	var arrow_y := top_y + (slot_w - arrow_h) * 0.5
	_prev_rect = Rect2(0.0, arrow_y, 22.0, arrow_h) if has_pages else Rect2()
	_next_rect = Rect2(size.x - 22.0, arrow_y, 22.0, arrow_h) if has_pages else Rect2()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _refresh_slots() -> void:
	_layout_slots()
	var base := _page * SLOTS_PER_PAGE
	for i in range(SLOTS_PER_PAGE):
		var idx := base + i
		var tr := _slot_rects[i]
		var atl := _slot_atlases[i]
		if idx >= _bins.size():
			tr.visible = false
			continue
		var entry: Dictionary = _bins[idx]
		var stock := int(entry.get("stock", 0))
		var key := str(entry.get("sprite_key", "empty"))
		var frame_i := 0 if stock <= 0 else int(FRAME_INDEX.get(key, 0))
		atl.region = Rect2(frame_i * BIN_PX, 0, BIN_PX, BIN_PX)
		tr.modulate = Color(0.84, 0.80, 0.76, 0.94) if stock <= 0 else Color.WHITE
		tr.visible = true
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _draw_badges() -> void:
	if not is_instance_valid(_overlay) or size.x <= 4.0 or size.y <= 4.0:
		return
	var c := _overlay
	var disp := CozyTheme.display_font()
	var mono := CozyTheme.mono_font()
	var ar := WorldDishCatalog.is_arabic()
	var base := _page * SLOTS_PER_PAGE

	for i in range(SLOTS_PER_PAGE):
		var idx := base + i
		if idx >= _bins.size():
			continue
		var entry: Dictionary = _bins[idx]
		var r := _slot_bounds[i]
		var stock := int(entry.get("stock", 0))
		var dose := int(entry.get("dose", 0))
		var lbl := str(entry.get("label_ar", entry.get("id", ""))) if ar else str(entry.get("label_en", entry.get("id", "")))

		# Top-right live stock pill (Terracotta red when 0, Dusk dark when stocked)
		var st_pill := Rect2(r.end.x - 28.0, r.position.y - 4.0, 30.0, 17.0)
		c.draw_rect(st_pill, CozyTheme.TERRACOTTA if stock <= 0 else CozyTheme.DUSK_SURFACE, true)
		c.draw_rect(st_pill, CozyTheme.ESPRESSO_INK, false, 1.5)
		if mono != null:
			var st_txt := "0" if stock <= 0 else ("x%d" % stock)
			c.draw_string(mono, Vector2(st_pill.position.x + 2.0, st_pill.position.y + 12.5), st_txt, HORIZONTAL_ALIGNMENT_CENTER, st_pill.size.x - 4.0, 10, CozyTheme.ON_TERRACOTTA if stock <= 0 else CozyTheme.IVORY)

		# Bottom Stitch label / dose pill
		var pill_w := maxf(r.size.x + 2.0, 68.0)
		var pill := Rect2(r.position.x + (r.size.x - pill_w) * 0.5, r.end.y - 6.0, pill_w, 20.0)
		var bg_col := CozyTheme.TERRACOTTA if stock <= 0 else (CozyTheme.AMBER if dose > 0 else CozyTheme.PAPYRUS)
		var txt_col := CozyTheme.ON_TERRACOTTA if stock <= 0 else CozyTheme.ESPRESSO_INK
		c.draw_rect(pill, bg_col, true)
		c.draw_rect(pill, CozyTheme.ESPRESSO_INK, false, 1.8)
		if disp != null:
			var b_txt := (lbl + (" (نفد)" if ar else " (Out)")) if stock <= 0 else (("%s x%d" % [lbl, dose]) if dose > 0 else lbl)
			c.draw_string(disp, Vector2(pill.position.x + 3.0, pill.position.y + 14.0), b_txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x - 6.0, 11, txt_col)

	# Pagination arrows & page indicator when > 4 unlocked bins!
	var pages := page_count()
	if pages > 1:
		for pair in [[_prev_rect, "<", _page > 0], [_next_rect, ">", _page < pages - 1]]:
			var ar_r: Rect2 = pair[0]
			var sym: String = pair[1]
			var enabled: bool = pair[2]
			c.draw_rect(ar_r, CozyTheme.AMBER if enabled else CozyTheme.DUSK_LOW, true)
			c.draw_rect(ar_r, CozyTheme.ESPRESSO_INK, false, 1.8)
			if mono != null:
				c.draw_string(mono, Vector2(ar_r.position.x, ar_r.position.y + ar_r.size.y * 0.68), sym, HORIZONTAL_ALIGNMENT_CENTER, ar_r.size.x, 13, CozyTheme.ESPRESSO_INK if enabled else CozyTheme.MUTED)

		# Compact page counter pill at top-right of rail ("1/2")
		var pg_r := Rect2(size.x - 42.0, -22.0, 38.0, 16.0)
		c.draw_rect(pg_r, CozyTheme.DUSK_SURFACE, true)
		c.draw_rect(pg_r, CozyTheme.ESPRESSO_INK, false, 1.5)
		if mono != null:
			c.draw_string(mono, Vector2(pg_r.position.x + 2.0, pg_r.position.y + 12.0), "%d/%d" % [_page + 1, pages], HORIZONTAL_ALIGNMENT_CENTER, pg_r.size.x - 4.0, 10, CozyTheme.AMBER)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_swipe_start_x = event.position.x
			if page_count() > 1:
				if _prev_rect.has_point(event.position) and _page > 0:
					set_page(_page - 1)
					accept_event()
					return
				if _next_rect.has_point(event.position) and _page < page_count() - 1:
					set_page(_page + 1)
					accept_event()
					return
			var base := _page * SLOTS_PER_PAGE
			for i in range(SLOTS_PER_PAGE):
				var idx := base + i
				if idx < _bins.size() and _slot_bounds[i].has_point(event.position):
					var entry: Dictionary = _bins[idx]
					if int(entry.get("stock", 0)) > 0:
						bin_clicked.emit(str(entry.get("id", "")))
					accept_event()
					return
		else:
			if _swipe_start_x >= 0.0 and page_count() > 1:
				var dx: float = float(event.position.x) - _swipe_start_x
				if dx <= -28.0 and _page < page_count() - 1:
					set_page(_page + 1)
					accept_event()
				elif dx >= 28.0 and _page > 0:
					set_page(_page - 1)
					accept_event()
			_swipe_start_x = -1.0
