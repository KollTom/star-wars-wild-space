shader_type spatial;
// Open ground of Ignis Prime: one painted map of the whole 1440 m world, with broken crust, glowing cracks, ash ripples
// and road wear up close.

uniform sampler2D paint_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D mask_map : filter_linear_mipmap, repeat_enable, hint_default_black; // R 0 ash dune .. 0.5 plain .. 1 hot cracks, G road, B sunlit, A lit by lava
uniform sampler2D crust_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white; // R tone, G cracks
uniform sampler2D crust_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float sun_from = 60.0;
uniform vec3 far_shade = vec3(0.60, 0.50, 0.60);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec4 mask = texture(mask_map, xz / 1440.0 + 0.5);
	float heat = clamp(mask.r * 2.0 - 1.04, 0.0, 1.0);
	float dune = clamp(0.96 - mask.r * 2.0, 0.0, 1.0);
	vec3 col = texture(paint_map, xz / 1440.0 + 0.5).rgb;
	vec3 n = normalize(world_nrm);
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(25.0, 90.0, dist);

	vec3 crust = texture(crust_tex, xz / 18.0).rgb;
	float broad = texture(grain_tex, xz / 48.0).g;
	float bare = (1.0 - dune) * (1.0 - 0.8 * mask.g);
	col *= 0.86 + 0.28 * broad;
	float plates = bare * max(0.30 + smoothstep(0.42, 0.68, broad) * 0.55, min(heat * 4.0, 1.0)); // broken crust, stronger in patches
	col *= mix(1.0, crust.r * 1.35, plates * 0.8 + bare * 0.15);
	col *= 1.0 - 0.5 * crust.g * plates;
	vec2 nm = vec2(0.0);

	if (close > 0.0) { // gravel and wind ripples; skipped far away, where nobody sees them
		float grain = texture(grain_tex, xz / 6.0).r;
		col *= mix(1.0, grain / 0.80, 0.30 * close);
		if (plates > 0.0) {
			nm = (texture(crust_normal, xz / 18.0).xy * 2.0 - 1.0) * 1.1 * plates * close;
		}
		float gravel = close * (1.0 - 0.55 * dune); // the same crust at the size of gravel, so the ground is never smooth at the feet
		vec2 fine = vec2(xz.x * 0.8 - xz.y * 0.6, xz.x * 0.6 + xz.y * 0.8) / 3.1;
		vec2 grit = texture(crust_tex, fine).rg;
		col *= mix(1.0, (0.62 + 0.52 * grit.r) * (1.0 - 0.35 * grit.g), gravel * (0.45 + 0.55 * smoothstep(0.35, 0.65, grain)));
		nm += (texture(crust_normal, fine).xy * 2.0 - 1.0) * 0.55 * gravel;
		if (dune > 0.0) {
			float warp = texture(grain_tex, xz / 90.0).g * 5.0 + texture(grain_tex, xz / 22.5).g * 1.1;
			float ph = dot(xz, vec2(0.51, 0.86)) * 2.6 + warp * 5.0;
			float rip = dune * close * (1.0 - mask.g) * smoothstep(0.80, 0.95, n.y);
			nm += vec2(0.51, 0.86) * cos(ph) * 0.22 * rip;
			col *= 1.0 + 0.07 * sin(ph + 0.8) * rip;
		}
	}

	float far = smoothstep(sun_from, sun_from + 25.0, dist);
	col *= mix(vec3(1.0), mix(far_shade, vec3(1.0), mask.b), far);
	n = normalize(n + vec3(nm.x, 0.0, nm.y));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	float breath = 0.8 + 0.2 * sin(TIME * 0.7 + broad * 19.0);
	float crack = smoothstep(0.75 - 0.6 * heat, 1.0 - 0.3 * heat, crust.g) * smoothstep(0.0, 0.25, heat) * (1.0 - mask.g);
	EMISSION = vec3(1.0, 0.13, 0.012) * crack * 1.7 * breath + ALBEDO * vec3(1.0, 0.34, 0.10) * mask.a * 1.8;
}
