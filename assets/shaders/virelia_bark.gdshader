shader_type spatial;
// Ridged bark with moss on everything that faces up. UV runs round and along the limb; vertex alpha is its own shade.

uniform sampler2D bark : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float to = 100000.0;  // beyond this the far model stands in
uniform float moss = 1.0;

varying vec3 world_pos;
varying vec3 world_nrm;
varying float low;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	low = VERTEX.y;
	if (distance(foot.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz) >= to) {
		VERTEX = vec3(0.0, -4.0, 0.0);
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_nrm);
	vec3 col = texture(bark, UV).rgb;
	col *= mix(0.42, 1.25, smoothstep(0.24, 0.60, texture(bark, UV * vec2(0.5, 0.31) + 0.3).r)); // broad furrows, seen from afar
	col *= COLOR.rgb * vec3(0.76, 0.68, 0.60);
	float g = texture(grain, world_pos.xz / 5.0 + world_pos.y * 0.13).g;
	float fine = texture(grain, UV * 3.0).r;
	float k = smoothstep(0.32, 0.62, n.y * 0.75 + g * 0.55 + 0.12 * exp(-max(low, 0.0) * 0.25)) * moss;
	vec3 green = mix(vec3(0.17, 0.24, 0.12), vec3(0.38, 0.46, 0.20), g * fine * 1.25);
	col = mix(col, green, k * 0.9);
	float ao = COLOR.a;
	col *= mix(vec3(0.34, 0.36, 0.40), vec3(1.0), smoothstep(0.1, 1.0, ao));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	vec2 nm = (texture(bark_normal, UV).xy * 2.0 - 1.0) * (1.0 - 0.6 * k) * 0.9;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.001), n));
	n = normalize(n + side * nm.x + cross(n, side) * nm.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	AO = ao;
}
