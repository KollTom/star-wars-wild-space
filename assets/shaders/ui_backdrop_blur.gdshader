shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 5.0) = 2.6;
uniform vec4 tint_color : source_color = vec4(0.015, 0.024, 0.044, 0.80);

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * (2.5 + blur_lod * 1.4);
	vec3 col = textureLod(screen_tex, SCREEN_UV, blur_lod).rgb * 0.28;
	col += textureLod(screen_tex, SCREEN_UV + vec2(px.x, 0.0), blur_lod).rgb * 0.12;
	col += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, 0.0), blur_lod).rgb * 0.12;
	col += textureLod(screen_tex, SCREEN_UV + vec2(0.0, px.y), blur_lod).rgb * 0.12;
	col += textureLod(screen_tex, SCREEN_UV + vec2(0.0, -px.y), blur_lod).rgb * 0.12;
	col += textureLod(screen_tex, SCREEN_UV + vec2(px.x, px.y), blur_lod).rgb * 0.06;
	col += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y), blur_lod).rgb * 0.06;
	col += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y), blur_lod).rgb * 0.06;
	col += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, -px.y), blur_lod).rgb * 0.06;
	float vig = smoothstep(0.32, 0.92, length((UV - vec2(0.5)) * vec2(1.15, 1.0)));
	vec3 tinted = mix(col, tint_color.rgb, clamp(tint_color.a + vig * 0.14, 0.0, 0.94));
	COLOR = vec4(tinted, 1.0);
}
