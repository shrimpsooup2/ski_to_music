shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Photographed skies for clear weather; night, blue hour and storm are painted on top. World feeds the first block of numbers, Weather the second.
uniform sampler2D sky_a : source_color, filter_linear, repeat_enable;
uniform sampler2D sky_b : source_color, filter_linear, repeat_enable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D puff : repeat_enable, filter_linear_mipmap;   // the sea of cloud's map: rg slope, b hollow..crest. Seen from below it is a storm
uniform float rot_a = 0.0; uniform float rot_b = 0.0; uniform float mixing = 0.0;
uniform float gain = 1.0; uniform float dark = 1.0; uniform float cover = 0.0; uniform float flash = 0.0; uniform float night = 0.0; uniform vec3 horizon : source_color = vec3(0.8);
uniform float blue = 0.0; uniform float aurora = 0.0; uniform float stars = 0.0; uniform float burn = 0.0;   // twilight gradient, northern lights, stars, how hard a low sun burns in the sky
uniform vec3 sun_dir = vec3(0.5, 0.4, -0.7); uniform vec3 sun_c : source_color = vec3(1.0, 0.8, 0.6); uniform vec2 drift = vec2(0.0);   // drift: how far the wind has pushed the storm
uniform vec4 bolt = vec4(0.0);   // x direction, y seed, z brightness of the fork, w top of the fork
global uniform float beat_pulse; global uniform float groove;
varying vec3 dir;
void vertex() { dir = VERTEX; }
vec3 pano(sampler2D t, vec3 d, float rot) {
	return textureLod(t, vec2(atan(d.x, -d.z) / TAU + 0.5 + rot, clamp(acos(clamp(d.y, -1.0, 1.0)) / PI * 2048.0 / 1088.0, 0.002, 0.995)), 0.0).rgb;
}
float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float N(vec2 p) { return textureLod(noise, p, 0.0).r; }
// thickness of the storm cloud (x) and which way its underside leans (yz)
vec3 deck(vec2 p, float lod) {
	p += (textureLod(noise, p * 0.011 + drift * 0.3, 3.0).rg - 0.5) * 1.6; const mat2 R = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82));
	vec3 a = textureLod(puff, p * vec2(0.046, 0.058) + drift, lod + 1.5).rgb, b = textureLod(puff, R * p * 0.150 + drift * 2.1, lod + 1.2).rgb; float big = textureLod(noise, p * 0.030 + drift * 0.6, 0.0).r;
	return vec3(big * 0.55 + a.b * 0.33 + b.b * 0.12, (a.rg * 2.0 - 1.0) + ((b.rg * 2.0 - 1.0) * R) * 0.45);
}
float fork(vec2 q, float seed, float top) {   // q: angle from the strike, height. A jagged trunk with a few limbs
	float g = 0.0; float w = 1.0 / max(0.0015, 0.75 * fwidth(q.y));      // never thinner than a pixel
	for (int i = 0; i < 4; i++) {
		float k = float(i); float y0 = i == 0 ? top : top * (0.86 - 0.21 * k); float side = fract(seed * 7.3 + k * 0.618) > 0.5 ? 1.0 : -1.0; float t = y0 - q.y;
		float trunk = (N(vec2(y0 * 1.3, seed)) - 0.5) * 0.16 + (N(vec2(y0 * 6.0, seed + 0.3)) - 0.5) * 0.040;
		float x = (N(vec2(q.y * 1.3, seed)) - 0.5) * 0.16 + (N(vec2(q.y * 6.0, seed + 0.3)) - 0.5) * 0.040;
		if (i > 0) x = trunk + side * t * (0.45 + 0.30 * fract(seed * 3.1 + k * 0.37)) + (N(vec2(q.y * 6.0 + k * 0.31, seed + 0.6)) - N(vec2(y0 * 6.0 + k * 0.31, seed + 0.6))) * 0.06;
		float len = i == 0 ? 1.0 : smoothstep(0.17, 0.03, t); float d = abs(q.x - x);
		g += step(0.0, t) * len * (exp(-d * w) * 2.6 + exp(-d * 70.0) * 0.30) * (i == 0 ? 1.0 : 0.5);
	}
	return g;
}
void fragment() {
	vec3 d = normalize(dir); vec3 S = normalize(vec3(sun_dir.x, sun_dir.y * 0.45 + 0.02, sun_dir.z)); float sd = max(dot(d, S), 0.0); float up = max(d.y, 0.0);
	float dj = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5);
	vec3 c = mix(pano(sky_a, d, rot_a), pano(sky_b, d, rot_b), mixing);
	float l = dot(c, vec3(0.3, 0.59, 0.11)); c = max(vec3(0.0), mix(vec3(l), c, mix(1.42, 0.55, smoothstep(0.45, 0.95, l)))) * gain;          // richer colour, but let the brightest part go white
	if (blue > 0.001) {   // before sunrise: deep blue overhead, a warm seam where the sun will come up
		vec2 az = normalize(d.xz + vec2(0.0, 0.0001)); float to = dot(az, normalize(S.xz + vec2(0.0001))) * 0.5 + 0.5;
		vec3 t = mix(vec3(0.115, 0.205, 0.385), vec3(0.014, 0.036, 0.118), smoothstep(0.0, 0.62, pow(up, 0.72)));
		t += vec3(0.46, 0.215, 0.115) * exp(-up * 13.0) * pow(to, 7.0) * 0.95 + vec3(0.17, 0.12, 0.15) * exp(-up * 6.0) * to * to * 0.55;
		c = mix(c, t, blue);
	}
	c *= mix(vec3(1.0), horizon / max(max(horizon.r, horizon.g), max(horizon.b, 0.02)) * 1.05, burn * 0.85);      // red air turns the whole sky
	c += sun_c * burn * (pow(sd, 6.0) * 0.16 + pow(sd, 40.0) * 0.42 + pow(sd, 420.0) * 0.9);
	if (night > 0.001) {
		vec3 nc = mix(vec3(0.055, 0.105, 0.21), vec3(0.010, 0.022, 0.065), smoothstep(-0.05, 0.6, d.y));
		if (aurora > 0.01) {   // a few curtains, brightening with the kick
			float u2 = max(d.y, 0.02); vec3 au = vec3(0.0);
			for (int i = 0; i < 26; i++) {
				float q2 = (float(i) + dj) * 14.0 / 26.0; float h = 0.55 + q2 * 0.05; vec2 p = d.xz / u2 * h * 0.055;
				float w = textureLod(noise, p + vec2(TIME * 0.0035, 0.0), 0.0).r;
				float cur = pow(max(0.0, 1.0 - abs(w - 0.5) * 12.0), 2.0) * textureLod(noise, p * 5.0 + TIME * 0.01, 0.0).g;
				au += cur * mix(vec3(0.05, 0.95, 0.55), vec3(0.55, 0.12, 0.95), q2 / 13.0) * exp(-q2 * 0.12) * 0.54;
			}
			nc += au * 0.95 * aurora * smoothstep(0.02, 0.16, d.y) * (0.70 + beat_pulse * 0.35 + groove * 0.2);
		}
		float moon = dot(d, normalize(vec3(0.52, 0.50, -0.72)));
		nc += vec3(0.85, 0.92, 1.0) * (smoothstep(0.99965, 0.9998, moon) * 1.5 + pow(max(moon, 0.0), 220.0) * 0.22);
		c = mix(c, nc, night * (1.0 - blue));
	}
	if (stars > 0.001) {
		vec3 q = floor(d * 170.0); float r = h31(q); vec3 f = fract(d * 170.0) - 0.5;
		c += step(0.9965, r) * smoothstep(0.45, 0.0, length(f)) * mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.9, 0.7), h31(q + 7.0)) * (0.6 + 0.4 * sin(TIME * 3.0 + r * 900.0)) * 1.6 * stars * smoothstep(0.08, 0.35, d.y);
	}
	if (cover > 0.001) {   // the storm: a deck of cloud overhead, coming down to the ridges as it closes
		vec2 p = d.xz / (up + 0.13) * 2.6; vec3 k = deck(p, clamp(log2(0.45 / (up + 0.13)), 0.0, 4.0)); float t = k.x; vec2 L = normalize(S.xz + vec2(0.0001));
		float edge = mix(0.42, -0.10, smoothstep(0.15, 0.95, cover)); float lump = (N(vec2(atan(d.x, -d.z) * 0.42 + drift.x * 2.0, up * 0.9 + 0.3)) - 0.5) * 0.26 + (t - 0.5) * 0.34;
		float m = smoothstep(edge - 0.01, edge + 0.09, up + lump * mix(1.0, 0.3, smoothstep(0.7, 1.0, cover))) * smoothstep(0.0, 0.30, cover);
		float thick = smoothstep(0.28, 0.72, t); float relief = clamp(dot(k.yz, L) * 1.5, -1.0, 1.0);
		vec3 body = horizon * mix(1.08, 0.40, smoothstep(0.02, 0.62, up)) * mix(1.14, 0.62, thick) * (1.0 + relief * 0.34);
		float under = exp(-max(0.0, up - 0.02) * 4.2) * (pow(sd, 3.0) * 0.9 + pow(sd, 16.0) * 1.2); body += sun_c * burn * under * (0.30 + 0.90 * smoothstep(-0.35, 0.65, relief)) * mix(1.0, 0.45, thick);   // a low sun lights the bellies
		float rim = m * (1.0 - m) * 4.0; body += sun_c * burn * rim * pow(sd, 5.0) * 0.9;
		float az = abs(atan(d.x, -d.z) - bolt.x); float glow = exp(-az * az * 3.2) * exp(-abs(up - 0.22) * 2.6); body += vec3(0.62, 0.72, 1.0) * flash * (0.05 + glow * 0.95) * mix(1.25, 0.35, thick) * (1.0 + relief * 0.7);                      // lightning inside the cloud
		c = mix(c, body, m);
		if (bolt.z > 0.003 && az < 0.5 && d.y > -0.02) c += vec3(0.80, 0.86, 1.0) * fork(vec2(atan(d.x, -d.z) - bolt.x, up), bolt.y, bolt.w) * bolt.z * smoothstep(bolt.w + 0.01, bolt.w - 0.09, up);
	}
	c = mix(c * dark, horizon + sun_c * burn * pow(sd, 10.0) * 0.30 * dark, smoothstep(0.10, -0.03, d.y) * 0.85);
	ALBEDO = max(c + (dj - 0.5) / 420.0, vec3(0.0));
}
