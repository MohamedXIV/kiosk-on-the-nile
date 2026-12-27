extends RefCounted
## Configurable PSX Bayer dithering + Nile Water + Atmosphere visual settings (#76).
## Loads defaults from res://tests/qualification/psx_visual_config.json, persists optional
## user overrides to user://qualification/psx_visual_config.json (skipped in --smoke),
## and exposes a compact scrollable settings drawer ready for both tuning and end-user Settings.

const SHADER: Shader = preload("res://assets/shaders/psx_dither.gdshader")
const DEFAULT_CONFIG_PATH := "res://tests/qualification/psx_visual_config.json"
const USER_CONFIG_PATH := "user://qualification/psx_visual_config.json"

const PRESET_ORDER: Array[String] = [
	"off",
	"bayer_2x2_soft",
	"bayer_4x4_psx",
	"bayer_4x4_retro",
]

const PRESETS: Dictionary = {
	"off": {
		"label": "PSX: Off",
		"enabled": false,
		"dither_mode": 0,
		"color_levels": 32.0,
		"dither_strength": 0.0,
		"warmth": 0.0,
	},
	"bayer_2x2_soft": {
		"label": "PSX: 2x2",
		"enabled": true,
		"dither_mode": 1,
		"color_levels": 24.0,
		"dither_strength": 0.65,
		"warmth": 0.06,
	},
	"bayer_4x4_psx": {
		"label": "PSX: 4x4",
		"enabled": true,
		"dither_mode": 2,
		"color_levels": 20.0,
		"dither_strength": 0.75,
		"warmth": 0.08,
	},
	"bayer_4x4_retro": {
		"label": "PSX: 4x4+",
		"enabled": true,
		"dither_mode": 2,
		"color_levels": 12.0,
		"dither_strength": 0.90,
		"warmth": 0.10,
	},
}

const TIME_MODES: Array[String] = ["auto", "day", "dusk", "night"]
const WATER_STYLES: Array[String] = ["hybrid", "smooth", "calm_pixel"]


static func default_config() -> Dictionary:
	var fallback := {
		"enabled": true,
		"preset": "bayer_4x4_psx",
		"dither_mode": 2,
		"color_levels": 20.0,
		"dither_strength": 0.75,
		"warmth": 0.08,
		"time_mode": "auto",
		"water_style": "hybrid",
		"water_speed": 0.48,
		"water_foam": 0.58,
		"water_glint": 0.85,
		"water_reflections": 1.0,
	}
	var parsed := _read_json(DEFAULT_CONFIG_PATH)
	if not parsed.is_empty():
		for key in fallback.keys():
			if parsed.has(key):
				fallback[key] = parsed[key]
	return sanitize_config(fallback)


static func load_config(allow_user_override: bool = true) -> Dictionary:
	var cfg := default_config()
	if allow_user_override:
		var user_cfg := _read_json(USER_CONFIG_PATH)
		for key in cfg.keys():
			if user_cfg.has(key):
				cfg[key] = user_cfg[key]
	return sanitize_config(cfg)


static func save_config(cfg: Dictionary) -> void:
	var clean := sanitize_config(cfg)
	var dir_path := USER_CONFIG_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(USER_CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(clean, "  ") + "\n")
		f.close()


static func sanitize_config(raw: Dictionary) -> Dictionary:
	var mode := clampi(int(raw.get("dither_mode", 2)), 0, 2)
	var preset := str(raw.get("preset", "bayer_4x4_psx"))
	if not PRESETS.has(preset) and preset != "custom":
		preset = "bayer_4x4_psx"
	var tmode := str(raw.get("time_mode", "auto"))
	if not (tmode in TIME_MODES):
		tmode = "auto"
	var wstyle := str(raw.get("water_style", "hybrid"))
	if not (wstyle in WATER_STYLES):
		wstyle = "hybrid"
	return {
		"enabled": bool(raw.get("enabled", true)),
		"preset": preset,
		"dither_mode": mode,
		"color_levels": clampf(float(raw.get("color_levels", 20.0)), 4.0, 64.0),
		"dither_strength": clampf(float(raw.get("dither_strength", 0.75)), 0.0, 1.5),
		"warmth": clampf(float(raw.get("warmth", 0.08)), 0.0, 0.5),
		"time_mode": tmode,
		"water_style": wstyle,
		"water_speed": clampf(float(raw.get("water_speed", 0.48)), 0.0, 1.2),
		"water_foam": clampf(float(raw.get("water_foam", 0.58)), 0.0, 1.0),
		"water_glint": clampf(float(raw.get("water_glint", 0.85)), 0.0, 1.5),
		"water_reflections": clampf(float(raw.get("water_reflections", 1.0)), 0.0, 1.5),
	}


