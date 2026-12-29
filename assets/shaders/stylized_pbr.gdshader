shader_type spatial;
// Opaque stylized Clone Wars / Ralph McQuarrie "Used Future" PBR shader.
// Intentionally never reads or writes ALPHA so shadows and SSAO stay intact.
// Backwards-compatible: untextured callers leave use_textures = false.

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

// M6.1 Hand-Painted Texture PBR extensions
uniform bool use_textures = false;
uniform bool use_triplanar_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 0.85;
uniform vec3 dust_color : source_color = vec3(0.84, 0.64, 0.45);
uniform float dust_amount : hint_range(0.0, 0.8) = 0.16;
uniform float vertex_ao_strength : hint_range(0.0, 1.0) = 0.60;
// Spherical planet horizon curvature (flat within curvature_flat_radius so local town/aiming stays exact!)
uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00024;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 58.0;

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

vec4 triplanar_sample(sampler2D tex, vec3 wp, vec3 weights, vec2 scale_uv) {
	vec4 sx = texture(tex, wp.zy * scale_uv);
	vec4 sy = texture(tex, wp.xz * scale_uv);
	vec4 sz = texture(tex, wp.xy * scale_uv);
	return sx * weights.x + sy * weights.y + sz * weights.z;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 275.0) {
			float dist_xz = length(wp.xz - cam_pos.xz);
			float excess = max(0.0, dist_xz - curvature_flat_radius);
			float fade = 1.0 - smoothstep(245.0, 275.0, cam_pos.y);
			float drop = min(excess * excess * planet_curvature * fade, 1400.0);
			if (drop > 0.001) {
				vec3 c0 = MODEL_MATRIX[0].xyz;
				vec3 c1 = MODEL_MATRIX[1].xyz;
				vec3 c2 = MODEL_MATRIX[2].xyz;
				VERTEX += vec3(
					-drop * c0.y / max(dot(c0, c0), 1e-6),
					-drop * c1.y / max(dot(c1, c1), 1e-6),
					-drop * c2.y / max(dot(c2, c2), 1e-6)
				);
				wp.y -= drop;
			}
		}
	}
	v_world_pos = wp;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w_abs = abs(v_world_normal);
	float up_factor = clamp(v_world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	float crevice = clamp(1.0 - up_factor, 0.0, 1.0);

	// Fast single-axis dominant UV for triplanar boxes/cliffs (cuts GPU texture bandwidth ~70% on iGPU!)
	vec2 dom_uv = (w_abs.y >= w_abs.x && w_abs.y >= w_abs.z)
		? v_world_pos.xz
		: ((w_abs.x >= w_abs.z) ? v_world_pos.zy : v_world_pos.xy);

	vec3 col;
	float rough = base_roughness;
	float metal = base_metallic;
	float ao_val = 1.0;

	if (use_textures) {
		vec2 t_uv = use_triplanar_tex ? (dom_uv * uv_scale * 0.25) : (UV * uv_scale);
		vec3 tex_alb = texture(albedo_tex, t_uv).rgb;
		vec3 tex_orm = texture(orm_tex, t_uv).rgb;
		vec3 tex_nrm = texture(normal_tex, t_uv).rgb;
		float breakup = value_noise(dom_uv * brush_scale * 0.32);
		col = tex_alb * base_color.rgb;
		col *= 1.0 + (breakup - 0.5) * brush_strength * 1.15;
		float dust_mask = smoothstep(0.58, 0.92, v_world_normal.y) * (0.45 + 0.55 * breakup);
		col = mix(col, dust_color, dust_mask * dust_amount);
		ao_val = tex_orm.r;
		rough = clamp(tex_orm.g, 0.12, 0.98);
		metal = clamp(tex_orm.b * max(base_metallic, 1.0), 0.0, 1.0);
		NORMAL_MAP = tex_nrm;
		NORMAL_MAP_DEPTH = normal_strength;
	} else {
		float brush = brush_fbm(dom_uv * brush_scale * 0.45);
		float grime = value_noise(v_world_pos.xz * brush_scale * 0.9 + v_world_pos.y * 0.6);
		col = mix(base_color.rgb, accent_color.rgb, smoothstep(0.32, 0.78, brush));
		col *= 1.0 + (brush - 0.5) * brush_strength * 2.0;
		col = mix(col, col * shadow_tint * 1.45, crevice * grime_strength * grime);
		rough = clamp(base_roughness + (brush - 0.5) * 0.18 + crevice * 0.08, 0.05, 1.0);
	}

	// Baked cavity AO tint toward cool-violet shadows (matching Clone Wars / concept_05)
	float v_ao = mix(1.0, clamp(COLOR.r, 0.25, 1.0), use_vertex_color * vertex_ao_strength);
	float comb_ao = clamp(ao_val * v_ao, 0.25, 1.0);
	col = mix(col * shadow_tint * 1.15, col, comb_ao);

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	AO = comb_ao;
	SPECULAR = 0.36;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float sky_rim = smoothstep(-0.15, 0.65, v_world_normal.y);
	EMISSION = rim_color * fresnel * rim_strength * (0.35 + 0.65 * sky_rim);
}
