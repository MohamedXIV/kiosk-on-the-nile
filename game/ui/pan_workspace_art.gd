class_name PanWorkspaceArt
extends CookingFeedbackSurface
## Top-Down Pixel-Art + Aseprite Animated + 2.5D PBR-Lite Relit Gas Burner Pan Workbench.
## 1:1 Equipment-Accurate (`gas_burner` + `frying_pan`) + Modular `WorkbenchBinRail`.
## Visualizes only staged or cooked ingredients; the job owns all state.

signal bin_added(material_id: String)

const RELIGHT_SHADER_PATH := "res://assets/shaders/cozy_workbench_relight.gdshader"
const COUNTER_ASPECT := 336.0 / 189.0

const GAS_COUNTER_ALBEDO := "res://assets/ui/workbench/gas_burner/gas_counter_albedo.png"
const GAS_COUNTER_NORMAL := "res://assets/ui/workbench/gas_burner/gas_counter_normal.png"
const GAS_COUNTER_MASK := "res://assets/ui/workbench/gas_burner/gas_counter_mask.png"

const PAN_SHEET := "res://assets/ui/workbench/gas_burner/frying_pan_sheet.png"
const PAN_SHEET_NORMAL := "res://assets/ui/workbench/gas_burner/frying_pan_sheet_normal.png"
const PAN_SHEET_MASK := "res://assets/ui/workbench/gas_burner/frying_pan_sheet_mask.png"

const FLAME_SHEET := "res://assets/ui/workbench/tea/tea_flame_sheet.png"
const STEAM_SHEET := "res://assets/ui/workbench/tea/tea_steam_sheet.png"

const SURFACE := Vector2(360, 136)
const CENTER := Vector2(180, 68)
const INNER := 20.0
const OUTER := 53.0

var accepts: Callable
var transfer: Callable
var stir: Callable
var _gesture := CircularCookingGesture.new()
var _state: Dictionary = {}
var _materials: Array = []
var _angle := -PI / 3.0
var _minute_of_day := 840
var _anim_t := 0.0

var _bg_rect: TextureRect
var _bin_rail: WorkbenchBinRail
var _flame_rect: TextureRect
var _flame_atlas: AtlasTexture
var _pan_rect: TextureRect
var _pan_atlas: AtlasTexture
var _steam_rect: TextureRect
var _steam_atlas: AtlasTexture
var _overlay_fx: Control
var _relight_mats: Array[ShaderMaterial] = []


func _init() -> void:
	custom_minimum_size.y = 216
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_pixel_layers()


func _stage_rect() -> Rect2:
	if size.x <= 4.0 or size.y <= 4.0:
		return Rect2(Vector2.ZERO, size)
	var w := size.x
	var h := w / COUNTER_ASPECT
	if h > size.y:
		h = size.y
		w = h * COUNTER_ASPECT
	return Rect2(Vector2((size.x - w) * 0.5, (size.y - h) * 0.5), Vector2(w, h))


func _build_pixel_layers() -> void:
	var shader := load(RELIGHT_SHADER_PATH) as Shader if ResourceLoader.exists(RELIGHT_SHADER_PATH) else null

	# 1. Clean Gas Burner Counter (zero baked ingredient bins!)
	_bg_rect = _make_relit_rect(GAS_COUNTER_ALBEDO, GAS_COUNTER_NORMAL, GAS_COUNTER_MASK, shader, 0.36, 0.22, 0.16)
	if _bg_rect != null:
		add_child(_bg_rect)

	# 2. Modular 1:1 Inventory-Driven Ingredient Bin Rail on the clean upper-right counter
	_bin_rail = WorkbenchBinRail.new()
	_bin_rail.bin_clicked.connect(func(bid: String): bin_added.emit(bid))
	add_child(_bin_rail)

	# 3. Animated 6-frame Aseprite gas burner flame ring (under pan!)
	if ResourceLoader.exists(FLAME_SHEET):
		_flame_atlas = AtlasTexture.new()
		_flame_atlas.atlas = load(FLAME_SHEET) as Texture2D
		_flame_atlas.region = Rect2(0, 0, 48, 48)
		_flame_rect = _make_simple_pixel_rect(_flame_atlas)
		_flame_rect.visible = false
		add_child(_flame_rect)

	# 4. Animated 4-frame Aseprite cast-iron frying pan (relit!)
	_pan_rect = _make_relit_atlas_rect(PAN_SHEET, PAN_SHEET_NORMAL, PAN_SHEET_MASK, shader, Rect2(0, 0, 96, 96), 0.44, 0.24, 0.38)
	if _pan_rect != null:
		_pan_atlas = _pan_rect.texture as AtlasTexture
		add_child(_pan_rect)

	# 5. Animated 6-frame Aseprite rising cooking steam above the pan
	if ResourceLoader.exists(STEAM_SHEET):
		_steam_atlas = AtlasTexture.new()
		_steam_atlas.atlas = load(STEAM_SHEET) as Texture2D
		_steam_atlas.region = Rect2(0, 0, 32, 48)
		_steam_rect = _make_simple_pixel_rect(_steam_atlas)
		_steam_rect.visible = false
		add_child(_steam_rect)

	# 6. Top dynamic overlay (sizzling ingredients in pan bowl, stir spoon, mini heat/progress gauge)
	_overlay_fx = Control.new()
	_overlay_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_fx.draw.connect(_draw_dynamic_overlay)
	add_child(_overlay_fx)

	resized.connect(_layout_sprites)
	_apply_lighting_uniforms()


