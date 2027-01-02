// Leaves, crowns and far trees of Virelia: painted cards from one atlas. Vertex colour: tint (rgb), own shade (a).
// Every tree of a cell swaps by itself between its near and its far model.

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float from = 0.0;     // drawn only where the tree stands further away than this ...
uniform float to = 100000.0;  // ... and nearer than this
uniform float sway = 0.05;
uniform vec3 gain = vec3(1.0);

varying vec3 hue;
varying float low;
#ifndef FAR
varying vec3 through;  // light of the sun that comes through the leaf
#endif

void vertex() {
	low = VERTEX.y;
	vec3 foot = MODEL_MATRIX[3].xyz;
	float d = distance(foot.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz);
	float id = fract(sin(dot(floor(foot.xz * 10.0), vec2(12.9898, 78.233))) * 43758.5453);
	hue = mix(vec3(0.72, 0.87, 0.88), vec3(0.96, 0.96, 0.82), id);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.9 + id * 6.0;
	float k = clamp(VERTEX.y * 0.12, 0.0, 1.0) * sway;
	VERTEX.x += (sin(t + wp.z * 0.21) + 0.45 * sin(t * 2.7 + wp.x * 0.9 + wp.y)) * k;
	VERTEX.y += 0.35 * sin(t * 2.1 + wp.x * 0.7 + wp.z * 0.6) * k;
	bool sun_view = PROJECTION_MATRIX[3][3] == 1.0; // shadow map: the far models cast for both
	if (sun_view) { // the crown throws its shadow from a little deeper, or it would lie in its own shade
		VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(0.52, -0.66, -0.38) * 3.0 * step(3.0, VERTEX.y);
	}
	if ((d < from && !sun_view) || d >= to) {
		VERTEX = vec3(0.0, -4.0, 0.0);
	}
}

void fragment() {
	bool plain = UV.x < -0.5; // mushrooms: colour from the vertices
	vec4 t = plain ? vec4(1.0) : texture(atlas, UV);
	float dist = length(VERTEX);
	float graze = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	bool whole = plain || (UV.x > 0.75 && UV.y > 0.75);
	ALPHA = t.a * (whole ? 1.0 : smoothstep(0.06, 0.28, graze)); // no smears from cards seen edge on
	ALPHA_SCISSOR_THRESHOLD = mix(0.45, 0.22, smoothstep(20.0, 160.0, dist));
	vec3 col = t.rgb * COLOR.rgb * hue * gain * mix(vec3(0.46, 0.60, 0.58), vec3(1.0), COLOR.a);
	if (whole) {
		col *= vec3(0.94, 0.77, 0.63); // trunk of a far tree: as brown and mossy as the near bark
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * (FRONT_FACING ? 1.0 : -1.0);
		col = mix(col, vec3(0.30, 0.38, 0.17) * (0.6 + 0.9 * t.g), smoothstep(0.22, 0.62, up * 0.8 + 0.45 * exp(-max(low, 0.0) * 0.30)) * 0.85);
	}
	if (plain) {
		col = COLOR.rgb * mix(0.45, 1.0, COLOR.a);
	}
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
#ifndef FAR
	EMISSION = plain ? ALBEDO * 0.9 * smoothstep(0.25, 0.45, COLOR.b - COLOR.r) : vec3(0.0);
#endif
	vec3 n = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0));
	vec3 through_leaf = ALBEDO * vec3(0.80, 0.88, 0.42) * mix(0.30, 0.75, COLOR.a);
	float ao = mix(0.55, 1.0, COLOR.a);
#ifdef FAR
	ALBEDO *= leaf_light(mat3(INV_VIEW_MATRIX) * n, 1.0, through_leaf, ao);
#else
	NORMAL = n;
	through = through_leaf;
	ROUGHNESS = 1.0;
	AO = ao;
#endif
}

#ifndef FAR
// The built-in BACKLIGHT turned whole crowns black near lamps, so light is added up here: soft round the edge, and the sun shines through.
void light() {
	float wrapped = max(0.0, (dot(NORMAL, LIGHT) + 1.0) * 0.25);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * wrapped;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * (1.0 - wrapped) * through;
	}
}
#endif
