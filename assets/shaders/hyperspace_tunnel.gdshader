shader_type canvas_item;

// Stylized Original Trilogy / Clone Wars hyperspace star-streak tunnel overlay.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float time_offset = 0.0;
uniform vec3 streak_color : source_color = vec3(0.46, 0.78, 1.0);
uniform vec3 core_color : source_color = vec3(0.92, 0.96, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 uv = UV * 2.0 - 1.0;
		float r = max(length(uv), 0.001);
		float angle = atan(uv.y, uv.x);
		float radial_band = floor((angle + 3.14159265) / 6.2831853 * 140.0);
		float seed = hash(vec2(radial_band, 3.7));
		float speed = 2.8 + seed * 3.8;
		float flow = fract(r * 1.3 - (TIME + time_offset) * speed + seed * 10.0);
		float streak = smoothstep(0.18, 0.96, flow) * smoothstep(0.10, 0.55, r);
		float thin = smoothstep(0.32, 0.0, abs(fract((angle + 3.14159265) / 6.2831853 * 140.0) - 0.5));
		float star = streak * thin * (0.55 + 0.85 * step(0.35, seed));

		float glow_tunnel = smoothstep(0.95, 0.06, r) * 0.35 + pow(clamp(1.0 - r, 0.0, 1.0), 2.5) * 0.65;
		vec3 col = mix(vec3(0.02, 0.04, 0.12), streak_color, clamp(glow_tunnel + star * 0.7, 0.0, 1.0));
		col += core_color * star * 1.45;
		col += vec3(0.70, 0.88, 1.0) * smoothstep(0.24, 0.0, r) * 0.9;
		COLOR = vec4(col, clamp(intensity * (0.86 + star * 0.14), 0.0, 1.0));
	}
}
