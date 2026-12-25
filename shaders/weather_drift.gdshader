shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, skip_vertex_transform;
// Spindrift: thin sheets of snow racing low across the slope.
// VERTEX.x = -1..1 across the run, VERTEX.y = layer 0..1, VERTEX.z = row
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 row_a[48]; uniform vec4 row_b[48];   // a: middle x, height, z, half width   b: tilt, lip at the edge, strength
uniform vec4 lit : source_color = vec4(1.0); uniform vec4 shade : source_color = vec4(0.7, 0.8, 1.0, 1.0); uniform float push = 0.0; uniform float wind = 1.0; uniform int last = 47;   // last: the row furthest ahead
varying float al; varying vec3 w; varying float up;
void vertex() {
	int i = int(VERTEX.z + 0.5); vec4 a = row_a[i], b = row_b[i]; float u = VERTEX.x * a.w; float e = clamp((abs(VERTEX.x) - 0.72) / 0.28, 0.0, 1.0); up = VERTEX.y;
	w = vec3(a.x + u, a.y + b.x * u + e * e * b.y + mix(0.10, 0.42, up), a.z); float d = distance(w, CAMERA_POSITION_WORLD);
	int first = (last + 1) % 48; al = (i == last || i == first) ? 0.0 : b.z * (1.0 - smoothstep(0.80, 1.0, abs(VERTEX.x))) * smoothstep(3.0, 9.0, d) * (1.0 - smoothstep(75.0, 112.0, d));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 q = vec2(w.x * 0.95 + w.z * 0.30, w.z * 0.95 - w.x * 0.30); q.x -= push * mix(1.0, 1.35, up);          // along the wind, across the wind
	q.y += (texture(noise, q * 0.013).r - 0.5) * 5.0;
	float gust = texture(noise, vec2(q.x * 0.009, q.y * 0.016) + up * 0.37).r; float veil = texture(noise, vec2(q.x * 0.022, q.y * 0.11) + up * 0.61).g; float fine = texture(noise, vec2(q.x * 0.05, q.y * 0.42)).g;
	float s = smoothstep(0.44, 0.74, gust * 0.55 + veil * 0.45) * (0.45 + 0.75 * fine);
	ALBEDO = mix(shade.rgb, lit.rgb, 0.60); ALPHA = clamp(al * s * wind * mix(0.80, 0.46, up), 0.0, 0.8);
}
