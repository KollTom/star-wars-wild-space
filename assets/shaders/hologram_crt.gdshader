shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 holo_color : source_color = vec3(0.95, 0.66, 0.24);
uniform float scanline_density : hint_range(20.0, 240.0) = 90.0;
uniform float flicker_speed : hint_range(0.5, 30.0) = 9.0;
uniform float base_alpha : hint_range(0.05, 1.0) = 0.55;

void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.8);
	float scan = 0.72 + 0.28 * sin(UV.y * scanline_density - TIME * 4.5);
	float flicker = 0.90 + 0.10 * sin(TIME * flicker_speed) * sin(TIME * 2.7);
	float alpha = clamp((base_alpha * 0.45 + fresnel * 0.75) * scan * flicker, 0.0, 1.0);
	ALBEDO = holo_color * (1.35 + fresnel * 1.4) * scan * flicker;
	ALPHA = alpha;
}
