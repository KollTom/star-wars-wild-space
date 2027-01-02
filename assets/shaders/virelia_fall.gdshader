shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap;
// Falling water and the foam it makes (tools/blender_scripts/virelia/build_falls.py). UV: metres across, seconds since the
// lip: the pattern moves with time alone, so it runs slowly over the edge and gets faster and longer on the way down.
// Vertex colour: r how solid (0 at the edges), g 1 on flat water, b foam.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 body = vec3(0.34, 0.62, 0.62);
uniform vec3 light = vec3(0.93, 0.99, 0.98);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 5.0 + UV.x * 1.7 - UV.y * 9.0;
	VERTEX += NORMAL * sin(t) * 0.05 * (1.0 - COLOR.g) * COLOR.b * COLOR.r;
}

void fragment() {
	float run = UV.y - TIME;
	float side = UV.x + world_pos.x * 0.13; // no two falls alike
	float thin = texture(grain, vec2(side * 0.42, run * 0.30)).g;
	float fine = texture(grain, vec2(side * 1.10 + 0.37, run * 0.52)).g;
	float lump = texture(grain, vec2(side * 0.17 + 0.71, run * 0.62)).g;
	float mean = 0.5;
	float strand = smoothstep(0.34, 0.72, thin * 0.50 + fine * 0.28 + lump * 0.34 - 0.06 * mean);
	float foam = COLOR.b;
	vec3 col = mix(body, light, clamp(strand * 0.85 + foam * 0.30, 0.0, 1.0));
	col *= mix(0.80, 1.06, smoothstep(0.25, 0.75, fine));
	float fall = mix(0.62, 0.97, strand) * smoothstep(0.02, 0.40, COLOR.r * 1.15 - (1.0 - lump) * 0.34 - foam * (1.0 - strand) * 0.30 + 0.10);
	// Flat water: thin and clear with foam that drifts on
	float skin = smoothstep(0.40, 0.66, thin * 0.45 + lump * 0.40 + fine * 0.15 + foam * 0.24 - 0.10);
	float flat_a = smoothstep(0.0, 0.5, COLOR.r) * mix(0.34, 0.92, skin);
	flat_a = mix(flat_a, skin * smoothstep(0.0, 0.55, COLOR.r), smoothstep(0.36, 0.40, foam) + 1.0 - smoothstep(0.30, 0.34, foam)); // rings are foam alone
	col = mix(col, mix(vec3(0.24, 0.56, 0.55), light, skin), COLOR.g);
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	EMISSION = ALBEDO * 0.14;
	BACKLIGHT = ALBEDO * 0.35;
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
	ALPHA = clamp(mix(fall, flat_a, COLOR.g), 0.0, 1.0);
}
