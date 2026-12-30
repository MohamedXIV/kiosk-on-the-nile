shader_type canvas_item;
// Single-Pass PBR-lite 2D Relighting Shader for Kiosk on the Nile Workbenches.
// GL Compatibility / Android ES 3.0 safe: zero multi-pass MRT G-Buffer overhead.
// Combines Albedo + Tangent Normal + Packed Mask (R=AO, G=Specularity, B=Emissive)
// with live Time-of-Day sun, warm Kiosk lamp, and flickering gas burner firelight.

uniform sampler2D normal_tex : hint_normal, filter_nearest;
uniform sampler2D mask_tex : hint_default_white, filter_nearest;

uniform vec3 sun_dir = vec3(-0.35, -0.55, 0.75);
uniform vec3 sun_color = vec3(1.0, 0.94, 0.82);
uniform float sun_intensity = 0.95;
uniform vec3 ambient_color = vec3(0.42, 0.40, 0.44);

uniform vec2 lamp_pos = vec2(0.55, 0.12);
uniform vec3 lamp_color = vec3(1.0, 0.78, 0.44);
uniform float lamp_intensity = 0.0;

uniform vec2 flame_pos = vec2(0.185, 0.64);
uniform vec3 flame_color = vec3(1.0, 0.50, 0.14);
uniform float flame_intensity = 0.0;
uniform float flame_radius = 0.58;

uniform float normal_strength = 1.0;
uniform float ao_strength = 0.55;
uniform float specular_strength = 0.42;

void fragment() {
	vec4 albedo = texture(TEXTURE, UV);
	if (albedo.a < 0.01) {
		discard;
	}

	vec3 n_sample = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3(n_sample.xy * normal_strength, max(0.2, n_sample.z)));

	vec3 mask = texture(mask_tex, UV).rgb;
	float ao = mix(1.0, mask.r, ao_strength);
	float spec_mask = mask.g;
	float emissive_mask = mask.b;

	vec3 view_dir = vec3(0.0, 0.0, 1.0);

	// 1. Time-of-Day Directional Light (Dawn / Noon / Sunset / Night moonlight)
	vec3 l_sun = normalize(sun_dir);
	float ndl_sun = max(dot(n, l_sun), 0.0);
	// Soft cozy wrap lighting so hand-painted colors stay rich
	float wrap_sun = clamp((dot(n, l_sun) + 0.35) / 1.35, 0.0, 1.0);
	vec3 half_sun = normalize(l_sun + view_dir);
	float spec_sun_raw = pow(max(dot(n, half_sun), 0.0), 22.0);
	// Soft toon-stepped specular for cozy illustrated brass & glass gleam
	float spec_sun = smoothstep(0.18, 0.55, spec_sun_raw) * spec_mask * specular_strength;

	vec3 lighting = ambient_color * ao + sun_color * (wrap_sun * sun_intensity * ao);
	vec3 spec_total = sun_color * spec_sun * sun_intensity;

	// 2. Overhead Warm Kiosk Lamp (Evening / Night)
	if (lamp_intensity > 0.01) {
		vec2 d_lamp = UV - lamp_pos;
		float dist_l = length(d_lamp * vec2(1.4, 1.0));
		float atten_l = clamp(1.0 - dist_l * 0.85, 0.0, 1.0);
		atten_l = atten_l * atten_l;
		vec3 l_lamp = normalize(vec3(-d_lamp.x, -d_lamp.y, 0.45));
		float ndl_l = clamp((dot(n, l_lamp) + 0.30) / 1.30, 0.0, 1.0);
		vec3 half_l = normalize(l_lamp + view_dir);
		float spec_l = smoothstep(0.20, 0.60, pow(max(dot(n, half_l), 0.0), 18.0)) * spec_mask * specular_strength;
		lighting += lamp_color * (ndl_l * atten_l * lamp_intensity * ao);
		spec_total += lamp_color * (spec_l * atten_l * lamp_intensity);
	}

	// 3. Dynamic Flickering Gas Burner Firelight + Burner Emissive Ring
	if (flame_intensity > 0.01) {
		float flicker = 0.90 + 0.10 * sin(TIME * 14.0) * cos(TIME * 8.7);
		float f_pwr = flame_intensity * flicker;
		vec2 d_flame = UV - flame_pos;
		float dist_f = length(d_flame * vec2(1.45, 1.0));
		float atten_f = clamp(1.0 - dist_f / max(0.1, flame_radius), 0.0, 1.0);
		atten_f = atten_f * atten_f;
		vec3 l_flame = normalize(vec3(-d_flame.x, -d_flame.y, 0.32));
		float ndl_f = clamp((dot(n, l_flame) + 0.25) / 1.25, 0.0, 1.0);
		vec3 half_f = normalize(l_flame + view_dir);
		float spec_f = smoothstep(0.16, 0.50, pow(max(dot(n, half_f), 0.0), 16.0)) * spec_mask * specular_strength * 1.35;
		lighting += flame_color * (ndl_f * atten_f * f_pwr * 1.35);
		spec_total += flame_color * (spec_f * atten_f * f_pwr);
		// Emissive burner ring glow
		spec_total += mix(flame_color, vec3(1.0, 0.88, 0.45), 0.45) * emissive_mask * f_pwr * 1.4;
	}

	vec3 final_rgb = albedo.rgb * lighting + spec_total;
	COLOR = vec4(final_rgb, albedo.a) * COLOR;
}
