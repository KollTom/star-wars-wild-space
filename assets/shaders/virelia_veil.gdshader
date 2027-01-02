shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Sheet in a doorway: hides the room from afar and clears when somebody comes near. See virelia_insides.gd.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 far_color = vec3(0.05, 0.20, 0.17);
uniform vec3 near_color = vec3(0.25, 0.95, 0.78);
uniform float glow = 0.0; // how much light still hangs in the door when one stands before it
uniform float clear_at = 4.5;
uniform float shut_at = 13.0;

varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float shut = smoothstep(clear_at, shut_at, length(VERTEX)) * float(FRONT_FACING);
	vec2 uv = vec2(pos.x + pos.z, pos.y) * 0.16;
	float a = texture(grain, uv + vec2(0.02, -0.05) * TIME).r;
	float b = texture(grain, uv * 1.7 - vec2(0.03, 0.04) * TIME).r;
	float curl = smoothstep(0.60, 0.95, a * b * 1.15);
	ALBEDO = mix(near_color * (0.6 + curl), far_color * (0.75 + 0.5 * a) + near_color * glow * curl * 0.7, shut);
	ALPHA = mix(glow * (0.10 + 0.30 * curl), 1.0, shut);
}
