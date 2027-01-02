shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rings that run out over calm water from a swimming animal, see scripts/creatures/water_ring.gd

instance uniform float age = 0.0; // 0..1

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float front = mix(0.12, 0.96, sqrt(age));
	float a = exp(-pow((r - front) * 14.0, 2.0)) + 0.55 * exp(-pow((r - front * 0.62) * 16.0, 2.0)) + 0.3 * exp(-pow((r - front * 0.3) * 18.0, 2.0));
	ALBEDO = vec3(0.86, 0.97, 0.95);
	ALPHA = clamp(a, 0.0, 1.0) * 0.55 * (1.0 - age) * smoothstep(1.0, 0.9, r);
}
