class_name TeaWorkspaceArt
extends CookingFeedbackSurface
## Relit 2.5D PBR-lite Tea Workbench surface (Albedo + Normal + Packed AO/Spec/Emissive).
## Preserves all existing drag/drop, circular stir gesture, and state contracts while
## reacting dynamically to time-of-day sunlight, warm Kiosk night lamp, and gas burner firelight.

const RELIGHT_SHADER_PATH := "res://assets/shaders/cozy_workbench_relight.gdshader"
const COUNTER_ALBEDO := "res://assets/ui/workbench/tea/tea_counter_albedo.png"
const COUNTER_NORMAL := "res://assets/ui/workbench/tea/tea_counter_normal.png"
const COUNTER_MASK := "res://assets/ui/workbench/tea/tea_counter_mask.png"
const KETTLE_ALBEDO := "res://assets/ui/workbench/tea/tea_kettle_albedo.png"
const KETTLE_NORMAL := "res://assets/ui/workbench/tea/tea_kettle_normal.png"
const KETTLE_MASK := "res://assets/ui/workbench/tea/tea_kettle_mask.png"
const CUP_ALBEDO := "res://assets/ui/workbench/tea/tea_cup_albedo.png"
const CUP_NORMAL := "res://assets/ui/workbench/tea/tea_cup_normal.png"
const CUP_MASK := "res://assets/ui/workbench/tea/tea_cup_mask.png"

var _stage := "measure"
var _tea := 0
var _sugar := 0
var _fill := 0.0
var _water_ready := false
var accepts: Callable
var transfer: Callable
var drag_source: CookingDragButton
var stir_action: Callable
var _gesture := CircularCookingGesture.new()
var _stir_turns := 0
var _stir_goal := 0
var _spoon_angle := -PI / 3.0
var _minute_of_day := 840 # Default 14:00 afternoon
var _burner_lit := false
var _anim_t := 0.0

# Relit 2.5D sprite nodes
var _bg_rect: TextureRect
var _kettle_rect: TextureRect
var _cup_rect: TextureRect
var _overlay_fx: Control
var _relight_mats: Array[ShaderMaterial] = []

const CUP_CENTER := Vector2(305, 77)
const STIR_INNER := 12.0
const STIR_OUTER := 29.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_relit_layers()


func _build_relit_layers() -> void:
	var shader := load(RELIGHT_SHADER_PATH) as Shader if ResourceLoader.exists(RELIGHT_SHADER_PATH) else null

	_bg_rect = _make_relit_rect(COUNTER_ALBEDO, COUNTER_NORMAL, COUNTER_MASK, shader, 1.0, 0.55, 0.28)
	if _bg_rect != null:
		_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(_bg_rect)

	_kettle_rect = _make_relit_rect(KETTLE_ALBEDO, KETTLE_NORMAL, KETTLE_MASK, shader, 1.25, 0.45, 0.72)
	if _kettle_rect != null:
		_kettle_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(_kettle_rect)

	_cup_rect = _make_relit_rect(CUP_ALBEDO, CUP_NORMAL, CUP_MASK, shader, 1.15, 0.40, 0.78)
	if _cup_rect != null:
		_cup_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(_cup_rect)

	_overlay_fx = Control.new()
	_overlay_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_fx.draw.connect(_draw_dynamic_overlay)
	add_child(_overlay_fx)

	resized.connect(_layout_sprites)
	_apply_lighting_uniforms()


func _make_relit_rect(albedo_p: String, normal_p: String, mask_p: String, shader: Shader, n_str: float, ao_str: float, spec_str: float) -> TextureRect:
	if not ResourceLoader.exists(albedo_p):
		return null
	var tr := TextureRect.new()
	tr.texture = load(albedo_p) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if shader != null:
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
	return tr


func _layout_sprites() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	# Kettle sits right over the brass gas burner on the left (~x: 8%..34%, y: 24%..84%)
	if is_instance_valid(_kettle_rect):
		var kw := minf(size.x * 0.28, size.y * 0.72)
		var kx := size.x * 0.17 - kw * 0.5
		var ky := size.y * 0.50 - kw * 0.5
		_kettle_rect.position = Vector2(kx, ky)
		_kettle_rect.size = Vector2(kw, kw)
		_kettle_rect.pivot_offset = Vector2(kw * 0.5, kw * 0.55)
		_kettle_rect.rotation = -0.18 if (_stage == "heat" and _water_ready) else 0.0

	# Ribbed glass cup sits squarely on the woven straw coaster on the right (~x: 83%)
	if is_instance_valid(_cup_rect):
		var cw := minf(size.x * 0.24, size.y * 0.64)
		var cx := size.x * 0.835 - cw * 0.5
		var cy := size.y * 0.60 - cw * 0.5
		_cup_rect.position = Vector2(cx, cy)
		_cup_rect.size = Vector2(cw, cw)


