shader_type spatial;
render_mode cull_disabled;

// Gently fluttering desert bazaar canvas awning & hanging banner cloth shader.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness : hint_range(0.2, 1.0) = 0.90;
uniform float sway_amp : hint_range(0.0, 0.25) = 0.055;
uniform float sway_speed : hint_range(0.2, 6.0) = 1.8;
uniform float sway_freq : hint_range(0.5, 8.0) = 2.6;
uniform bool use_textures = true;

void vertex() {
	float pin = clamp(UV.y, 0.0, 1.0);
	float wave = sin(TIME * sway_speed + VERTEX.x * sway_freq + VERTEX.z * 1.9);
	float wave2 = cos(TIME * sway_speed * 0.72 + VERTEX.z * 2.5);
	VERTEX.y += (wave * 0.7 + wave2 * 0.3) * sway_amp * pin;
	VERTEX.x += wave2 * sway_amp * 0.35 * pin;
}

void fragment() {
	if (use_textures) {
		ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.75;
	} else {
		ALBEDO = tint.rgb;
	}
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}
