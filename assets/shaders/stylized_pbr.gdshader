shader_type spatial;
// Opaque stylized Clone Wars / "Used Future" PBR shader.
// Intentionally never reads or writes ALPHA so shadows and SSAO stay intact.

uniform vec4 base_color : source_color = vec4(0.76, 0.59, 0.42, 1.0);
uniform vec4 accent_color : source_color = vec4(0.62, 0.44, 0.30, 1.0);
uniform float base_roughness : hint_range(0.05, 1.0) = 0.78;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float brush_scale : hint_range(0.2, 8.0) = 1.8;
uniform float brush_strength : hint_range(0.0, 0.4) = 0.14;
uniform float grime_strength : hint_range(0.0, 0.5) = 0.16;
uniform vec3 rim_color : source_color = vec3(1.0, 0.78, 0.52);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform vec3 shadow_tint : source_color = vec3(0.42, 0.32, 0.46);
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float brush_fbm(vec2 uv) {
	float v = 0.0;
	v += value_noise(uv * vec2(1.0, 2.8)) * 0.55;
	v += value_noise(uv * vec2(2.4, 5.5) + vec2(7.3, 2.1)) * 0.30;
	v += value_noise(uv * vec2(5.1, 10.0) + vec2(1.7, 9.2)) * 0.15;
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w_abs = abs(v_world_normal);
	vec3 weights = pow(max(w_abs, vec3(0.0001)), vec3(4.0));
	weights /= (weights.x + weights.y + weights.z);

	float n_x = brush_fbm(v_world_pos.zy * brush_scale * 0.45);
	float n_y = brush_fbm(v_world_pos.xz * brush_scale * 0.45);
	float n_z = brush_fbm(v_world_pos.xy * brush_scale * 0.45);
	float brush = n_x * weights.x + n_y * weights.y + n_z * weights.z;

	float grime = value_noise(v_world_pos.xz * brush_scale * 0.9 + v_world_pos.y * 0.6);
	float up_factor = clamp(v_world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	float crevice = clamp(1.0 - up_factor, 0.0, 1.0);

	vec3 col = mix(base_color.rgb, accent_color.rgb, smoothstep(0.32, 0.78, brush));
	col *= 1.0 + (brush - 0.5) * brush_strength * 2.0;
	col = mix(col, col * shadow_tint * 1.45, crevice * grime_strength * grime);

	vec3 vcol = COLOR.rgb;
	ALBEDO = mix(col, col * vcol, use_vertex_color);
	ROUGHNESS = clamp(base_roughness + (brush - 0.5) * 0.18 + crevice * 0.08, 0.05, 1.0);
	METALLIC = base_metallic;
	SPECULAR = 0.35;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float sky_rim = smoothstep(-0.15, 0.65, v_world_normal.y);
	EMISSION = rim_color * fresnel * rim_strength * (0.35 + 0.65 * sky_rim);
}
