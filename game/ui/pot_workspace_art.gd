class_name PotWorkspaceArt
extends CookingFeedbackSurface
## Top-Down Pixel-Art + Aseprite Animated + 2.5D PBR-Lite Relit Egyptian Ful Pot Workbench.
## 1:1 Equipment-Accurate (`gas_burner` + `ful_pot`) + Modular `WorkbenchBinRail`.

const RELIGHT_SHADER_PATH := "res://assets/shaders/cozy_workbench_relight.gdshader"
const COUNTER_ASPECT := 336.0 / 189.0

const GAS_COUNTER_ALBEDO := "res://assets/ui/workbench/gas_burner/gas_counter_albedo.png"
const GAS_COUNTER_NORMAL := "res://assets/ui/workbench/gas_burner/gas_counter_normal.png"
const GAS_COUNTER_MASK := "res://assets/ui/workbench/gas_burner/gas_counter_mask.png"

const POT_SHEET := "res://assets/ui/workbench/gas_burner/ful_pot_sheet.png"
const POT_SHEET_NORMAL := "res://assets/ui/workbench/gas_burner/ful_pot_sheet_normal.png"
const POT_SHEET_MASK := "res://assets/ui/workbench/gas_burner/ful_pot_sheet_mask.png"

const FLAME_SHEET := "res://assets/ui/workbench/tea/tea_flame_sheet.png"
const STEAM_SHEET := "res://assets/ui/workbench/tea/tea_steam_sheet.png"

const SURFACE := Vector2(360, 136)
const POT := Vector2(180, 61)

var accepts: Callable
var transfer: Callable
var _state: Dictionary = {}
var _minute_of_day := 840
var _anim_t := 0.0

var _bg_rect: TextureRect
var _bin_rail: WorkbenchBinRail
var _flame_rect: TextureRect
var _flame_atlas: AtlasTexture
var _pot_rect: TextureRect
var _pot_atlas: AtlasTexture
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

	_bg_rect = _make_relit_rect(GAS_COUNTER_ALBEDO, GAS_COUNTER_NORMAL, GAS_COUNTER_MASK, shader, 0.36, 0.22, 0.16)
	if _bg_rect != null:
		add_child(_bg_rect)

	_bin_rail = WorkbenchBinRail.new()
	add_child(_bin_rail)

	if ResourceLoader.exists(FLAME_SHEET):
		_flame_atlas = AtlasTexture.new()
		_flame_atlas.atlas = load(FLAME_SHEET) as Texture2D
		_flame_atlas.region = Rect2(0, 0, 48, 48)
		_flame_rect = _make_simple_pixel_rect(_flame_atlas)
		_flame_rect.visible = false
		add_child(_flame_rect)

	_pot_rect = _make_relit_atlas_rect(POT_SHEET, POT_SHEET_NORMAL, POT_SHEET_MASK, shader, Rect2(0, 0, 96, 96), 0.46, 0.24, 0.46)
	if _pot_rect != null:
		_pot_atlas = _pot_rect.texture as AtlasTexture
		add_child(_pot_rect)

	if ResourceLoader.exists(STEAM_SHEET):
		_steam_atlas = AtlasTexture.new()
		_steam_atlas.atlas = load(STEAM_SHEET) as Texture2D
		_steam_atlas.region = Rect2(0, 0, 32, 48)
		_steam_rect = _make_simple_pixel_rect(_steam_atlas)
		_steam_rect.visible = false
		add_child(_steam_rect)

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

	var burner_c := sr.position + Vector2(sr.size.x * 0.185, sr.size.y * 0.745)
	if is_instance_valid(_flame_rect):
		var fw := sr.size.y * 0.34
		_flame_rect.position = burner_c - Vector2(fw * 0.5, fw * 0.50)
		_flame_rect.size = Vector2(fw, fw)

	if is_instance_valid(_pot_rect):
		var pw := sr.size.y * 0.44
		# During prepare/soak, pot rests on the center dashed prep mat; on stove when passive_heat/batch_hold
		var kind := str(_state.get("kind", "prepare"))
		var pot_c := sr.position + Vector2(sr.size.x * 0.49, sr.size.y * 0.73) if kind in ["prepare", "soak"] else burner_c
		_pot_rect.position = pot_c - Vector2(pw * 0.5, pw * 0.5)
		_pot_rect.size = Vector2(pw, pw)
		_pot_rect.visible = (kind != "transfer")

	if is_instance_valid(_steam_rect):
		var sw := sr.size.y * 0.18
		_steam_rect.position = burner_c - Vector2(sw * 0.5, sw * 1.85)
		_steam_rect.size = Vector2(sw, sw * 1.45)


func _heat_level_ratio() -> float:
	var h := str(_state.get("heat", "off"))
	return 0.0 if h == "off" else (0.45 if h == "low" else (0.78 if h == "medium" else 1.15))


