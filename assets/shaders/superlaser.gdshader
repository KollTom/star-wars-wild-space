shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A green beam with a white core that flickers along its length.

uniform float power = 0.0;

void fragment() {
	// Only across the beam, so that it also glows when somebody looks along it
	vec3 axis = normalize((VIEW_MATRIX * MODEL_MATRIX[1]).xyz);
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW - axis * dot(VIEW, axis))));
	float core = pow(edge, 5.0);
	float run = 0.86 + 0.14 * sin(UV.y * 900.0 - TIME * 60.0);
	ALBEDO = mix(vec3(0.16, 1.0, 0.2), vec3(0.92, 1.0, 0.88), core) * (0.7 + core) * run;
	ALPHA = clamp(pow(edge, 1.3) * power, 0.0, 1.0);
}
