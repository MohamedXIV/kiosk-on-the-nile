class_name UserSettings
extends RefCounted
## Centralized persistent user preferences stored at user://settings.cfg.
## Migrates legacy user://language.cfg automatically on first load.
signal changed
const PATH := "user://settings.cfg"
const LEGACY_LANG_PATH := "user://language.cfg"

static var current: UserSettings

var language: String = "ar_EG"
var font_family: String = "cairo"
var audio_master: float = 0.85
var audio_ambience: float = 0.80
var audio_sfx: float = 0.90
var audio_muted: bool = false
var fatigue_visual_scale: float = 1.0
var visuals_3d: Dictionary = {}
var _save_path: String = PATH

func _init(path: String = PATH) -> void:
	_save_path = path

func load_settings() -> void:
	current = self
	var cfg := ConfigFile.new()
	var err := cfg.load(_save_path)
	if err == OK:
		language = str(cfg.get_value("display", "locale", language))
		font_family = str(cfg.get_value("display", "font_family", font_family))
		fatigue_visual_scale = clampf(float(cfg.get_value("display", "fatigue_visual_scale", fatigue_visual_scale)), 0.0, 1.0)
		audio_master = clampf(float(cfg.get_value("audio", "master", audio_master)), 0.0, 1.0)
		audio_ambience = clampf(float(cfg.get_value("audio", "ambience", audio_ambience)), 0.0, 1.0)
		audio_sfx = clampf(float(cfg.get_value("audio", "sfx", audio_sfx)), 0.0, 1.0)
		audio_muted = bool(cfg.get_value("audio", "muted", audio_muted))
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
	cfg.set_value("audio", "master", audio_master)
	cfg.set_value("audio", "ambience", audio_ambience)
	cfg.set_value("audio", "sfx", audio_sfx)
	cfg.set_value("audio", "muted", audio_muted)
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
	var normalized := "noto" if value == "noto" else "cairo"
	if font_family == normalized and CozyTheme.font_family() == normalized:
		return
	font_family = normalized
	CozyTheme.set_font_family(normalized)
	save_settings()
	changed.emit()

func set_volume(bus_key: String, value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	match bus_key:
		"master": audio_master = clamped
		"ambience": audio_ambience = clamped
		"sfx": audio_sfx = clamped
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
	for bus_name in ["Ambience", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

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
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, headless or audio_muted or audio_sfx <= 0.001)
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(audio_sfx, 0.0001)))
