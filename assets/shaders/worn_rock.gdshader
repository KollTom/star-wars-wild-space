shader_type spatial;
// Cliffs and mountains of every planet. Upright faces: beds, joints and chipped blocks, laid out in world space from the
// east or the south, with a ragged change at the corners. Level faces: loose grit. Vertex colour: paint (rgb), baked occlusion (a).
// Software drawing showed how dear every texture read is here: a wall takes 3, level ground 2, close up 2 more.
// UV.x is the baked sun shadow for rocks beyond the shadow map, UV.y how much lava lights them.

uniform sampler2D rock_tex : filter_linear_mipmap, repeat_enable, hint_default_white; // r tone, g cracks
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 band_dark = vec3(0.80, 0.72, 0.76); // broad strata: darkest and lightest beds
uniform vec3 band_light = vec3(1.14, 1.15, 1.10);
uniform sampler2D grit_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D crust_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D crust_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float metres_per_tile = 12.0;
uniform float gravel = 1.0; // how stony level parts are
uniform float level_tone = 0.80;
uniform float ground_share = 0.65; // colour of the open ground on level parts
uniform vec3 shade_tint = vec3(0.50, 0.40, 0.48);
uniform float lava_glow = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.35; // the low sun drew thin shadow lines across level sand
	}
}

void fragment() {
	vec3 n = normalize(world_nrm) * (FRONT_FACING ? 1.0 : -1.0);
	float flat_part = smoothstep(0.56, 0.80, n.y);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(14.0, 40.0, dist); // close up the same rock again, finer
	float close = 1.0 - smoothstep(25.0, 90.0, dist); // gravel; from afar its tiles would show
	vec3 col = vec3(0.0);
	vec3 bump = vec3(0.0);
	if (flat_part < 1.0) {
		bool east = abs(n.x) > abs(n.z) * (1.0 + 0.35 * sin(world_pos.y * 1.7 + 2.0 * sin(world_pos.x * 0.9 + world_pos.z * 1.1)));
		vec2 uv = vec2(east ? world_pos.z : world_pos.x + 5.3, -world_pos.y);
		vec2 tuv = uv / metres_per_tile;
		float tone = texture(rock_tex, tuv).r;
		vec2 m = texture(rock_normal, tuv).xy * 2.0 - 1.0;
		if (near > 0.0) {
			tone *= mix(1.0, texture(rock_tex, tuv.yx * 5.3).r * 1.40, near * 0.6);
			m += (texture(rock_normal, tuv * 5.3).xy * 2.0 - 1.0) * near * 0.6;
		}
		col = COLOR.rgb * tone / 0.62 * mix(band_dark, band_light, texture(grit_tex, uv / vec2(160.0, 26.0)).g) * (1.0 - flat_part);
		bump = (east ? vec3(0.0, -m.y, m.x) : vec3(m.x, -m.y, 0.0)) * 1.1 * (1.0 - flat_part);
	}
	if (flat_part > 0.0) {
		float grit = level_tone * (0.90 + 0.20 * texture(grit_tex, world_pos.xz / 48.0).g);
		if (close > 0.0) {
			grit *= mix(1.0, texture(grit_tex, world_pos.xz / 6.0).r / 0.80, 0.30 * close);
			if (gravel > 0.0) {
				vec2 g = vec2(world_pos.x * 0.8 - world_pos.z * 0.6, world_pos.x * 0.6 + world_pos.z * 0.8) / 3.1; // gravel, as on the open ground
				vec2 stones = texture(crust_tex, g).rg;
				vec2 big = texture(crust_tex, world_pos.zx / 11.0).rg;
				grit = mix(grit, (0.60 + 0.55 * stones.r) * (1.0 - 0.45 * stones.g) * (0.72 + 0.36 * big.r) * (1.0 - 0.2 * big.g), close * gravel);
				vec2 m = (texture(crust_normal, g).xy * 2.0 - 1.0) * 0.8 + (texture(crust_normal, world_pos.zx / 11.0).yx * 2.0 - 1.0) * 0.5;
				bump += vec3(m.x, 0.0, m.y) * 0.9 * flat_part * close * gravel;
			}
		}
		col += mix(COLOR.rgb, texture(ground_map, world_pos.xz / 1440.0 + 0.5).rgb, ground_share) * grit * flat_part;
	}
	float ao = clamp(COLOR.a * 1.22 - 0.06, 0.0, 1.0);
	col *= mix(shade_tint, vec3(1.0), smoothstep(0.10, 0.85, ao));
	float far = smoothstep(60.0, 85.0, dist);
	col *= mix(vec3(1.0), mix(vec3(0.60, 0.56, 0.70), vec3(1.0), UV.x), far);
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump), 0.0)).xyz);
	AO = ao;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * vec3(1.0, 0.34, 0.10) * UV.y * lava_glow;
}
