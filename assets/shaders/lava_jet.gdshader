shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// A whole lava fountain in one draw (scripts/worlds/lava_fountains.gd): every quad flies its own throw, worked out from
// the age of the eruption alone, so friends see the same jet. INSTANCE_CUSTOM: x phase, y and z random, w what it is:
// 0 smoke, 1 glow over the throat, 2 torn sheets of the column, 3 clots that fly wide, 4 low splashes round the foot.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float age = -100.0; // seconds since the eruption began, below 0 the throat only spits
uniform float duration = 6.5;
uniform float height = 12.0;
uniform float spread = 3.2; // m/s sideways
uniform float seed = 0.0;
uniform vec3 fog_color : source_color = vec3(0.50, 0.29, 0.24);
uniform vec2 fog_range = vec2(110.0, 630.0);

const float G = 14.0;
const float WARN = 3.0;

varying flat vec4 data;
varying flat float heat; // 1 fresh from the throat, 0 crusted over
varying flat float fade;
varying vec2 q;

float rnd(float v) {
	return fract(sin(v * 78.233 + seed * 3.7) * 43758.5453);
}

float power(float t) {
	if (t < 0.0) {
		return 0.035 + 0.075 * smoothstep(-WARN, 0.0, t) * (0.6 + 0.4 * sin(t * 9.0));
	}
	float pulse = 0.80 + 0.14 * sin(t * 2.3 + seed) + 0.10 * sin(t * 5.1 + seed * 2.0);
	return mix(0.11, 1.0, smoothstep(0.0, 0.55, t)) * mix(0.05, 1.0, 1.0 - smoothstep(duration - 2.4, duration, t)) * pulse;
}

void vertex() {
	data = INSTANCE_CUSTOM;
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 c = UV * 2.0 - 1.0;
	q = c;
	float big = pow(height / 14.0, 0.62);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 pos = base;
	heat = 1.0;
	fade = 0.0;
	if (data.w > 1.5) {
		// what the throw can reach sets how long this quad needs until it may fly again
		float reach = data.w < 2.5 ? mix(0.10, 0.88, data.y * data.y * 0.6 + data.y * 0.4) : (data.w < 3.5 ? mix(0.35, 1.15, data.y) : mix(0.03, 0.14, data.y));
		float cycle = 2.0 * sqrt(2.0 * height * reach / G) + 0.15;
		float turn = floor((age + WARN) / cycle - data.x);
		float birth = (turn + data.x) * cycle - WARN;
		float t = age - birth;
		float r1 = rnd(data.x * 61.0 + turn * 7.13 + data.z);
		float r2 = rnd(data.z * 47.0 + turn * 3.71 + data.x);
		float strong = power(birth);
		float v = sqrt(2.0 * G * height * reach * strong);
		float side = spread * big * (data.w < 2.5 ? 0.10 + 0.34 * r2 : (data.w < 3.5 ? 0.25 + 1.05 * r2 : 0.9 + 0.9 * r2)) * mix(0.35, 1.0, strong);
		float a = (r1 + data.z) * TAU;
		vec3 out_dir = vec3(cos(a), 0.0, sin(a));
		pos += out_dir * (side * t + (data.w > 3.5 ? 0.9 : 0.35) * big * r2) + vec3(0.0, v * t - 0.5 * G * t * t, 0.0);
		vec3 vel = out_dir * side + vec3(0.0, v - G * t, 0.0);
		float fly = clamp(t / max(2.0 * v / G, 0.05), 0.0, 1.0);
		fade = step(-WARN, birth) * step(birth, duration) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.96, 1.06, t / max(2.0 * v / G, 0.05)));
		float size = (data.w < 2.5 ? mix(0.70, 1.30, r1) * (0.62 + 0.70 * fly) : mix(0.13, 0.58, r1 * r1)) * big * mix(0.45, 1.0, strong);
		vec3 along = normalize(vel + vec3(0.0, 0.001, 0.0));
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - pos);
		vec3 across = normalize(cross(along, to_eye) + right * 0.001);
		float stretch = 1.0 + length(vel) * (data.w < 2.5 ? 0.12 : 0.085);
		pos += (across * c.x + along * -c.y * stretch) * size;
		heat = clamp(1.02 - fly * (data.w < 2.5 ? 0.62 : 0.72) - 0.30 * r2 * fly, 0.0, 1.0);
	} else if (data.w > 0.5) {
		float strong = age < 0.0 ? 0.34 * smoothstep(-WARN, 0.0, age) : power(age);
		fade = strong * (1.0 - smoothstep(duration - 0.5, duration + 1.5, age)) * (0.92 + 0.08 * sin(age * 21.0));
		vec3 to_eye = CAMERA_POSITION_WORLD - base;
		pos += vec3(0.0, height * 0.22 * fade, 0.0) + normalize(to_eye) * 1.5 + (right * c.x * 0.85 + up * -c.y * 1.25) * height * (0.35 + 0.45 * fade);
	} else {
		float cycle = 5.5;
		float turn = floor(age / cycle - data.x);
		float birth = (turn + data.x) * cycle;
		float life = (age - birth) / cycle;
		float grow = (1.5 + 5.0 * life) * big * (0.8 + 0.5 * data.y);
		float a = data.z * TAU;
		pos += vec3(cos(a), 0.0, sin(a)) * big * (0.8 + 2.2 * life) + vec3(life * life * 5.0, height * (0.30 + 0.25 * data.y + 0.95 * life), 0.0) + (right * c.x + up * c.y) * grow;
		fade = step(0.0, birth) * step(birth, duration - 0.6) * smoothstep(0.0, 0.15, life) * (1.0 - life) * 0.62;
		heat = 1.0 - smoothstep(0.0, 0.45, life);
	}
	if (fade < 0.004) {
		pos = base + vec3(0.0, -400.0, 0.0);
	}
	VERTEX = pos;
}

