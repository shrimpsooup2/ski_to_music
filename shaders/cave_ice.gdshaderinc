// Glacier ice, shared by the cave shell, the pillars and the crevasse walls. Nothing here is really transparent: light that has come through
// `m` metres of ice from the sky outside is worked out from a painted thickness, and the eye believes the rest.
// ice eats red first, then green: turquoise when thin, deep blue, then black. hue 0 = old clear ice, sapphire   1 = younger ice, sea green
vec3 through(float m, float hue) { return vec3(0.84, 0.96, 1.0) * exp(-m * mix(vec3(0.58, 0.165, 0.098), vec3(0.50, 0.118, 0.128), hue)); }
const float CUP = 20.0;                                                                              // metres per tile of scallop.jpg, about 2.2 m per cup
vec2 cup_slope(vec4 t) { return (t.xy * 2.0 - 1.0) * (9.0 / 0.24) / CUP; }                           // dh/dx for a cup one metre deep
// darkness in the ice: beds of volcanic ash (x) and white fracture planes (y). q: height in the ice, l: metres along it
vec2 beds(sampler2D noise, float q, float l) {
	float wob = texture(noise, vec2(l * 0.006, q * 0.012)).r * 5.0;
	float a = texture(noise, vec2((q + wob) * 0.026, l * 0.0011)).g, b = texture(noise, vec2((q + wob) * 0.11, l * 0.0035 + 0.3)).b;
	return vec2(smoothstep(0.60, 0.70, a + (b - 0.5) * 0.30) * 0.85 + smoothstep(0.68, 0.80, b) * 0.40, smoothstep(0.70, 0.86, texture(noise, vec2((q * 0.55 + l * 0.35) * 0.09, l * 0.004)).b));
}
// The two renderers draw dark tones very differently (AgX lifts shadows a lot more on the desktop one). Everything here is tuned in the
// web renderer; this bends it so that the desktop picture has the same depth, and keeps large bright areas from drowning in glow.
vec3 depth(vec3 e, bool web) {
	if (web) return e;
	float l = max(dot(e, vec3(0.2, 0.5, 0.3)), 0.0001); vec3 d = 0.90 * mix(pow(max(e, vec3(0.0)), vec3(1.95)), e * pow(l, 0.95), 0.30); vec3 o = max(d - 0.55, vec3(0.0)); return min(d, vec3(0.55)) + o / (1.0 + o * 1.6);
}
