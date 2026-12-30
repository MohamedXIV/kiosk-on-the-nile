class_name TeaWorkspaceArt
extends CookingFeedbackSurface
## Top-Down Pixel-Art + Aseprite Animated + 2.5D PBR-Lite Relit Tea Workbench.
## 1:1 Equipment-Accurate:
##   - "electric_kettle" (default): matches Kiosk's starter electric `kettle` on its corded power base.
##   - "stovetop_gas": matches `stovetop_tea_pot` placed on `gas_burner`.
## Crisp TEXTURE_FILTER_NEAREST pixel art inspired by Good Coffee, Great Coffee's
## overhead counter layout, locked to exact 16:9 aspect ratio (zero stretching!)
## with subtle form-only Normal/AO relighting for Noon / Sunset / Cairo Night.

const RELIGHT_SHADER_PATH := "res://assets/shaders/cozy_workbench_relight.gdshader"
const COUNTER_ASPECT := 336.0 / 189.0 # Exact 16:9 pixel-art canvas aspect ratio (zero distortion!)

# 1:1 Electric Kettle Counter & Kettle (default Kiosk starter `kettle`)
const ELECTRIC_COUNTER_ALBEDO := "res://assets/ui/workbench/tea/tea_electric_counter_albedo.png"
const ELECTRIC_COUNTER_NORMAL := "res://assets/ui/workbench/tea/tea_electric_counter_normal.png"
const ELECTRIC_COUNTER_MASK := "res://assets/ui/workbench/tea/tea_electric_counter_mask.png"

const ELECTRIC_KETTLE_SHEET := "res://assets/ui/workbench/tea/electric_kettle_sheet.png"
const ELECTRIC_KETTLE_SHEET_NORMAL := "res://assets/ui/workbench/tea/electric_kettle_sheet_normal.png"
const ELECTRIC_KETTLE_SHEET_MASK := "res://assets/ui/workbench/tea/electric_kettle_sheet_mask.png"

# Stovetop Brass Tea Pot + Gas Burner (for `stovetop_tea_pot` on `gas_burner`)
const COUNTER_ALBEDO := "res://assets/ui/workbench/tea/tea_counter_albedo.png"
const COUNTER_NORMAL := "res://assets/ui/workbench/tea/tea_counter_normal.png"
const COUNTER_MASK := "res://assets/ui/workbench/tea/tea_counter_mask.png"

const KETTLE_SHEET := "res://assets/ui/workbench/tea/tea_kettle_sheet.png"
const KETTLE_SHEET_NORMAL := "res://assets/ui/workbench/tea/tea_kettle_sheet_normal.png"
const KETTLE_SHEET_MASK := "res://assets/ui/workbench/tea/tea_kettle_sheet_mask.png"

# Shared Egyptian Ribbed Glass Cup + Animated Flame & Steam
const CUP_SHEET := "res://assets/ui/workbench/tea/tea_cup_sheet.png"
const CUP_SHEET_NORMAL := "res://assets/ui/workbench/tea/tea_cup_sheet_normal.png"
const CUP_SHEET_MASK := "res://assets/ui/workbench/tea/tea_cup_sheet_mask.png"

const FLAME_SHEET := "res://assets/ui/workbench/tea/tea_flame_sheet.png"
const STEAM_SHEET := "res://assets/ui/workbench/tea/tea_steam_sheet.png"

# Backward-compatible asset aliases
const KETTLE_ALBEDO := KETTLE_SHEET
const KETTLE_NORMAL := KETTLE_SHEET_NORMAL
const KETTLE_MASK := KETTLE_SHEET_MASK
const CUP_ALBEDO := CUP_SHEET
const CUP_NORMAL := CUP_SHEET_NORMAL
const CUP_MASK := CUP_SHEET_MASK

var _apparatus := "electric_kettle"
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
var _minute_of_day := 840
var _burner_lit := false
var _anim_t := 0.0

