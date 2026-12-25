shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A whole ski in one go: topsheet, steel edges, sidewalls, base and binding. scripts/ski.gd says which triangle is what (UV2.y) and what the looks mean.
// flex > 0 means weight in the middle, so tip and tail come up. The ski itself bends, the parts of the binding tilt as a whole around their own z (UV2.x).
uniform float flex = 0.0; uniform float fill = 0.14;             // fill: light of its own, so that you can always see where they point. The same as the bean's
uniform vec3 tint : source_color; uniform vec3 deck : source_color; uniform vec3 line : source_color; uniform vec3 base : source_color; uniform vec3 trim : source_color;
uniform vec2 cut; uniform float slant; uniform float echo; uniform float wood; uniform float dust;
uniform sampler2D worn : repeat_enable, filter_linear_mipmap_anisotropic;
const int DECK = 0; const int STEEL = 1; const int WALL = 2; const int BASE = 3; const int DARK = 4; const int ACCENT = 5; const int METAL = 6; const int RUBBER = 7;
varying flat int part; varying vec3 lp; varying vec3 ln; varying vec2 rim;
void vertex() {
	part = int(UV2.y + 0.5); lp = VERTEX; ln = NORMAL; rim = UV; float a = flex / 1.44; float s = 2.0 * a * UV2.x;
	VERTEX.y += a * UV2.x * (2.0 * lp.z - UV2.x); VERTEX.z -= s * lp.y; NORMAL = normalize(vec3(ln.x, ln.y + s * ln.z, ln.z - s * ln.y));
}
float over(float d) { return clamp(d / max(fwidth(d), 1e-5) + 0.5, 0.0, 1.0); }                       // 1 where d > 0, sharp at any distance
float band(float d, float w) { float f = max(fwidth(d), 1e-5); return clamp((w * 0.5 - abs(d)) / f + 0.5, 0.0, 1.0) * min(1.0, w / f); }
// colour at both ends, cut off on a slant, with thin lines running after the cut. x: how much end colour, y: how much line
vec2 paint(vec2 p, vec2 c, float lean) {
	float a = c.x - p.y + lean * p.x; float b = p.y + lean * p.x - c.y; float d = max(a, b); vec2 o = vec2(over(d), band(d + 0.020, 0.013));
	for (float i = 1.0; i <= echo; i++) o.x = max(o.x, band(d + 0.030 + i * 0.022, 0.0085 / (0.6 + 0.5 * i)));
	return o;
}
void fragment() {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); float sky = smoothstep(-0.15, 0.65, dot(reflect(-VIEW, NORMAL), up)); float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);   // the world has no reflections, so gloss gets a horizon of its own, in whatever light there is
	vec3 c; float rough = 0.5; float metal = 0.0; float coat = 0.0; float glow = 0.0; float ao = COLOR.r; vec3 w = texture(worn, vec2(lp.x * 4.0 + 0.5, lp.z * 2.0)).rgb; float snow = 0.0;
	if (part == DECK || part == WALL) {
		vec2 g = paint(lp.xz, cut, slant); vec2 t = lp.xz * vec2(110.0, 95.0); float near = 1.0 - smoothstep(0.15, 0.6, max(fwidth(t.x), fwidth(t.y)));
		float twill = mod(floor(t.x) + floor(t.y), 4.0) < 2.0 ? abs(fract(t.x) - 0.5) : abs(fract(t.y) - 0.5);        // a carbon weave, only there when you are close
		vec3 mid = mix(deck * (1.0 + (0.9 - 2.8 * twill) * 0.45 * near * float(part == DECK)), mix(deck, vec3(0.42, 0.25, 0.12), 0.55) * (0.55 + 0.9 * w.b), wood);
		float facet = over(rim.x * 0.5 + (lp.z < 0.0 ? (lp.z + 1.05) * 1.5 : (lp.z - 0.86) * -1.8));                    // the end colour is folded once along its length
		vec3 end = tint * mix(1.0, 0.62, facet * float(part == DECK));
		c = mix(mid, end, g.x); c = mix(c, line, g.y); glow = max(g.x, g.y);
		float hair = band(abs(rim.x) - 0.53, 0.0035 / max(rim.y, 0.03)) * (1.0 - glow) * float(part == DECK); c = mix(c, line, hair * 0.55);
		float guard = over(lp.z - 1.028) + over(-1.272 - lp.z); c = mix(c, vec3(0.055), guard * float(part == DECK)); glow *= 1.0 - guard;      // tip and tail guards
		rough = mix(0.30, 0.42, w.r); coat = part == DECK ? 0.5 : 0.0; c = mix(c, vec3(0.62), w.r * 0.22); rough = part == DECK ? rough : 0.45;
		vec2 foot = vec2(max(0.0, abs(lp.x) - 0.045), max(0.0, abs(lp.z - 0.03) - 0.44)); if (part == DECK) ao = mix(0.42, 1.0, smoothstep(0.0, 0.05, length(foot)));
		snow = smoothstep(0.55, 1.05, w.g + 0.22 * smoothstep(0.07, 0.0, length(foot)) + 0.12 * smoothstep(0.7, 1.0, abs(rim.x))) * dust * smoothstep(0.7, 0.95, ln.y);
	} else if (part == STEEL) { c = vec3(0.66, 0.68, 0.71) * (0.85 + 0.3 * w.b); rough = 0.26 + 0.2 * w.b; metal = 0.35; c *= mix(0.40, 1.35, sky); }
	else if (part == BASE) {
		vec2 g = paint(lp.xz * vec2(-1.0, 1.0), cut + vec2(0.20, -0.10), slant); float facet = over((lp.z < 0.0 ? (lp.z + 0.82) * 1.3 : (lp.z - 0.80) * -1.6) - rim.x * 0.5);
		c = mix(base, tint * mix(1.0, 0.72, facet), g.x); c = mix(c, line, g.y); glow = max(g.x, g.y) * 0.9;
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
