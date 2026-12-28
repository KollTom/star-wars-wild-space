shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 blade_color : source_color = vec3(0.08, 0.58, 1.0);
uniform float core_intensity : hint_range(1.0, 8.0) = 3.8;
uniform float glow_intensity : hint_range(1.0, 8.0) = 2.6;
uniform float core_width : hint_range(0.1, 0.9) = 0.62;
uniform float flicker_speed : hint_range(0.0, 60.0) = 28.0;
uniform float flicker_amount : hint_range(0.0, 0.25) = 0.07;
uniform float ignite_progress : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// UV.y runs 0 at emitter -> 1 at blade tip
	if (UV.y > ignite_progress || ignite_progress <= 0.001) {
		discard;
	}
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float flicker = 1.0 + sin(TIME * flicker_speed + UV.y * 19.0) * flicker_amount
		+ sin(TIME * flicker_speed * 2.13 - UV.y * 7.0) * (flicker_amount * 0.5);
	float core_mask = smoothstep(core_width - 0.14, core_width + 0.22, ndv);
	float tip_hot = smoothstep(ignite_progress - 0.08, ignite_progress, UV.y) * 0.65;
	vec3 col = mix(blade_color * glow_intensity, core_color * core_intensity, clamp(core_mask + tip_hot, 0.0, 1.0));
	ALBEDO = col * flicker;
}