# Crisp nearest-neighbor Aseprite pixel-art sprite layers
var _bg_rect: TextureRect
var _flame_rect: TextureRect
var _flame_atlas: AtlasTexture
var _kettle_rect: TextureRect
var _kettle_atlas: AtlasTexture
var _cup_rect: TextureRect
var _cup_atlas: AtlasTexture
var _steam_kettle_rect: TextureRect
var _steam_kettle_atlas: AtlasTexture
var _steam_cup_rect: TextureRect
var _steam_cup_atlas: AtlasTexture
var _overlay_fx: Control
var _relight_mats: Array[ShaderMaterial] = []

const CUP_CENTER := Vector2(305, 77)
const STIR_INNER := 12.0
const STIR_OUTER := 29.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_pixel_layers()


func _stage_rect() -> Rect2:
	# Exact 16:9 aspect-locked rect centered inside the control so pixel art NEVER stretches or squishes!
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
	var use_elec := _apparatus == "electric_kettle" and ResourceLoader.exists(ELECTRIC_COUNTER_ALBEDO)
	var bg_a := ELECTRIC_COUNTER_ALBEDO if use_elec else COUNTER_ALBEDO
	var bg_n := ELECTRIC_COUNTER_NORMAL if use_elec else COUNTER_NORMAL
	var bg_m := ELECTRIC_COUNTER_MASK if use_elec else COUNTER_MASK

	# 1. Top-down pixel-art wooden counter (subtle form normal = 0.36, clean AO = 0.22, zero stretching!)
	_bg_rect = _make_relit_rect(bg_a, bg_n, bg_m, shader, 0.36, 0.22, 0.16)
	if _bg_rect != null:
		_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(_bg_rect)

	# 2. Aseprite 6-frame animated pixel-art gas burner flame ring (used only for stovetop_gas!)
	if ResourceLoader.exists(FLAME_SHEET):
		_flame_atlas = AtlasTexture.new()
		_flame_atlas.atlas = load(FLAME_SHEET) as Texture2D
		_flame_atlas.region = Rect2(0, 0, 48, 48)
		_flame_rect = TextureRect.new()
		_flame_rect.texture = _flame_atlas
		_flame_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_flame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_flame_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_flame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flame_rect.visible = false
		add_child(_flame_rect)

	# 3. Aseprite 4-frame animated pixel-art electric kettle (or stovetop brass kettle), gentle form normal!
	var k_a := ELECTRIC_KETTLE_SHEET if (use_elec and ResourceLoader.exists(ELECTRIC_KETTLE_SHEET)) else KETTLE_SHEET
	var k_n := ELECTRIC_KETTLE_SHEET_NORMAL if (use_elec and ResourceLoader.exists(ELECTRIC_KETTLE_SHEET_NORMAL)) else KETTLE_SHEET_NORMAL
	var k_m := ELECTRIC_KETTLE_SHEET_MASK if (use_elec and ResourceLoader.exists(ELECTRIC_KETTLE_SHEET_MASK)) else KETTLE_SHEET_MASK
	_kettle_rect = _make_relit_atlas_rect(k_a, k_n, k_m, shader, Rect2(0, 0, 96, 96), 0.46, 0.25, 0.42)
	if _kettle_rect != null:
		_kettle_atlas = _kettle_rect.texture as AtlasTexture
		add_child(_kettle_rect)

	# 4. Aseprite 5-frame animated pixel-art ribbed glass tea cup (gentle form normal!)
	_cup_rect = _make_relit_atlas_rect(CUP_SHEET, CUP_SHEET_NORMAL, CUP_SHEET_MASK, shader, Rect2(0, 0, 64, 64), 0.42, 0.22, 0.46)
	if _cup_rect != null:
		_cup_atlas = _cup_rect.texture as AtlasTexture
		add_child(_cup_rect)

	# 5. Aseprite 6-frame animated cozy pixel steam above kettle & cup
	if ResourceLoader.exists(STEAM_SHEET):
		var st_tex := load(STEAM_SHEET) as Texture2D
		_steam_kettle_atlas = AtlasTexture.new()
		_steam_kettle_atlas.atlas = st_tex
		_steam_kettle_atlas.region = Rect2(0, 0, 32, 48)
		_steam_kettle_rect = _make_simple_pixel_rect(_steam_kettle_atlas)
		_steam_kettle_rect.visible = false
		add_child(_steam_kettle_rect)

		_steam_cup_atlas = AtlasTexture.new()
		_steam_cup_atlas.atlas = st_tex
		_steam_cup_atlas.region = Rect2(64, 0, 32, 48)
		_steam_cup_rect = _make_simple_pixel_rect(_steam_cup_atlas)
		_steam_cup_rect.visible = false
		add_child(_steam_cup_rect)

	# 6. Top HUD/interactive overlay (dose badges on bins, stir ring, mini brew gauge)
	_overlay_fx = Control.new()
	_overlay_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_fx.draw.connect(_draw_dynamic_overlay)
	add_child(_overlay_fx)

	resized.connect(_layout_sprites)
	_apply_lighting_uniforms()


