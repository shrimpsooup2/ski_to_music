shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A whole ski or snowboard in one go: topsheet, steel edges, sidewalls, base and binding. scripts/ski.gd says which triangle is what (UV2.y) and what the looks mean.
// flex > 0 means weight in the middle, so tip and tail come up. The board itself bends, the parts of the binding tilt as a whole around their own z (UV2.x).
uniform float flex = 0.0; uniform float fill = 0.14;             // fill: light of its own, so that you can always see where they point. The same as the bean's
uniform vec3 tint : source_color; uniform vec3 deck : source_color; uniform vec3 line : source_color; uniform vec3 base : source_color; uniform vec3 trim : source_color;
uniform int graphic = 0; uniform vec2 cut; uniform float slant; uniform float echo; uniform float wood; uniform float dust; uniform vec2 ends = vec2(-1.30, 1.05); uniform float board = 0.0;
uniform sampler2D worn : repeat_enable, filter_linear_mipmap_anisotropic;
const int DECK = 0; const int STEEL = 1; const int WALL = 2; const int BASE = 3; const int DARK = 4; const int ACCENT = 5; const int METAL = 6; const int RUBBER = 7;
varying flat int part; varying vec3 lp; varying vec3 ln; varying vec2 rim;
void vertex() {
	part = int(UV2.y + 0.5); lp = VERTEX; ln = NORMAL; rim = UV; float a = flex / 1.44; float s = 2.0 * a * UV2.x;
	VERTEX.y += a * UV2.x * (2.0 * lp.z - UV2.x); VERTEX.z -= s * lp.y; NORMAL = normalize(vec3(ln.x, ln.y + s * ln.z, ln.z - s * ln.y));
}
float over(float d) { return clamp(d / max(fwidth(d), 1e-5) + 0.5, 0.0, 1.0); }                       // 1 where d > 0, sharp at any distance
float band(float d, float w) { float f = max(fwidth(d), 1e-5); return clamp((w * 0.5 - abs(d)) / f + 0.5, 0.0, 1.0) * min(1.0, w / f); }
const int CUTS = 0; const int SPEARS = 1; const int CONTOURS = 2; const int BLOCKS = 3; const int STRIPES = 4; const int SUN = 5;
// colour at both ends, cut off on a slant, with thin lines running after the cut. x: how much end colour, y: how much line
vec2 paint(vec2 p, vec2 c, float lean) {
	float a = c.x - p.y + lean * p.x; float b = p.y + lean * p.x - c.y; float d = max(a, b); vec2 o = vec2(over(d), band(d + 0.020, 0.013));
	for (float i = 1.0; i <= echo; i++) o.x = max(o.x, band(d + 0.030 + i * 0.022, 0.0085 / (0.6 + 0.5 * i)));
	return o;
}
vec3 block(float i) { float k = mod(i, 4.0); return k < 0.5 ? vec3(1.0, 0.0, 1.0) : (k < 1.5 ? vec3(0.0, 0.0, 1.0) : (k < 2.5 ? vec3(1.0, 0.0, 0.60) : vec3(0.0, 1.0, 1.0))); }
// What is printed at p (metres), u across from -1 to 1, w half as wide as it is there. x: how much tint, y: how much line, z: how bright the tint
vec3 print(vec2 p, float u, float w, vec2 c) {
	float l = p.y < 0.0 ? p.y / ends.x : p.y / ends.y;                                                                  // 0 in the middle, 1 at either end
	float fold = over(u * 0.5 + (p.y < 0.0 ? (p.y - ends.x - 0.25) * 1.5 : (p.y - ends.y + 0.19) * -1.8)); vec3 o = vec3(0.0, 0.0, mix(1.0, 0.62, fold));      // the end colour is folded once along its length
	if (graphic == CUTS) o.xy = paint(p, c, slant);
	else if (graphic == SPEARS) {      // a long point of colour from each end to the binding
		float d = (pow(smoothstep(mix(0.22, 0.42, board), 0.90, l), 0.85) * 1.12 - 0.04 - abs(u)) * w; o.xy = vec2(over(d), band(d + 0.0085, 0.0055) * smoothstep(0.24, 0.30, l)); o.z = mix(1.0, 0.66, over(u));
	} else if (graphic == CONTOURS) {  // height lines of a mountain, the colour comes up towards the ends
		vec2 q = vec2(u * mix(0.80, 1.35, board), p.y * 2.3); float h = sin(q.y * 1.7 + 0.8) * 0.9 + sin(q.x * 1.6 + q.y * 0.9) * 0.8 + sin(q.x * 2.7 - q.y * 2.1 + 1.0) * 0.45 + sin(q.x * 1.1 + q.y * 4.3) * 0.22; h += q.x * 0.95; float k = h * 3.0; float f = max(fwidth(k), 1e-4);
		float iso = clamp((0.055 - abs(fract(k) - 0.5)) / f + 0.5, 0.0, 1.0) * min(1.0, 0.11 / f + 0.25); o = vec3(smoothstep(0.30, 0.86, l), iso * mix(0.85, 0.45, smoothstep(0.5, 1.0, l)), 1.0);
	} else if (graphic == BLOCKS) {    // big slanted fields
		float t = p.y * mix(3.3, 2.7, board) + u * mix(0.22, 0.42, board) + 40.35; float f = fwidth(t); o = mix(block(floor(t)), block(floor(t) + 1.0), smoothstep(1.0 - max(f, 1e-4), 1.0, fract(t)));
		o = mix(o, vec3(1.0, 0.0, 1.0), over(l - 0.86));
	} else if (graphic == STRIPES) {   // the seventies
		float x = p.x - mix(0.0, 0.055, board); float r = mix(0.021, 0.034, board); float ws = mix(0.0105, 0.021, board); o.x = band(x, ws) + band(x - r * 2.0, ws); o.y = band(x - r, ws) + band(x + r, ws * 0.5); o.x += band(x + r * 1.7, ws * 0.6);
		float d = l - 0.80; o.y *= 1.0 - over(d); o.x = max(o.x * (1.0 - over(d)), over(d)); float ring = band((d + 0.018) * 1.1, 0.012); o.x *= 1.0 - ring; o.y = max(clamp(o.y, 0.0, 1.0), ring); o.z = 1.0;
	} else {                           // a sun going down behind lines of water
		vec2 q = vec2(p.x, p.y - ends.x * 0.50); float R = 0.125; float d = R - length(q); float s = clamp((q.y + R * 0.35) / (R * 1.35), 0.0, 1.0); float slit = over(abs(fract(q.y / 0.034) - 0.5) - s * 0.42) ; o.x = over(d) * (q.y < -R * 0.35 ? 1.0 : slit);
		float far = (p.y - ends.x * 0.50 - R * 0.62) / 0.050; float n = floor(far); float wave = (fract(far) - 0.5) * 0.050 + 0.0050 * sin(p.x * 34.0 + n * 1.7); o.y = band(wave, 0.0060) * step(0.0, far) * step(far, 11.0) * (1.0 - over(d) * 0.0) * smoothstep(11.5, 3.0, far) * (1.0 - o.x);
		o.x = max(o.x, over(p.y - ends.y * 0.62 + 0.012 * sin(p.x * 26.0))); o.y = max(o.y, band(p.y - ends.y * 0.62 + 0.020 + 0.012 * sin(p.x * 26.0), 0.008)); o.z = 1.0;
	}
	return o;
}
void fragment() {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); float sky = smoothstep(-0.15, 0.65, dot(reflect(-VIEW, NORMAL), up)); float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);   // the world has no reflections, so gloss gets a horizon of its own, in whatever light there is
	vec3 c; float rough = 0.5; float metal = 0.0; float coat = 0.0; float glow = 0.0; float ao = COLOR.r; vec3 w = texture(worn, vec2(lp.x * 4.0 + 0.5, lp.z * 2.0)).rgb; float snow = 0.0;
	if (part == DECK || part == WALL) {
		vec3 g = print(lp.xz, rim.x, rim.y, cut); vec2 t = lp.xz * vec2(110.0, 95.0); float near = 1.0 - smoothstep(0.15, 0.6, max(fwidth(t.x), fwidth(t.y)));
		float twill = mod(floor(t.x) + floor(t.y), 4.0) < 2.0 ? abs(fract(t.x) - 0.5) : abs(fract(t.y) - 0.5);        // a carbon weave, only there when you are close
		vec3 mid = mix(deck * (1.0 + (0.9 - 2.8 * twill) * mix(0.45, 0.06, smoothstep(0.05, 0.4, deck.g)) * near * float(part == DECK)), mix(deck, vec3(0.42, 0.25, 0.12), 0.70) * (0.55 + 0.9 * w.b) * (1.0 + 0.16 * sin(lp.x * 210.0 + 5.0 * sin(lp.z * 3.1) + 2.0 * sin(lp.z * 9.7))), wood);
		c = mix(mid, tint * mix(1.0, g.z, float(part == DECK)), g.x); c = mix(c, line, g.y); glow = max(g.x, g.y);
		float hair = band(abs(rim.x) - 0.53, 0.0035 / max(rim.y, 0.03)) * (1.0 - glow) * float(part == DECK && graphic == CUTS && board < 0.5); c = mix(c, line, hair * 0.55);
		float guard = (over(lp.z - ends.y + 0.022) + over(ends.x + 0.028 - lp.z)) * (1.0 - board); c = mix(c, vec3(0.055), guard * float(part == DECK)); glow *= 1.0 - guard;      // tip and tail guards
		rough = mix(0.30, 0.42, w.r); coat = part == DECK ? 0.5 : 0.0; c = mix(c, vec3(0.62), w.r * 0.22); rough = part == DECK ? rough : 0.45;
		float foot = board > 0.5 ? max(0.0, length(vec2(lp.x * 0.62, abs(lp.z) - 0.30)) - 0.075) : length(vec2(max(0.0, abs(lp.x) - 0.045), max(0.0, abs(lp.z - 0.03) - 0.44))); if (part == DECK) ao = mix(0.42, 1.0, smoothstep(0.0, 0.05, foot));
		snow = smoothstep(0.55, 1.05, w.g + 0.22 * smoothstep(0.07, 0.0, foot) + 0.12 * smoothstep(0.7, 1.0, abs(rim.x))) * dust * smoothstep(0.7, 0.95, ln.y);
	} else if (part == STEEL) { c = vec3(0.66, 0.68, 0.71) * (0.85 + 0.3 * w.b); rough = 0.26 + 0.2 * w.b; metal = 0.35; c *= mix(0.40, 1.35, sky); }
	else if (part == BASE) {
		vec3 g = print(lp.xz * vec2(-1.0, 1.0), -rim.x, rim.y, cut + vec2(0.20, -0.10)); c = mix(base, tint * mix(1.0, g.z, 0.8), g.x); c = mix(c, line, g.y); glow = max(g.x, g.y) * 0.9;
		c = c * (0.95 + 0.10 * w.b) + 0.010 * w.b; rough = 0.30 + 0.12 * w.b;                                             // stone ground, freshly waxed
	} else if (part == ACCENT) { c = tint; rough = 0.36; glow = 1.0; coat = 0.3; }
	else if (part == METAL) { c = vec3(0.60, 0.61, 0.63) * (0.8 + 0.4 * w.b); rough = 0.30 + 0.16 * w.b; metal = 0.35; c *= mix(0.30, 1.40, sky); }
	else if (part == RUBBER) { c = vec3(0.050, 0.053, 0.060); rough = 0.85; }
	else if (part == DARK) { c = vec3(0.040, 0.043, 0.050); rough = 0.46; }
	else { c = trim; rough = 0.40; coat = 0.2; }
	if (part >= DARK) snow = smoothstep(0.60, 1.0, w.g) * dust * smoothstep(0.80, 0.98, ln.y) * 0.6;
	c = mix(c, vec3(0.70, 0.80, 0.95) * sky, clamp(graze * (0.25 + coat) * (1.0 - metal), 0.0, 0.5));
	ALBEDO = mix(c, vec3(0.86, 0.90, 0.95), snow); ROUGHNESS = mix(rough, 0.95, snow); METALLIC = metal * (1.0 - snow); SPECULAR = 0.5; AO = ao; AO_LIGHT_AFFECT = 0.35;
	CLEARCOAT = coat * (1.0 - snow); CLEARCOAT_ROUGHNESS = 0.18; EMISSION = c * glow * (0.05 + fill * 1.7) * (1.0 - snow);      // more than the bean: they are thin, and often in its shadow
}
