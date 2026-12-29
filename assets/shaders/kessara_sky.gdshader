shader_type sky;
// Kessara Twin-Moon Twilight Sky Shader.
// Smoothly blends the lower hemisphere below the curved horizon into warm atmospheric
// twilight haze so NO sharp flat brown ground seam appears behind the curving planet edge.

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 haze_color : source_color = vec3(0.76, 0.49, 0.37);
uniform vec3 deep_haze_color : source_color = vec3(0.36, 0.21, 0.16);
uniform float energy_multiplier : hint_range(0.0, 4.0) = 1.12;
uniform float space_fade : hint_range(0.0, 1.0) = 0.0;

void sky() {
	vec3 dir = normalize(EYEDIR);
	if (AT_CUBEMAP_PASS) {
		// Fast ambient sky/horizon gradient for radiance cubemap bakes (skips pano trig/fetch).
		float up = smoothstep(-0.15, 0.65, dir.y);
		float down = smoothstep(0.05, -0.45, dir.y);
		vec3 zenith = haze_color * 0.48 + vec3(0.14, 0.16, 0.24);
		vec3 amb = mix(haze_color, zenith, up);
		amb = mix(amb, deep_haze_color, down * 0.85);
		COLOR = mix(amb * energy_multiplier, vec3(0.012, 0.016, 0.030), space_fade);
	} else {
		float u = atan(dir.x, -dir.z) / (2.0 * PI) + 0.5;
		float v = acos(clamp(dir.y, -1.0, 1.0)) / PI;
		vec3 pano = texture(panorama_tex, vec2(u, v)).rgb * energy_multiplier;
		// Smooth atmospheric horizon fade for curved planet edges (-0.25 .. +0.06)
		float below_mask = smoothstep(0.05, -0.22, dir.y);
		float deep_mask = smoothstep(-0.08, -0.55, dir.y);
		vec3 ground_haze = mix(haze_color, deep_haze_color, deep_mask);
		vec3 col = mix(pano, ground_haze, below_mask * 0.92);
		COLOR = mix(col, vec3(0.012, 0.016, 0.030), space_fade);
	}
}
