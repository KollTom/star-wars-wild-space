shader_type spatial;
// Kyber crystals of Virelia: every facet has its own tone from deep teal to mint, veins inside, bright edges.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

varying vec3 local;

void vertex() {
	local = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n *= sign(dot(n, VIEW));
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float side = fract(sin(dot(floor(wn * 9.0 + 0.5), vec3(12.99, 78.23, 37.7))) * 43758.5);
	float cloud = texture(grain, vec2(local.x + local.z, local.y * 0.8) / 7.0).g;
	float vein = texture(grain, vec2(local.z - local.x, local.y * 0.8) / 2.6 + 0.4).r;
	float tone = clamp(side * 0.80 + cloud * 0.30 + wn.y * 0.30 - 0.08, 0.0, 1.0);
	vec3 col = mix(vec3(0.015, 0.25, 0.30), vec3(0.34, 0.92, 0.70), tone * tone * 0.5 + tone * 0.5);
	col = mix(col, vec3(0.60, 0.98, 0.84), smoothstep(0.62, 0.80, vein) * 0.45);
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.5);
	col = mix(col, vec3(0.86, 1.0, 0.92), fres * 0.30);
	vec3 own = pow(col, vec3(2.2)) * mix(vec3(1.0), COLOR.rgb, 0.4);
	ALBEDO = own * 0.22; // they shine by themselves: the facets must not drown in sunlight
	EMISSION = own * (0.50 + 0.35 * tone);
	NORMAL = n;
	ROUGHNESS = 0.18;
	SPECULAR = 0.35;
}
