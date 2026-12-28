shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 trail_color : source_color = vec3(0.22, 0.72, 1.0);
uniform vec3 core_color : source_color = vec3(0.92, 0.98, 1.0);
uniform float intensity : hint_range(0.0, 6.0) = 2.4;

void fragment() {
	// UV.x = 1 at leading blade edge, 0 at tail end.
	// UV.y = 0 at hilt base, 1 at blade tip.
	float age_fade = pow(clamp(UV.x, 0.0, 1.0), 1.65);
	float tip_boost = smoothstep(0.0, 0.2, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y) * 0.3);
	float lead_hot = smoothstep(0.72, 1.0, UV.x);
	vec3 col = mix(trail_color, core_color, lead_hot * 0.72);
	float alpha = age_fade * tip_boost * 0.85;
	ALBEDO = col * intensity * alpha;
	ALPHA = alpha;
}
