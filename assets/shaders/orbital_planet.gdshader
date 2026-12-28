shader_type spatial;
// Detailed procedural 3D spherical planet shader for high orbit & distant corridor planets.
// planet_type:
//   0 = Kessara (golden dunes, red canyon strata, wispy desert dust storms)
//   1 = Ignis Prime (cracked obsidian basalt + incandescent glowing magma rivers matching concept_04!)
//   2 = Virelia (emerald-teal canopy continents, swirling turquoise mist, night-side kyber veins)

uniform int planet_type = 0;
uniform vec3 sun_dir = vec3(0.55, 0.36, 0.75);
uniform float cloud_speed = 0.012;
uniform float rot_offset = 0.0;

varying vec3 v_obj_n;
varying vec3 v_world_n;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0,0,0));
	float n100 = hash31(i + vec3(1,0,0));
	float n010 = hash31(i + vec3(0,1,0));
	float n110 = hash31(i + vec3(1,1,0));
	float n001 = hash31(i + vec3(0,0,1));
	float n101 = hash31(i + vec3(1,0,1));
	float n011 = hash31(i + vec3(0,1,1));
	float n111 = hash31(i + vec3(1,1,1));
	return mix(
		mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y),
		u.z
	);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise3(p);
		p = p * 2.07 + vec3(13.1, 7.7, 5.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_obj_n = normalize(VERTEX);
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float ang = TIME * 0.004 + rot_offset;
	float ca = cos(ang);
	float sa = sin(ang);
	vec3 p = vec3(v_obj_n.x * ca - v_obj_n.z * sa, v_obj_n.y, v_obj_n.x * sa + v_obj_n.z * ca);

	vec3 warp = vec3(fbm(p * 2.4 + vec3(1.2)), fbm(p * 2.4 + vec3(4.7)), fbm(p * 2.4 + vec3(8.3)));
	float n = fbm(p * 3.2 + warp * 1.45);
	float detail = fbm(p * 11.5 + warp * 0.65);
	float ridge = 1.0 - abs(fbm(p * 5.8 + warp * 2.1) * 2.0 - 1.0);
	float lat = abs(p.y);

	vec3 c_pos = vec3(p.x * cos(TIME * cloud_speed) - p.z * sin(TIME * cloud_speed), p.y, p.x * sin(TIME * cloud_speed) + p.z * cos(TIME * cloud_speed));
	float clouds = fbm(c_pos * vec3(3.8, 7.2, 3.8) + warp * 1.6);

	vec3 sdir = normalize(sun_dir);
	float ndl = dot(normalize(v_world_n), sdir);
	float day = smoothstep(-0.14, 0.36, ndl);
	float night = 1.0 - day;
	float limb = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);

	vec3 alb = vec3(0.5);
	vec3 em = vec3(0.0);
	float rgh = 0.88;

	if (planet_type == 0) {
		// KESSARA: rich terracotta canyon rifts, warm amber dunes, wispy pale dust bands
		vec3 sand = vec3(0.68, 0.44, 0.24);
		vec3 ochre = vec3(0.46, 0.24, 0.12);
		vec3 canyon = vec3(0.22, 0.085, 0.05);
		vec3 pole = vec3(0.72, 0.60, 0.48);
		alb = mix(canyon, mix(ochre, sand, smoothstep(0.32, 0.72, n)), smoothstep(0.18, 0.56, detail));
		alb = mix(alb, canyon * 0.75, smoothstep(0.72, 0.92, ridge) * 0.78);
		alb = mix(alb, pole, smoothstep(0.84, 0.97, lat) * 0.50);
		float dust_mask = smoothstep(0.60, 0.84, clouds) * 0.36;
		alb = mix(alb, vec3(0.82, 0.64, 0.44), dust_mask);
		// Faint amber spaceport city lights near equatorial canyons on night side
		float city = smoothstep(0.78, 0.90, detail) * smoothstep(0.60, 0.78, ridge) * (1.0 - smoothstep(0.0, 0.45, lat));
		em = vec3(1.0, 0.68, 0.26) * city * night * 0.85;
		em += vec3(0.88, 0.52, 0.24) * limb * (0.14 + 0.38 * day);
		rgh = 0.92;
	} else if (planet_type == 1) {
		// IGNIS PRIME (concept_04 hero volcanic planet!): dark obsidian basalt + razor-sharp blazing magma rivers!
		vec3 basalt = vec3(0.045, 0.038, 0.042);
		vec3 ash = vec3(0.14, 0.09, 0.08);
		alb = mix(basalt, ash, smoothstep(0.35, 0.78, n) * (0.55 + 0.45 * detail));
		float cracks = smoothstep(0.83, 0.96, ridge);
		float magma_pool = smoothstep(0.79, 0.89, n) * smoothstep(0.62, 0.82, detail);
		float lava = clamp(cracks * 1.15 + magma_pool * 0.90, 0.0, 1.0);
		vec3 lava_col = mix(vec3(0.88, 0.14, 0.02), vec3(1.0, 0.68, 0.14), smoothstep(0.45, 0.94, lava));
		float ash_cloud = smoothstep(0.58, 0.84, clouds) * 0.38;
		alb = mix(alb, vec3(0.18, 0.10, 0.09), ash_cloud);
		em = lava_col * lava * (1.25 + 0.85 * night) * (1.0 - ash_cloud * 0.55);
		em += vec3(0.95, 0.26, 0.05) * limb * (0.28 + 0.44 * day);
		rgh = mix(0.92, 0.30, lava);
	} else {
		// VIRELIA: deep sapphire-teal oceans, rich emerald canopy continents, swirling clouds, night kyber veins!
		vec3 deep_sea = vec3(0.04, 0.13, 0.19);
		vec3 forest = vec3(0.08, 0.26, 0.14);
		vec3 highlands = vec3(0.18, 0.36, 0.22);
		float land = smoothstep(0.44, 0.58, n);
		alb = mix(deep_sea, mix(forest, highlands, smoothstep(0.35, 0.75, detail)), land);
		alb = mix(alb, vec3(0.68, 0.84, 0.88), smoothstep(0.85, 0.97, lat) * 0.60);
		float mist = smoothstep(0.58, 0.82, clouds) * 0.52;
		alb = mix(alb, vec3(0.76, 0.90, 0.90), mist);
		float kyber_veins = smoothstep(0.82, 0.95, ridge) * land;
		em = vec3(0.16, 0.88, 0.82) * kyber_veins * (0.35 + 0.95 * night);
		em += vec3(0.24, 0.78, 0.70) * limb * (0.18 + 0.42 * day);
		rgh = mix(0.24, 0.88, land);
	}

	ALBEDO = alb;
	ROUGHNESS = rgh;
	METALLIC = 0.02;
	SPECULAR = 0.14;
	EMISSION = em;
}