func _update_aseprite_frames() -> void:
	var kind := str(_state.get("kind", "prepare"))
	var heat_r := _heat_level_ratio()
	var heat_on := heat_r > 0.0 and kind in ["passive_heat", "batch_hold"]

	if is_instance_valid(_pot_rect):
		_pot_rect.visible = (kind != "transfer")
	if is_instance_valid(_flame_rect) and _flame_atlas != null:
		_flame_rect.visible = heat_on
		if heat_on:
			var fi := int(floor(_anim_t * (7.0 + heat_r * 5.0))) % 6
			_flame_atlas.region = Rect2(fi * 48, 0, 48, 48)

	if _pot_atlas != null:
		var pi := 0
		if kind == "batch_hold":
			pi = 3 # Hot copper shimmer!
		elif heat_on:
			pi = 1 + (int(floor(_anim_t * 5.0)) % 2) # Simmer A/B bubbles
		_pot_atlas.region = Rect2(pi * 96, 0, 96, 96)

	if is_instance_valid(_steam_rect) and _steam_atlas != null:
		_steam_rect.visible = heat_on and (kind == "passive_heat" or str(_state.get("temperature", "hot")) == "hot")
		if _steam_rect.visible:
			var si := int(floor(_anim_t * 6.0)) % 6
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


func update_state(value: Dictionary) -> void:
	if _state == value:
		return
	_state = value.duplicate(true)
	var h := str(_state.get("heat", "off"))
	set_ambient_heat(h != "off" and str(_state.get("kind", "")) in ["passive_heat", "batch_hold"])
	_layout_sprites()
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
	var burner_c := sr.position + Vector2(sr.size.x * 0.185, sr.size.y * 0.745)
	var hit_visual := position.distance_to(burner_c) <= sr.size.y * 0.28
	var hit_legacy := Rect2(112, 35, 136, 93).has_point(_point(position))
	var ok: bool = _state.get("kind") == "transfer" and (hit_visual or hit_legacy) and accepts.is_valid() and bool(accepts.call(data))
	set_drop_highlight(ok)
	return ok


func _drop_data(position: Vector2, data: Variant) -> void:
	set_drop_highlight(false)
	if _can_drop_data(position, data) and transfer.is_valid():
		pulse("clink")
		transfer.call(data)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CozyTheme.DUSK_LOW, true)


func _draw_dynamic_overlay() -> void:
	if not is_instance_valid(_overlay_fx) or size.x <= 4.0 or size.y <= 4.0:
		return
	var c := _overlay_fx
	var sr := _stage_rect()
	var burner_c := sr.position + Vector2(sr.size.x * 0.185, sr.size.y * 0.745)
	var kind := str(_state.get("kind", "prepare"))
	var disp := CozyTheme.display_font()
	var mono := CozyTheme.mono_font()

	if kind == "transfer" or drop_highlight:
		c.draw_arc(burner_c, sr.size.y * 0.20, 0.0, TAU, 32, CozyTheme.AMBER, 3.0, true)

	# Good-Coffee-style Zoomed Simmer / Hold Gauge Card in the right dashed mat!
	if kind in ["soak", "passive_heat", "batch_hold"]:
		var card := Rect2(sr.position.x + sr.size.x * 0.66, sr.position.y + sr.size.y * 0.56, sr.size.x * 0.27, sr.size.y * 0.35)
		c.draw_rect(card, Color(CozyTheme.PAPYRUS.r, CozyTheme.PAPYRUS.g, CozyTheme.PAPYRUS.b, 0.94), true)
		c.draw_rect(Rect2(card.position.x, card.end.y - 3.0, card.size.x, 3.0), CozyTheme.ESPRESSO_INK, true)
		c.draw_rect(card, CozyTheme.ESPRESSO_INK, false, 2.0)

		var ratio := 1.0 if kind == "batch_hold" else clampf(float(_state.get("ratio", 0.0)), 0.0, 1.0)
		var bar := Rect2(card.position.x + 12.0, card.position.y + 14.0, 16.0, card.size.y - 28.0)
		c.draw_rect(bar, CozyTheme.DUSK_LOW, true)
		c.draw_rect(Rect2(bar.position.x + 2.0, bar.position.y + bar.size.y * 0.14, bar.size.x - 4.0, bar.size.y * 0.26), CozyTheme.MINT, true)
		var fh := bar.size.y * clampf(ratio, 0.08, 1.0)
		c.draw_rect(Rect2(bar.position.x + 3.0, bar.end.y - fh, bar.size.x - 6.0, fh), CozyTheme.AMBER if kind == "batch_hold" else CozyTheme.TERRACOTTA_HOVER, true)
		c.draw_rect(bar, CozyTheme.ESPRESSO_INK, false, 2.0)

		var ar := WorldDishCatalog.is_arabic()
		if disp != null:
			var top_s := ("فول جاهز!" if kind == "batch_hold" else ("تدميس..." if kind == "passive_heat" else "نقع الفول...")) if ar else ("Ful Ready!" if kind == "batch_hold" else ("Simmering..." if kind == "passive_heat" else "Soaking..."))
			c.draw_string(disp, Vector2(bar.end.x + 10.0, card.position.y + 32.0), top_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 13, CozyTheme.ESPRESSO_INK)
		if mono != null:
			var pct_s := "%d%%" % int(round(ratio * 100.0))
			c.draw_string(mono, Vector2(bar.end.x + 10.0, card.position.y + 52.0), pct_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 14, CozyTheme.NILE_DARK)
			var portions := int(_state.get("portions", 0))
			var tot := int(_state.get("total", portions))
			var sub_s := ("%d/%d حصة" % [portions, tot]) if ar else ("%d/%d serv." % [portions, tot])
			c.draw_string(disp if disp != null else mono, Vector2(bar.end.x + 10.0, card.position.y + 74.0), sub_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 12, CozyTheme.MUTED)

	c.draw_rect(sr.grow(-1.0), CozyTheme.ESPRESSO_INK, false, 2.0)
