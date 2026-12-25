shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Real terrain around the Matterhorn. Shape, normals and where the snow lies are baked from elevation data by tools/make_mountains.py
uniform sampler2D shape : repeat_enable, filter_linear_mipmap_anisotropic;   // rg = normal xz, b = snow (over a half) or rock
uniform sampler2D occ : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 haze : source_color = vec3(0.7, 0.8, 0.95); uniform vec3 sun_haze : source_color = vec3(1.0, 0.85, 0.7); uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); uniform vec3 key_dir = vec3(0.7, 0.5, 0.3); uniform vec3 key = vec3(1.0); uniform vec3 amb = vec3(0.2, 0.3, 0.5);   // linear
uniform float haze_amt = 0.55; uniform float relief = 1.25;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 t = texture(shape, UV).rgb; float ao = texture(occ, UV).r;
	vec3 n = vec3(t.r * 2.0 - 1.0, 0.0, t.g * 2.0 - 1.0); n.y = sqrt(max(0.02, 1.0 - dot(n.xz, n.xz))); n = normalize(vec3(n.x * relief, n.y, n.z * relief));
	float d = length(lp.xz); vec2 wall = vec2(atan(lp.x, -lp.z) * d, lp.y);                                 // metres along the face, metres up
	float k = d > 2640.0 ? 0.37 : 1.0;                                                                       // the second range stands much further off: coarser detail, or it shimmers and repeats
	vec4 a = texture(noise, wall * vec2(0.0045, 0.0062) * k); vec4 b = texture(noise, (wall * vec2(0.021, 0.015) + lp.xz * 0.004 + a.ba * 0.22) * k);
	float strat = texture(noise, vec2(wall.x * 0.0011, lp.y * 0.024 + wall.x * 0.0022 + a.r * 0.22)).b;     // rock bands, tilted
	// two sizes of the same rock at odd angles to each other, so no repeat shows; large soft stains on top
	vec3 r1 = texture(rock_a, wall * vec2(0.0061, 0.0074) + a.rg * 0.10).rgb; vec3 r2 = texture(rock_a, mat2(vec2(0.0019, 0.0011), vec2(-0.0013, 0.0023)) * wall + 0.37).rgb;
	vec3 rock = mix(vec3(0.27, 0.27, 0.28), r1 * 0.45 + r2 * 0.55, 0.62) * mix(vec3(0.54, 0.56, 0.62), vec3(0.88, 0.82, 0.78), smoothstep(0.35, 0.68, strat)) * (0.66 + 0.68 * a.b);
	// couloirs: snow lying in the clefts that run down the big faces, fuller lower down
	float cleft = texture(noise, vec2(wall.x * 0.0085 * k + (a.g - 0.5) * 0.16, lp.y * 0.0016)).g; float fine = texture(noise, vec2(wall.x * 0.027 * k + (a.r - 0.5) * 0.14, lp.y * 0.0042)).r;
	float gul = smoothstep(0.50, 0.66, cleft * 0.62 + fine * 0.38 + (b.r - 0.5) * 0.10);
	float s0 = t.b + (b.g - 0.5) * 0.16 + (a.g - 0.5) * 0.10 + (smoothstep(0.44, 0.60, strat) - 0.5) * 0.09 + gul * mix(0.44, 0.30, k) * smoothstep(0.0, 0.25, t.b + (1.0 - k) * 0.2); float w = max(fwidth(t.b) * 0.8, 0.022); float cover = smoothstep(0.5 - w, 0.5 + w, s0);
	float dust = smoothstep(0.34, 0.5, s0) * 0.26;                                                           // a little snow sticks to the rock near the edge
	float trees = (1.0 - smoothstep(-150.0, -90.0, lp.y + (a.r - 0.5) * 60.0)) * (1.0 - smoothstep(0.35, 0.65, 1.0 - n.y));
	vec3 snow = mix(vec3(0.90, 0.93, 0.98), vec3(0.70, 0.82, 0.95), smoothstep(0.62, 0.36, ao) * 0.55); vec3 col = mix(mix(rock, snow, dust), snow, cover); col = mix(col, vec3(0.055, 0.085, 0.095), trees * 0.80);
	vec3 dn = normalize(n + vec3(b.g - 0.5, 0.0, b.r - 0.5) * mix(1.1, 0.24, cover) + vec3((fine - 0.5) * 0.9 * (1.0 - cover), 0.0, 0.0));
	float low = 1.0 - smoothstep(0.26, 0.52, sun_dir.y); float reach = mix(1.0, mix(0.34, 1.30, smoothstep(-60.0, 230.0, lp.y + (a.r - 0.5) * 70.0)), low);        // a low sun only reaches the tops
	float broad = smoothstep(-0.05, 0.30, dot(n, key_dir)); float nd = max(0.0, dot(dn, key_dir)); vec3 fill = mix(amb, vec3(dot(amb, vec3(0.3, 0.5, 0.2))), 0.22) + key * 0.07;                          // snow and cloud all around throw light back into the shade
	vec3 light = fill * mix(0.50, 1.0, ao) * (0.72 + 0.28 * dn.y) + key * nd * broad * reach * mix(0.55, 1.0, ao);
	// air between us and them: thicker low down and far away, warmer towards the sun
	float h = clamp(haze_amt * mix(0.34, 1.75, smoothstep(950.0, 3300.0, d)) + 0.75 * (1.0 - smoothstep(-200.0, 40.0, lp.y)), 0.0, 1.0);
	float s = pow(max(0.0, dot(normalize(lp), sun_dir)), 6.0);
	ALBEDO = mix(col * light, mix(haze, sun_haze, s * 0.55), h);
}
