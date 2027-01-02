shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Soft drifting haze sheet inside the gorge.

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 color : source_color = vec3(0.90, 0.66, 0.58);
uniform float opacity = 0.5;
uniform float drift = 0.004;

void fragment() {
	float a = texture(mask_tex, UV * vec2(1.0, 0.45) + vec2(TIME * drift, 0.0)).g;
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x) * smoothstep(0.0, 0.55, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = color;
	ALPHA = smoothstep(0.15, 0.95, a) * edge * opacity;
}