func _make_simple_pixel_rect(tex: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _make_relit_rect(albedo_p: String, normal_p: String, mask_p: String, shader: Shader, n_str: float, ao_str: float, spec_str: float) -> TextureRect:
	if not ResourceLoader.exists(albedo_p):
		return null
	var tr := _make_simple_pixel_rect(load(albedo_p) as Texture2D)
	_attach_relight_mat(tr, normal_p, mask_p, shader, n_str, ao_str, spec_str)
	return tr


func _make_relit_atlas_rect(albedo_p: String, normal_p: String, mask_p: String, shader: Shader, region: Rect2, n_str: float, ao_str: float, spec_str: float) -> TextureRect:
	if not ResourceLoader.exists(albedo_p):
		return null
	var atl := AtlasTexture.new()
	atl.atlas = load(albedo_p) as Texture2D
	atl.region = region
	var tr := _make_simple_pixel_rect(atl)
	_attach_relight_mat(tr, normal_p, mask_p, shader, n_str, ao_str, spec_str)
	return tr


func _attach_relight_mat(tr: TextureRect, normal_p: String, mask_p: String, shader: Shader, n_str: float, ao_str: float, spec_str: float) -> void:
	if shader == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if ResourceLoader.exists(normal_p):
		mat.set_shader_parameter("normal_tex", load(normal_p))
	if ResourceLoader.exists(mask_p):
		mat.set_shader_parameter("mask_tex", load(mask_p))
	mat.set_shader_parameter("normal_strength", n_str)
	mat.set_shader_parameter("ao_strength", ao_str)
	mat.set_shader_parameter("specular_strength", spec_str)
	tr.material = mat
	_relight_mats.append(mat)


func set_inventory_bins(entries: Array[Dictionary]) -> void:
	if is_instance_valid(_bin_rail):
		_bin_rail.set_bins(entries)


func bin_rail() -> WorkbenchBinRail:
	return _bin_rail


func set_lighting_for_minute(minute_of_day: int) -> void:
	_minute_of_day = clampi(minute_of_day, 0, 1439)
	_apply_lighting_uniforms()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _pan_bowl_center(sr: Rect2) -> Vector2:
	return sr.position + Vector2(sr.size.x * 0.185, sr.size.y * 0.745)


func _layout_sprites() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	var sr := _stage_rect()
	if is_instance_valid(_bg_rect):
		_bg_rect.position = sr.position
		_bg_rect.size = sr.size

	if is_instance_valid(_bin_rail):
		_bin_rail.position = sr.position + Vector2(sr.size.x * 0.33, sr.size.y * 0.20)
		_bin_rail.size = Vector2(sr.size.x * 0.62, sr.size.y * 0.32)

	var burner_c := _pan_bowl_center(sr)
	if is_instance_valid(_flame_rect):
		var fw := sr.size.y * 0.34
		_flame_rect.position = burner_c - Vector2(fw * 0.5, fw * 0.50)
		_flame_rect.size = Vector2(fw, fw)

	if is_instance_valid(_pan_rect):
		# Pan sprite has handle pointing down-right; bowl center sits at ~ (43%, 44%) of sprite
		var pw := sr.size.y * 0.56
		_pan_rect.position = burner_c - Vector2(pw * 0.43, pw * 0.44)
		_pan_rect.size = Vector2(pw, pw)

	if is_instance_valid(_steam_rect):
		var sw := sr.size.y * 0.18
		_steam_rect.position = burner_c - Vector2(sw * 0.5, sw * 1.90)
		_steam_rect.size = Vector2(sw, sw * 1.45)


func _heat_level_ratio() -> float:
	var h := str(_state.get("heat", "off"))
	return 0.0 if h == "off" else (0.45 if h == "low" else (0.78 if h == "medium" else 1.15))


func _update_aseprite_frames() -> void:
	var heat_r := _heat_level_ratio()
	var heat_on := heat_r > 0.0 and str(_state.get("kind", "")) in ["passive_heat", "batch_hold"]
	var loaded: Array = _state.get("pan_loaded", [])

	if is_instance_valid(_flame_rect) and _flame_atlas != null:
		_flame_rect.visible = heat_on
		if heat_on:
			var fi := int(floor(_anim_t * (7.0 + heat_r * 5.0))) % 6
			_flame_atlas.region = Rect2(fi * 48, 0, 48, 48)

	if _pan_atlas != null:
		var pi := 0
		if heat_on:
			pi = 2 + (int(floor(_anim_t * 6.0)) % 2) # Active sizzle A/B
		elif "oil" in loaded:
			pi = 1 # Oiled glistening pan
		_pan_atlas.region = Rect2(pi * 96, 0, 96, 96)

	if is_instance_valid(_steam_rect) and _steam_atlas != null:
		_steam_rect.visible = heat_on
		if heat_on:
			var si := int(floor(_anim_t * 6.5)) % 6
			_steam_atlas.region = Rect2(si * 32, 0, 32, 48)


func _apply_lighting_uniforms() -> void:
	var hour := float(_minute_of_day) / 60.0
	var sun_dir := Vector3(-0.18, -0.55, 0.82)
	var sun_color := Vector3(1.0, 0.98, 0.92)
	var sun_int := 0.58
	var ambient := Vector3(0.48, 0.46, 0.47)
	var lamp_int := 0.0

	if hour >= 5.0 and hour < 9.0:
		sun_dir = Vector3(-0.62, -0.35, 0.70)
		sun_color = Vector3(1.0, 0.84, 0.70)
		sun_int = 0.82
		ambient = Vector3(0.48, 0.46, 0.52)
		lamp_int = 0.20
	elif hour >= 16.0 and hour < 19.5:
		sun_dir = Vector3(0.58, -0.34, 0.74)
		sun_color = Vector3(1.0, 0.68, 0.38)
		sun_int = 0.86
		ambient = Vector3(0.42, 0.36, 0.44)
		lamp_int = 0.45
	elif hour < 5.0 or hour >= 19.5:
		sun_dir = Vector3(0.25, -0.45, 0.85)
		sun_color = Vector3(0.42, 0.54, 0.78)
		sun_int = 0.34
		ambient = Vector3(0.24, 0.28, 0.38)
		lamp_int = 0.90

	var heat_r := _heat_level_ratio()
	var flame_int := heat_r if str(_state.get("kind", "")) in ["passive_heat", "batch_hold"] else 0.0
	for mat in _relight_mats:
		mat.set_shader_parameter("sun_dir", sun_dir)
		mat.set_shader_parameter("sun_color", sun_color)
		mat.set_shader_parameter("sun_intensity", sun_int)
		mat.set_shader_parameter("ambient_color", ambient)
		mat.set_shader_parameter("lamp_intensity", lamp_int)
		mat.set_shader_parameter("flame_intensity", flame_int)
		mat.set_shader_parameter("flame_pos", Vector2(0.185, 0.745))
	if is_instance_valid(_bin_rail):
		_bin_rail.apply_lighting(sun_dir, sun_color, sun_int, ambient, lamp_int, flame_int * 0.55)


func update_state(value: Dictionary, materials: Array) -> void:
	if _state == value and _materials == materials:
		return
	_state = value.duplicate(true)
	_materials = materials.duplicate()
	_apply_lighting_uniforms()
	_update_aseprite_frames()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	_anim_t += delta
	_update_aseprite_frames()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _factor() -> float:
	return minf(size.x / SURFACE.x, size.y / SURFACE.y)


func _point(position: Vector2) -> Vector2:
	return (position - (size - SURFACE * _factor()) * 0.5) / maxf(0.001, _factor())


func _can_drop_data(position: Vector2, data: Variant) -> bool:
	var sr := _stage_rect()
	var bowl := _pan_bowl_center(sr)
	var hit_visual := position.distance_to(bowl) <= sr.size.y * 0.28
	var hit_legacy := _point(position).distance_to(CENTER) < 58.0
	var ok: bool = accepts.is_valid() and bool(accepts.call(data)) and (hit_visual or hit_legacy)
	set_drop_highlight(ok)
	return ok


func _drop_data(position: Vector2, data: Variant) -> void:
	set_drop_highlight(false)
	if _can_drop_data(position, data) and transfer.is_valid():
		pulse("sizzle")
		transfer.call(data)


func _gui_input(event: InputEvent) -> void:
	if _state.get("kind") != "passive_heat" or _state.get("heat") == "off" or int(_state.get("pan_turns", 0)) >= int(_state.get("pan_target", 0)) or not stir.is_valid():
		_gesture.reset()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _gesture.begin(_point(event.position), CENTER, INNER, OUTER):
				accept_event()
		else:
			_gesture.reset()
			if is_instance_valid(_overlay_fx):
				_overlay_fx.queue_redraw()
	elif event is InputEventMouseMotion and _gesture.active:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_gesture.reset()
			return
		var point := _point(event.position)
		_angle = (point - CENTER).angle()
		if _gesture.feed(point):
			stir.call()
		accept_event()
		if is_instance_valid(_overlay_fx):
			_overlay_fx.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CozyTheme.DUSK_LOW, true)


