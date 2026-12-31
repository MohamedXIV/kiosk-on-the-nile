class_name FryerWorkspaceArt
extends CookingFeedbackSurface
## Top-Down Pixel-Art + Aseprite Animated + 2.5D PBR-Lite Relit Electric Deep Fryer Workbench.
## 1:1 Equipment-Accurate (`fryer`) + Modular `WorkbenchBinRail`.
## Visualizes only the current batch state; RecipeWorkflow owns all state.

signal bin_added(material_id: String)

const RELIGHT_SHADER_PATH := "res://assets/shaders/cozy_workbench_relight.gdshader"
const COUNTER_ASPECT := 336.0 / 189.0

const COUNTER_ALBEDO := "res://assets/ui/workbench/fryer/fryer_counter_albedo.png"
const COUNTER_NORMAL := "res://assets/ui/workbench/fryer/fryer_counter_normal.png"
const COUNTER_MASK := "res://assets/ui/workbench/fryer/fryer_counter_mask.png"

const BASKET_SHEET := "res://assets/ui/workbench/fryer/fryer_basket_sheet.png"
const BASKET_NORMAL := "res://assets/ui/workbench/fryer/fryer_basket_sheet_normal.png"
const BASKET_MASK := "res://assets/ui/workbench/fryer/fryer_basket_sheet_mask.png"

const STEAM_SHEET := "res://assets/ui/workbench/tea/tea_steam_sheet.png"

var accepts: Callable
var transfer: Callable
var _state: Dictionary = {}
var _minute_of_day := 840
var _anim_t := 0.0

var _bg_rect: TextureRect
var _bin_rail: WorkbenchBinRail
var _basket_rect: TextureRect
var _basket_atlas: AtlasTexture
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

	_bg_rect = _make_relit_rect(COUNTER_ALBEDO, COUNTER_NORMAL, COUNTER_MASK, shader, 0.36, 0.22, 0.16)
	if _bg_rect != null:
		add_child(_bg_rect)

	_bin_rail = WorkbenchBinRail.new()
	_bin_rail.bin_clicked.connect(func(bid: String): bin_added.emit(bid))
	add_child(_bin_rail)

	_basket_rect = _make_relit_atlas_rect(BASKET_SHEET, BASKET_NORMAL, BASKET_MASK, shader, Rect2(0, 0, 96, 96), 0.42, 0.22, 0.34)
	if _basket_rect != null:
		_basket_atlas = _basket_rect.texture as AtlasTexture
		add_child(_basket_rect)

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


func _vat_center(sr: Rect2) -> Vector2:
	return sr.position + Vector2(sr.size.x * 0.195, sr.size.y * 0.725)


func _drain_mat_center(sr: Rect2) -> Vector2:
	return sr.position + Vector2(sr.size.x * 0.485, sr.size.y * 0.735)


func _heat_level_ratio() -> float:
	var h := str(_state.get("heat", "off"))
	return 0.0 if h == "off" else (0.45 if h == "low" else (0.78 if h == "medium" else 1.15))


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

	var kind := str(_state.get("kind", "prepare"))
	var vat_c := _vat_center(sr)
	var mat_c := _drain_mat_center(sr)
	if is_instance_valid(_basket_rect):
		var bw := sr.size.y * 0.40
		var target_c := vat_c if kind == "passive_heat" else mat_c
		# Basket handle extends slightly left; shift slightly left so wire basket centers over vat/mat
		_basket_rect.position = target_c - Vector2(bw * 0.56, bw * 0.50)
		_basket_rect.size = Vector2(bw, bw)

	if is_instance_valid(_steam_rect):
		var sw := sr.size.y * 0.18
		_steam_rect.position = vat_c - Vector2(sw * 0.42, sw * 1.65)
		_steam_rect.size = Vector2(sw, sw * 1.45)


func _update_aseprite_frames() -> void:
	var kind := str(_state.get("kind", "prepare"))
	var heat_r := _heat_level_ratio()
	var frying := kind == "passive_heat" and heat_r > 0.0
	var sellable := bool(_state.get("sellable", true))
	var ratio := clampf(float(_state.get("ratio", 0.0)), 0.0, 1.0)

	if is_instance_valid(_basket_rect) and _basket_atlas != null:
		var bi := 0
		if frying:
			bi = 1 + (int(floor(_anim_t * (5.5 + heat_r * 3.0))) % 2) # Bubbling oil A/B
		elif kind == "batch_hold" and sellable:
			bi = 3 # Golden crispy shimmer
		_basket_atlas.region = Rect2(bi * 96, 0, 96, 96)
		if kind == "batch_hold" and not sellable:
			_basket_rect.modulate = Color(0.55, 0.46, 0.38, 1.0)
		elif kind == "prepare" or kind == "transfer":
			_basket_rect.modulate = Color(0.95, 0.94, 0.88, 1.0)
		else:
			_basket_rect.modulate = Color.WHITE.lerp(Color(1.04, 0.97, 0.86, 1.0), ratio)

	if is_instance_valid(_steam_rect) and _steam_atlas != null:
		_steam_rect.visible = frying or (kind == "batch_hold" and sellable)
		if _steam_rect.visible:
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
	var glow_int := heat_r * 0.70 if str(_state.get("kind", "")) == "passive_heat" else 0.0
	for mat in _relight_mats:
		mat.set_shader_parameter("sun_dir", sun_dir)
		mat.set_shader_parameter("sun_color", sun_color)
		mat.set_shader_parameter("sun_intensity", sun_int)
		mat.set_shader_parameter("ambient_color", ambient)
		mat.set_shader_parameter("lamp_intensity", lamp_int)
		mat.set_shader_parameter("flame_intensity", glow_int)
		mat.set_shader_parameter("flame_pos", Vector2(0.195, 0.725))
	if is_instance_valid(_bin_rail):
		_bin_rail.apply_lighting(sun_dir, sun_color, sun_int, ambient, lamp_int, glow_int * 0.45)