static func config_for_preset(preset_id: String, base_cfg: Dictionary = {}) -> Dictionary:
	var key := preset_id if PRESETS.has(preset_id) else "bayer_4x4_psx"
	var p: Dictionary = PRESETS[key]
	var merged := sanitize_config(base_cfg) if not base_cfg.is_empty() else default_config()
	merged.enabled = p.enabled
	merged.preset = key
	merged.dither_mode = p.dither_mode
	merged.color_levels = p.color_levels
	merged.dither_strength = p.dither_strength
	merged.warmth = p.warmth
	return sanitize_config(merged)


static func create_material(preset_id: String = "bayer_4x4_psx") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	apply_preset(mat, preset_id)
	return mat


static func apply_preset(mat: ShaderMaterial, preset_id: String) -> String:
	return apply_config(mat, config_for_preset(preset_id))


static func apply_config(mat: ShaderMaterial, raw_cfg: Dictionary) -> String:
	var cfg := sanitize_config(raw_cfg)
	if mat != null:
		mat.set_shader_parameter("enabled", bool(cfg.enabled))
		mat.set_shader_parameter("dither_mode", int(cfg.dither_mode))
		mat.set_shader_parameter("color_levels", float(cfg.color_levels))
		mat.set_shader_parameter("dither_strength", float(cfg.dither_strength))
		mat.set_shader_parameter("warmth", float(cfg.warmth))
	return button_label(cfg)


static func button_label(cfg: Dictionary) -> String:
	if not bool(cfg.get("enabled", true)):
		return "PSX: Off"
	var preset := str(cfg.get("preset", "custom"))
	if PRESETS.has(preset):
		return str(PRESETS[preset].label)
	var mode := int(cfg.get("dither_mode", 2))
	var tag := "2x2" if mode == 1 else "4x4" if mode == 2 else "Quant"
	return "PSX: %s*" % tag


static func sync_resolution(mat: ShaderMaterial, viewport: SubViewport) -> void:
	if mat == null or viewport == null:
		return
	var sz := Vector2(viewport.size)
	if sz.x > 0.0 and sz.y > 0.0:
		mat.set_shader_parameter("world_resolution", sz)


static func next_preset(current_id: String) -> String:
	var idx := PRESET_ORDER.find(current_id)
	if idx < 0:
		return PRESET_ORDER[0]
	return PRESET_ORDER[(idx + 1) % PRESET_ORDER.size()]


