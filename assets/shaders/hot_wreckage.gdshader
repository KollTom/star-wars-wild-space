shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;
// Torn hull plates: dark steel whose edges still glow.

uniform float heat = 1.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float torn = fract(sin(dot(floor(at * 7.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
	float edge = smoothstep(0.62, 1.25, length(at * vec3(0.8, 1.0, 1.1)));
	ALBEDO = vec3(0.17, 0.18, 0.2) * (0.6 + 0.6 * torn);
	ROUGHNESS = 0.7;
	METALLIC = 0.4;
	EMISSION = mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.72, 0.3), heat * edge) * (edge * 2.6 + 0.25 * step(0.8, torn)) * heat;
}
