shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
// one burst of thrown snow. The whole flight is worked out here: gravity, drag against the wind, never through the slope.
// instance: [0] the throw  [1] what it keeps of our speed  [2] birth, size, seed  [3] where from.  custom: grains 1 .. powder 0, drag, life, strength
uniform sampler2D puff : filter_linear_mipmap; uniform float now = 0.0; uniform vec3 wind = vec3(0.0); uniform vec3 sun = vec3(0.0, 1.0, 0.0); uniform float sunlit = 1.0;
uniform vec3 lit : source_color = vec3(1.0); uniform vec3 shade : source_color = vec3(0.6, 0.72, 0.9);
varying vec2 at; varying flat vec4 q; varying float age; varying float through; varying float near;
void vertex() {
	vec3 o = MODEL_MATRIX[0].xyz; vec3 a = MODEL_MATRIX[1].xyz; vec3 b = MODEL_MATRIX[2].xyz; vec3 p = MODEL_MATRIX[3].xyz;
	q = INSTANCE_CUSTOM; float t = now - b.x; age = t / q.z; float k = q.y; float e = exp(-k * t); float run = (1.0 - e) / k; float hang = (t - run) / k;
	vec3 c = p + a * t; float ground = c.y; vec3 w = wind * (1.0 - q.x * 0.7); c += o * run + w * k * hang; c.y -= 15.0 * hang;
	float size = b.y * mix(mix(0.45, 2.3, sqrt(clamp(age, 0.0, 1.0))), mix(0.55, 1.5, clamp(age, 0.0, 1.0)), q.x);
	c.y = max(c.y, ground + size * 0.22); vec3 v = o * e + w * (1.0 - e); v.y -= 15.0 * run;
	vec3 vp = (VIEW_MATRIX * vec4(c, 1.0)).xyz; vec2 dir = (VIEW_MATRIX * vec4(v, 0.0)).xy; float sp = length(dir);
	vec2 ax = sp > 0.01 ? dir / sp : vec2(1.0, 0.0); float s0 = b.z * 6.2831; ax = normalize(mix(vec2(cos(s0), abs(sin(s0)) * 0.6), ax, clamp(sp * 0.18, 0.0, 1.0) * mix(0.6, 1.0, q.x)) + 1e-4);
	float st = 1.0 + min(sp * mix(0.03, 0.10, q.x), 1.6);      // fast snow smears along its path, slow snow is round
	vec2 r = VERTEX.xy * size * vec2(st, 1.0 / sqrt(st)); vp.xy += ax * r.x + vec2(-ax.y, ax.x) * r.y * (ax.x < 0.0 ? -1.0 : 1.0);
	near = smoothstep(1.0, 3.6, -vp.z);
	if (t < 0.0 || age >= 1.0) vp = vec3(0.0, 0.0, 10.0);
	float id = floor(b.z * 3.999); at = (UV + vec2(mod(id, 2.0), floor(id * 0.5))) * 0.5; through = pow(max(dot(normalize(c - CAMERA_POSITION_WORLD), sun), 0.0), 5.0);
	VERTEX = vp; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec3 s = texture(puff, at).rgb; float g = smoothstep(0.06 + age * 0.55, 0.30 + age * 0.55, s.r); float cut = mix(0.04, 0.80, age * age * 0.6 + age * 0.4);
	float d = smoothstep(cut, cut + mix(0.72, 0.60, q.x), s.g) * mix(0.92, 0.55, q.x);
	float a = max(d, g * mix(0.25, 1.0, q.x)) * q.w * near * smoothstep(1.0, 0.75, age); if (a < 0.004) discard;
	ALBEDO = mix(mix(shade, lit, clamp(s.b * 1.25 - 0.08, 0.0, 1.0)), lit * 1.12, g * q.x) * (1.0 + through * 1.3 * sunlit); ALPHA = min(a, 0.96);
}
