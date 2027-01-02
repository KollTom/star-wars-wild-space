shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// A ball of fire on a unit sphere. age 0: white hot, 1: thin dark smoke.

uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
varying vec3 at;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	float lump = noise(VERTEX * 2.3 + seed + age * 1.5) * 0.65 + noise(VERTEX * 6.0 + seed) * 0.35;
	VERTEX *= 0.78 + 0.44 * lump;
	at = VERTEX;
}

void fragment() {
	vec3 p = at * 3.1 + seed + vec3(0.0, -age * 2.2, age);
	float n = noise(p) * 0.5 + noise(p * 2.3) * 0.28 + noise(p * 5.1) * 0.15 + noise(p * 11.0) * 0.07;
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float hot = clamp((1.0 - age) * 1.5 - 0.45 + (n - 0.5) * 2.2, 0.0, 1.6);
	vec3 c = mix(vec3(0.05, 0.035, 0.035), vec3(0.75, 0.1, 0.01), smoothstep(0.0, 0.4, hot));
	c = mix(c, vec3(1.0, 0.48, 0.08), smoothstep(0.35, 0.8, hot));
	c = mix(c, vec3(1.0, 0.93, 0.72), smoothstep(0.75, 1.3, hot));
	ALBEDO = c * (1.0 + 0.9 * smoothstep(0.5, 1.2, hot));
	float holes = smoothstep(age * 1.25 - 0.35, age * 1.25, n + 0.12);
	ALPHA = clamp(holes * smoothstep(0.0, 0.85, face + n * 0.3 - 0.12) * (1.0 - smoothstep(0.72, 1.0, age)), 0.0, 1.0);
}
