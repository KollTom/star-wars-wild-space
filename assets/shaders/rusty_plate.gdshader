shader_type spatial;
// Old painted armour plate for things that move (sandcrawler, sled): the texture sticks to the model, not to the world.
// Vertex colour carries the paint tint (rgb) and baked occlusion (a).

uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black; // rock_paint: g = clouds, r = cracks
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plate_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float corrosion = 0.5;      // how much of the paint has gone
uniform float bare = 0.25;          // how much of that is polished down to the metal
uniform float dust_below = 3.5;     // sand sticks to everything under this height ...
uniform float dust_top = 0.55;      // ... and lies on surfaces that face up
uniform vec3 dust_color = vec3(0.80, 0.59, 0.43);
uniform float ambient = 1.0;        // rooms inside get less light from the sky
uniform float treads = 0.0;         // 1 = belt: UV.x is metres along it
uniform float roll = 0.0;           // metres the belt has run
uniform float grip = 0.0;           // floor with a raised pattern

varying vec3 pos;
varying vec3 nrm;

void vertex() {
	pos = VERTEX;
	nrm = NORMAL;
}

void fragment() {
	vec3 n = normalize(nrm) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 w = abs(n);
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec2 uv = pos.xz;
	float wall = 0.0;
	if (w.y < 0.72) {
		wall = 1.0;
		b = vec3(0.0, -1.0, 0.0);
		uv = vec2(pos.x, -pos.y);
		if (w.x > w.z) {
			uv = vec2(pos.z, -pos.y);
			t = vec3(0.0, 0.0, 1.0);
		}
	}
	float ao = clamp(COLOR.a * 1.22 - 0.06, 0.0, 1.0);
	float broad = texture(mask_tex, uv / 7.0 + 0.13).g;
	float mid = texture(mask_tex, uv / 2.3 + vec2(0.41, 0.77)).g;
	float fine = texture(mask_tex, uv / 0.62).g;
	float streak = texture(mask_tex, vec2(uv.x / 1.1, uv.y / 11.0) + 0.3).g;   // water and oil running down
	float streak2 = texture(mask_tex, vec2(uv.x / 0.37, uv.y / 6.0) + 0.6).g;
	float brushed = texture(plate_tex, uv / 2.6).g / 0.41;

	vec3 col = COLOR.rgb * mix(0.80, 1.18, broad) * mix(1.0, brushed, 0.45);
	col *= mix(1.0, mix(0.70, 1.10, smoothstep(0.25, 0.75, streak * 0.6 + streak2 * 0.4)), wall);
	// Rust eats in from the clouds of the mask, orange at the rim, dark brown inside
	float eat = broad * 0.35 + mid * 0.40 + fine * 0.25 + (1.0 - ao) * 0.12;
	float at = 1.0 - corrosion * 0.72;
	float rim = smoothstep(at - 0.10, at, eat);
	float core = smoothstep(at, at + 0.10, eat);
	col = mix(col, vec3(0.62, 0.32, 0.15) * mix(0.75, 1.15, fine), rim * 0.75);
	col = mix(col, vec3(0.27, 0.15, 0.11) * mix(0.7, 1.3, fine), core * 0.85);
	float metal = core * smoothstep(0.52, 0.66, mid) * bare;
	col = mix(col, vec3(0.50, 0.46, 0.42), metal);

	float bump = 0.0;
	if (treads > 0.5) {
		float s = fract((UV.x + roll) / 0.5);
		float bar = smoothstep(0.10, 0.16, s) * (1.0 - smoothstep(0.56, 0.62, s));
		float link = smoothstep(0.86, 0.90, s) * (1.0 - smoothstep(0.95, 0.99, s));
		col *= mix(0.42, 1.12, bar) * (1.0 - link * 0.5);
		bump = (smoothstep(0.06, 0.13, s) * (1.0 - smoothstep(0.13, 0.20, s)) - smoothstep(0.52, 0.59, s) * (1.0 - smoothstep(0.59, 0.66, s))) * 0.9;
	}
	if (grip > 0.0) {
		vec2 g = vec2(uv.x + uv.y, uv.x - uv.y) / 0.34;
		vec2 f = abs(fract(g) - 0.5);
		float even = mod(floor(g.x) + floor(g.y), 2.0);
		float d = even > 0.5 ? max(f.x * 0.45, f.y * 1.9) : max(f.x * 1.9, f.y * 0.45);
		float px = length(fwidth(g));
		float raised = (1.0 - smoothstep(0.16, 0.22 + px, d)) * (1.0 - smoothstep(0.25, 0.9, px)) * grip;
		col *= mix(0.92, 1.30, raised);
	}
	// Sand: low down, on ledges and in corners
	float low = 1.0 - smoothstep(dust_below * 0.25, dust_below, pos.y + (mid - 0.5) * 2.2);
	float ledge = smoothstep(0.55, 0.95, n.y) * smoothstep(0.30, 0.62, mid * 0.6 + broad * 0.5);
	float dust = clamp(low * 0.72 * smoothstep(0.15, 0.7, fine * 0.5 + mid * 0.6) + ledge * dust_top, 0.0, 0.92);
	col = mix(col, dust_color * mix(0.86, 1.08, fine), dust);
	col *= mix(vec3(0.42, 0.34, 0.42), vec3(1.0), smoothstep(0.08, 0.85, ao));
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));

	vec2 nm = (texture(normal_tex, uv / 1.9).xy * 2.0 - 1.0) * (0.22 + rim * 0.35);
	n = normalize(n + t * nm.x + b * nm.y);
	vec3 nv = (VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz;
	if (treads > 0.5) {
		nv += (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, n.z, -n.y, 0.0)).xyz * bump;
	}
	NORMAL = normalize(nv);
	AO = ao * ambient;
	METALLIC = mix(0.25, 0.75, metal) * (1.0 - dust);
	ROUGHNESS = mix(mix(0.70, 0.92, max(rim, dust)), 0.42, metal * (1.0 - dust));
	SPECULAR = 0.35;
}
