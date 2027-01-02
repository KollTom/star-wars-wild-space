shader_type sky;
// The game's hand-painted Kessara twilight, with its two painted moons cut out and hung over the gorge.

uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D band : source_color, filter_linear, repeat_enable; // build_sky_band.py
uniform vec3 haze : source_color = vec3(1.0, 0.77, 0.52);
uniform vec3 zenith : source_color = vec3(0.37, 0.32, 0.54);
uniform float energy_multiplier = 1.0;
uniform float space_fade : hint_range(0.0, 1.0) = 0.0;

// Disc of the painting (centre/radius in UV of a 1376x768 image) placed at az/el degrees, lit side turned to the sun.
vec4 moon(vec3 dir, vec2 az_el, float radius_deg, vec2 c, float r_px) {
	vec2 a = radians(az_el);
	vec3 m = vec3(sin(a.x) * cos(a.y), sin(a.y), -cos(a.x) * cos(a.y));
	vec3 right = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
	vec2 p = vec2(dot(dir, right), dot(dir, cross(right, m))) / sin(radians(radius_deg));
	float d = length(p);
	if (d > 1.0 || dot(dir, m) < 0.0) {
		return vec4(0.0);
	}
	vec3 t = textureLod(painting, c + vec2(-p.x / 1376.0, -p.y / 768.0) * r_px, 0.0).rgb;
	float lit = smoothstep(0.30, 0.62, dot(t, vec3(0.33)));
	float other = smoothstep(0.22, 0.30, distance(p, vec2(-1.03, 0.17))); // hides the painted small moon in the big disc
	return vec4(t * 1.25, smoothstep(1.0, 0.94, d) * mix(0.20, 1.0, lit) * mix(1.0, other, step(3.0, radius_deg)));
}

void sky() {
	float el = degrees(asin(clamp(EYEDIR.y, -1.0, 1.0)));
	vec3 col;
	if (AT_CUBEMAP_PASS) {
		col = mix(haze, zenith, smoothstep(-5.0, 55.0, el));
		col = mix(col, haze * vec3(0.52, 0.40, 0.44), smoothstep(0.0, -50.0, el));
	} else {
		// The painting without moons and with joining ends, four times around.
		float az = degrees(atan(EYEDIR.x, -EYEDIR.z));
		float v = 1.0 - clamp((el + 3.0) / 40.0, 0.001, 0.999);
		col = textureLod(band, vec2(az / 90.0 + 0.5, v), 0.0).rgb;
		col = max((col - 0.40) * 1.30 + 0.40, vec3(0.0));
		col = mix(col, zenith, smoothstep(7.0, 30.0, el) * 0.80);
		col = mix(col, zenith, smoothstep(18.0, 36.0, el)); // the painting ends at 37 degrees
		vec3 low_sun = vec3(0.86, 0.10, -0.50); // gold breaking over the east rim
		col += vec3(0.55, 0.32, 0.08) * pow(max(dot(EYEDIR, normalize(low_sun)), 0.0), 7.0);
		vec4 a = moon(EYEDIR, vec2(20.0, 12.0), 4.6, vec2(0.6860, 0.2773), 117.0);
		vec4 b = moon(EYEDIR, vec2(27.0, 15.5), 1.6, vec2(0.7733, 0.2513), 21.0);
		col = mix(col, a.rgb, a.a);
		col = mix(col, b.rgb, b.a);
		col = mix(col, haze, smoothstep(4.0, -2.0, el));
	}
	COLOR = mix(col * energy_multiplier, vec3(0.012, 0.016, 0.030), space_fade);
}
