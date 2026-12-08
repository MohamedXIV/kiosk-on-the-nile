extends RefCounted
## Data-driven PSX post-process presets for Kiosk 3D qualification (#76).
## Keeps textures clean while letting the owner dial Bayer dithering and color depth
## live at runtime without rebaking assets.

const SHADER: Shader = preload("res://assets/shaders/psx_dither.gdshader")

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


static func create_material(preset_id: String = "bayer_4x4_psx") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	apply_preset(mat, preset_id)
	return mat


static func apply_preset(mat: ShaderMaterial, preset_id: String) -> String:
	var key := preset_id if PRESETS.has(preset_id) else "bayer_4x4_psx"
	var cfg: Dictionary = PRESETS[key]
	mat.set_shader_parameter("enabled", bool(cfg.enabled))
	mat.set_shader_parameter("dither_mode", int(cfg.dither_mode))
	mat.set_shader_parameter("color_levels", float(cfg.color_levels))
	mat.set_shader_parameter("dither_strength", float(cfg.dither_strength))
	mat.set_shader_parameter("warmth", float(cfg.warmth))
	return str(cfg.label)


static func sync_resolution(mat: ShaderMaterial, viewport: SubViewport) -> void:
	if mat == null or viewport == null:
		return
	var sz := Vector2(viewport.size)
	if sz.x > 0.0 and sz.y > 0.0:
		mat.set_shader_parameter("world_resolution", sz)


static func next_preset(current_id: String) -> String:
	var idx := PRESET_ORDER.find(current_id)
	return PRESET_ORDER[(idx + 1) % PRESET_ORDER.size()]
