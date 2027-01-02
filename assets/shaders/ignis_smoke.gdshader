shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// Puffs rising from vents, one quad each. INSTANCE_CUSTOM: x phase, y size in metres, z how yellow, w sideways drift.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float opacity = 0.5;

varying flat vec4 data;
varying flat float life;

void vertex() {
	data = INSTANCE_CUSTOM;
	life = fract(TIME / (5.0 + data.y * 1.4) + data.x);
	float grow = data.y * (0.55 + 1.9 * life);
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	base += vec3(data.y * (1.6 * life * life + data.w * life), data.y * (0.4 + 5.2 * life), data.y * data.w * 0.6 * life);
	float turn = data.x * 40.0 + life * 1.2;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (UV - 0.5) * grow;
	VERTEX = base + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 0.42 + data.x * 7.0).g;
	float a = smoothstep(1.0, 0.1, r + (n - 0.5) * 0.9);
	a *= smoothstep(0.0, 0.12, life) * (1.0 - life) * opacity * smoothstep(1.0, 6.0, length(VERTEX));
	vec3 col = mix(vec3(0.30, 0.22, 0.22), vec3(0.62, 0.56, 0.30), data.z * (1.0 - life));
	ALBEDO = pow(col * (0.75 + 0.5 * n), vec3(2.2)) * 1.3;
	ALPHA = a;
}