func set_apparatus(kind: String) -> void:
	var target := "stovetop_gas" if kind == "stovetop_gas" else "electric_kettle"
	if target == _apparatus:
		return
	_apparatus = target
	var use_elec := _apparatus == "electric_kettle" and ResourceLoader.exists(ELECTRIC_COUNTER_ALBEDO)
	if is_instance_valid(_bg_rect):
		var bg_a := ELECTRIC_COUNTER_ALBEDO if use_elec else COUNTER_ALBEDO
		var bg_n := ELECTRIC_COUNTER_NORMAL if use_elec else COUNTER_NORMAL
		var bg_m := ELECTRIC_COUNTER_MASK if use_elec else COUNTER_MASK
		if ResourceLoader.exists(bg_a):
			_bg_rect.texture = load(bg_a) as Texture2D
		var bg_mat := _bg_rect.material as ShaderMaterial
		if bg_mat != null:
			if ResourceLoader.exists(bg_n):
				bg_mat.set_shader_parameter("normal_tex", load(bg_n))
			if ResourceLoader.exists(bg_m):
				bg_mat.set_shader_parameter("mask_tex", load(bg_m))
	if is_instance_valid(_kettle_rect) and _kettle_atlas != null:
		var k_a := ELECTRIC_KETTLE_SHEET if (use_elec and ResourceLoader.exists(ELECTRIC_KETTLE_SHEET)) else KETTLE_SHEET
		var k_n := ELECTRIC_KETTLE_SHEET_NORMAL if (use_elec and ResourceLoader.exists(ELECTRIC_KETTLE_SHEET_NORMAL)) else KETTLE_SHEET_NORMAL
		var k_m := ELECTRIC_KETTLE_SHEET_MASK if (use_elec and ResourceLoader.exists(ELECTRIC_KETTLE_SHEET_MASK)) else KETTLE_SHEET_MASK
		if ResourceLoader.exists(k_a):
			_kettle_atlas.atlas = load(k_a) as Texture2D
		var k_mat := _kettle_rect.material as ShaderMaterial
		if k_mat != null:
			if ResourceLoader.exists(k_n):
				k_mat.set_shader_parameter("normal_tex", load(k_n))
			if ResourceLoader.exists(k_m):
				k_mat.set_shader_parameter("mask_tex", load(k_m))
	_layout_sprites()
	_apply_lighting_uniforms()
	_update_aseprite_frames()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func apparatus() -> String:
	return _apparatus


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


