shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The shock ring: a thin bright edge that leaves torn streaks behind it.

uniform float fade = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec2 dir = p / max(d, 0.001);
	float torn = noise(dir * 9.0 + 7.0) * 0.6 + noise(dir * 31.0) * 0.4;
	float rim = exp(-pow((d - 0.93) * 42.0, 2.0)) * (0.6 + torn * 0.8);
	float tail = smoothstep(0.35, 0.93, d) * step(d, 0.93) * pow(torn, 2.2) * 0.75;
	float glow = rim + tail;
	ALBEDO = mix(vec3(1.0, 0.42, 0.12), vec3(0.85, 0.95, 1.0), clamp(rim, 0.0, 1.0)) * (0.8 + rim);
	ALPHA = clamp(glow * fade * fade * 0.9, 0.0, 1.0);
}