func update_state(value: Dictionary) -> void:
	if _state == value:
		return
	var prev_kind := str(_state.get("kind", ""))
	_state = value.duplicate(true)
	if prev_kind != str(_state.get("kind", "")):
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


func _drop_zone() -> Rect2:
	var sr := _stage_rect()
	return Rect2(sr.position + Vector2(sr.size.x * 0.08, sr.size.y * 0.18), Vector2(sr.size.x * 0.84, sr.size.y * 0.76))


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var ok: bool = _drop_zone().has_point(at_position) and accepts.is_valid() and bool(accepts.call(data))
	set_drop_highlight(ok)
	return ok


func _drop_data(_position: Vector2, data: Variant) -> void:
	set_drop_highlight(false)
	if _can_drop_data(_position, data) and transfer.is_valid():
		pulse("sizzle")
		transfer.call(data)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CozyTheme.DUSK_LOW, true)


func _draw_dynamic_overlay() -> void:
	if not is_instance_valid(_overlay_fx) or size.x <= 4.0 or size.y <= 4.0:
		return
	var c := _overlay_fx
	var sr := _stage_rect()
	var vat_c := _vat_center(sr)
	var disp := CozyTheme.display_font()
	var mono := CozyTheme.mono_font()

	var kind := str(_state.get("kind", "prepare"))
	var ratio := clampf(float(_state.get("ratio", 0.0)), 0.0, 1.0)
	var heat := str(_state.get("heat", "off"))
	var sellable := bool(_state.get("sellable", true))
	var portions := int(_state.get("portions", 0))
	var total := maxi(1, int(_state.get("total", 1)))
	var tex_stage := str(_state.get("texture_stage", ""))

	if drop_highlight:
		c.draw_arc(vat_c, sr.size.y * 0.17, 0.0, TAU, 32, CozyTheme.AMBER, 3.0, true)

	# Good-Coffee-style Zoomed Mini Frying & Crispness Card in right dashed mat
	if kind == "passive_heat" or kind == "batch_hold":
		var card := Rect2(sr.position.x + sr.size.x * 0.66, sr.position.y + sr.size.y * 0.56, sr.size.x * 0.27, sr.size.y * 0.35)
		c.draw_rect(card, Color(CozyTheme.PAPYRUS.r, CozyTheme.PAPYRUS.g, CozyTheme.PAPYRUS.b, 0.94), true)
		c.draw_rect(Rect2(card.position.x, card.end.y - 3.0, card.size.x, 3.0), CozyTheme.ESPRESSO_INK, true)
		c.draw_rect(card, CozyTheme.ESPRESSO_INK, false, 2.0)

		var bar := Rect2(card.position.x + 12.0, card.position.y + 14.0, 16.0, card.size.y - 28.0)
		c.draw_rect(bar, CozyTheme.DUSK_LOW, true)
		c.draw_rect(Rect2(bar.position.x + 2.0, bar.position.y + bar.size.y * 0.12, bar.size.x - 4.0, bar.size.y * 0.26), CozyTheme.MINT, true)
		var fill_ratio := 1.0 if kind == "batch_hold" else ratio
		var fh := bar.size.y * clampf(fill_ratio, 0.08, 1.0)
		var fill_col := CozyTheme.AMBER if (kind == "batch_hold" and sellable) else (CozyTheme.TERRACOTTA if not sellable else CozyTheme.TERRACOTTA_HOVER)
		c.draw_rect(Rect2(bar.position.x + 3.0, bar.end.y - fh, bar.size.x - 6.0, fh), fill_col, true)
		c.draw_rect(bar, CozyTheme.ESPRESSO_INK, false, 2.0)

		var ar := WorldDishCatalog.is_arabic()
		if disp != null:
			var top_s := ""
			if kind == "batch_hold":
				top_s = ("مقرمش وجاهز!" if sellable else "غير صالح") if ar else ("Golden & Crisp!" if sellable else "Unservable")
			else:
				top_s = ("زيت: " + heat) if ar else ("Oil: " + heat.capitalize())
			c.draw_string(disp, Vector2(bar.end.x + 10.0, card.position.y + 32.0), top_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 13, CozyTheme.ESPRESSO_INK)
		if mono != null:
			var pct_s := "%d%%" % int(round(fill_ratio * 100.0))
			c.draw_string(mono, Vector2(bar.end.x + 10.0, card.position.y + 52.0), pct_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 14, CozyTheme.NILE_DARK)
			var sub_s := ("%d/%d وجبة" % [portions, total]) if ar else ("%d/%d serv." % [portions, total])
			if not tex_stage.is_empty():
				sub_s = tex_stage.capitalize() + " · " + sub_s
			c.draw_string(disp if disp != null else mono, Vector2(bar.end.x + 10.0, card.position.y + 74.0), sub_s, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 44.0, 11, CozyTheme.MUTED)

	c.draw_rect(sr.grow(-1.0), CozyTheme.ESPRESSO_INK, false, 2.0)
