shader_type spatial;
// Kessara's open ground: one painted map of the whole 1440 m world, with grain, wind ripples and road wear up close.

uniform sampler2D paint_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D mask_map : filter_linear_mipmap, repeat_enable, hint_default_black; // R sand, G road, B sunlit
uniform sampler2D grain_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D flag_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float sun_from = 60.0;
uniform vec3 gain = vec3(1.0);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec2 uv = xz / 1440.0 + 0.5;
	vec3 mask = texture(mask_map, uv).rgb;
	vec3 col = texture(paint_map, uv).rgb * gain;
	vec3 n = normalize(world_nrm);
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(25.0, 90.0, dist);

	float grain = texture(grain_tex, xz / 6.0).r;
	float broad = texture(grain_tex, xz / 48.0).g;
	col *= mix(1.0, grain / 0.80, 0.38 * (1.0 - 0.7 * mask.r) * (0.35 + 0.65 * close));
	col *= 0.90 + 0.20 * broad;
	vec2 nm = (texture(grain_normal, xz / 6.0).xy * 2.0 - 1.0) * 0.42 * (1.0 - 0.75 * mask.r) * (0.25 + 0.75 * close); // its 6 m repeat would show as a weave far off

	if (close > 0.0) { // skipped beyond 90 m, where most of the screen is
		// Wind ripples: warped lines across the drifted sand, gone on roads and slopes.
		float warp = texture(grain_tex, xz / 90.0).g * 5.0 + texture(grain_tex, xz / 22.5).g * 1.1;
		float ph = dot(xz, vec2(0.86, 0.51)) * 2.6 + warp * 5.0;
		float rip = mask.r * close * (1.0 - mask.g) * smoothstep(0.80, 0.95, n.y) * smoothstep(0.25, 0.6, broad + mask.r * 0.4);
		nm += vec2(0.86, 0.51) * cos(ph) * 0.20 * rip;
		col *= 1.0 + 0.055 * sin(ph + 0.8) * rip;

		// Caravan roads: packed earth with worn slabs showing through in places.
		vec3 slab = texture(flag_tex, xz / 8.0).rgb;
		float worn = mask.g * smoothstep(0.42, 0.62, broad) * close;
		col = mix(col, slab * vec3(0.92, 0.80, 0.68), worn * 0.55);
	}

	float far = smoothstep(sun_from, sun_from + 25.0, dist);
	col *= mix(vec3(1.0), mix(vec3(0.60, 0.56, 0.70), vec3(1.0), mask.b), far);
	n = normalize(n + vec3(nm.x, 0.0, nm.y));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
