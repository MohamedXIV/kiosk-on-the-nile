shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength : hint_range(0.0, 2.0) = 1.0;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.35;
uniform vec3 wind_dir = vec3(0.45, 0.0, 0.89);

void vertex() {
	// UV.y = 0 at the pinned top edge (clothespins), UV.y = 1 at the free bottom hem.
	// UV2.x carries a per-garment phase offset so every piece moves independently.
	float phase = UV2.x;
	float pin = smoothstep(0.0, 0.22, UV.y);
	float hang = pow(UV.y, 1.35);
	float t = TIME * wind_speed + phase;

	// Gentle Cairo rooftop breeze: macro gusting pendulum sway + organic cloth ripple + corner flutter
	float gust = 0.55 + 0.45 * sin(TIME * 0.42 + phase * 0.37) * cos(TIME * 0.19 - phase * 0.21);
	float sway = (sin(t * 1.45) * 0.65 + sin(t * 2.7 + 1.1) * 0.35) * 0.11 * gust * wind_strength;
	float ripple = sin(UV.x * 7.5 + UV.y * 5.2 - t * 3.1) * 0.026 * pin * wind_strength;
	float flutter = cos(UV.x * 13.0 - t * 5.2) * 0.012 * smoothstep(0.55, 1.0, UV.y) * wind_strength;

	// Displace perpendicular to the garment normal (cloth billow) plus subtle vertical lift on strong gusts
	vec3 disp_dir = normalize(NORMAL + wind_dir * 0.35);
	VERTEX += disp_dir * (sway * hang + ripple + flutter);
	VERTEX.y += abs(sway) * hang * 0.22;
}

void fragment() {
	// Subtle woven cotton micro-texture modulation from UV
	float weave = (sin(UV.x * 90.0) * sin(UV.y * 90.0)) * 0.025;
	ALBEDO = clamp(COLOR.rgb + vec3(weave), vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}
