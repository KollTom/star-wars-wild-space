shader_type spatial;
render_mode cull_disabled;

// Gently fluttering desert bazaar canvas awning & hanging banner cloth shader.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness : hint_range(0.2, 1.0) = 0.90;
uniform float sway_amp : hint_range(0.0, 0.25) = 0.055;
uniform float sway_speed : hint_range(0.2, 6.0) = 1.8;
uniform float sway_freq : hint_range(0.5, 8.0) = 2.6;
uniform bool use_textures = true;
uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00024;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 58.0;

void vertex() {
	float pin = clamp(UV.y, 0.0, 1.0);
	float wave = sin(TIME * sway_speed + VERTEX.x * sway_freq + VERTEX.z * 1.9);
	float wave2 = cos(TIME * sway_speed * 0.72 + VERTEX.z * 2.5);
	VERTEX.y += (wave * 0.7 + wave2 * 0.3) * sway_amp * pin;
	VERTEX.x += wave2 * sway_amp * 0.35 * pin;
	if (planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 275.0) {
			vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
			}
		}
	}
}

void fragment() {
	if (use_textures) {
		ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.75;
	} else {
		ALBEDO = tint.rgb;
	}
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}
