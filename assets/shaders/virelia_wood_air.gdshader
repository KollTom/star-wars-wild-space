shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// The air under the trees: slanting sunbeams, or patches of teal mist between the trunks. Like the undergrowth, one
// multimesh follows the camera and every sheet belongs to a fixed spot of the world; the mask map says where woods are.

uniform sampler2D height_map : filter_linear, repeat_enable;
uniform sampler2D mask_map : filter_linear_mipmap, repeat_enable; // B sunlit, A woods
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform int per_side = 10;
uniform float cell = 15.0;     // metres; 1440 / cell must be whole
uniform bool beam = false;
uniform vec3 to_sun = vec3(-0.52, 0.66, 0.38);
uniform vec3 color = vec3(1.0);
uniform float strength = 0.3;
uniform float share = 0.7;
uniform vec2 extent = vec2(2.0, 24.0);

varying float power;
varying float seed;
varying vec3 world_pos;

vec3 rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

void vertex() {
	float span = float(per_side) * cell;
	vec2 cam = CAMERA_POSITION_WORLD.xz;
	vec2 mid = cam - INV_VIEW_MATRIX[2].xz * span * 0.34;
	vec2 own = (vec2(float(INSTANCE_ID % per_side), float(INSTANCE_ID / per_side)) + 0.5) * cell;
	vec2 at = own + span * round((mid - own) / span);
	float n = 1440.0 / cell;
	vec2 id = mod(floor(at / cell) + n * 4.0, n);
	vec3 a = rnd(id + 3.5);
	vec3 b = rnd(id.yx + 47.3);
	at += (a.xy - 0.5) * cell * 0.9;
	float woods = smoothstep(0.35, 0.8, textureLod(mask_map, at / 1440.0 + 0.5, 1.0).a);
	float y = textureLod(height_map, (at + 720.0) / 1440.0 + 0.5 / 480.0, 0.0).r;
	vec3 foot = vec3(at.x, y, at.y);
	float dist = distance(foot.xz, cam);
	vec3 axis = beam ? normalize(to_sun) : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - (foot + axis * 4.0)));
	vec2 size = extent * mix(0.6, 1.4, b.x) * vec2(1.0, mix(0.8, 1.2, b.y));
	float open = UV.y; // a beam widens a little towards the ground
	vec3 wp = foot + side * VERTEX.x * size.x * (beam ? mix(1.0, 0.72, open) : 1.0) + axis * (VERTEX.y * size.y - (beam ? 0.6 : 0.9));
	power = woods * step(a.z, share) * strength * mix(0.55, 1.0, b.z) * (1.0 - smoothstep(span * 0.42, span * 0.62, dist)) * (beam ? smoothstep(3.0, 11.0, dist) : smoothstep(9.0, 30.0, dist));
	seed = b.y * 7.0;
	if (power < 0.004) {
		wp = CAMERA_POSITION_WORLD + vec3(0.0, -50.0, 0.0);
	}
	world_pos = wp;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float soft = clamp((VERTEX.z - behind.z / behind.w) / (beam ? 1.2 : 3.5), 0.0, 1.0);
	float a;
	if (beam) {
		float x = UV.x * 2.0 - 1.0;
		float streak = texture(grain, vec2(UV.x * 0.22 + seed, TIME * 0.006 + seed)).g;
		a = pow(max(1.0 - x * x, 0.0), 2.6) * smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.45, UV.y) * mix(0.45, 1.25, streak);
	} else {
		float g = texture(grain, vec2(UV.x * 0.8, UV.y * 0.35) + vec2(seed + TIME * 0.004, seed)).g;
		float e = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.35, UV.y);
		a = smoothstep(0.15, 0.85, g) * e;
	}
	a *= power * soft;
	ALBEDO = color * a;
	ALPHA = beam ? 0.0 : a; // beams only add light
}
