shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Animated flat-world luminous sanctuary water shader (Virelia pools, rivers & Crystal Lagoon).
uniform vec3 shallow_color : source_color = vec3(0.22, 0.78, 0.76);
uniform vec3 deep_color : source_color = vec3(0.06, 0.34, 0.38);
uniform vec3 kyber_glint_color : source_color = vec3(0.38, 0.96, 1.0);
uniform float wave_speed : hint_range(0.0, 2.0) = 0.38;
uniform float wave_amp : hint_range(0.0, 0.25) = 0.04;
uniform float alpha_val : hint_range(0.2, 1.0) = 0.84;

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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(wp.x * 0.45 + TIME * wave_speed * 2.4) * cos(wp.z * 0.38 - TIME * wave_speed * 1.9);
	VERTEX.y += ripple * wave_amp;
	wp.y += ripple * wave_amp;
	v_wp = wp;
}

void fragment() {
	vec2 uv = v_wp.xz * 0.24;
	float t = TIME * wave_speed;
	float r1 = vnoise(uv + vec2(t * 0.42, t * 0.26));
	float r2 = vnoise(uv * 1.85 + vec2(-t * 0.34, t * 0.51) + vec2(4.2, 8.7));
	float caustic = smoothstep(0.58, 0.86, abs(r1 - r2) * 2.4 + r1 * 0.35);
	float depth_n = clamp(r1 * 0.65 + r2 * 0.35, 0.0, 1.0);

	vec3 col = mix(deep_color, shallow_color, depth_n);
	col = mix(col, kyber_glint_color, caustic * 0.36);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	ROUGHNESS = mix(0.22, 0.08, fresnel);
	METALLIC = 0.08;
	SPECULAR = 0.72;
	EMISSION = kyber_glint_color * (caustic * 0.55 + fresnel * 0.28 + 0.14);
	ALPHA = clamp(alpha_val + fresnel * 0.12, 0.0, 1.0);
}
