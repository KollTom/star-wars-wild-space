shader_type spatial;
render_mode unshaded, cull_disabled;
// Flowing lava with dark rafts of crust. Vertex colour: r towards the middle, gb flow direction.

uniform sampler2D crust_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float speed = 1.1; // m/s
uniform float energy = 1.0;

varying vec3 world_pos;
varying vec2 fall; // on a lavafall the pattern runs on downwards

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fall = -(COLOR.gb * 2.0 - 1.0) * world_pos.y * smoothstep(0.3, 0.7, 1.0 - abs(normalize(mat3(MODEL_MATRIX) * NORMAL).y));
}

vec2 layer(vec2 xz, vec2 flow, float phase) {
	vec2 p = xz - flow * speed * 9.0 * (phase - 0.5);
	vec2 bend = vec2(texture(grain_tex, p / 45.0).g, texture(grain_tex, p.yx / 36.0 + 0.3).g) - 0.5;
	vec3 c = texture(crust_tex, (p + bend * 9.0) / 24.0).rgb;
	return vec2(c.g, c.r);
}

void fragment() {
	vec2 flow = COLOR.gb * 2.0 - 1.0;
	vec2 xz = world_pos.xz + fall;
	float t = TIME / 9.0;
	float a = fract(t);
	float b = fract(t + 0.5);
	vec2 s = mix(layer(xz, flow, a), layer(xz + 11.0, flow, b), abs(a * 2.0 - 1.0));
	float broad = texture(grain_tex, (xz - flow * TIME * speed) / 90.0).g;
	// Crust floats in the middle, the banks and wide veins stay liquid
	float raft = smoothstep(0.47, 0.60, broad + COLOR.r * 0.10) * smoothstep(0.02, 0.30, COLOR.r);
	float swirl = texture(grain_tex, (xz - flow * TIME * speed * 1.2) / 22.5).g;
	float liquid = 0.50 + 0.55 * smoothstep(0.35, 0.72, swirl) - 0.30 * smoothstep(0.55, 0.95, s.y) * (1.0 - swirl) + 0.25 * s.x;
	float hot = clamp(mix(liquid, smoothstep(0.04, 0.55, s.x), raft), 0.0, 1.0);
	hot *= 0.92 + 0.08 * sin(TIME * 0.9 + broad * 23.0);
	vec3 col = mix(vec3(0.035, 0.012, 0.012), vec3(0.50, 0.045, 0.006), smoothstep(0.0, 0.35, hot));
	col = mix(col, vec3(0.95, 0.15, 0.008), smoothstep(0.25, 0.68, hot));
	col = mix(col, vec3(1.25, 0.46, 0.05), smoothstep(0.66, 1.0, hot));
	ALBEDO = col * energy;
}
