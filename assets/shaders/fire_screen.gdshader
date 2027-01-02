shader_type canvas_item;
render_mode blend_add;
// Flames that lick into the picture from below and the sides while the hero burns in first person

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float strength = 0.0;

void fragment() {
	vec2 uv = vec2(UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0 - UV.y);
	float n = texture(noise_tex, vec2(uv.x * 0.34, uv.y * 0.24 - TIME * 0.28)).g;
	float n2 = texture(noise_tex, vec2(uv.x * 0.80 + 0.4, uv.y * 0.50 - TIME * 0.60)).g;
	float side = abs(UV.x - 0.5) * 2.0;
	// Low in the middle, up to a third of the picture in the corners, so the view stays free
	float body = (0.02 + 0.13 * pow(side, 3.0)) * strength - uv.y * (1.0 - 0.45 * pow(side, 6.0)) + ((n - 0.5) * 0.40 + (n2 - 0.5) * 0.26) * (0.45 + 0.55 * side);
	float a = smoothstep(0.0, 0.10, body) * strength;
	float h = clamp(body * 3.2, 0.0, 1.0);
	vec3 col = mix(vec3(0.80, 0.13, 0.02), vec3(1.0, 0.48, 0.07), smoothstep(0.05, 0.45, h));
	col = mix(col, vec3(1.0, 0.86, 0.45), smoothstep(0.50, 1.0, h));
	float warm = strength * 0.14 * smoothstep(0.35, 1.25, length(UV - 0.5) * 2.0);
	COLOR = vec4(mix(vec3(0.85, 0.20, 0.03), col, a), max(a * 0.62, warm));
}
