class_name UserSettings
extends RefCounted
## Centralized persistent user preferences stored at user://settings.cfg.
## Migrates legacy user://language.cfg automatically on first load.
signal changed
const PATH := "user://settings.cfg"
const LEGACY_LANG_PATH := "user://language.cfg"

static var current: UserSettings

var language: String = "ar_EG"
var font_family: String = "readex"
var audio_master: float = 0.85
var audio_ambience: float = 0.80
var audio_radio: float = 0.75
var audio_sfx: float = 0.90
var audio_ui: float = 0.85
var audio_muted: bool = false
var fatigue_visual_scale: float = 1.0
var reduced_motion: bool = false
var haptics_enabled: bool = true
var dialogue_blips: bool = true
var visuals_3d: Dictionary = {}
var _save_path: String = PATH

func _init(path: String = PATH) -> void:
	_save_path = path

static func _normalize_font_family(value: String) -> String:
	match value:
		"readex", "cairo", "noto":
			return value
		_:
			return "readex"

static func is_reduced_motion() -> bool:
	return current.reduced_motion if current != null else false

static func is_haptics_enabled() -> bool:
	return current.haptics_enabled if current != null else true

static func is_dialogue_blips_enabled() -> bool:
	return current.dialogue_blips if current != null else true

func load_settings() -> void:
	current = self
	var cfg := ConfigFile.new()
	var err := cfg.load(_save_path)
	if err == OK:
		language = str(cfg.get_value("display", "locale", language))
		font_family = _normalize_font_family(str(cfg.get_value("display", "font_family", font_family)))
		fatigue_visual_scale = clampf(float(cfg.get_value("display", "fatigue_visual_scale", fatigue_visual_scale)), 0.0, 1.0)
		reduced_motion = bool(cfg.get_value("display", "reduced_motion", reduced_motion))
		haptics_enabled = bool(cfg.get_value("display", "haptics_enabled", haptics_enabled))
		audio_master = clampf(float(cfg.get_value("audio", "master", audio_master)), 0.0, 1.0)
		audio_ambience = clampf(float(cfg.get_value("audio", "ambience", audio_ambience)), 0.0, 1.0)
		audio_radio = clampf(float(cfg.get_value("audio", "radio", audio_radio)), 0.0, 1.0)
		audio_sfx = clampf(float(cfg.get_value("audio", "sfx", audio_sfx)), 0.0, 1.0)
		audio_ui = clampf(float(cfg.get_value("audio", "ui", audio_ui)), 0.0, 1.0)
		audio_muted = bool(cfg.get_value("audio", "muted", audio_muted))
		dialogue_blips = bool(cfg.get_value("audio", "dialogue_blips", dialogue_blips))
		var v3d: Variant = cfg.get_value("visuals_3d", "config", {})
		visuals_3d = v3d.duplicate(true) if v3d is Dictionary else {}
	else:
		# One-time migration from legacy user://language.cfg
		var legacy := ConfigFile.new()
		if legacy.load(LEGACY_LANG_PATH) == OK:
			language = str(legacy.get_value("display", "locale", language))
		save_settings()
	ensure_audio_buses()
	apply_audio()
	CozyTheme.set_font_family(font_family)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "locale", language)
	cfg.set_value("display", "font_family", font_family)
	cfg.set_value("display", "fatigue_visual_scale", fatigue_visual_scale)
	cfg.set_value("display", "reduced_motion", reduced_motion)
	cfg.set_value("display", "haptics_enabled", haptics_enabled)
	cfg.set_value("audio", "master", audio_master)
	cfg.set_value("audio", "ambience", audio_ambience)
	cfg.set_value("audio", "radio", audio_radio)
	cfg.set_value("audio", "sfx", audio_sfx)
	cfg.set_value("audio", "ui", audio_ui)
	cfg.set_value("audio", "muted", audio_muted)
	cfg.set_value("audio", "dialogue_blips", dialogue_blips)
	cfg.set_value("visuals_3d", "config", visuals_3d)
	cfg.save(_save_path)
	if OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()

