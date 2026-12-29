shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Soft painterly crepuscular god-ray sunbeam shader for Mos Vespera canyon gorge.
// Very low GPU cost (< 0.2 ms for 4-5 shafts on Radeon iGPU).

uniform vec3 beam_color : source_color = vec3(1.0, 0.78, 0.46);
uniform float intensity : hint_range(0.0, 1.0) = 0.14;
uniform float shimmer_speed : hint_range(0.0, 2.0) = 0.25;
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
	// Fade softly at cylinder/cone edges facing away from camera
	float edge = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.65);
	// Fade softly near top origin and bottom haze end
	float v_fade = smoothstep(0.0, 0.28, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
	// Gentle dust streaks drifting along beam length
	float streak = 0.80 + 0.20 * sin(UV.x * 26.0 + TIME * shimmer_speed) * cos(UV.y * 8.0 - TIME * shimmer_speed * 0.6);
	float alpha = edge * v_fade * streak * intensity;
	ALBEDO = beam_color * alpha * 1.45;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
