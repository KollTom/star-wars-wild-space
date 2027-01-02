shader_type sky;
// Painted sky of Virelia behind bright mist: pale over the horizon and warm round the sun, as in the pictures.

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 mist_color : source_color = vec3(0.62, 0.78, 0.70);
uniform vec3 to_sun = vec3(-0.56, 0.71, 0.41);
uniform float energy_multiplier : hint_range(0.0, 4.0) = 1.35;
uniform float space_fade : hint_range(0.0, 1.0) = 0.0;

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 col;
	if (AT_CUBEMAP_PASS) {
		col = mix(mist_color, vec3(0.20, 0.42, 0.40), smoothstep(0.0, 0.8, dir.y));
	} else {
		float u = atan(dir.x, -dir.z) / (2.0 * PI) + 0.5;
		float v = clamp(acos(clamp(dir.y, -1.0, 1.0)) / PI, 0.002, 0.998);
		vec3 pano = textureLod(panorama_tex, vec2(u, v), 0.0).rgb; // fixed level: u jumps at the join
		vec3 top = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			top += textureLod(panorama_tex, vec2(float(i) / 8.0, 0.06), 5.0).rgb * 0.125;
		}
		pano = mix(pano, top, smoothstep(0.90, 0.99, dir.y)) * energy_multiplier;
		float up = max(dir.y, 0.0);
		col = mix(pano, mist_color, mix(1.0, 0.30, smoothstep(0.02, 0.55, up)));
		float s = max(dot(dir, normalize(to_sun)), 0.0);
		col += vec3(1.0, 0.92, 0.66) * (pow(s, 5.0) * 0.22 + pow(s, 60.0) * 0.5);
	}
	COLOR = mix(col, vec3(0.012, 0.016, 0.030), space_fade);
}
