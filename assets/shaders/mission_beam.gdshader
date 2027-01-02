shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// The mission light pillar: a white core with a blue edge, opaque enough to read against a bright sky.
uniform vec3 edge_colour : source_color = vec3(0.05, 0.45, 1.0);
uniform float strength = 0.8;

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float core = smoothstep(0.72, 0.98, facing);
	float pulse = 0.88 + 0.12 * sin(TIME * 2.2 - UV.y * 60.0);
	ALBEDO = mix(edge_colour, vec3(0.80, 0.97, 1.0), core) * 1.25;
	ALPHA = clamp(smoothstep(0.0, 0.75, facing) * strength * pulse * smoothstep(0.0, 0.35, UV.y * 2.0), 0.0, 1.0);
}
