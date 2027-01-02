shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Pillar of starlight over the great crystal of the observatory

varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	float soft = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float pulse = 0.85 + 0.15 * sin(TIME * 0.9 + high * 0.12);
	ALBEDO = vec3(0.30, 1.0, 0.82) * soft * pulse * 0.30 * (1.0 - smoothstep(70.0, 136.0, high));
}
