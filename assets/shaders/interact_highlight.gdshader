shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;

uniform vec3 stripe_gold : source_color = vec3(1.0, 0.80, 0.12);
uniform vec3 stripe_orange : source_color = vec3(0.98, 0.42, 0.05);
uniform float stripe_scale : hint_range(1.0, 20.0) = 6.5;
uniform float scroll_speed : hint_range(0.0, 6.0) = 1.65;
uniform float overlay_alpha : hint_range(0.0, 1.0) = 0.56;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float diag = (v_world_pos.x + v_world_pos.y + v_world_pos.z * 0.7) * stripe_scale - TIME * scroll_speed;
	float band = smoothstep(0.38, 0.52, fract(diag)) * (1.0 - smoothstep(0.88, 0.98, fract(diag)));
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.9);
	float pulse = 0.86 + 0.14 * sin(TIME * 4.5);
	vec3 col = mix(stripe_orange, stripe_gold, band) * (1.15 * pulse);
	float alpha = clamp((0.20 + band * 0.34 + fres * 0.62) * overlay_alpha, 0.0, 0.88);
	ALBEDO = col;
	ALPHA = alpha;
}