static func build_embedded_controls(initial_cfg: Dictionary, on_change: Callable, on_reset: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var state: Dictionary = sanitize_config(initial_cfg)
	var rtl := LocaleService.current == null or LocaleService.current.rtl()

	var enable_check := CheckButton.new()
	enable_check.custom_minimum_size.y = 44
	enable_check.text = UiText.localized("ui3d.psx_enabled", {}, "تأثير PSX الكلاسيكي" if rtl else "PSX Dither Effect")
	enable_check.button_pressed = bool(state.enabled)
	enable_check.toggled.connect(func(on: bool):
		state.enabled = on
		if on_change.is_valid(): on_change.call(state.duplicate(true)))
	box.add_child(enable_check)

	var preset_row := HFlowContainer.new()
	preset_row.add_theme_constant_override("h_separation", 4)
	preset_row.add_theme_constant_override("v_separation", 4)
	box.add_child(preset_row)
	for pid in PRESET_ORDER:
		var btn := UiText.button(str(PRESETS[pid].label).replace("PSX: ", ""), func():
			state = sanitize_config(PRESETS[pid])
			enable_check.set_pressed_no_signal(bool(state.enabled))
			if on_change.is_valid(): on_change.call(state.duplicate(true)))
		btn.custom_minimum_size = Vector2(0, 44)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preset_row.add_child(btn)

	for spec in [
		{"key": "color_levels", "ar": "درجات الألوان", "en": "Color Levels", "min": 4.0, "max": 64.0, "step": 2.0},
		{"key": "dither_strength", "ar": "قوة الـ Dither", "en": "Dither Strength", "min": 0.0, "max": 1.5, "step": 0.05},
		{"key": "warmth", "ar": "دفء الإضاءة", "en": "Warmth", "min": 0.0, "max": 0.4, "step": 0.02},
	]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := SheetControls.label(str(spec.ar) if rtl else str(spec.en))
		lbl.custom_minimum_size.x = 110
		row.add_child(lbl)
		var slider := HSlider.new()
		slider.min_value = float(spec.min)
		slider.max_value = float(spec.max)
		slider.step = float(spec.step)
		slider.value = float(state.get(spec.key, spec.min))
		slider.custom_minimum_size = Vector2(120, 44)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key_name := str(spec.key)
		slider.value_changed.connect(func(v: float):
			state[key_name] = v
			if on_change.is_valid(): on_change.call(state.duplicate(true)))
		row.add_child(slider)
		box.add_child(row)

	var reset_btn := UiText.button(UiText.localized("ui3d.reset_visuals", {}, "إعادة ضبط العرض" if rtl else "Reset 3D Visuals"), func():
		if on_reset.is_valid(): on_reset.call())
	reset_btn.theme_type_variation = "QuietButton"
	reset_btn.custom_minimum_size.y = 44
	box.add_child(reset_btn)
	return box

static func build_settings_panel(initial_cfg: Dictionary, on_change: Callable, on_reset: Callable) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "VisualSettingsPanel"
	panel.visible = false
	panel.custom_minimum_size = Vector2(304, 0)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -318
	panel.offset_right = -12
	panel.offset_top = 40
	panel.offset_bottom = 556

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.11, 0.14, 0.92)
	bg.border_color = Color(0.84, 0.68, 0.42, 0.72)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", bg)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	scroll.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "Visuals & Nile Water"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(func(): panel.visible = false)
	header.add_child(close_btn)

	var state: Dictionary = sanitize_config(initial_cfg)
	var syncing := [false]

	# --- PSX Post-FX Controls ---
	var enable_check := CheckButton.new()
	enable_check.text = "PSX Dither Enabled"
	enable_check.button_pressed = bool(state.enabled)
	vbox.add_child(enable_check)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	vbox.add_child(preset_row)
	var preset_buttons: Dictionary = {}
	for pid in PRESET_ORDER:
		var btn := Button.new()
		btn.text = str(PRESETS[pid].label).replace("PSX: ", "")
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preset_row.add_child(btn)
		preset_buttons[pid] = btn

	var mode_row := HBoxContainer.new()
	vbox.add_child(mode_row)
	var mode_lbl := Label.new()
	mode_lbl.text = "Bayer Grid"
	mode_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_lbl)
	var mode_opt := OptionButton.new()
	mode_opt.add_item("Off (Quant)", 0)
	mode_opt.add_item("2x2 Ordered", 1)
	mode_opt.add_item("4x4 Ordered", 2)
	mode_opt.selected = int(state.dither_mode)
	mode_row.add_child(mode_opt)

	var levels_ctrl := _slider_row(vbox, "Color Levels", 4.0, 64.0, 2.0, float(state.color_levels), "%.0f")
	var strength_ctrl := _slider_row(vbox, "Dither Strength", 0.0, 1.5, 0.05, float(state.dither_strength), "%.2f")
	var warmth_ctrl := _slider_row(vbox, "Warmth", 0.0, 0.4, 0.02, float(state.warmth), "%.2f")

	# --- Atmosphere & Nile Water Controls ---
	var time_row := HBoxContainer.new()
	vbox.add_child(time_row)
	var time_lbl := Label.new()
	time_lbl.text = "Time of Day"
	time_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_row.add_child(time_lbl)
	var time_opt := OptionButton.new()
	for label in ["Auto (Clock)", "Day (10:30)", "Dusk (18:35)", "Night (21:00)"]:
		time_opt.add_item(label)
	time_opt.selected = maxi(TIME_MODES.find(str(state.time_mode)), 0)
	time_row.add_child(time_opt)

	var water_row := HBoxContainer.new()
	vbox.add_child(water_row)
	var water_lbl := Label.new()
	water_lbl.text = "Nile Water"
	water_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	water_row.add_child(water_lbl)
	var water_opt := OptionButton.new()
	for label in ["Hybrid 16px/m", "Smooth + PSX", "Calm Pixel"]:
		water_opt.add_item(label)
	water_opt.selected = maxi(WATER_STYLES.find(str(state.water_style)), 0)
	water_row.add_child(water_opt)

	var speed_ctrl := _slider_row(vbox, "Water Flow Speed", 0.0, 1.2, 0.04, float(state.water_speed), "%.2f")
	var foam_ctrl := _slider_row(vbox, "Shoreline Foam", 0.0, 1.0, 0.05, float(state.water_foam), "%.2f")
	var glint_ctrl := _slider_row(vbox, "Sun/Moon Glint", 0.0, 1.5, 0.05, float(state.water_glint), "%.2f")
	var refl_ctrl := _slider_row(vbox, "Lamp Reflections", 0.0, 1.5, 0.05, float(state.water_reflections), "%.2f")

	var reset_btn := Button.new()
	reset_btn.text = "Reset Defaults"
	vbox.add_child(reset_btn)

	var sync_ui := func(cfg: Dictionary) -> void:
		syncing[0] = true
		var clean := sanitize_config(cfg)
		for k in clean.keys():
			state[k] = clean[k]
		enable_check.button_pressed = bool(state.enabled)
		mode_opt.selected = int(state.dither_mode)
		levels_ctrl.slider.value = float(state.color_levels)
		levels_ctrl.value_label.text = "%.0f" % float(state.color_levels)
		strength_ctrl.slider.value = float(state.dither_strength)
		strength_ctrl.value_label.text = "%.2f" % float(state.dither_strength)
		warmth_ctrl.slider.value = float(state.warmth)
		warmth_ctrl.value_label.text = "%.2f" % float(state.warmth)
		time_opt.selected = maxi(TIME_MODES.find(str(state.time_mode)), 0)
		water_opt.selected = maxi(WATER_STYLES.find(str(state.water_style)), 0)
		speed_ctrl.slider.value = float(state.water_speed)
		speed_ctrl.value_label.text = "%.2f" % float(state.water_speed)
		foam_ctrl.slider.value = float(state.water_foam)
		foam_ctrl.value_label.text = "%.2f" % float(state.water_foam)
		glint_ctrl.slider.value = float(state.water_glint)
		glint_ctrl.value_label.text = "%.2f" % float(state.water_glint)
		refl_ctrl.slider.value = float(state.water_reflections)
		refl_ctrl.value_label.text = "%.2f" % float(state.water_reflections)
		syncing[0] = false

	var emit_change := func() -> void:
		if syncing[0]:
			return
		on_change.call(state.duplicate(true))

	enable_check.toggled.connect(func(pressed: bool):
		state.enabled = pressed
		state.preset = "custom" if pressed else "off"
		emit_change.call())

	for pid in PRESET_ORDER:
		var btn: Button = preset_buttons[pid]
		btn.pressed.connect(func():
			var next := config_for_preset(pid, state)
			sync_ui.call(next)
			on_change.call(state.duplicate(true)))

	mode_opt.item_selected.connect(func(idx: int):
		state.dither_mode = idx
		state.preset = "custom"
		emit_change.call())

	levels_ctrl.slider.value_changed.connect(func(val: float):
		levels_ctrl.value_label.text = "%.0f" % val
		state.color_levels = val
		state.preset = "custom"
		emit_change.call())

	strength_ctrl.slider.value_changed.connect(func(val: float):
		strength_ctrl.value_label.text = "%.2f" % val
		state.dither_strength = val
		state.preset = "custom"
		emit_change.call())

	warmth_ctrl.slider.value_changed.connect(func(val: float):
		warmth_ctrl.value_label.text = "%.2f" % val
		state.warmth = val
		state.preset = "custom"
		emit_change.call())

	time_opt.item_selected.connect(func(idx: int):
		state.time_mode = TIME_MODES[clampi(idx, 0, TIME_MODES.size() - 1)]
		emit_change.call())

	water_opt.item_selected.connect(func(idx: int):
		state.water_style = WATER_STYLES[clampi(idx, 0, WATER_STYLES.size() - 1)]
		emit_change.call())

	speed_ctrl.slider.value_changed.connect(func(val: float):
		speed_ctrl.value_label.text = "%.2f" % val
		state.water_speed = val
		emit_change.call())

	foam_ctrl.slider.value_changed.connect(func(val: float):
		foam_ctrl.value_label.text = "%.2f" % val
		state.water_foam = val
		emit_change.call())

	glint_ctrl.slider.value_changed.connect(func(val: float):
		glint_ctrl.value_label.text = "%.2f" % val
		state.water_glint = val
		emit_change.call())

	refl_ctrl.slider.value_changed.connect(func(val: float):
		refl_ctrl.value_label.text = "%.2f" % val
		state.water_reflections = val
		emit_change.call())

	reset_btn.pressed.connect(func():
		var defaults: Dictionary = on_reset.call()
		sync_ui.call(defaults))

	return {"panel": panel, "sync": sync_ui}


static func _slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, initial: float, fmt: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	parent.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var val_lbl := Label.new()
	val_lbl.text = fmt % initial
	row.add_child(val_lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = initial
	box.add_child(slider)
	return {"slider": slider, "value_label": val_lbl}


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}