func set_language(value: String) -> void:
	if language == value:
		return
	language = value
	save_settings()
	changed.emit()

func set_font_family(value: String) -> void:
	var normalized := _normalize_font_family(value)
	if font_family == normalized and CozyTheme.font_family() == normalized:
		return
	font_family = normalized
	CozyTheme.set_font_family(normalized)
	save_settings()
	changed.emit()

func set_reduced_motion(value: bool) -> void:
	if reduced_motion == value:
		return
	reduced_motion = value
	save_settings()
	changed.emit()

func set_haptics_enabled(value: bool) -> void:
	if haptics_enabled == value:
		return
	haptics_enabled = value
	save_settings()
	changed.emit()

func set_dialogue_blips(value: bool) -> void:
	if dialogue_blips == value:
		return
	dialogue_blips = value
	apply_audio()
	save_settings()
	changed.emit()

func set_volume(bus_key: String, value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	match bus_key:
		"master": audio_master = clamped
		"ambience": audio_ambience = clamped
		"radio": audio_radio = clamped
		"sfx": audio_sfx = clamped
		"ui": audio_ui = clamped
	apply_audio()
	save_settings()
	changed.emit()

func set_muted(value: bool) -> void:
	audio_muted = value
	apply_audio()
	save_settings()
	changed.emit()

func set_fatigue_scale(value: float) -> void:
	fatigue_visual_scale = clampf(value, 0.0, 1.0)
	save_settings()
	changed.emit()

func cycle_fatigue_scale() -> float:
	var next_val := 0.35 if fatigue_visual_scale > 0.5 else 0.0 if fatigue_visual_scale > 0.0 else 1.0
	set_fatigue_scale(next_val)
	return next_val

static func ensure_audio_buses() -> void:
	for bus_name in ["Ambience", "Radio", "SFX", "UI", "Voice"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	var amb_idx := AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0:
		var has_lpf := AudioServer.get_bus_effect_count(amb_idx) > 0 and (AudioServer.get_bus_effect(amb_idx, 0) is AudioEffectLowPassFilter)
		if not has_lpf:
			var lpf := AudioEffectLowPassFilter.new()
			lpf.cutoff_hz = 20500.0
			AudioServer.add_bus_effect(amb_idx, lpf, 0)

func apply_audio() -> void:
	ensure_audio_buses()
	var headless := DisplayServer.get_name() == "headless"
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, headless or audio_muted or audio_master <= 0.001)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(audio_master, 0.0001)))
	var amb_idx := AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0:
		AudioServer.set_bus_mute(amb_idx, headless or audio_muted or audio_ambience <= 0.001)
		AudioServer.set_bus_volume_db(amb_idx, linear_to_db(maxf(audio_ambience, 0.0001)))
	var radio_idx := AudioServer.get_bus_index("Radio")
	if radio_idx >= 0:
		AudioServer.set_bus_mute(radio_idx, headless or audio_muted or audio_radio <= 0.001)
		AudioServer.set_bus_volume_db(radio_idx, linear_to_db(maxf(audio_radio, 0.0001)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, headless or audio_muted or audio_sfx <= 0.001)
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(audio_sfx, 0.0001)))
	var ui_idx := AudioServer.get_bus_index("UI")
	if ui_idx >= 0:
		AudioServer.set_bus_mute(ui_idx, headless or audio_muted or audio_ui <= 0.001)
		AudioServer.set_bus_volume_db(ui_idx, linear_to_db(maxf(audio_ui, 0.0001)))
	var voice_idx := AudioServer.get_bus_index("Voice")
	if voice_idx >= 0:
		AudioServer.set_bus_mute(voice_idx, headless or audio_muted or (not dialogue_blips) or audio_ui <= 0.001)
		AudioServer.set_bus_volume_db(voice_idx, linear_to_db(maxf(audio_ui, 0.0001)))
