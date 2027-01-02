// Plants and small things of the forest floor. One multimesh per kind follows the camera: every instance belongs to a
// fixed spot of a grid over the whole 1440 m world, takes its height from the height map and grows only where the painted
// mask wants it. So the ground is full everywhere, and nothing has to be placed or stored.

#include "virelia_light.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D height_map : filter_linear, repeat_enable;
uniform sampler2D mask_map : filter_linear_mipmap, repeat_enable; // R grass, G trail, B sunlit, A woods
uniform sampler2D paint_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_map : filter_linear_mipmap, repeat_enable; // 1 where something is built low over the ground
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform int per_side = 64;
uniform float cell = 1.0;       // metres; 1440 / cell must be whole
uniform vec4 want = vec4(1.0, 0.0, 0.0, 0.0);  // how much each channel of the mask lets it grow
uniform float bias = 0.0;
uniform float edge = 0.0;       // 1: grows at the edge of the woods only
uniform float patches = 0.0;    // 0 even .. 1 in groups
uniform float patch_size = 40.0;
uniform vec2 size = vec2(0.8, 1.3);
uniform float sway = 0.05;
uniform float ground_tint = 0.0;
uniform float steep = 0.9;      // steepest slope it grows on
uniform float sink = 0.0;
uniform float room = 0.0;       // how far it keeps from floors: 0 about 0.4 m, each step doubles it
uniform vec3 gain = vec3(1.0);

varying vec3 tone;
varying float shade;
varying float sun;
varying vec3 world_nrm;

vec3 rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

float ground(vec2 xz) {
	return textureLod(height_map, (xz + 720.0) / 1440.0 + 0.5 / 480.0, 0.0).r;
}

void vertex() {
	vec3 corner = VERTEX;
	tone = vec3(1.0);
	shade = 1.0;
	float span = float(per_side) * cell;
	vec2 cam = CAMERA_POSITION_WORLD.xz;
	vec2 ahead = -INV_VIEW_MATRIX[2].xz;
	vec2 at = (floor(cam / cell) + INSTANCE_CUSTOM.xy + 0.5) * cell;
	float n = 1440.0 / cell;
	vec2 id = mod(floor(at / cell) + n * 4.0, n);
	vec3 a = rnd(id + 0.5);
	vec3 b = rnd(id.yx + 91.7);
	at += (a.xy - 0.5) * cell * 0.95;
	float reach = span * 0.62;
	vec2 from_cam = at - cam;
	// Most instances are out of sight or unwanted here: leave before the costly part
	VERTEX = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + vec3(0.0, -50.0, 0.0), 1.0)).xyz;
	bool gone = dot(from_cam, from_cam) > reach * reach || dot(from_cam, ahead) < -3.0 - abs(INV_VIEW_MATRIX[2].y) * 30.0
		|| (abs(INV_VIEW_MATRIX[2].y) < 0.5 && abs(dot(from_cam, INV_VIEW_MATRIX[0].xz)) * PROJECTION_MATRIX[0][0] > dot(from_cam, ahead) * 1.3 + 7.0);
	vec4 m = vec4(0.0);
	vec2 uv = at / 1440.0 + 0.5;
	if (!gone) {
		m = textureLod(mask_map, uv, 0.0);
	}
	float w = dot(m, want) + bias;
	w = mix(w, w * 4.0 * m.a * (1.0 - m.a), edge);
	float lump = gone || patches == 0.0 ? 1.0 : textureLod(grain, at / patch_size + float(per_side) * 0.013, 2.0).g;
	w *= mix(1.0, smoothstep(0.42, 0.72, lump) * 1.6, patches);
	if (!gone && a.z <= w && textureLod(floor_map, uv, room).r > 0.10) {
		gone = true;
	}
	if (!gone && a.z <= w) {
	float y = ground(at);
	float fall = length(vec2(ground(at + vec2(1.5, 0.0)) - y, ground(at + vec2(0.0, 1.5)) - y)) / 1.5;
	float dist = distance(vec3(at.x, y, at.y), CAMERA_POSITION_WORLD);
	float s = mix(size.x, size.y, b.x) * step(a.z, w) * step(fall, steep) * (1.0 - smoothstep(reach * 0.72, reach, dist));
	float ang = b.y * TAU;
	mat2 turn = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
	vec3 v = corner * s;
	v.xz = turn * v.xz;
	float t = TIME * 1.3 + at.x * 0.31 + at.y * 0.23;
	v.xz += vec2(sin(t) + 0.4 * sin(t * 2.3 + b.z * 6.0), 0.5 * cos(t * 0.8)) * sway * corner.y * s;
	vec3 wp = vec3(at.x, y - sink * s, at.y) + v;
	vec3 nrm = NORMAL;
	nrm.xz = turn * nrm.xz;
	vec3 g = textureLod(paint_map, uv, 1.0).rgb;
	tone = mix(vec3(1.0), g * vec3(1.95, 2.25, 1.75), ground_tint) * (0.88 + 0.24 * b.z) * gain;
	sun = smoothstep(0.25, 0.70, m.b);
	world_nrm = nrm;
	shade = COLOR.a * mix(0.72, 1.0, m.b);
	if (s > 0.001) {
		VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	}
}

void fragment() {
#ifdef SOLID
	vec4 t = UV.x < -0.5 ? vec4(1.0) : textureLod(atlas, UV, 0.0); // a blade has one colour
#else
	vec4 t = texture(atlas, UV);
	float graze = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	ALPHA = t.a * (UV.y > 0.5 ? 1.0 : smoothstep(0.06, 0.28, graze)); // no smears from bush cards seen edge on
	ALPHA_SCISSOR_THRESHOLD = 0.32;
#endif
	vec3 col = t.rgb * COLOR.rgb * tone;
	col *= mix(vec3(0.30, 0.40, 0.42), vec3(1.0), shade);
	float glow = 0.0;
#ifdef SOLID
	if (UV.x < -0.5) { // stones, and mushrooms that shine: colour from the vertices
		glow = 0.9 * smoothstep(0.25, 0.45, COLOR.b - COLOR.r);
		col *= COLOR.b - COLOR.r < 0.25 ? vec3(0.80, 0.78, 0.70) : vec3(1.0);
	}
#endif
	vec3 flesh = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	vec3 n = normalize(world_nrm) * (FRONT_FACING ? 1.0 : -1.0);
	ALBEDO = flesh * (leaf_light(n, sun, flesh * 0.35, 1.0) + glow);
}
