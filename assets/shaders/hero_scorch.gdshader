shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
// Soot with glowing edges over a hero who burns or just stopped burning. Drawn as an overlay on the model.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float soot = 0.0; // 0..1 how much of the hero is black
uniform float ember = 0.0; // 0..1 how hot the edges still are

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float n = texture(noise_tex, at.xy * 0.55 + at.z * 0.4).g * 0.62 + texture(noise_tex, at.zy * 1.7 + at.x).g * 0.38;
	float edge = soot * 0.95;
	float black = smoothstep(edge + 0.02, edge - 0.10, n);
	float rim = smoothstep(0.030, 0.0, abs(n - edge + 0.01)) * ember * (0.65 + 0.35 * sin(TIME * 8.0 + n * 30.0));
	ALBEDO = mix(vec3(0.018, 0.013, 0.013), vec3(1.5, 0.34, 0.03), rim);
	ALPHA = max(black * 0.72, rim) * step(0.01, soot);
}
