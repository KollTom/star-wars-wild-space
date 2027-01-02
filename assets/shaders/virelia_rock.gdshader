shader_type spatial;
// Cliffs and mountains of Virelia. Upright faces: broken beds and blocks, laid out in world space from both sides and
// blended at the corners, with dark runs of water. Every ledge is grown over with moss, level tops look like the ground.
// Vertex colour: paint (rgb), baked occlusion (a). UV.x is the baked sun shadow for rocks beyond the shadow map.

uniform sampler2D rock_tex : filter_linear_mipmap, repeat_enable, hint_default_white; // r tone, g hollows
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable, hint_default_white; // r grass strokes, g leaves and soil
uniform sampler2D ground_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float metres_per_tile = 11.0;
uniform vec3 shade_tint = vec3(0.42, 0.50, 0.50);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_nrm) * (FRONT_FACING ? 1.0 : -1.0);
	float side = smoothstep(0.38, 0.62, abs(n.x) / (abs(n.x) + abs(n.z) + 0.001)); // 1: face looks east or west
	float dist = length(VERTEX);
	vec2 a = vec2(world_pos.z, -world_pos.y) / metres_per_tile;
	vec2 b = vec2(world_pos.x + 5.3, -world_pos.y) / metres_per_tile;
	bool distant = dist > 90.0; // small in the picture: one side, no bumps, a third of the time
	vec3 ta;
	vec3 tb;
	vec2 na = vec2(0.0);
	vec2 nb = vec2(0.0);
	vec2 ax = dFdx(a);
	vec2 ay = dFdy(a);
	vec2 bx = dFdx(b);
	vec2 by = dFdy(b);
	if (distant) {
		ta = side > 0.5 ? textureGrad(rock_tex, a, ax, ay).rgb : textureGrad(rock_tex, b, bx, by).rgb;
		tb = ta;
	} else {
		ta = textureGrad(rock_tex, a, ax, ay).rgb;
		tb = textureGrad(rock_tex, b, bx, by).rgb;
		na = textureGrad(rock_normal, a, ax, ay).xy * 2.0 - 1.0;
		nb = textureGrad(rock_normal, b, bx, by).xy * 2.0 - 1.0;
	}
	float near = 1.0 - smoothstep(14.0, 40.0, dist); // close up the same rock again, finer
	if (near > 0.0) {
		ta.r *= mix(1.0, texture(rock_tex, a.yx * 5.3).r * 1.40, near * 0.6);
		tb.r *= mix(1.0, texture(rock_tex, b.yx * 5.3).r * 1.40, near * 0.6);
		na += (texture(rock_normal, a * 5.3).xy * 2.0 - 1.0) * near * 0.6;
		nb += (texture(rock_normal, b * 5.3).xy * 2.0 - 1.0) * near * 0.6;
	}
	vec2 face = vec2(mix(world_pos.x, world_pos.z, side), -world_pos.y);
	float broad = texture(grain, face / vec2(160.0, 26.0)).g;
	float runs = texture(grain, face / vec2(6.0, 70.0)).g;
	vec3 wall = COLOR.rgb * mix(tb.r, ta.r, side) / 0.60 * mix(vec3(0.82, 0.80, 0.76), vec3(1.12, 1.10, 1.06), broad);
	wall *= mix(0.66, 1.05, smoothstep(0.25, 0.58, runs));
	vec3 bump = mix(vec3(nb.x, -nb.y, 0.0), vec3(0.0, -na.y, na.x), side) * 1.15;
	// Moss: thick on level parts, in cushions on ledges and in damp patches of the wall
	float hollow = mix(tb.g, ta.g, side);
	float damp = texture(grain, face / 15.0).g;
	float grown = smoothstep(0.50, 0.72, n.y * 0.85 + bump.y * 0.22 + (damp - 0.5) * 0.75 + (hollow - 0.6) * 0.18);
	vec2 strokes = texture(detail, world_pos.xz / 5.0 + face.y * 0.02).rg;
	vec3 moss = mix(vec3(0.22, 0.30, 0.13), vec3(0.47, 0.55, 0.23), clamp(strokes.r * 1.1 - 0.1 + (damp - 0.5) * 0.6, 0.0, 1.0));
	moss = mix(moss, texture(ground_map, world_pos.xz / 1440.0 + 0.5).rgb * (0.70 + 0.65 * strokes.r), smoothstep(0.72, 0.92, n.y) * 0.8);
	moss *= 0.62 + 0.76 * texture(detail, world_pos.zx / 17.0).g; // cushions that still show from afar
	vec3 col = mix(wall * vec3(1.10, 1.02, 0.92), moss, grown * 0.92);
	float ao = clamp(COLOR.a * 1.22 - 0.06, 0.0, 1.0);
	col *= mix(shade_tint, vec3(1.0), smoothstep(0.10, 0.85, ao));
	col *= mix(vec3(1.0), mix(vec3(0.56, 0.62, 0.64), vec3(1.0), UV.x), smoothstep(60.0, 85.0, dist));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump * (1.0 - grown * 0.65)), 0.0)).xyz);
	AO = ao;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