func set_lighting_for_minute(minute_of_day: int, burner_lit: bool = false) -> void:
	_minute_of_day = clampi(minute_of_day, 0, 1439)
	_burner_lit = burner_lit or (_stage == "heat")
	_apply_lighting_uniforms()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _apply_lighting_uniforms() -> void:
	var hour := float(_minute_of_day) / 60.0
	var sun_dir := Vector3(-0.35, -0.55, 0.75)
	var sun_color := Vector3(1.0, 0.95, 0.85)
	var sun_int := 0.95
	var ambient := Vector3(0.45, 0.43, 0.46)
	var lamp_int := 0.0

	if hour >= 5.0 and hour < 9.0:
		# Dawn / Early morning Cairo golden-rose light from left window
		sun_dir = Vector3(-0.65, -0.35, 0.68)
		sun_color = Vector3(1.0, 0.82, 0.68)
		sun_int = 0.85
		ambient = Vector3(0.38, 0.36, 0.45)
		lamp_int = 0.22
	elif hour >= 9.0 and hour < 16.0:
		# Bright Noon / Afternoon warm Nile sunlight
		sun_dir = Vector3(-0.18, -0.68, 0.72)
		sun_color = Vector3(1.0, 0.96, 0.86)
		sun_int = 1.05
		ambient = Vector3(0.48, 0.46, 0.48)
		lamp_int = 0.0
	elif hour >= 16.0 and hour < 19.5:
		# Golden Sunset along the Nile
		sun_dir = Vector3(0.62, -0.32, 0.70)
		sun_color = Vector3(1.0, 0.66, 0.36)
		sun_int = 0.95
		ambient = Vector3(0.34, 0.28, 0.36)
		lamp_int = 0.48
	else:
		# Cozy Cairo Night: cool moonlight ambient + warm amber overhead kiosk bulb
		sun_dir = Vector3(0.25, -0.50, 0.82)
		sun_color = Vector3(0.36, 0.48, 0.72)
		sun_int = 0.32
		ambient = Vector3(0.16, 0.20, 0.28)
		lamp_int = 0.95

	var flame_int := (1.05 if _water_ready else 0.75) if (_burner_lit or _stage == "heat") else (0.18 if _stage == "brew" else 0.0)

	for mat in _relight_mats:
		mat.set_shader_parameter("sun_dir", sun_dir)
		mat.set_shader_parameter("sun_color", sun_color)
		mat.set_shader_parameter("sun_intensity", sun_int)
		mat.set_shader_parameter("ambient_color", ambient)
		mat.set_shader_parameter("lamp_intensity", lamp_int)
		mat.set_shader_parameter("flame_intensity", flame_int)


func set_stir_progress(turns: int, goal: int) -> void:
	if turns == _stir_turns and goal == _stir_goal:
		return
	_stir_turns = turns
	_stir_goal = goal
	if turns >= goal:
		_gesture.reset()
	queue_redraw()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _surface_point(position: Vector2) -> Vector2:
	var factor := minf(size.x / 360.0, size.y / 126.0)
	if factor <= 0:
		return Vector2(-1000, -1000)
	return (position - (size - Vector2(360, 126) * factor) * 0.5) / factor


func _gui_input(event: InputEvent) -> void:
	if _stage != "brew" or _stir_goal <= 0 or _stir_turns >= _stir_goal or not stir_action.is_valid():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _gesture.begin(_surface_point(event.position), CUP_CENTER, STIR_INNER, STIR_OUTER):
				accept_event()
		elif _gesture.active:
			_gesture.reset()
			accept_event()
			if is_instance_valid(_overlay_fx):
				_overlay_fx.queue_redraw()
	elif event is InputEventMouseMotion and _gesture.active:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_gesture.reset()
			return
		var point := _surface_point(event.position)
		_spoon_angle = (point - CUP_CENTER).angle()
		if _gesture.feed(point):
			stir_action.call()
		accept_event()
		if is_instance_valid(_overlay_fx):
			_overlay_fx.queue_redraw()