void fragment() {
	vec2 p = UV * 0.34 + vec2(data.x * 7.3, data.z * 5.1);
	float n = texture(noise_tex, p).g;
	float far = smoothstep(fog_range.x, fog_range.y, length(VERTEX)) * 0.85;
	float near = smoothstep(0.8, 3.5, length(VERTEX)); // never fills the screen
	if (data.w > 1.5) {
		// Torn lump: thick at the head, ragged tail. The sheets have soft edges, so that they melt into one column
		bool sheet = data.w < 2.5;
		float r = length(vec2(q.x * (1.0 + 0.40 * q.y), q.y));
		float torn = texture(noise_tex, vec2(q.x * 0.16, q.y * 0.07) + p).g;
		float body = 1.0 - r + (torn - 0.5) * (sheet ? 1.5 : 0.62);
		float a = smoothstep(0.08, sheet ? 0.62 : 0.26, body) * smoothstep(1.0, 0.75, max(abs(q.x), abs(q.y)));
		float fine = texture(noise_tex, vec2(UV.x * 0.9, UV.y * 0.42) + p).g;
		float h = clamp(heat * (sheet ? 0.86 : 0.60 + 0.5 * smoothstep(0.1, 0.7, body)) + (fine - 0.55) * (sheet ? 0.95 : 0.6), 0.0, 1.0);
		vec3 col = mix(vec3(0.050, 0.012, 0.010), vec3(0.42, 0.035, 0.006), smoothstep(0.05, 0.26, h));
		col = mix(col, vec3(0.95, 0.13, 0.010), smoothstep(0.22, 0.52, h));
		col = mix(col, vec3(1.30, 0.38, 0.035), smoothstep(0.50, 0.78, h));
		col = mix(col, vec3(1.60, 0.80, 0.16), smoothstep(0.80, 1.0, h));
		a *= fade * near;
		ALBEDO = mix(col, fog_color, far) * a;
		ALPHA = a;
	} else if (data.w > 0.5) {
		float g = pow(max(0.0, 1.0 - length(q)), 3.0) * fade * near * (1.0 - far);
		ALBEDO = vec3(1.0, 0.24, 0.03) * g * 0.55;
		ALPHA = 0.0;
	} else {
		float body = smoothstep(1.0, 0.15, length(q) + (n - 0.5) * 0.95);
		float a = body * fade * near;
		vec3 col = mix(vec3(0.060, 0.040, 0.040), vec3(0.42, 0.10, 0.025), heat * (0.4 + 0.6 * n));
		ALBEDO = mix(col * (0.6 + 0.8 * n), fog_color, far) * a;
		ALPHA = a;
	}
}
