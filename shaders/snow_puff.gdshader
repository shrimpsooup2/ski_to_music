shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
// one scrap of thrown snow, hundreds make a sheet. The whole flight is worked out here: gravity, drag against the wind, never through the slope.
// instance: [0] the throw  [1] what it keeps of our speed  [2] birth, size, seed  [3] where from.  custom: 1 streak of the sheet .. 0 mist, drag, life, strength
uniform sampler2D puff : filter_linear_mipmap; uniform float now = 0.0; uniform vec3 wind = vec3(0.0); uniform vec3 sun = vec3(0.0, 1.0, 0.0); uniform float sunlit = 1.0;
uniform vec3 lit : source_color = vec3(1.0); uniform vec3 shade : source_color = vec3(0.6, 0.72, 0.9); uniform vec3 rider = vec3(0.0, -9999.0, 0.0);
varying vec2 at; varying flat vec4 q; varying float age; varying float through; varying float near; varying float high; varying flat vec3 mid; varying flat vec2 up; varying flat float since;
void vertex() {
	vec3 o = MODEL_MATRIX[0].xyz; vec3 a = MODEL_MATRIX[1].xyz; vec3 b = MODEL_MATRIX[2].xyz; vec3 p = MODEL_MATRIX[3].xyz;
	q = INSTANCE_CUSTOM; float t = now - b.x; age = t / q.z; float k = q.y; float e = exp(-k * t); float run = (1.0 - e) / k; float hang = (t - run) / k;
	vec3 c = p + a * t; float ground = c.y; vec3 w = wind * (1.0 - q.x * 0.6); float g = mix(7.0, 14.0, q.x); c += o * run + w * k * hang; c.y -= g * hang;
	float young = clamp(age, 0.0, 1.0); float size = b.y * mix(mix(0.35, 1.9, sqrt(young)), mix(0.40, 1.9, sqrt(young)), q.x);
	c.y = max(c.y, ground + size * 0.10); high = clamp((c.y - ground) * 0.75, 0.0, 1.0);
	vec3 v = o * e + w * (1.0 - e) - a * 0.13; v.y -= g * run;      // as seen by someone skiing along: thrown snow also falls behind
	vec3 vp = (VIEW_MATRIX * vec4(c, 1.0)).xyz; vec2 dir = (VIEW_MATRIX * vec4(v, 0.0)).xy; float sp = length(dir); vec2 ax = sp > 0.01 ? dir / sp : vec2(1.0, 0.0);
	float s0 = b.z * 6.2831; if (q.x < 0.5) ax = vec2(cos(s0), sin(s0));
	float st = 1.0 + min(sp * 0.18, 1.5) * q.x;      // fast snow smears along its path, mist is round
	vec2 r = VERTEX.xy * size * vec2(st, 1.0 / sqrt(st)); vp.xy += ax * r.x + vec2(-ax.y, ax.x) * r.y;
	near = smoothstep(1.0, 3.4, -vp.z); mid = (VIEW_MATRIX * vec4(rider, 1.0)).xyz; up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xy; since = t;
	if (t < 0.0 || age >= 1.0) vp = vec3(0.0, 0.0, 10.0);
	float id = floor(b.z * 3.999); at = (UV + vec2(id, q.x > 0.5 ? 0.0 : 1.0)) * vec2(0.25, 0.5); through = pow(max(dot(normalize(c - CAMERA_POSITION_WORLD), sun), 0.0), 5.0);
	VERTEX = vp; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec3 s = texture(puff, at).rgb;
	float thin = age * age; float d = smoothstep(thin * 0.10, 0.62 + thin * 0.50, s.g);      // the sheet tears open as it flies
	float g = smoothstep(0.15, 0.5, s.r) * smoothstep(0.02, 0.2, s.g) * q.x;
	// what flies between the camera and the skier thins out at once, so they stay in sight
	vec2 off = (VERTEX.xy / -VERTEX.z - mid.xy / -mid.z) * -mid.z; float clear = smoothstep(0.85, 1.7, length(vec2(dot(off, vec2(up.y, -up.x)) / 0.36, dot(off, up) / 0.62)));
	clear = mix(1.0, mix(0.015, 1.0, clear), smoothstep(0.0, 0.08, since) * smoothstep(-0.9, -0.3, VERTEX.z - mid.z));
	float a = max(d, g * 0.9) * q.w * near * clear * smoothstep(1.0, 0.55, age) * smoothstep(0.0, 0.03, age); if (a < 0.004) discard;
	float l = smoothstep(0.15, 0.95, s.b * 0.85 + high * 0.34);
	ALBEDO = mix(mix(shade, lit, l), lit * 1.10, g * 0.6) * (1.0 + through * 0.22 * sunlit); ALPHA = min(a, 0.96);
}
