shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

// Stylized yet grounded Nile river shader for Kiosk on the Nile (#76).
// GL Compatibility / mobile-first: single draw call, zero screen-depth reads,
// elongated horizontal Nile river ripples, subtle shoreline lap, crisp specular glints,
// warm Cairo street-lamp reflections at dusk/night, and Smooth vs. Hybrid Pixel-Cel mode.

uniform float river_edge_z = -2.8;
uniform float wave_speed : hint_range(0.0, 2.5) = 0.55;
uniform float pixel_snap_density : hint_range(0.0, 32.0) = 0.0; // 0 = Smooth + PSX post-FX, >0 = Hybrid Pixel-Cel mode
uniform float foam_strength : hint_range(0.0, 1.0) = 0.58;
uniform float glint_strength : hint_range(0.0, 1.5) = 0.85;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.44, 0.46, 1.0);
uniform vec4 mid_color : source_color = vec4(0.12, 0.32, 0.40, 1.0);
uniform vec4 deep_color : source_color = vec4(0.08, 0.22, 0.31, 1.0);
uniform vec4 foam_color : source_color = vec4(0.80, 0.88, 0.86, 1.0);
uniform vec4 glint_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);

uniform float lamp_glow : hint_range(0.0, 1.5) = 0.0;
uniform float reflection_strength : hint_range(0.0, 1.5) = 1.0;
uniform vec4 lamp_color : source_color = vec4(1.0, 0.77, 0.42, 1.0);
uniform float lamp_x_left = -7.5;
uniform float lamp_x_right = 7.5;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Elongated horizontal river wave layers (stretched along X flow, tighter along Z)
float nile_wave_field(vec2 p, float t) {
	vec2 p1 = vec2(p.x * 0.24 - t * 0.20, p.y * 0.95 + t * 0.03);
	float w1 = vnoise(p1);
	vec2 p2 = vec2(p.x * 0.58 - t * 0.34 + p.y * 0.14, p.y * 2.10 - t * 0.08);
	float w2 = vnoise(p2);
	vec2 p3 = vec2(p.x * 1.35 - t * 0.52 - p.y * 0.18, p.y * 4.40 + t * 0.12);
	float w3 = vnoise(p3);
	return w1 * 0.45 + w2 * 0.35 + w3 * 0.20;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool hybrid_mode = pixel_snap_density > 0.5;
	vec2 wp = v_world_pos.xz;
	if (hybrid_mode) {
		// Anisotropic river pixel-texel snap (crisp elongated pixel ripples)
		vec2 snap = vec2(pixel_snap_density * 0.75, pixel_snap_density);
		wp = floor(wp * snap) / snap;
	}

	float t = TIME * wave_speed;
	float shore_dist = max(river_edge_z - wp.y, 0.0);

	// 1. Calm layered Nile depth palette
	float d_mid = smoothstep(0.0, 4.5, shore_dist);
	float d_deep = smoothstep(3.2, 15.0, shore_dist);
	vec3 water_col = mix(shallow_color.rgb, mid_color.rgb, d_mid);
	water_col = mix(water_col, deep_color.rgb, d_deep);

	// 2. Flowing elongated river ripples
	float wave = nile_wave_field(wp, t);
	float wave_dx = nile_wave_field(wp + vec2(0.14, 0.0), t) - wave;
	float wave_dz = nile_wave_field(wp + vec2(0.0, 0.10), t) - wave;

	float band = smoothstep(0.38, 0.70, wave);
	if (hybrid_mode) {
		// Quantize water ripples into 3 crisp stylized pixel-art tonal steps
		band = floor(band * 3.0 + 0.25) / 3.0;
	}
	water_col = mix(water_col * 0.87, water_col * 1.18, band);

	// 3. Retaining-wall contact shadow + gentle breathing shoreline foam
	float wall_ao = mix(0.68, 1.0, smoothstep(0.0, 0.90, shore_dist));
	water_col *= wall_ao;

	float lap = sin(t * 2.1 + wp.x * 0.9 + wave * 2.8) * 0.07;
	float foam_band = 1.0 - smoothstep(0.05, 0.40 + lap, shore_dist);
	float foam_breakup = smoothstep(0.38, 0.64, wave + 0.14 * (1.0 - shore_dist));
	float foam_mask = foam_band * foam_breakup * foam_strength;
	float ripple_line = smoothstep(0.18, 0.23, shore_dist + lap) * (1.0 - smoothstep(0.25, 0.34, shore_dist + lap));
	foam_mask = clamp(foam_mask + ripple_line * foam_breakup * 0.32 * foam_strength, 0.0, 1.0);
	if (hybrid_mode) {
		foam_mask = step(0.32, foam_mask) * 0.78;
	}
	water_col = mix(water_col, foam_color.rgb, foam_mask * 0.72);

	// 4. Crisp horizontal river-ripple specular glints (thin streaks, never cloudy blobs)
	float fine_ripple = vnoise(vec2(wp.x * 1.15 - t * 0.45, wp.y * 5.6 + t * 0.16));
	float glint_raw = wave * 0.48 + fine_ripple * 0.62;
	float glint = smoothstep(0.79, 0.86, glint_raw);
	if (hybrid_mode) {
		glint = step(0.81, glint_raw);
	}
	glint *= smoothstep(0.35, 1.8, shore_dist) * glint_strength;

	// 5. Iconic Cairo dusk/night warm street-lamp reflections dancing on the Nile
	vec3 lamp_refl = vec3(0.0);
	if (lamp_glow > 0.01) {
		float ripple_wobble = (wave - 0.5) * 1.15;
		float d_left = abs((wp.x + ripple_wobble) - lamp_x_left);
		float d_right = abs((wp.x + ripple_wobble) - lamp_x_right);
		float d_kiosk = abs((wp.x + ripple_wobble * 0.65) - 0.0);

		float col_l = exp(-(d_left * d_left) / (1.15 + shore_dist * 0.24)) * exp(-shore_dist * 0.13);
		float col_r = exp(-(d_right * d_right) / (1.15 + shore_dist * 0.24)) * exp(-shore_dist * 0.13);
		float col_k = exp(-(d_kiosk * d_kiosk) / (2.8 + shore_dist * 0.32)) * exp(-shore_dist * 0.22) * 0.40;

		float shimmer_bars = smoothstep(0.38, 0.70, fine_ripple * 0.65 + wave * 0.45);
		if (hybrid_mode) {
			shimmer_bars = floor(shimmer_bars * 3.0 + 0.3) / 3.0;
		}
		float total_lamp = (col_l + col_r + col_k) * (0.28 + 0.92 * shimmer_bars) * lamp_glow;
		lamp_refl = lamp_color.rgb * total_lamp * 0.95 * reflection_strength;
	}

	ALBEDO = water_col;
	EMISSION = glint_color.rgb * glint * 0.55 + lamp_refl;
	ROUGHNESS = mix(0.40, 0.78, foam_mask);
	SPECULAR = 0.36;
	NORMAL = normalize(NORMAL + vec3(wave_dx * 0.52, 0.0, wave_dz * 0.65));
}
