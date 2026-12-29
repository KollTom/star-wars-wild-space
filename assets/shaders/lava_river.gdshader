shader_type spatial;
// Animated curved-world molten lava river shader (Ignis Prime).
// Uses fast VERTEX.y -= drop (zero inverse(MODEL_MATRIX)!) matching Kessara/Ignis terrain curvature.

uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00024;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 58.0;
uniform vec2 flow_dir = vec2(0.85, 0.25);
uniform float flow_speed : hint_range(0.0, 2.0) = 0.14;
uniform float crust_scale : hint_range(0.02, 1.0) = 0.16;
uniform float emission_strength : hint_range(0.5, 6.0) = 2.9;

varying vec3 v_wp;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += vnoise(p) * 0.52;
	v += vnoise(p * 2.07 + vec2(5.2, 1.3)) * 0.30;
	v += vnoise(p * 4.13 - vec2(2.7, 6.1)) * 0.18;
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 275.0) {
			float d = length(wp.xz - cam_pos.xz);
			float ex = max(0.0, d - curvature_flat_radius);
			float fade = 1.0 - smoothstep(245.0, 275.0, cam_pos.y);
			float drop = min(ex * ex * planet_curvature * fade, 1400.0);
			if (drop > 0.001) {
				VERTEX.y -= drop;
				wp.y -= drop;
			}
		}
	}
	v_wp = wp;
}

void fragment() {
	vec2 drift = normalize(flow_dir) * TIME * flow_speed;
	vec2 uv = v_wp.xz * crust_scale;
	float warp_x = fbm(uv * 0.8 + drift * 0.65);
	float warp_z = fbm(uv * 0.8 - drift * 0.45 + vec2(7.1, 3.4));
	float n1 = fbm(uv + drift + vec2(warp_x, warp_z) * 1.15);
	float n2 = fbm(uv * 1.9 + drift * 1.45 - vec2(warp_z, warp_x) * 0.7);
	float magma = clamp(n1 * 0.68 + n2 * 0.32, 0.0, 1.0);

	// Cooled basalt crust plates floating over bright molten orange-gold rivers
	float vein_mask = smoothstep(0.56, 0.28, magma);
	float core_mask = smoothstep(0.36, 0.16, magma);
	float edge_glow = smoothstep(0.68, 0.48, magma) * 0.55;

	vec3 crust = vec3(0.085, 0.068, 0.068);
	vec3 red_lava = vec3(0.88, 0.18, 0.03);
	vec3 orange_lava = vec3(1.0, 0.46, 0.07);
	vec3 gold_core = vec3(1.0, 0.86, 0.32);

	vec3 emit_col = mix(red_lava * edge_glow, orange_lava, vein_mask);
	emit_col = mix(emit_col, gold_core, core_mask);

	// Gentle heat pulse across molten seams
	float pulse = 0.88 + 0.16 * sin(TIME * 2.1 + v_wp.x * 0.18 + v_wp.z * 0.13);
	ALBEDO = mix(crust, orange_lava * 0.4, vein_mask * 0.65);
	ROUGHNESS = mix(0.92, 0.32, vein_mask);
	METALLIC = 0.04;
	EMISSION = emit_col * emission_strength * pulse;
}
