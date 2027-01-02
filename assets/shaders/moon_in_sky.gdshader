shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Something as big as a moon, seen through a planet's air: a sunlit side, the rest sinks into the colour of the sky.

uniform sampler2D skin : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 sun = vec3(-0.55, 0.45, 0.6);
uniform vec3 air : source_color = vec3(0.52, 0.72, 0.72);
varying vec3 n;

void vertex() {
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float lit = smoothstep(-0.12, 0.75, dot(normalize(n), normalize(sun)));
	vec3 c = texture(skin, UV).rgb * tint.rgb;
	ALBEDO = mix(air * 0.78, c * 1.25 + air * 0.25, lit * 0.85);
}
