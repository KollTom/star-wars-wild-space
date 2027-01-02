shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The Homeward Light of Virelia: soft at the edges, slow bands that climb, gone in the mist at the top.

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float band = 0.75 + 0.25 * sin(UV.y * 90.0 + TIME * 1.6);
	float up = smoothstep(0.0, 0.42, UV.y);
	ALBEDO = mix(vec3(0.45, 1.0, 0.82), vec3(0.95, 1.0, 0.86), edge);
	ALPHA = edge * band * up * 0.55;
}
