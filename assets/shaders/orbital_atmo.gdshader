shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never;

uniform vec3 atmo_color : source_color = vec3(0.95, 0.68, 0.42);
uniform vec3 sun_dir = vec3(0.55, 0.36, 0.75);
uniform float intensity : hint_range(0.1, 3.0) = 1.25;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;

varying vec3 v_world_n;

void vertex() {
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Outer back-face Fresnel glow that fades softly to zero at the outer silhouette edge
	float view_dot = clamp(dot(-normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float inner_glow = pow(view_dot, rim_power);
	float outer_soft = smoothstep(0.0, 0.28, view_dot);
	float rim = inner_glow * outer_soft * 1.4;
	float sun_wrap = smoothstep(-0.30, 0.60, dot(normalize(v_world_n), normalize(sun_dir)));
	vec3 col = atmo_color * rim * intensity * (0.14 + 0.86 * sun_wrap);
	ALBEDO = col;
	ALPHA = clamp(rim * (0.20 + 0.80 * sun_wrap), 0.0, 0.85);
}
