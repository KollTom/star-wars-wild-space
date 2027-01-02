shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Level sheets of rolling poisonous gas, see canyon_gas.gd. Vertex colour alpha: how dense this sheet is.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 thin : source_color = vec3(0.34, 0.44, 0.06);
uniform vec3 dense : source_color = vec3(0.66, 0.76, 0.12);

uniform float rise = 0.0;  // metres, see CanyonGas.surge()

varying vec3 world_pos;

void vertex() {
	VERTEX.y += rise;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_pos.xz + world_pos.y * 7.0;
	float big = texture(noise_tex, at / 90.0 + TIME * vec2(0.006, 0.004)).g;
	float small = texture(noise_tex, at / 36.0 - TIME * vec2(0.008, 0.011) + big * 0.4).g;
	float cloud = smoothstep(0.55, 1.25, big + small);
	ALBEDO = mix(thin, dense, cloud);
	// Fades out close to the eyes, so nobody sees a hard sheet while passing through
	ALPHA = clamp(COLOR.a * (0.45 + 0.9 * cloud), 0.0, 1.0) * smoothstep(0.5, 7.0, length(VERTEX));
	if (!FRONT_FACING) {
		ALPHA *= 0.45;  // from below the rim stays visible, that is the way out
	}
}
