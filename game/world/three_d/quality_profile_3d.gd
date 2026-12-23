class_name QualityProfile3D
extends RefCounted
## Mobile-first GL Compatibility quality tiers & measured budgets (#78).
## Native Android first, native desktop second, Web third.

const TIERS := {
	"mobile_low": {
		"label": "Mobile (Performance)",
		"stretch_shrink": 2,
		"shadow_max_distance": 22.0,
		"shadow_bias": 0.045,
		"shadow_normal_bias": 1.6,
		"shadow_blur": 0.6,
		"max_draw_calls_budget": 200,
		"max_primitives_budget": 65000,
	},
	"balanced": {
		"label": "Balanced (Default)",
		"stretch_shrink": 2,
		"shadow_max_distance": 32.0,
		"shadow_bias": 0.03,
		"shadow_normal_bias": 1.2,
		"shadow_blur": 1.0,
		"max_draw_calls_budget": 220,
		"max_primitives_budget": 95000,
	},
	"desktop_high": {
		"label": "Desktop (Crisp)",
		"stretch_shrink": 1,
		"shadow_max_distance": 40.0,
		"shadow_bias": 0.025,
		"shadow_normal_bias": 1.0,
		"shadow_blur": 1.2,
		"max_draw_calls_budget": 220,
		"max_primitives_budget": 140000,
	},
}


static func detect_default_tier() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			var req := arg.trim_prefix("--quality=").to_lower()
			if req == "mobile" or req == "low":
				return "mobile_low"
			if req == "high" or req == "desktop":
				return "desktop_high"
			if TIERS.has(req):
				return req
	if OS.has_feature("mobile") or OS.has_feature("android"):
		return "mobile_low"
	return "balanced"


static func spec(tier_name: String) -> Dictionary:
	if TIERS.has(tier_name):
		return TIERS[tier_name]
	return TIERS["balanced"]


static func apply(tier_name: String, display: SubViewportContainer, sun: DirectionalLight3D) -> Dictionary:
	var cfg := spec(tier_name)
	if is_instance_valid(display):
		display.stretch_shrink = int(cfg.stretch_shrink)
	if is_instance_valid(sun):
		sun.directional_shadow_max_distance = float(cfg.shadow_max_distance)
		sun.shadow_bias = float(cfg.shadow_bias)
		sun.shadow_normal_bias = float(cfg.shadow_normal_bias)
		sun.shadow_blur = float(cfg.shadow_blur)
	return cfg


static func sample_render_metrics(viewport: Viewport) -> Dictionary:
	if viewport == null:
		return {}
	var rid := viewport.get_viewport_rid()
	return {
		"draw_calls": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"objects": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		"video_mem_mb": snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.01),
	}
