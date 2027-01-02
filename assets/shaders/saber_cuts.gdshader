shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

// Laid over a hull that a lightsaber has hit (see saber_cuts.gd): burnt lines that glow and cool down, and the edges and
// the dark inside where a part was cut off. Everything is in the space of the mesh, so it moves and falls with it.

uniform int line_count = 0;
uniform vec4 line_a[48]; // start, w = heat there (1 = just now, 0 = cold)
uniform vec4 line_b[48];
uniform vec3 lines_min;
uniform vec3 lines_max;

uniform int plane_count = 0;
uniform vec4 planes[32]; // xyz = normal towards the part that is gone, w = distance
uniform vec4 plane_part[32]; // x = which cut it belongs to, y = heat

varying vec3 at;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Dark red, orange, yellow, nearly white
vec3 molten(float h) {
	return vec3(2.6, 0.0, 0.0) * smoothstep(0.0, 0.45, h) + vec3(0.6, 1.25, 0.05) * smoothstep(0.18, 0.8, h) + vec3(0.6, 1.1, 1.3) * smoothstep(0.7, 1.0, h);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float rough = noise(at * 34.0) * 0.6 + noise(at * 90.0) * 0.4;
	float soot = 0.0; // how black
	float heat = 0.0;
	if (line_count > 0 && all(greaterThan(at, lines_min)) && all(lessThan(at, lines_max))) {
		for (int i = 0; i < line_count; i++) {
			vec3 ab = line_b[i].xyz - line_a[i].xyz;
			float t = clamp(dot(at - line_a[i].xyz, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0);
			float d = length(at - line_a[i].xyz - ab * t) + (rough - 0.5) * 0.013;
			float h = mix(line_a[i].w, line_b[i].w, t);
			soot = max(soot, smoothstep(0.026, 0.015, d) * 0.97);
			soot = max(soot, smoothstep(0.11, 0.012, d) * 0.5);
			heat = max(heat, h * smoothstep(0.02 + 0.018 * h, 0.005, d));
		}
	}
	float gap = 1000.0; // to the nearest cut
	float cut_heat = 0.0;
	for (int i = 0; i < plane_count;) {
		float part = plane_part[i].x;
		float inside = 1000.0;
		float h = plane_part[i].y;
		for (; i < plane_count && plane_part[i].x == part; i++) {
			inside = min(inside, dot(planes[i].xyz, at) - planes[i].w);
		}
		if (abs(inside) < gap) {
			gap = abs(inside);
			cut_heat = h;
		}
	}
	if (FRONT_FACING) {
		if (gap < 0.3) {
			float d = gap + (rough - 0.5) * 0.03;
			soot = max(soot, smoothstep(0.24, 0.03, d) * 0.9);
			heat = max(heat, cut_heat * smoothstep(0.024 + 0.05 * cut_heat, 0.0, d));
		}
		if (soot + heat < 0.01) {
			discard;
		}
		ALBEDO = mix(vec3(0.012, 0.011, 0.01), molten(heat), smoothstep(0.02, 0.3, heat));
		ALPHA = clamp(max(soot, heat * 2.0), 0.0, 1.0);
	} else {
		// Through the hole: the inner side of the hull, with ribs and cables, lit by the hot edge
		if (gap > 4.0) {
			discard;
		}
		vec3 cell = abs(fract(at * vec3(2.3, 3.1, 2.3)) - 0.5);
		float rib = smoothstep(0.44, 0.47, max(cell.x, max(cell.y, cell.z)));
		vec3 metal = mix(vec3(0.02, 0.021, 0.024), vec3(0.075, 0.072, 0.07), rib) * (0.5 + rough);
		float edge = cut_heat * exp(-gap * 7.0);
		ALBEDO = metal + molten(edge) * (0.55 + 0.45 * rough);
		ALPHA = 1.0;
	}
}
