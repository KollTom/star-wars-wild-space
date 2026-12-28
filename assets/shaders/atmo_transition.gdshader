shader_type canvas_item;

uniform float veil_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float reentry_heat : hint_range(0.0, 1.0) = 0.0;
uniform vec3 veil_color : source_color = vec3(0.88, 0.56, 0.34);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - vec2(0.5);
	float dist = length(c) * 2.0;
	float ang = atan(c.y, c.x);

	// Soft volumetric cloud-haze curtain peaking smoothly at atmosphere/space boundary
	float wave = sin(uv.x * 11.0 + TIME * 1.8) * 0.08 + cos(uv.y * 9.0 - TIME * 1.4) * 0.08;
	float cloud = smoothstep(0.0, 1.0, veil_intensity);
	vec3 dark_tint = mix(veil_color * 0.42, vec3(0.03, 0.04, 0.07), smoothstep(0.35, 0.95, dist));
	vec3 col = mix(veil_color, dark_tint, 0.55 + wave);
	float alpha = clamp(cloud * (0.86 + 0.14 * clamp(dist, 0.0, 1.0)), 0.0, 0.98);

	// Fiery amber-orange plasma ionization streaks radiating from edges during fast re-entry
	if (reentry_heat > 0.01) {
		float streak = pow(max(0.0, sin(ang * 24.0 + TIME * 9.0) * 0.5 + 0.5), 4.0);
		float streak2 = pow(max(0.0, cos(ang * 15.0 - TIME * 13.0) * 0.5 + 0.5), 5.0);
		float edge_mask = smoothstep(0.35, 1.15, dist);
		float plasma = (streak * 0.65 + streak2 * 0.55) * edge_mask * reentry_heat;
		vec3 heat_col = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.88, 0.55), clamp(plasma, 0.0, 1.0));
		col = mix(col, heat_col, clamp(plasma * 1.25, 0.0, 1.0));
		alpha = clamp(alpha + plasma * 0.78, 0.0, 0.98);
	}

	COLOR = vec4(col, alpha);
}
