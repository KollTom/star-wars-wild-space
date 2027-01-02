shader_type spatial;
// Painted surface for the sample corner. Vertex colour carries the paint tint (rgb) and baked occlusion (a).
// Works without UVs or tangents: textures are laid out in world space unless use_uv is set.

uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float metres_per_tile = 4.0;
uniform float normal_strength = 0.8;
uniform bool use_uv = false;
uniform bool tone_only = false; // rock: red channel is a grey tone, colour comes from the vertices
uniform float strata = 0.0;
uniform vec3 gain = vec3(1.0);
uniform float wear = 0.0; // peeled plaster showing brick
uniform vec3 wear_color = vec3(0.70, 0.42, 0.30);
uniform vec3 shade_tint = vec3(0.50, 0.42, 0.62);
uniform float rough = 0.9;
uniform float metal = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_nrm) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 w = abs(n);
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec2 uv = world_pos.xz;
	if (w.y < 0.72) {
		b = vec3(0.0, -1.0, 0.0);
		if (w.x > w.z) {
			uv = vec2(world_pos.z, -world_pos.y);
			t = vec3(0.0, 0.0, 1.0);
		} else {
			uv = vec2(world_pos.x, -world_pos.y);
		}
	}
	vec2 tuv = (use_uv ? UV : uv) / metres_per_tile;
	vec3 tex = texture(paint_tex, tuv).rgb;
	vec3 col;
	if (tone_only) {
		float broad = texture(mask_tex, uv / vec2(170.0, 26.0) * vec2(1.0, 1.0)).g; // stretched noise reads as strata
		col = COLOR.rgb * (tex.r / 0.80) * mix(vec3(1.0), mix(vec3(0.84, 0.76, 0.80), vec3(1.10, 1.12, 1.08), broad), strata);
	} else {
		col = COLOR.rgb * tex * gain;
	}
	float ao = clamp(COLOR.a * 1.22 - 0.06, 0.0, 1.0);
	if (wear > 0.0) {
		float m = texture(mask_tex, uv / 7.0 + vec2(0.37, 0.18)).g + (1.0 - ao) * 0.22;
		float k = smoothstep(1.0 - wear, 1.0 - wear + 0.035, m);
		float rim = smoothstep(0.80 - wear, 1.0 - wear, m) * (1.0 - k);
		col = mix(col * (1.0 - rim * 0.10), wear_color * (0.75 + 0.5 * tex.g), k);
	}
	col *= mix(shade_tint, vec3(1.0), smoothstep(0.10, 0.85, ao));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	if (!use_uv) {
		vec2 nm = (texture(normal_tex, tuv).xy * 2.0 - 1.0) * normal_strength;
		n = normalize(n + t * nm.x + b * nm.y);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.25;
}
