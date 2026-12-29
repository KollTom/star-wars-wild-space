shader_type spatial;
// Alpha-transparent / unshaded curved-world shader for oasis water, windows, ghost pieces, and beacon orbs.

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.42;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;
uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 emission_col : source_color = vec3(0.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform bool unshaded_mode = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float curvature_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00024;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 58.0;

void vertex() {
	if (curvature_enabled > 0.001 && planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 275.0) {
			vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float dist_xz = length(wp.xz - cam_pos.xz);
			float excess = max(0.0, dist_xz - curvature_flat_radius);
			float fade = (1.0 - smoothstep(245.0, 275.0, cam_pos.y)) * curvature_enabled;
			float drop = min(excess * excess * planet_curvature * fade, 1400.0);
			if (drop > 0.001) {
				vec3 c0 = MODEL_MATRIX[0].xyz;
				vec3 c1 = MODEL_MATRIX[1].xyz;
				vec3 c2 = MODEL_MATRIX[2].xyz;
				VERTEX += vec3(-drop * c0.y / max(dot(c0, c0), 1e-6), -drop * c1.y / max(dot(c1, c1), 1e-6), -drop * c2.y / max(dot(c2, c2), 1e-6));
			}
		}
	}
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 col = albedo_color;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, uv);
	}
	if (unshaded_mode) {
		ALBEDO = vec3(0.0);
		vec3 em = (emission_energy > 0.0) ? (emission_col * emission_energy) : col.rgb;
		if (use_emission_tex) {
			em *= texture(emission_tex, uv).rgb;
		}
		EMISSION = em;
	} else {
		ALBEDO = col.rgb;
		ROUGHNESS = roughness_val;
		METALLIC = metallic_val;
		if (emission_energy > 0.0 || use_emission_tex) {
			vec3 em = emission_col;
			if (use_emission_tex) {
				vec3 et = texture(emission_tex, uv).rgb;
				em = (length(emission_col) > 0.001) ? (em * et) : et;
			}
			EMISSION = em * max(emission_energy, use_emission_tex ? 1.0 : 0.0);
		}
	}
	ALPHA = col.a;
}
