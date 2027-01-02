shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A burning splinter that faces the camera.

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float glow = exp(-d * 4.0) * smoothstep(1.0, 0.7, d);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), glow * 0.6) * 1.4;
	ALPHA = clamp(glow * 1.5, 0.0, 1.0) * COLOR.a;
}
