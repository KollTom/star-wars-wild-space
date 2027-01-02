shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// A glare that always faces the camera, with long thin rays.

uniform float power = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.46, 1.0);

void vertex() {
	mat4 turn = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * turn * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float rays = pow(0.5 + 0.5 * sin(a * 7.0 + 0.6), 6.0) * 0.5 + pow(0.5 + 0.5 * sin(a * 13.0 + 2.0), 9.0) * 0.35;
	float streak = exp(-abs(p.y) * 46.0) * exp(-abs(p.x) * 2.4);
	float glare = exp(-d * 7.5) * 1.6 + exp(-d * 3.2) * 0.4 * (0.55 + rays) + streak * 0.9;
	float edge = smoothstep(1.0, 0.6, d);
	vec3 c = mix(tint.rgb, vec3(1.0), clamp(glare * power * 0.7, 0.0, 1.0));
	ALBEDO = c * glare * power * edge;
	ALPHA = clamp(glare * power * edge, 0.0, 1.0);
}
