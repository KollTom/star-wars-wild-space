shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// The robes of the Jawas: coarse brown cloth that keeps its shape in the shade, where only even light reaches it.

uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.42, 0.27, 0.16);
uniform float weave_mean = 0.45;

varying vec3 up;     // world up, in the figure's own direction
varying float high;  // metres above its feet

void vertex() {
	up = normalize(mat3(MODEL_MATRIX) * NORMAL);
	high = VERTEX.y;
}

void fragment() {
	vec3 n = normalize(up);
	float cloth = dot(texture(weave, UV).rgb, vec3(0.3, 0.6, 0.1)) / weave_mean;
	float dusty = smoothstep(0.34, 0.0, high + (cloth - 1.0) * 0.14);
	vec3 col = tint * mix(1.0, cloth, 0.85);
	// Folds: cloth that turns away from the viewer's light side lies deeper
	float side = dot(n, normalize(vec3(0.55, 0.35, -0.75)));
	float form = mix(0.34, 1.12, smoothstep(-0.95, 0.95, side * 0.75 + n.y * 0.55));
	col = mix(col, vec3(0.50, 0.29, 0.16), dusty * 0.55);
	ALBEDO = col * mix(0.72, 1.05, form);
	AO = clamp(form, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 1.0;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO += tint * edge * 0.5;  // fuzz
}