func _draw_dynamic_overlay() -> void:
	if not is_instance_valid(_overlay_fx) or size.x <= 4.0 or size.y <= 4.0:
		return
	var c := _overlay_fx
	var sr := _stage_rect()
	var bowl := _pan_bowl_center(sr)
	var bowl_r := sr.size.y * 0.145
	var disp := CozyTheme.display_font()
	var mono := CozyTheme.mono_font()

	var loaded: Array = _state.get("pan_loaded", [])
	var kind := str(_state.get("kind", "prepare"))
	var progress := clampf(float(_state.get("elapsed", 0)) / maxf(0.001, float(_state.get("pan_base_duration", _state.get("duration", 1)))), 0.0, 1.0) if kind == "passive_heat" else (1.0 if kind == "batch_hold" else 0.0)

	# 1. Oil pool & sizzling ingredients rendered cleanly inside the top-down cast-iron pan bowl
	if "oil" in loaded:
		c.draw_circle(bowl, bowl_r * 0.92, Color(0.76, 0.58, 0.22, 0.55))

	var total := int(_state.get("portions", 0))
	var remaining := clampf(float(total) / maxf(1.0, float(_state.get("pan_portions_total", total))), 0.0, 1.0) if kind == "batch_hold" else 1.0
	var fill_ratio := float(_state.get("pan_portions_total", 1)) / maxf(1.0, float(_state.get("pan_portions_reference", 1)))
	for index in range(_materials.size()):
		var material: String = str(_materials[index])
		if not (material in loaded) or material == "oil":
			continue
		var col := Color("#9e4942").lerp(Color("#74472c"), progress) if material == "kebda_portion" else (Color("#bd7555").lerp(Color("#8f4a2d"), progress) if material == "sausage" else (Color("#eee0c8").lerp(Color("#d2b387"), progress) if material == "onion" else (Color("#70a24d").lerp(Color("#58763d"), progress) if material == "green_pepper" else Color("#c28a46"))))
		if kind == "batch_hold":
			col = col.lerp(Color("#382b24"), clampf(float(_state.get("holding", {}).get("damage", 0)) / 100.0, 0.0, 1.0))
		var piece_cnt := mini(14, ceili((10 if material in ["kebda_portion", "sausage"] else 6) * remaining * fill_ratio))
		for n in range(piece_cnt):
			var off := Vector2.from_angle((float(n) * 2.39996 + float(index) * 1.7) + float(_state.get("pan_turns", 0)) * 0.45) * sqrt(float(n + 1)) * (bowl_r * 0.24)
			var pt := bowl + off.limit_length(bowl_r * 0.78)
			c.draw_rect(Rect2(pt - Vector2(5.0, 3.0), Vector2(10.0, 6.0)), col, true)
			c.draw_rect(Rect2(pt - Vector2(5.0, 3.0), Vector2(10.0, 6.0)), col.darkened(0.35), false, 1.0)

	# 2. Circular stir guide + wooden spoon over the pan when passive_heat is active
	if kind == "passive_heat" and str(_state.get("heat", "off")) != "off" and (int(_state.get("pan_turns", 0)) < int(_state.get("pan_target", 0)) or pulse_fraction("stir") > 0.0):
		c.draw_arc(bowl, bowl_r * 0.85, 0.0, TAU, 32, CozyTheme.AMBER, 2.5, true)
		var ang := _angle if _gesture.active else _angle + TAU * (1.0 - pulse_fraction("stir"))
		var tip := bowl + Vector2.from_angle(ang) * (bowl_r * 0.65)
		c.draw_line(tip, tip + Vector2.from_angle(ang) * 24.0, CozyTheme.IVORY, 4.0, true)
		c.draw_circle(tip, 4.0, CozyTheme.AMBER)

	if drop_highlight:
		c.draw_arc(bowl, bowl_r * 1.15, 0.0, TAU, 32, CozyTheme.AMBER, 3.0, true)

	# 3. Good-Coffee-style Zoomed Mini Sizzle & Progress Card in the right dashed mat!
	if kind == "passive_heat" or kind == "batch_hold":
		var card := Rect2(sr.position.x + sr.size.x * 0.66, sr.position.y + sr.size.y * 0.56, sr.size.x * 0.27, sr.size.y * 0.35)
		c.draw_rect(card, Color(CozyTheme.PAPYRUS.r, CozyTheme.PAPYRUS.g, CozyTheme.PAPYRUS.b, 0.94), true)
		c.draw_rect(Rect2(card.position.x, card.end.y - 3.0, card.size.x, 3.0), CozyTheme.ESPRESSO_INK, true)
		c.draw_rect(card, CozyTheme.ESPRESSO_INK, false, 2.0)

		var bar := Rect2(card.position.x + 12.0, card.position.y + 14.0, 16.0, card.size.y - 28.0)
		c.draw_rect(bar, CozyTheme.DUSK_LOW, true)
		c.draw_rect(Rect2(bar.position.x + 2.0, bar.position.y + bar.size.y * 0.14, bar.size.x - 4.0, bar.size.y * 0.26), CozyTheme.MINT, true)
		var fh := bar.size.y * clampf(progress, 0.08, 1.0)
		c.draw_rect(Rect2(bar.position.x + 3.0, bar.end.y - fh, bar.size.x - 6.0, fh), CozyTheme.AMBER if kind == "batch_hold" else CozyTheme.TERRACOTTA_HOVER, true)
		c.draw_rect(bar, CozyTheme.ESPRESSO_INK, false, 2.0)

		var ar := WorldDishCatalog.is_arabic()
		var h_lbl := str(_state.get("heat", "off"))
		if disp != null:
			var top_s := ("جاهز للتقديم!" if kind == "batch_hold" else ("نار: " + h_lbl)) if ar else ("Ready to Serve!" if kind == "batch_hold" else ("Flame: " + h_lbl.capitalize()))
			c.draw_string(disp, Vector2(bar.end.x + 10.0, card.position.y + 32.0), top_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 13, CozyTheme.ESPRESSO_INK)
		if mono != null:
			var pct_s := "%d%%" % int(round(progress * 100.0))
			c.draw_string(mono, Vector2(bar.end.x + 10.0, card.position.y + 52.0), pct_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 14, CozyTheme.NILE_DARK)
			if kind == "passive_heat" and int(_state.get("pan_target", 0)) > 0:
				var st_s := ("تقليب %d/%d" % [int(_state.get("pan_turns", 0)), int(_state.get("pan_target", 0))]) if ar else ("Stir %d/%d" % [int(_state.get("pan_turns", 0)), int(_state.get("pan_target", 0))])
				c.draw_string(disp if disp != null else mono, Vector2(bar.end.x + 10.0, card.position.y + 74.0), st_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 12, CozyTheme.MUTED)

	c.draw_rect(sr.grow(-1.0), CozyTheme.ESPRESSO_INK, false, 2.0)