func _layout_sprites() -> void:
	if size.x <= 4.0 or size.y <= 4.0:
		return
	var sr := _stage_rect()
	if is_instance_valid(_bg_rect):
		_bg_rect.position = sr.position
		_bg_rect.size = sr.size

	var is_elec := _apparatus == "electric_kettle"
	# Electric corded dock center: (18.5%, 75.5%) inside 16:9 stage; Gas stove center: (18.5%, 64.5%)
	var stove_c := sr.position + Vector2(sr.size.x * 0.185, sr.size.y * (0.745 if is_elec else 0.645))

	if is_instance_valid(_flame_rect):
		var fw := sr.size.y * 0.34
		_flame_rect.position = stove_c - Vector2(fw * 0.5, fw * 0.50)
		_flame_rect.size = Vector2(fw, fw)

	if is_instance_valid(_kettle_rect):
		var kw := sr.size.y * (0.41 if is_elec else 0.44)
		var y_off := 0.58 if is_elec else 0.62
		_kettle_rect.position = stove_c - Vector2(kw * 0.48, kw * y_off)
		_kettle_rect.size = Vector2(kw, kw)
		_kettle_rect.pivot_offset = Vector2(kw * 0.5, kw * 0.55)
		_kettle_rect.rotation = -0.14 if (_stage == "heat" and _water_ready) else 0.0

	if is_instance_valid(_steam_kettle_rect):
		var sw := sr.size.y * 0.17
		_steam_kettle_rect.position = stove_c - Vector2(sw * (1.15 if is_elec else 0.85), sw * (1.85 if is_elec else 2.15))
		_steam_kettle_rect.size = Vector2(sw, sw * 1.45)

	# First dashed serving mat is centered at ~ (49%, 73%) inside 16:9 stage
	var mat1_c := sr.position + Vector2(sr.size.x * (0.49 if is_elec else 0.485), sr.size.y * (0.73 if is_elec else 0.725))
	if is_instance_valid(_cup_rect):
		var cw := sr.size.y * 0.33
		_cup_rect.position = mat1_c - Vector2(cw * 0.5, cw * 0.56)
		_cup_rect.size = Vector2(cw, cw)

	if is_instance_valid(_steam_cup_rect):
		var scw := sr.size.y * 0.15
		_steam_cup_rect.position = mat1_c - Vector2(scw * 0.5, scw * 2.05)
		_steam_cup_rect.size = Vector2(scw, scw * 1.45)


func _update_aseprite_frames() -> void:
	var heat_active := _burner_lit or _stage == "heat"
	var is_elec := _apparatus == "electric_kettle"

	if is_instance_valid(_flame_rect) and _flame_atlas != null:
		_flame_rect.visible = (not is_elec) and heat_active
		if _flame_rect.visible:
			var fi := int(floor(_anim_t * 9.0)) % 6
			_flame_atlas.region = Rect2(fi * 48, 0, 48, 48)

	if _kettle_atlas != null:
		var ki := 0
		if is_elec:
			if _water_ready:
				ki = 3 # Mint LED ready + subtle steam glint!
			elif heat_active:
				ki = 1 + (int(floor(_anim_t * 5.0)) % 2) # Red-amber LED heating / rolling boil
		else:
			if heat_active:
				ki = 1 + (int(floor(_anim_t * (7.0 if _water_ready else 4.0))) % 3)
		_kettle_atlas.region = Rect2(ki * 96, 0, 96, 96)

	if _cup_atlas != null:
		var ci := 0
		if _stage == "brew":
			if _fill >= 0.75 and (_stir_turns >= _stir_goal or _water_ready):
				ci = 4 # Brewed Egyptian tea + fresh pixel mint leaf!
			elif _fill >= 0.55:
				ci = 3
			elif _fill >= 0.28:
				ci = 2
			else:
				ci = 1
		elif _stage == "heat" and _tea > 0:
			ci = 1
		_cup_atlas.region = Rect2(ci * 64, 0, 64, 64)

	if is_instance_valid(_steam_kettle_rect) and _steam_kettle_atlas != null:
		_steam_kettle_rect.visible = heat_active or _water_ready
		if _steam_kettle_rect.visible:
			var si := int(floor(_anim_t * 7.0)) % 6
			_steam_kettle_atlas.region = Rect2(si * 32, 0, 32, 48)

	if is_instance_valid(_steam_cup_rect) and _steam_cup_atlas != null:
		_steam_cup_rect.visible = (_stage == "brew")
		if _steam_cup_rect.visible:
			var sci := (int(floor(_anim_t * 6.0)) + 2) % 6
			_steam_cup_atlas.region = Rect2(sci * 32, 0, 32, 48)


