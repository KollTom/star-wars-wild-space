shader_type spatial;
// Cratered procedural orbital moon shader with maria basins and crisp rim lighting.

uniform vec3 base_color : source_color = vec3(0.68, 0.65, 0.60);
uniform vec3 maria_color : source_color = vec3(0.38, 0.36, 0.35);
uniform vec3 rim_color : source_color = vec3(0.92, 0.82, 0.66);
uniform float glow_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_obj_n;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash31(i), hash31(i+vec3(1,0,0)), u.x), mix(hash31(i+vec3(0,1,0)), hash31(i+vec3(1,1,0)), u.x), u.y),
		mix(mix(hash31(i+vec3(0,0,1)), hash31(i+vec3(1,0,1)), u.x), mix(hash31(i+vec3(0,1,1)), hash31(i+vec3(1,1,1)), u.x), u.y),
		u.z
	);
}

void vertex() {
	v_obj_n = normalize(VERTEX);
}

void fragment() {
	float m = noise3(v_obj_n * 3.2) * 0.55 + noise3(v_obj_n * 7.8) * 0.30 + noise3(v_obj_n * 16.0) * 0.15;
	float crater_ring = abs(noise3(v_obj_n * 12.0) * 2.0 - 1.0);
	vec3 col = mix(maria_color, base_color, smoothstep(0.36, 0.68, m));
	col *= 0.82 + 0.28 * crater_ring;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.02;
	EMISSION = rim_color * rim * 0.14 + (rim_color * smoothstep(0.75, 0.95, m) * glow_amount);
}
