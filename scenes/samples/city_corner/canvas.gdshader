shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Striped bazaar cloth: UV.x is metres across, UV.y runs 0 at the wall to 1 at the free edge.

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 color_a = vec3(0.80, 0.40, 0.20);
uniform vec3 color_b = vec3(0.90, 0.66, 0.36);
uniform float stripe = 0.42;
uniform float stripe_share = 0.35;

void vertex() {
	float s = sin(TIME * 1.5 + VERTEX.x * 2.1 + VERTEX.z * 1.7) * 0.035;
	VERTEX.y += s * smoothstep(0.15, 1.0, UV.y);
}

void fragment() {
	float f = abs(fract(UV.x / stripe) - 0.5) * 2.0;
	float aa = fwidth(UV.x / stripe) * 2.0 + 0.02;
	vec3 tex = texture(mask_tex, vec2(UV.x * 0.35, UV.y * 0.8)).rgb;
	vec3 col = mix(color_a, color_b, smoothstep(1.0 - stripe_share - aa, 1.0 - stripe_share + aa, f));
	col *= 0.74 + 0.30 * tex.g + (tex.r - 0.8) * 0.5;
	col *= mix(vec3(0.62, 0.54, 0.66), vec3(1.0), smoothstep(0.15, 0.7, COLOR.a));
	col *= UV.y > 1.0 ? 0.86 : 1.0;
	ALBEDO = pow(col, vec3(2.2));
	BACKLIGHT = pow(col, vec3(2.2)) * 0.55; // sun glows through the cloth
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