func set_lighting_for_minute(minute_of_day: int, burner_lit: bool = false) -> void:
	_minute_of_day = clampi(minute_of_day, 0, 1439)
	_burner_lit = burner_lit or (_stage == "heat")
	_apply_lighting_uniforms()
	_update_aseprite_frames()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _apply_lighting_uniforms() -> void:
	var hour := float(_minute_of_day) / 60.0
	var sun_dir := Vector3(-0.30, -0.55, 0.78)
	var sun_color := Vector3(1.0, 0.96, 0.88)
	var sun_int := 0.92
	var ambient := Vector3(0.54, 0.52, 0.54)
	var lamp_int := 0.0

	if hour >= 5.0 and hour < 9.0:
		sun_dir = Vector3(-0.62, -0.35, 0.70)
		sun_color = Vector3(1.0, 0.84, 0.70)
		sun_int = 0.82
		ambient = Vector3(0.48, 0.46, 0.52)
		lamp_int = 0.20
	elif hour >= 9.0 and hour < 16.0:
		# Bright inviting overhead Noon daylight (Good Coffee, Great Coffee clarity!)
		sun_dir = Vector3(-0.18, -0.55, 0.82)
		sun_color = Vector3(1.0, 0.98, 0.92)
		sun_int = 0.58
		ambient = Vector3(0.48, 0.46, 0.47)
		lamp_int = 0.0
	elif hour >= 16.0 and hour < 19.5:
		sun_dir = Vector3(0.58, -0.34, 0.74)
		sun_color = Vector3(1.0, 0.68, 0.38)
		sun_int = 0.86
		ambient = Vector3(0.42, 0.36, 0.44)
		lamp_int = 0.45
	else:
		# Cozy Cairo Night: cool moonlight + warm amber overhead lamp
		sun_dir = Vector3(0.25, -0.45, 0.85)
		sun_color = Vector3(0.42, 0.54, 0.78)
		sun_int = 0.34
		ambient = Vector3(0.24, 0.28, 0.38)
		lamp_int = 0.90

	# Electric kettle has NO open gas flame (relying on emissive LED + overhead lamp); gas burner casts warm firelight!
	var flame_int := 0.0
	if _apparatus == "stovetop_gas":
		flame_int = (1.10 if _water_ready else 0.82) if (_burner_lit or _stage == "heat") else (0.20 if _stage == "brew" else 0.0)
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
	_update_aseprite_frames()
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
	_update_aseprite_frames()
	queue_redraw()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	_anim_t += delta
	_update_aseprite_frames()
	if is_instance_valid(_overlay_fx):
		_overlay_fx.queue_redraw()


func _draw() -> void:
	# Warm Dusk framing around the exact 16:9 pixel-art stage so there is zero stretching
	draw_rect(Rect2(Vector2.ZERO, size), CozyTheme.DUSK_LOW, true)