func set_state(stage: String, tea: int, sugar: int, fill: float, ready: bool) -> void:
	if [_stage, _tea, _sugar, _fill, _water_ready] == [stage, tea, sugar, fill, ready]:
		return
	_stage = stage
	_tea = tea
	_sugar = sugar
	_fill = fill
	_water_ready = ready
	_layout_sprites()
	_apply_lighting_uniforms()
	queue_redraw()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	_anim_t += delta
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _draw() -> void:
	# Fallback backdrop if textures aren't loaded yet
	if not is_instance_valid(_bg_rect):
		draw_rect(Rect2(Vector2.ZERO, size), CozyTheme.DUSK_CONTAINER, true)


func _draw_dynamic_overlay() -> void:
	if not is_instance_valid(_overlay_fx) or size.x <= 4.0 or size.y <= 4.0:
		return
	var c := _overlay_fx

	# 1. Live flickering gas burner flame ring under the brass kettle when heating!
	var flame_active := _burner_lit or _stage == "heat"
	if flame_active:
		var fx := size.x * 0.168
		var fy := size.y * 0.785
		var pulse_f := 0.90 + 0.10 * sin(_anim_t * 16.0)
		var ring_r := minf(size.x * 0.036, 20.0) * pulse_f
		c.draw_circle(Vector2(fx, fy), ring_r * 1.55, Color(1.0, 0.50, 0.12, 0.22))
		for i in range(6):
			var t_x := lerpf(-ring_r, ring_r, float(i) / 5.0)
			var tip := Vector2(fx + t_x, fy - absf(sin(_anim_t * 11.0 + float(i))) * 4.0)
			c.draw_circle(tip, 3.0, Color(0.26, 0.72, 1.0, 0.72))
			c.draw_circle(tip + Vector2(0, -2.5), 2.0, Color(1.0, 0.82, 0.30, 0.82))

	# 2. Measured tea leaves & sugar scoops in center counter tray (during measure/heat)
	if _stage != "brew" and (_tea > 0 or _sugar > 0):
		var tray_y := size.y * 0.74
		var tea_pos := Vector2(size.x * 0.43, tray_y)
		var sug_pos := Vector2(size.x * 0.58, tray_y)
		for pair in [[tea_pos, _tea, Color("#5A3320"), "شاي" if WorldDishCatalog.is_arabic() else "Tea"], [sug_pos, _sugar, Color("#FFFDF7"), "سكر" if WorldDishCatalog.is_arabic() else "Sugar"]]:
			var pos: Vector2 = pair[0]
			var amt: int = pair[1]
			var col: Color = pair[2]
			c.draw_circle(pos, 22.0, Color(CozyTheme.PAPYRUS.r, CozyTheme.PAPYRUS.g, CozyTheme.PAPYRUS.b, 0.86))
			c.draw_arc(pos, 22.0, 0.0, TAU, 32, CozyTheme.ESPRESSO_INK, 2.0, true)
			for n in range(mini(28, amt * 3)):
				var off := Vector2.from_angle(float(n) * 2.39996) * sqrt(float(n)) * 2.6
				c.draw_circle(pos + off, 2.2, col)

	# 3. Dynamic amber tea liquid inside the ribbed glass cup + cozy steam wisps
	var cup_cx := size.x * 0.835
	var cup_cy := size.y * 0.59
	var liquid_fill := _fill if _stage == "brew" else (0.18 if (_tea > 0 and _stage == "heat") else 0.0)
	if liquid_fill > 0.02:
		var f := clampf(liquid_fill, 0.0, 1.0)
		var bot_w := minf(size.x * 0.056, size.y * 0.145)
		var top_w := lerpf(bot_w, minf(size.x * 0.074, size.y * 0.190), f)
		var max_h := minf(size.y * 0.24, 96.0)
		var ch := max_h * f
		var y_bot := cup_cy + max_h * 0.42
		var y_top := y_bot - ch
		var tea_col := Color(0.74, 0.32, 0.08, 0.56).lerp(Color(0.50, 0.16, 0.04, 0.68), clampf(_fill, 0.0, 1.0))
		var poly := PackedVector2Array([
			Vector2(cup_cx - top_w * 0.5, y_top),
			Vector2(cup_cx + top_w * 0.5, y_top),
			Vector2(cup_cx + bot_w * 0.5, y_bot),
			Vector2(cup_cx - bot_w * 0.5, y_bot),
		])
		c.draw_colored_polygon(poly, tea_col)
		c.draw_line(Vector2(cup_cx - top_w * 0.5, y_top), Vector2(cup_cx + top_w * 0.5, y_top), Color(CozyTheme.AMBER.r, CozyTheme.AMBER.g, CozyTheme.AMBER.b, 0.85), 2.0)

	# Rising cozy steam wisps above kettle (when heating) & cup (when brewing)
	if flame_active or _water_ready:
		for i in range(4):
			var sx := size.x * 0.17 - 12.0 + float(i) * 8.0 + sin(_anim_t * 2.8 + float(i) * 1.4) * 5.0
			var sy := size.y * 0.26 - fmod(_anim_t * 16.0 + float(i) * 9.0, 26.0)
			c.draw_circle(Vector2(sx, sy), 4.0, Color(CozyTheme.IVORY.r, CozyTheme.IVORY.g, CozyTheme.IVORY.b, 0.34))
	if _stage == "brew":
		for i in range(3):
			var sx := cup_cx - 8.0 + float(i) * 8.0 + sin(_anim_t * 2.4 + float(i) * 1.6) * 4.0
			var sy := cup_cy - 26.0 - fmod(_anim_t * 14.0 + float(i) * 8.0, 22.0)
			c.draw_circle(Vector2(sx, sy), 3.5, Color(CozyTheme.IVORY.r, CozyTheme.IVORY.g, CozyTheme.IVORY.b, 0.32))

	# 4. Interactive circular stir guide & spoon during brew stage
	if _stage == "brew" and _stir_goal > 0:
		if _stir_turns < _stir_goal or pulse_fraction("stir") > 0.0:
			c.draw_arc(Vector2(cup_cx, cup_cy - 8.0), 26.0, 0.0, TAU, 36, CozyTheme.AMBER, 2.2, true)
			var ang := _spoon_angle if _gesture.active else _spoon_angle + TAU * (1.0 - pulse_fraction("stir"))
			var tip := Vector2(cup_cx, cup_cy - 8.0) + Vector2.from_angle(ang) * 18.0
			var hdl := tip + Vector2.from_angle(ang) * 24.0
			c.draw_line(tip, hdl, CozyTheme.IVORY, 4.0, true)
			c.draw_circle(tip, 4.5, CozyTheme.AMBER)
		else:
			c.draw_arc(Vector2(cup_cx, cup_cy - 8.0), 28.0, 0.0, TAU, 36, CozyTheme.MINT, 2.6, true)

	# 5. Drop highlight ring & crisp Stitch Espresso Ink stage frame
	if drop_highlight:
		var tgt := Vector2(cup_cx, cup_cy) if _stage == "heat" else Vector2(size.x * 0.50, size.y * 0.72)
		c.draw_arc(tgt, 38.0, 0.0, TAU, 36, CozyTheme.AMBER, 3.0, true)
	c.draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), CozyTheme.ESPRESSO_INK, false, 2.0)


