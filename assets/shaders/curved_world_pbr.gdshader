shader_type spatial;
// Opaque curved-world PBR shader that replaces StandardMaterial3D on static world
// GLBs, houses, nature meshes, ships, speeders, props, and MultiMeshes so EVERY
// surface curves identically over the planet's spherical horizon without breaking
// shadows or stripping full Blender PBR textures (ORM / normal / emission / vcolor).

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_scale : hint_range(0.0, 2.0) = 1.0;
uniform bool use_roughness_tex = false;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int roughness_channel = 1; // 0=R, 1=G, 2=B, 3=A
uniform bool use_metallic_tex = false;
uniform sampler2D metallic_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int metallic_channel = 2; // 0=R, 1=G, 2=B, 3=A
uniform bool use_ao_tex = false;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int ao_channel = 0; // 0=R, 1=G, 2=B, 3=A
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.85;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 emission_col : source_color = vec3(0.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform bool use_vertex_color = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float curvature_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00024;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 58.0;

float pick_ch(vec4 s, int ch) {
	if (ch == 0) return s.r;
	if (ch == 1) return s.g;
	if (ch == 2) return s.b;
	return s.a;
}

void vertex() {
	if (curvature_enabled > 0.001 && planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 960.0) {
			vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float dist_xz = length(wp.xz - cam_pos.xz);
			float excess = max(0.0, dist_xz - curvature_flat_radius);
			float fade = (1.0 - smoothstep(790.0, 960.0, cam_pos.y)) * curvature_enabled;
			float drop = min(excess * excess * planet_curvature * fade, 1400.0);
			if (drop > 0.001) {
				vec3 c0 = MODEL_MATRIX[0].xyz;
				vec3 c1 = MODEL_MATRIX[1].xyz;
				vec3 c2 = MODEL_MATRIX[2].xyz;
				VERTEX += vec3(-drop * c0.y / max(dot(c0, c0), 1e-6), -drop * c1.y / max(dot(c1, c1), 1e-6), -drop * c2.y / max(dot(c2, c2), 1e-6));
			}
		}
	}
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 col = albedo_color.rgb;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, uv).rgb;
	}
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}
	float rgh = roughness_val;
	if (use_roughness_tex) {
		rgh *= pick_ch(texture(roughness_tex, uv), roughness_channel);
	}
	float met = metallic_val;
	if (use_metallic_tex) {
		met *= pick_ch(texture(metallic_tex, uv), metallic_channel);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rgh, 0.04, 1.0);
	METALLIC = clamp(met, 0.0, 1.0);
	if (use_ao_tex) {
		AO = mix(1.0, pick_ch(texture(ao_tex, uv), ao_channel), ao_strength);
	}
	if (emission_energy > 0.0 || use_emission_tex) {
		vec3 em = emission_col;
		if (use_emission_tex) {
			vec3 et = texture(emission_tex, uv).rgb;
			em = (length(emission_col) > 0.001) ? (em * et) : et;
		}
		EMISSION = em * max(emission_energy, use_emission_tex ? 1.0 : 0.0);
	}
}