func _draw_dynamic_overlay() -> void:
	if not is_instance_valid(_overlay_fx) or size.x <= 4.0 or size.y <= 4.0:
		return
	var c := _overlay_fx
	var sr := _stage_rect()
	var disp := CozyTheme.display_font()
	var mono := CozyTheme.mono_font()
	var is_elec := _apparatus == "electric_kettle"

	# 1. Crisp Stitch dose badges pinned cleanly below the overhead Tea & Sugar bins!
	var tea_bin := sr.position + Vector2(sr.size.x * (0.415 if is_elec else 0.34), sr.size.y * (0.49 if is_elec else 0.42))
	var sug_bin := sr.position + Vector2(sr.size.x * (0.565 if is_elec else 0.51), sr.size.y * (0.49 if is_elec else 0.42))
	for pair in [
		[tea_bin, ("شاي x%d" % _tea) if WorldDishCatalog.is_arabic() else ("Tea x%d" % _tea), _tea > 0],
		[sug_bin, ("سكر x%d" % _sugar) if WorldDishCatalog.is_arabic() else ("Sugar x%d" % _sugar), _sugar > 0],
	]:
		var pos: Vector2 = pair[0]
		var txt: String = pair[1]
		var active: bool = pair[2]
		var pill := Rect2(pos.x - 36.0, pos.y - 11.0, 72.0, 22.0)
		c.draw_rect(pill, CozyTheme.AMBER if active else CozyTheme.PAPYRUS, true)
		c.draw_rect(pill, CozyTheme.ESPRESSO_INK, false, 2.0)
		if disp != null:
			c.draw_string(disp, Vector2(pill.position.x + 4.0, pill.position.y + 15.0), txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x - 8.0, 12, CozyTheme.ESPRESSO_INK)

	# 2. Good-Coffee-style Zoomed Mini Brew/Temp Gauge Card in the right serving slot when heating/brewing!
	if _stage == "heat" or _stage == "brew":
		var card := Rect2(sr.position.x + sr.size.x * 0.66, sr.position.y + sr.size.y * 0.55, sr.size.x * 0.27, sr.size.y * 0.36)
		c.draw_rect(card, Color(CozyTheme.PAPYRUS.r, CozyTheme.PAPYRUS.g, CozyTheme.PAPYRUS.b, 0.94), true)
		c.draw_rect(Rect2(card.position.x, card.end.y - 3.0, card.size.x, 3.0), CozyTheme.ESPRESSO_INK, true)
		c.draw_rect(card, CozyTheme.ESPRESSO_INK, false, 2.0)

		# Vertical thermometer / steep meter with green/amber sweet zone
		var bar := Rect2(card.position.x + 12.0, card.position.y + 14.0, 16.0, card.size.y - 28.0)
		c.draw_rect(bar, CozyTheme.DUSK_LOW, true)
		var sweet_bar := Rect2(bar.position.x + 2.0, bar.position.y + bar.size.y * 0.14, bar.size.x - 4.0, bar.size.y * 0.26)
		c.draw_rect(sweet_bar, CozyTheme.MINT, true)
		var fh := bar.size.y * clampf(_fill, 0.08, 1.0)
		c.draw_rect(Rect2(bar.position.x + 3.0, bar.end.y - fh, bar.size.x - 6.0, fh), CozyTheme.AMBER if _water_ready else CozyTheme.TERRACOTTA_HOVER, true)
		c.draw_rect(bar, CozyTheme.ESPRESSO_INK, false, 2.0)

		if disp != null:
			var lbl := ("مظبوط!" if _water_ready else ("بيغلي..." if _stage == "heat" else "تخمير...")) if WorldDishCatalog.is_arabic() else ("Perfect!" if _water_ready else ("Boiling..." if _stage == "heat" else "Steeping..."))
			c.draw_string(disp, Vector2(bar.end.x + 10.0, card.position.y + 32.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 13, CozyTheme.ESPRESSO_INK)
		if mono != null:
			var pct_s := "%d%%" % int(round(clampf(_fill, 0.0, 1.0) * 100.0))
			c.draw_string(mono, Vector2(bar.end.x + 10.0, card.position.y + 52.0), pct_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 14, CozyTheme.NILE_DARK)
			if _stage == "brew" and _stir_goal > 0:
				var st_s := ("تقليب %d/%d" % [_stir_turns, _stir_goal]) if WorldDishCatalog.is_arabic() else ("Stir %d/%d" % [_stir_turns, _stir_goal])
				c.draw_string(disp if disp != null else mono, Vector2(bar.end.x + 10.0, card.position.y + 74.0), st_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 12, CozyTheme.MUTED)

	# 3. Interactive circular stir guide right over the cup in the first dashed mat
	var mat1_c := sr.position + Vector2(sr.size.x * (0.49 if is_elec else 0.485), sr.size.y * 0.71)
	if _stage == "brew" and _stir_goal > 0:
		if _stir_turns < _stir_goal or pulse_fraction("stir") > 0.0:
			c.draw_arc(mat1_c, 26.0, 0.0, TAU, 32, CozyTheme.AMBER, 2.5, true)
			var ang := _spoon_angle if _gesture.active else _spoon_angle + TAU * (1.0 - pulse_fraction("stir"))
			var tip := mat1_c + Vector2.from_angle(ang) * 16.0
			var hdl := tip + Vector2.from_angle(ang) * 20.0
			c.draw_line(tip, hdl, CozyTheme.IVORY, 4.0, true)
			c.draw_circle(tip, 4.0, CozyTheme.AMBER)
		else:
			c.draw_arc(mat1_c, 28.0, 0.0, TAU, 32, CozyTheme.MINT, 2.8, true)

	# 4. Crisp Stitch Espresso Ink border around the 16:9 stage
	c.draw_rect(sr.grow(-1.0), CozyTheme.ESPRESSO_INK, false, 2.0)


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
