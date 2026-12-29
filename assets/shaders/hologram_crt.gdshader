shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 holo_color : source_color = vec3(0.95, 0.66, 0.24);
uniform float scanline_density : hint_range(20.0, 240.0) = 90.0;
uniform float flicker_speed : hint_range(0.5, 30.0) = 9.0;
uniform float base_alpha : hint_range(0.05, 1.0) = 0.55;
uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00024;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 58.0;

void vertex() {
	if (planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 960.0) {
			vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float dist_xz = length(wp.xz - cam_pos.xz);
			float excess = max(0.0, dist_xz - curvature_flat_radius);
			float fade = 1.0 - smoothstep(790.0, 960.0, cam_pos.y);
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
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.8);
	float scan = 0.72 + 0.28 * sin(UV.y * scanline_density - TIME * 4.5);
	float flicker = 0.90 + 0.10 * sin(TIME * flicker_speed) * sin(TIME * 2.7);
	float alpha = clamp((base_alpha * 0.45 + fresnel * 0.75) * scan * flicker, 0.0, 1.0);
	ALBEDO = holo_color * (1.35 + fresnel * 1.4) * scan * flicker;
	ALPHA = alpha;
}
