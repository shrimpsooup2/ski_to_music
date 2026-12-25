shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 focus = vec2(0.5); uniform float aspect = 1.777; uniform vec3 accent : source_color = vec3(0.2, 0.6, 1.0);
uniform float aberr = 0.0; uniform float blur = 0.0; uniform float shock_r = -1.0; uniform float shock_a = 0.0;
uniform int impact = 0;             // 1 = white on black, 2 = black on white: one frame each, straight from the key-animation playbook
uniform float seed = 0.0; uniform float vig = 0.18; uniform float dead = 0.0;
uniform vec2 sun = vec2(0.5); uniform float rays = 0.0; uniform float horizon = 0.5; uniform vec3 ray_c : source_color = vec3(1.0, 0.85, 0.6);
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float hash(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }
vec3 S(vec2 u) { return textureLod(screen, clamp(u, vec2(0.001), vec2(0.999)), 0.0).rgb; }
void fragment() {
	vec2 u = SCREEN_UV; vec2 d = (u - focus) * vec2(aspect, 1.0); float r = length(d);
	if (shock_a > 0.001) { float k = (r - shock_r) / 0.10; u -= normalize(d + 0.0001) / vec2(aspect, 1.0) * exp(-k * k * 3.0) * k * shock_a; }
	vec2 dir = u - focus; vec3 c; float j = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5);
	if (blur > 0.002 || aberr > 0.0005) {   // speed: streaks away from the skier. Split colours travel along the streak, red ahead and blue behind, like through a lens
		float ab = aberr * (0.4 + r); float len = blur * smoothstep(0.10, 0.65, r) + ab * 2.0; float split = smoothstep(0.0, 0.007, aberr); c = vec3(0.0);
		for (int i = 0; i < 8; i++) { float t = (float(i) + j) / 8.0; c += S(u + dir * (ab - t * len)) * mix(vec3(1.0), 2.0 * vec3(1.0 - t, 1.0 - abs(2.0 * t - 1.0), t), split); }
		c /= 8.0;
	} else c = S(u);
	if (rays > 0.01) {   // light shafts: march towards the sun, collect the bright sky
		vec2 st = (sun - u) / 14.0; vec2 q = u + st * j; float acc = 0.0;
		for (int i = 0; i < 14; i++) { acc += smoothstep(0.70, 1.0, lum(S(q))) * step(q.y, horizon + 0.02) * step(abs(q.x - 0.5), 0.5) * step(abs(q.y - 0.5), 0.5); q += st; }
		c += ray_c * acc / 14.0 * rays * smoothstep(1.1, 0.0, length((sun - u) * vec2(aspect, 1.0))) * (1.0 - c);
	}
	c = mix(vec3(lum(c)), c, 1.22); c = clamp(c, 0.0, 1.0); c = mix(c, c * c * (3.0 - 2.0 * c), 0.42);                 // grade: a little richer, a little deeper
	float g = lum(c);
	if (impact > 0) {
		vec2 px = SCREEN_PIXEL_SIZE * 2.6; float a = lum(S(u + vec2(px.x, 0.0))), b = lum(S(u - vec2(px.x, 0.0))), e = lum(S(u + vec2(0.0, px.y))), f = lum(S(u - vec2(0.0, px.y)));
		float soft = (g + a + b + e + f) / 5.0; float line = smoothstep(0.10, 0.17, length(vec2(a - b, e - f)));
		float an = atan(d.y, d.x) / TAU; float cell = floor(an * 150.0); float h = hash(cell); float w = abs(fract(an * 150.0) - 0.5) * 2.0;
		float ray = step(0.42, h) * step(w, clamp((r - (0.13 + 0.5 * hash(cell + 9.0))) * 2.4, 0.0, 0.95));         // tapered strokes from the point of contact
		vec3 raw = S(SCREEN_UV); float bean = smoothstep(0.22, 0.34, raw.r - raw.b) * step(raw.g, 0.55) * smoothstep(0.45, 0.25, r);
		float tone = step(0.50, soft); float hot = smoothstep(0.30, 0.0, r);
		if (impact == 1) { float v = max(max(line * 0.9, ray), hot * 0.0); c = mix(mix(vec3(0.0), accent * 0.16, tone), vec3(1.0), v); c = mix(c, vec3(1.0), bean); }
		else { float v = max(max(line, ray), (1.0 - tone) * 0.92); c = mix(vec3(1.0), vec3(0.0), v); c = mix(c, vec3(0.0), bean); }
	}
	c = mix(c, vec3(lum(c)) * vec3(0.80, 0.86, 0.96) * 0.72, dead);
	c *= 1.0 - vig * smoothstep(0.45, 1.20, length((SCREEN_UV - 0.5) * vec2(aspect, 1.0)));
	c += (j - 0.5) * 0.012;                                                     // a breath of film grain, hides banding in the sky
	COLOR = vec4(c, 1.0);
}
