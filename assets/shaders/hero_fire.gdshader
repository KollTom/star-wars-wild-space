shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// Fire on a hero (scripts/combat/hero_fire.gd): every quad sits on a bone. INSTANCE_CUSTOM: x phase, y size in metres,
// z random, w what it is: 0 smoke, 1 flame, 2 ember.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float strength = 1.0;
uniform vec3 drift = vec3(0.0); // the way the flames blow, m/s

varying flat vec4 data;
varying flat float life;
varying vec2 q;

void vertex() {
	data = INSTANCE_CUSTOM;
	vec3 pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - pos);
	q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); // y from the root of the flame to its tip
	if (data.w > 0.5 && data.w < 1.5) {
		life = fract(TIME * (1.25 + data.z * 0.8) + data.x);
		float tall = data.y * (1.5 + 0.9 * life) * (0.45 + 0.55 * strength) * (0.85 + 0.25 * sin(TIME * 13.0 + data.x * 40.0));
		vec3 tip = vec3(0.0, 1.0, 0.0) + drift * 0.12;
		tip = normalize(tip) * tall * min(length(tip), 1.5);
		vec3 across = normalize(cross(tip, to_eye) + right * 0.001);
		pos += to_eye * 0.06 + tip * (q.y - 0.16) + across * q.x * data.y * 0.80 * (0.7 + 0.3 * strength);
		pos += drift * 0.03 * q.y * q.y;
	} else if (data.w > 1.5) {
		life = fract(TIME * (0.75 + data.z * 0.5) + data.x);
		float a = (data.z * 9.0 + floor(TIME * (0.75 + data.z * 0.5) + data.x) * 2.4);
		pos += vec3(cos(a), 0.0, sin(a)) * life * 0.55 + (vec3(0.0, 1.7, 0.0) + drift * 0.75) * life + vec3(sin(TIME * 7.0 + a), 0.0, cos(TIME * 6.0 + a)) * 0.07;
		pos += (right * q.x + INV_VIEW_MATRIX[1].xyz * (q.y * 2.0 - 1.0)) * data.y;
	} else {
		life = fract(TIME * 0.55 + data.x);
		float grow = data.y * (0.35 + 1.5 * life);
		pos += (vec3((data.z - 0.5) * 0.5, 1.5, 0.2 * data.z) + drift * 0.8) * life + vec3(0.0, 0.35, 0.0) + (right * q.x + INV_VIEW_MATRIX[1].xyz * (q.y * 2.0 - 1.0)) * grow;
	}
	VERTEX = pos;
}

void fragment() {
	float near = smoothstep(0.35, 1.3, length(VERTEX));
	if (data.w > 0.5 && data.w < 1.5) {
		// Tongues that tear off at the tip
		float up = TIME * 0.55 + data.x * 3.0;
		float n = texture(noise_tex, vec2(q.x * 0.075 + data.z * 3.0, q.y * 0.085 - up * 0.45)).g;
		float n2 = texture(noise_tex, vec2(q.x * 0.19 + data.x * 5.0, q.y * 0.20 - up)).g;
		float x = q.x + (n - 0.5) * 1.5 * q.y;
		float foot = clamp(q.y / 0.34, 0.0, 1.0);
		// Rounded foot, pointed tip, eaten away by the noise more and more towards the tip
		float wide = sqrt(max(0.0, 1.0 - (1.0 - foot) * (1.0 - foot))) * pow(1.0 - q.y, 0.75) * 0.95;
		float body = (1.0 - abs(x) / max(wide, 0.01)) * 0.75 - (1.0 - smoothstep(0.25, 0.85, n2)) * (0.35 + 1.05 * q.y);
		float a = smoothstep(0.0, 0.22, body) * smoothstep(1.0, 0.85, abs(q.x)) * smoothstep(0.0, 0.15, life) * smoothstep(1.0, 0.65, life) * strength * near;
		float h = clamp(body * 1.25 - q.y * 0.15, 0.0, 1.0);
		vec3 col = mix(vec3(0.50, 0.035, 0.005), vec3(1.05, 0.20, 0.012), smoothstep(0.04, 0.30, h));
		col = mix(col, vec3(1.35, 0.48, 0.045), smoothstep(0.28, 0.58, h));
		col = mix(col, vec3(1.60, 0.90, 0.24), smoothstep(0.66, 1.0, h));
		ALBEDO = col * a;
		ALPHA = a * mix(0.35, 0.68, h);
	} else if (data.w > 1.5) {
		float a = smoothstep(1.0, 0.25, length(vec2(q.x, q.y * 2.0 - 1.0))) * (1.0 - life) * smoothstep(0.0, 0.1, life) * strength;
		ALBEDO = mix(vec3(1.5, 0.28, 0.02), vec3(1.8, 1.0, 0.30), 1.0 - life) * a;
		ALPHA = a;
	} else {
		float n = texture(noise_tex, vec2(q.x, q.y * 2.0) * 0.17 + data.x * 7.0).g;
		float a = smoothstep(1.0, 0.1, length(vec2(q.x, q.y * 2.0 - 1.0)) + (n - 0.5) * 0.9) * smoothstep(0.0, 0.2, life) * (1.0 - life) * 0.42 * strength * near;
		ALBEDO = vec3(0.045, 0.036, 0.036) * (0.6 + 0.8 * n) * a;
		ALPHA = a;
	}
}
