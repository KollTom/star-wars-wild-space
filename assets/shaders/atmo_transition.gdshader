shader_type canvas_item;

uniform float veil_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float reentry_heat : hint_range(0.0, 1.0) = 0.0;
uniform float pitch_norm : hint_range(-1.0, 1.0) = 0.0;
uniform float roll_rad = 0.0;
uniform vec3 veil_color : source_color = vec3(0.88, 0.56, 0.34);

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - vec2(0.5);
	float dist = length(c) * 2.0;
	float ang = atan(c.y, c.x);

	// Rotate horizon plane by ship roll & shift vertically with pitch so SPACE vs PLANET is always unmistakable!
	float cr = cos(-roll_rad);
	float sr = sin(-roll_rad);
	vec2 rot_c = vec2(c.x * cr - c.y * sr, c.x * sr + c.y * cr);
	float horizon_y = rot_c.y - pitch_norm * 0.55;
	// Negative horizon_y = upper hemisphere (SPACE), positive = lower hemisphere (PLANET)
	float planet_mask = smoothstep(-0.18, 0.22, horizon_y);
	float horizon_band = exp(-abs(horizon_y) * 10.5);

	float cloud = smoothstep(0.0, 1.0, veil_intensity);
	vec3 space_tint = vec3(0.05, 0.14, 0.28);
	vec3 planet_tint = mix(veil_color, vec3(0.95, 0.62, 0.32), 0.25);
	vec3 col = mix(space_tint, planet_tint, planet_mask);
	col = mix(col, mix(vec3(0.35, 0.80, 1.0), veil_color * 1.15, 0.45), horizon_band * 0.65);

	// Translucent edge-biased atmospheric haze (never blinds the center viewport!)
	float vig = mix(0.10, 0.48, smoothstep(0.28, 1.15, dist));
	float alpha = clamp(cloud * (vig + horizon_band * 0.16), 0.0, 0.54);

	// Fiery amber-orange plasma ionization streaks radiating from edges during fast re-entry
	if (reentry_heat > 0.01) {
		float streak = pow(max(0.0, sin(ang * 24.0 + TIME * 9.0) * 0.5 + 0.5), 4.0);
		float streak2 = pow(max(0.0, cos(ang * 15.0 - TIME * 13.0) * 0.5 + 0.5), 5.0);
		float edge_mask = smoothstep(0.38, 1.15, dist);
		float plasma = (streak * 0.62 + streak2 * 0.52) * edge_mask * reentry_heat;
		vec3 heat_col = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.88, 0.55), clamp(plasma, 0.0, 1.0));
		col = mix(col, heat_col, clamp(plasma * 1.15, 0.0, 1.0));
		alpha = clamp(alpha + plasma * 0.55, 0.0, 0.72);
	}

	COLOR = vec4(col, alpha);
}
