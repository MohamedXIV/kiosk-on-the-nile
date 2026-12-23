shader_type canvas_item;
// Clean PSX-inspired ordered Bayer dithering & color quantization post-process (#76).
// Runs on the SubViewportContainer (640x315 world) so native HUD/UI stays untouched.
// No vertex wobble or affine warping — crisp, eye-friendly retro dithering with full
// runtime control over matrix size, color depth, and dither strength.

uniform bool enabled = true;
uniform int dither_mode : hint_range(0, 2) = 2; // 0 = off, 1 = Bayer 2x2, 2 = Bayer 4x4
uniform float color_levels : hint_range(4.0, 64.0) = 24.0;
uniform float dither_strength : hint_range(0.0, 1.5) = 0.70;
uniform float warmth : hint_range(0.0, 0.5) = 0.08;
uniform vec2 world_resolution = vec2(640.0, 315.0);

float bayer2x2(ivec2 p) {
	int x = p.x & 1;
	int y = p.y & 1;
	int idx = x + y * 2;
	if (idx == 0) return (0.0 / 4.0) - 0.375;
	if (idx == 1) return (2.0 / 4.0) - 0.375;
	if (idx == 2) return (3.0 / 4.0) - 0.375;
	return (1.0 / 4.0) - 0.375;
}

float bayer4x4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int idx = x + y * 4;
	float v = 0.0;
	if (idx == 0) v = 0.0;
	else if (idx == 1) v = 8.0;
	else if (idx == 2) v = 2.0;
	else if (idx == 3) v = 10.0;
	else if (idx == 4) v = 12.0;
	else if (idx == 5) v = 4.0;
	else if (idx == 6) v = 14.0;
	else if (idx == 7) v = 6.0;
	else if (idx == 8) v = 3.0;
	else if (idx == 9) v = 11.0;
	else if (idx == 10) v = 1.0;
	else if (idx == 11) v = 9.0;
	else if (idx == 12) v = 15.0;
	else if (idx == 13) v = 7.0;
	else if (idx == 14) v = 13.0;
	else v = 5.0;
	return (v / 16.0) - 0.46875;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (!enabled) {
		COLOR = tex;
	} else {
		vec3 col = tex.rgb;
		// Subtle warm golden-hour grade (optional, 0.0 disables)
		if (warmth > 0.001) {
			vec3 warm_tint = vec3(1.0 + warmth * 0.35, 1.0 + warmth * 0.12, 1.0 - warmth * 0.32);
			col = clamp(col * warm_tint, 0.0, 1.0);
		}
		// Lock Bayer grid 1:1 to the low-resolution SubViewport pixel grid
		ivec2 px = ivec2(floor(UV * world_resolution));
		float d = 0.0;
		if (dither_mode == 1) {
			d = bayer2x2(px);
		} else if (dither_mode == 2) {
			d = bayer4x4(px);
		}
		float step_inv = max(color_levels - 1.0, 1.0);
		vec3 dithered = clamp(col + (d * dither_strength) / step_inv, 0.0, 1.0);
		vec3 quantized = floor(dithered * step_inv + 0.5) / step_inv;
		COLOR = vec4(quantized, tex.a);
	}
}
