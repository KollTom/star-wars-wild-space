shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Soft painterly crepuscular god-ray sunbeam shader for Mos Vespera canyon gorge.
// Very low GPU cost (< 0.2 ms for 4-5 shafts on Radeon iGPU).

uniform vec3 beam_color : source_color = vec3(1.0, 0.78, 0.46);
uniform float intensity : hint_range(0.0, 1.0) = 0.14;
uniform float shimmer_speed : hint_range(0.0, 2.0) = 0.25;

void fragment() {
	// Fade softly at cylinder/cone edges facing away from camera
	float edge = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.65);
	// Fade softly near top origin and bottom haze end
	float v_fade = smoothstep(0.0, 0.28, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
	// Gentle dust streaks drifting along beam length
	float streak = 0.80 + 0.20 * sin(UV.x * 26.0 + TIME * shimmer_speed) * cos(UV.y * 8.0 - TIME * shimmer_speed * 0.6);
	float alpha = edge * v_fade * streak * intensity;
	ALBEDO = beam_color * alpha * 1.45;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
