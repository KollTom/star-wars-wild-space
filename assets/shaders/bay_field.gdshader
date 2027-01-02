shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The magnetic field over a hangar mouth: pale blue, brighter towards the rim, slow ripples.

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float rim = smoothstep(0.82, 1.0, max(abs(p.x), abs(p.y)));
	float ripple = 0.5 + 0.5 * sin(length(p * vec2(2.4, 1.0)) * 22.0 - TIME * 2.4);
	ALBEDO = vec3(0.32, 0.66, 1.0);
	ALPHA = 0.16 + 0.07 * ripple + 0.6 * rim;
}
