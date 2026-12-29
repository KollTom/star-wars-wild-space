shader_type spatial;
// Alpha-transparent / unshaded flat-world PBR shader (curvature bending removed;
// distance haze is handled cleanly by Environment depth fog).

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.42;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;
uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 emission_col : source_color = vec3(0.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform bool unshaded_mode = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 col = albedo_color;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, uv);
	}
	if (unshaded_mode) {
		ALBEDO = vec3(0.0);
		vec3 em = (emission_energy > 0.0) ? (emission_col * emission_energy) : col.rgb;
		if (use_emission_tex) {
			em *= texture(emission_tex, uv).rgb;
		}
		EMISSION = em;
	} else {
		ALBEDO = col.rgb;
		ROUGHNESS = roughness_val;
		METALLIC = metallic_val;
		if (emission_energy > 0.0 || use_emission_tex) {
			vec3 em = emission_col;
			if (use_emission_tex) {
				vec3 et = texture(emission_tex, uv).rgb;
				em = (length(emission_col) > 0.001) ? (em * et) : et;
			}
			EMISSION = em * max(emission_energy, use_emission_tex ? 1.0 : 0.0);
		}
	}
	ALPHA = col.a;
}
