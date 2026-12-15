extends RefCounted
## Configurable PSX Bayer dithering post-process controller & live settings drawer (#76).
## Loads defaults from res://tests/qualification/psx_visual_config.json, persists optional
## local overrides to user://qualification/psx_visual_config.json (skipped in --smoke),
## and exposes a compact collapsible UI drawer for live tuning without rebaking textures.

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


static func default_config() -> Dictionary:
	var fallback := {
		"enabled": true,
		"preset": "bayer_4x4_psx",
		"dither_mode": 2,
		"color_levels": 20.0,
		"dither_strength": 0.75,
		"warmth": 0.08,
		"time_mode": "auto",
		"water_snap": 0.0,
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
	return {
		"enabled": bool(raw.get("enabled", true)),
		"preset": preset,
		"dither_mode": mode,
		"color_levels": clampf(float(raw.get("color_levels", 20.0)), 4.0, 64.0),
		"dither_strength": clampf(float(raw.get("dither_strength", 0.75)), 0.0, 1.5),
		"warmth": clampf(float(raw.get("warmth", 0.08)), 0.0, 0.5),
		"time_mode": tmode,
		"water_snap": clampf(float(raw.get("water_snap", 0.0)), 0.0, 32.0),
	}


static func config_for_preset(preset_id: String, current_time_mode: String = "auto") -> Dictionary:
	var key := preset_id if PRESETS.has(preset_id) else "bayer_4x4_psx"
	var p: Dictionary = PRESETS[key]
	return sanitize_config({
		"enabled": p.enabled,
		"preset": key,
		"dither_mode": p.dither_mode,
		"color_levels": p.color_levels,
		"dither_strength": p.dither_strength,
		"warmth": p.warmth,
		"time_mode": current_time_mode,
		"water_snap": 0.0,
	})


static func create_material(preset_id: String = "bayer_4x4_psx") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	apply_preset(mat, preset_id)
	return mat


static func apply_preset(mat: ShaderMaterial, preset_id: String) -> String:
	var cfg := config_for_preset(preset_id)
	return apply_config(mat, cfg)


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


static func build_settings_panel(initial_cfg: Dictionary, on_change: Callable, on_reset: Callable) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "VisualSettingsPanel"
	panel.visible = false
	panel.custom_minimum_size = Vector2(288, 0)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -304
	panel.offset_right = -12
	panel.offset_top = 42
	panel.offset_bottom = 386

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.11, 0.14, 0.90)
	bg.border_color = Color(0.84, 0.68, 0.42, 0.72)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", bg)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "Visuals & Atmosphere"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(func(): panel.visible = false)
	header.add_child(close_btn)

	var state: Dictionary = sanitize_config(initial_cfg)
	var syncing := [false]

	# Enable toggle
	var enable_check := CheckButton.new()
	enable_check.text = "PSX Dither Enabled"
	enable_check.button_pressed = bool(state.enabled)
	vbox.add_child(enable_check)

	# Preset quick row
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

	# Bayer Matrix selector
	var mode_row := HBoxContainer.new()
	vbox.add_child(mode_row)
	var mode_lbl := Label.new()
	mode_lbl.text = "Bayer Grid"
	mode_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_lbl)
	var mode_opt := OptionButton.new()
	mode_opt.add_item("Off (Quant only)", 0)
	mode_opt.add_item("2x2 Ordered", 1)
	mode_opt.add_item("4x4 Ordered", 2)
	mode_opt.selected = int(state.dither_mode)
	mode_row.add_child(mode_opt)

	# Sliders helper
	var levels_ctrl := _slider_row(vbox, "Color Levels", 4.0, 64.0, 2.0, float(state.color_levels), "%.0f")
	var strength_ctrl := _slider_row(vbox, "Dither Strength", 0.0, 1.5, 0.05, float(state.dither_strength), "%.2f")
	var warmth_ctrl := _slider_row(vbox, "Warmth", 0.0, 0.4, 0.02, float(state.warmth), "%.2f")

	# Time-of-day selector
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

	# Water style selector (Smooth + PSX vs Hybrid 16 px/m world snap)
	var water_row := HBoxContainer.new()
	vbox.add_child(water_row)
	var water_lbl := Label.new()
	water_lbl.text = "Nile Water"
	water_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	water_row.add_child(water_lbl)
	var water_opt := OptionButton.new()
	water_opt.add_item("Smooth + PSX", 0)
	water_opt.add_item("Hybrid 16 px/m", 1)
	water_opt.selected = 1 if float(state.water_snap) >= 8.0 else 0
	water_row.add_child(water_opt)

	# Reset button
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
		water_opt.selected = 1 if float(state.water_snap) >= 8.0 else 0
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
			var next := config_for_preset(pid, str(state.time_mode))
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
		state.water_snap = 16.0 if idx == 1 else 0.0
		emit_change.call())

	reset_btn.pressed.connect(func():
		var defaults: Dictionary = on_reset.call()
		sync_ui.call(defaults))

	return {"panel": panel, "sync": sync_ui}


static func _slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, initial: float, fmt: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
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
