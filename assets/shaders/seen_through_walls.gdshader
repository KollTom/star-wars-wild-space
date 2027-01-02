shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, depth_test_inverted, blend_mix, fog_disabled, shadows_disabled;

// Drawn only where something solid stands in front of the enemy. The depth is pulled towards the viewer by "gap"
// metres, so an arm in front of the chest does not count as a wall.
uniform vec4 colour : source_color = vec4(1.0, 0.22, 0.12, 1.0);
uniform float gap = 1.4;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	float len = max(length(view.xyz), 0.01);
	vec4 near_clip = PROJECTION_MATRIX * vec4(view.xyz * max(1.0 - gap / len, 0.05), 1.0);
	POSITION = vec4(clip.xy, near_clip.z / near_clip.w * clip.w, clip.w);
}

void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);
	ALBEDO = colour.rgb;
	ALPHA = 0.45 + 0.5 * rim;
}
