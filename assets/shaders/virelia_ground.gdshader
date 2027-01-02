shader_type spatial;
// Forest floor of Virelia: one painted map of the whole 1440 m world; up close painted grass, fallen leaves, stones of
// the trails and moss come in, each where the mask wants it.

uniform sampler2D paint_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D mask_map : filter_linear_mipmap, repeat_enable, hint_default_black; // R grass, G trail, B sunlit, A woods
uniform sampler2D detail : filter_linear_mipmap, repeat_enable, hint_default_white; // R grass, G leaves, B stones
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float sun_from = 60.0;
uniform vec3 far_shade = vec3(0.52, 0.62, 0.66);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec4 mask = texture(mask_map, xz / 1440.0 + 0.5);
	vec3 col = texture(paint_map, xz / 1440.0 + 0.5).rgb;
	vec3 n = normalize(world_nrm);
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(30.0, 140.0, dist);

	vec3 d = dist < 150.0 ? texture(detail, xz / 8.0).rgb : vec3(0.5); // far away the small textures only cost time
	vec3 d2 = texture(detail, xz.yx / 22.5 + 0.37).rgb; // turned and larger, hides the repeat
	float broad = texture(grain, xz / 48.0).g;
	float mid = texture(grain, xz / 14.4).g;
	float stones = dist < 150.0 && mask.g > 0.02 ? texture(detail, xz / 6.0).b : 0.5;

	float litter = clamp(mask.a * 1.1 - 0.15, 0.0, 1.0) * smoothstep(0.30, 0.62, mid * 0.6 + broad * 0.5);
	float g = d.r * 0.65 + d2.r * 0.35;
	float turf = mask.r * (1.0 - litter * 0.75);
	col *= mix(1.0, 0.50 + g * 1.05, turf * (0.75 + 0.25 * close));
	vec3 leaves = mix(vec3(0.30, 0.215, 0.12), vec3(0.50, 0.37, 0.20), d.g) * (0.55 + 0.65 * d.g);
	col = mix(col, leaves, litter * 0.72 * (0.35 + 0.65 * close));
	vec3 moss = mix(vec3(0.20, 0.29, 0.12), vec3(0.40, 0.50, 0.20), d2.r);
	col = mix(col, moss, mask.a * smoothstep(0.55, 0.75, 1.0 - mid) * 0.75);
	float bare = clamp(1.0 - mask.r - mask.g, 0.0, 1.0);
	col *= mix(1.0, 0.72 + 0.42 * (0.35 + 0.5 * d.g), bare);
	float path = smoothstep(0.30, 0.62, mask.g + (mid - 0.5) * 0.45);
	vec3 slab = mix(vec3(0.44, 0.385, 0.27), vec3(0.66, 0.585, 0.44), stones);
	col = mix(col, slab * (0.80 + 0.35 * d.g), path * smoothstep(0.42, 0.66, broad * 0.55 + mid * 0.5) * 0.8);
	col *= 0.88 + 0.24 * broad;
	// Darker mossy hollows and paler dry grass, so that open land never looks like one sheet
	float wide = texture(grain, xz.yx / 90.0 + 0.2).g;
	col *= mix(vec3(1.0), mix(vec3(0.62, 0.74, 0.74), vec3(1.05, 1.03, 0.92), smoothstep(0.26, 0.74, wide * 0.60 + broad * 0.40)), mask.r * (1.0 - path));

	vec2 nm = dist < 150.0 ? (texture(detail_normal, xz / 8.0).xy * 2.0 - 1.0) * (0.25 + 0.75 * close) * 0.8 : vec2(0.0);
	col *= mix(vec3(0.94), vec3(0.74, 0.77, 0.70), mask.r * (1.0 - 0.8 * path));
	// Beyond the drawn plants the clumps of the undergrowth are painted
	float clumps = dist > 22.0 ? dot(texture(detail, xz.yx / 37.0 + 0.11).rg, vec2(0.4, 0.6)) : 0.5;
	col *= mix(1.0, 0.45 + 1.15 * smoothstep(0.25, 0.75, clumps), mask.r * (1.0 - path) * smoothstep(22.0, 45.0, dist) * 0.8);
	float far = smoothstep(sun_from, sun_from + 25.0, dist);
	col *= mix(vec3(1.0), mix(far_shade, vec3(1.0), mask.b), far);
	n = normalize(n + vec3(nm.x, 0.0, nm.y));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
