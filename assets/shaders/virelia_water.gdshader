shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Lakes, river and falls of Virelia. Vertex colour: r foam of the falls, gb direction of the flow, a distance from the bank.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow = vec3(0.25, 0.53, 0.48);
uniform vec3 deep = vec3(0.04, 0.27, 0.32);
uniform float glow = 0.16; // the pool of the temple shines by itself
uniform vec3 sky = vec3(0.62, 0.84, 0.80);
uniform vec4 crystals[10];     // x, z, top and thickness of the crystals round the lagoon, mirrored below
uniform vec2 lagoon = vec2(280.0, -258.0);
uniform vec2 vault = vec2(-350.0, 330.0);  // its water is so clear that the sunken floors show
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_nrm);
	n *= sign(n.y + 0.001);
	float up = smoothstep(0.55, 0.9, n.y);
	vec2 flow = (COLOR.gb * 2.0 - 1.0);
	float speed = length(flow);
	vec2 dir = flow / max(speed, 0.01);
	vec2 along = mix(world_pos.xz, vec2(dot(world_pos.xz, vec2(-dir.y, dir.x)), world_pos.y * 0.6), 1.0 - up);
	// The pattern is carried along for a few seconds, then starts again, two in turn: carried on for ever, water that
	// flows at different speeds side by side would pull it into thin streaks
	flow *= smoothstep(0.22, 0.34, speed);
	vec2 age = fract(TIME / 5.0 + vec2(0.0, 0.5));
	vec2 run = flow * (age.x - 0.5) * 4.5;
	vec2 run2 = flow * (age.y - 0.5) * 4.5;
	float turn = abs(age.x * 2.0 - 1.0);
	vec2 down = vec2(0.0, -TIME * 2.6) * step(up, 0.5);
	float a = mix(texture(grain, (along - run - down) / 7.2).g, texture(grain, (along - run2 - down) / 7.2 + 0.43).g, turn);
	float b = mix(texture(grain, (along - run * 1.5 - down * 1.5) / 2.9 + 0.31).g, texture(grain, (along - run2 * 1.5 - down * 1.5) / 2.9 + 0.77).g, turn);
	// Two sizes, turned against each other, or a lake shows the same dark patch every few metres
	float still = mix(texture(grain, world_pos.xz / 11.0 + vec2(TIME * 0.012, -TIME * 0.009)).g, texture(grain, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * world_pos.xz / 31.0 + vec2(-TIME * 0.004, TIME * 0.005)).g, 0.55);
	float waves = mix(still, a * 0.6 + b * 0.4, smoothstep(0.25, 0.7, speed));
	float dep = clamp(COLOR.a, 0.0, 1.0);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 0.8, dep));
	col *= 0.86 + 0.30 * waves;
	col = mix(col, vec3(0.50, 0.78, 0.76), (1.0 - up) * 0.75);
	float vein = 1.0 - abs(still * 2.0 - 1.0 + (b - 0.5) * 0.4);
	col = mix(col, vec3(0.70, 0.93, 0.86), smoothstep(0.90, 1.0, vein) * mix(0.10, 0.35, smoothstep(0.25, 0.7, speed)));
	float bank = 1.0 - smoothstep(0.02, 0.17, dep + (b - 0.5) * 0.12);
	float foam = clamp(COLOR.r * 1.3 * mix(0.35, 1.0, up) * smoothstep(0.40, 0.74, a * 0.5 + b * 0.5 + COLOR.r * 0.12) + bank * 0.45 * smoothstep(0.45, 0.6, b), 0.0, 1.0);
	foam *= mix(1.0, smoothstep(0.0, 0.05, dep), up); // nothing floats on the dry bank
	foam = max(foam, (1.0 - up) * smoothstep(0.42, 0.78, a * 0.55 + b * 0.55) * 0.9);
	vec2 nm = (mix(texture(ripple, (world_pos.xz - run) / 9.0).xy, texture(ripple, (world_pos.xz - run2) / 9.0 + 0.37).xy, turn) + texture(ripple, world_pos.xz * 0.19 + TIME * 0.012).xy - 1.0) * 0.30 * up;
	n = normalize(n + vec3(nm.x, 0.0, nm.y));
	vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 3.0);
	vec3 look = normalize(world_pos - CAMERA_POSITION_WORLD);
	vec3 mirror = reflect(look, normalize(vec3(nm.x * 0.45, 1.0, nm.y * 0.45)));
	vec3 over = mix(vec3(0.09, 0.24, 0.21), sky, smoothstep(0.40, 0.78, mirror.y + (still - 0.5) * 0.16)); // dark woods on the bank, bright sky above
	col = mix(col, over, clamp(0.22 + fres * 0.95, 0.0, 0.78) * up);
	vec3 shine = vec3(0.0);
	vec2 here = mod(world_pos.xz - lagoon + 720.0, 1440.0) - 720.0;
	if (up > 0.5 && dot(here, here) < 2600.0) {
		float flat_len = max(dot(mirror.xz, mirror.xz), 0.0001);
		for (int i = 0; i < 10; i++) {
			vec2 to = crystals[i].xy - here;
			float t = dot(to, mirror.xz) / flat_len;
			float off = length(to - mirror.xz * t);
			float high = world_pos.y + mirror.y * t;
			float wide = crystals[i].w * (1.0 - smoothstep(crystals[i].z * 0.6, crystals[i].z, high));
			shine += vec3(0.14, 0.72, 0.62) * step(0.0, t) * (smoothstep(wide + 0.25, wide * 0.6, off) * 0.75 + 0.16 * exp(-off * 0.45) * step(high, crystals[i].z * 1.3));
		}
		col += min(shine, vec3(1.0)) * 0.55;
	}
	col = mix(col, vec3(0.90, 0.97, 0.94), foam);
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	EMISSION = ALBEDO * glow + pow(min(shine, vec3(1.0)), vec3(2.2)) * 0.45;
	NORMAL = vn;
	ROUGHNESS = mix(0.12, 0.7, foam);
	SPECULAR = 0.55;
	ALPHA = clamp(mix(0.62, 0.95, smoothstep(0.0, 0.55, dep)) + foam + fres * 0.3, 0.0, 1.0) * smoothstep(0.0, 0.015, 0.001 + dep + foam + (1.0 - up));
	vec2 pit = mod(world_pos.xz - vault + 720.0, 1440.0) - 720.0;
	if (up > 0.5 && dot(pit, pit) < 2300.0) {
		float d = texture(depth_tex, SCREEN_UV).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		float thick = max(0.0, VERTEX.z - behind.z / behind.w);
		ALBEDO = mix(ALBEDO, vec3(0.03, 0.30, 0.31), 0.55 * (1.0 - foam));
		ALPHA = clamp(mix(0.16, 0.80, 1.0 - exp(-thick * 0.085)) + foam * 0.8 + fres * 0.35, 0.0, 1.0) * smoothstep(0.0, 0.25, thick);
	}
}