func _can_drop_data(position: Vector2, data: Variant) -> bool:
	if not accepts.is_valid() or not accepts.call(data):
		set_drop_highlight(false)
		return false
	var scale_factor := minf(size.x / 360.0, size.y / 126.0)
	if scale_factor <= 0:
		return false
	var point := (position - (size - Vector2(360, 126) * scale_factor) * 0.5) / scale_factor
	var target := Vector2(55 if data.get("material") == "tea" else 116, 73) if _stage == "measure" else Vector2(305, 77) if _stage == "heat" else Vector2(77, 74)
	var ok := point.distance_to(target) <= (46.0 if _stage != "brew" else 56.0)
	set_drop_highlight(ok)
	return ok


func _drop_data(position: Vector2, data: Variant) -> void:
	set_drop_highlight(false)
	if _can_drop_data(position, data) and transfer.is_valid():
		transfer.call(data)


func _get_drag_data(position: Vector2) -> Variant:
	if not is_instance_valid(drag_source) or drag_source.disabled:
		return null
	var scale_factor := minf(size.x / 360.0, size.y / 126.0)
	if scale_factor <= 0:
		return null
	var point := (position - (size - Vector2(360, 126) * scale_factor) * 0.5) / scale_factor
	var center := Vector2(216, 66) if _stage == "heat" else Vector2(305, 77)
	if point.distance_to(center) > 48:
		return null
	if _stage == "brew" and _stir_turns < _stir_goal and point.distance_to(CUP_CENTER) >= STIR_INNER and point.distance_to(CUP_CENTER) <= STIR_OUTER:
		return null
	var preview := ItemGlyph.new()
	preview.configure(drag_source.preview_definition, str(drag_source.payload.definition_id))
	preview.size = Vector2(64, 64)
	set_drag_preview(preview)
	return drag_source.payload.duplicate(true)
