shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back, depth_draw_never, blend_mix;
// The sea of cloud below the ridge. Real billows: a height field in world space, the same heaps of puffs at three sizes, on a fan of rings around the camera.
uniform sampler2D heights : repeat_enable, filter_linear_mipmap;
uniform sampler2D shape : repeat_enable, filter_linear_mipmap_anisotropic;   // rg = slope, b = 0 in a hollow, 1 on a crest
uniform sampler2D shore : repeat_enable, filter_linear;                      // height of the rock around us, by direction and distance
uniform float shore_low = -260.0; uniform float shore_span = 260.0; uniform float level = -135.0;
uniform vec3 lit : source_color = vec3(1.0); uniform vec3 shade : source_color = vec3(0.6, 0.7, 0.85); uniform vec3 horizon : source_color = vec3(0.8); uniform vec3 sun_dir = vec3(0.4, 0.5, -0.7); uniform float night = 0.0; uniform float aurora = 0.0;
const float S1 = 1800.0, S2 = 510.0, S3 = 150.0;   // metres per tile
const float A1 = 100.0, A2 = 25.0, A3 = 2.7;       // metres from hollow to crest
const float RELIEF = 0.0624, SLOPE = 1.2;          // what make_clouds.py printed: relief / N, and its slope range
const mat2 TURN = mat2(vec2(0.848, 0.530), vec2(-0.530, 0.848)); const mat2 TURN3 = mat2(vec2(0.921, -0.390), vec2(0.390, 0.921));
varying vec3 wp; varying vec3 lp; varying vec3 gn; varying float hh; varying float sh; varying float under;

vec2 drift(vec2 p) { return p + vec2(3.0, 1.2) * TIME; }
vec2 slope(vec2 t, float amp, float size) { return (t * 2.0 - 1.0) * SLOPE * amp / (RELIEF * size); }
float rock(vec2 p) {
	float r = length(p); if (r < 850.0) return -660.0;
	vec2 z = vec2(textureSize(shore, 0)); float v = clamp((r - 950.0) / 2350.0, 0.0, 1.0) * (z.y - 0.5) + 0.5;
	float h = textureLod(shore, vec2(atan(p.x, -p.y) / TAU + 0.5 / z.x, min(v, z.y - 0.5) / z.y), 0.0).r;
	return shore_low + shore_span * h - 400.0 * (1.0 - smoothstep(850.0, 960.0, r));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 p = drift(wp.xz); vec2 q = TURN * p; float r = length(VERTEX.xz);
	float l1 = max(0.0, log2(UV.x * 1024.0 / S1) - 0.25), l2 = max(0.0, log2(UV.x * 1024.0 / S2) - 0.25);   // never finer than the rings can carry, so nothing shimmers
	float a = textureLod(heights, p / S1, l1).r, b = textureLod(heights, q / S2, l2).r;
	vec2 s = slope(textureLod(shape, p / S1, l1).rg, A1, S1) + slope(textureLod(shape, q / S2, l2).rg, A2, S2) * TURN;
	// low sun: is there a taller billow between here and the light?
	vec2 L = sun_dir.xz / max(0.05, length(sun_dir.xz)); float rise = sun_dir.y / max(0.05, length(sun_dir.xz)); float hid = 0.0;
	for (int i = 0; i < 3; i++) { float d = 45.0 + float(i * i) * 55.0 + float(i) * 25.0; hid = max(hid, ((textureLod(heights, (p + L * d) / S1, max(l1, 2.0 + float(i))).r - a) * A1 - d * rise * 0.55) / (14.0 + d * 0.16)); }
	sh = 1.0 - clamp(hid, 0.0, 1.0);
	hh = a * 0.8 + b * 0.2; VERTEX.y = (a - 0.55) * A1 + (b - 0.5) * A2 + 34.0 * smoothstep(900.0, 2600.0, r); VERTEX.xz -= s * 6.0;
	under = step(0.5, UV.y); if (under > 0.5) { VERTEX.y = 34.0 * smoothstep(900.0, 2600.0, r) - 12.0; s *= 0.0; }
	lp = VERTEX; gn = vec3(-s.x, 1.0, -s.y);
}
void fragment() {
	vec2 p = drift(wp.xz); vec3 V = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(lp, 1.0)).xyz); float r = length(lp.xz);
	vec3 a = texture(shape, p / S1).rgb, b = texture(shape, TURN * p / S2).rgb, c = texture(shape, TURN3 * p / S3).rgb;
	vec2 s = slope(a.rg, A1, S1) + slope(b.rg, A2, S2) * TURN + slope(c.rg, A3, S3) * TURN3;
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y)); vec3 g = normalize(gn); vec3 L = normalize(sun_dir + vec3(0.0, 0.0001, 0.0));
	float open = clamp(a.b * 0.56 + b.b * 0.36 + c.b * 0.08, 0.0, 1.0); float up = smoothstep(0.18, 0.80, hh * 0.5 + open * 0.5);
	// droplets scatter white: the light keeps its hue only faintly, the hollows go cool
	vec3 warm = mix(lit, vec3(max(lit.r, max(lit.g, lit.b))), 0.20 * (1.0 - night)); float grey = dot(shade, vec3(0.3, 0.5, 0.2)); vec3 cool = mix(shade, grey * vec3(0.76, 0.93, 1.42), 0.32);
	float d = clamp((dot(normalize(mix(n, g, 0.50)), L) + 0.42) / 1.42, 0.0, 1.0);
	vec3 col = cool * mix(0.50, 0.56, up) + warm * d * mix(0.35, 1.0, sh) * mix(0.20, 1.0, up) * mix(1.34, 0.98, smoothstep(0.35, 0.65, L.y));
	float toward = max(0.0, dot(-V, L)); float glow = pow(toward, 5.0);
	float thin = 1.0 - clamp(dot(g, V) / 0.55, 0.0, 1.0); col += warm * thin * thin * (0.12 + 0.55 * glow) * up;       // light leaks through the thin edges
	col += vec3(0.06, 0.44, 0.35) * lit.g * aurora * up * clamp(g.y * 1.4 - 0.4, 0.0, 1.0);                                 // the aurora overhead
	float above = lp.y + level - rock(lp.xz);                                                                         // metres of cloud over the rock behind it
	float air = 1.0 - exp(-pow(r / 2200.0, 1.9)); air = max(air, (1.0 - smoothstep(10.0, 150.0, above)) * 0.8); col = mix(col, mix(horizon, warm, glow * 0.45), air);
	float edge = clamp(V.y * 0.42, 0.02, 0.13); float soft = max(under, smoothstep(edge, edge + 0.20 + 0.24 * V.y, dot(g, V) + (c.b - 0.5) * 0.08));   // billows end in a soft edge
	float land = smoothstep(4.0, 60.0, above + (b.b - 0.5) * 34.0);
	float m = max(max(col.r, col.g), max(col.b, 0.001)); if (m > 0.66) col *= (0.66 + 0.30 * (1.0 - exp((0.66 - m) / 0.30))) / m;   // shoulder: white, but never bright enough to set off the glow
	ALBEDO = col; ALPHA = clamp(soft * land, 0.0, 1.0);
}
