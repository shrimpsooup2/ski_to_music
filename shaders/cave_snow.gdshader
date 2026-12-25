shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
// Snow blowing in through a mouth or down a melt shaft. VERTEX: place in the box 0..1, UV corner, UV2 two random numbers. Streaks by how fast the camera passes it.
uniform vec3 box = vec3(6.0, 16.0, 6.0); uniform vec3 go = vec3(0.3, -2.0, 0.0); uniform vec3 tint = vec3(0.75, 0.88, 1.0); uniform float rush = 0.55; uniform float strength = 0.8;
varying float al;
void vertex() {
	vec3 k = vec3(sin(TIME * (0.7 + UV2.x) + UV2.y * 40.0), 0.0, cos(TIME * (0.6 + UV2.y) + UV2.x * 40.0)) * 0.35;
	vec3 u = fract(VERTEX + (go * (0.7 + 0.6 * UV2.y) * TIME + k) / box); vec3 p = (MODEL_MATRIX * vec4((u - vec3(0.5, 0.0, 0.5)) * box, 1.0)).xyz;
	vec3 a = (VIEW_MATRIX * vec4(p, 1.0)).xyz; float dist = max(0.1, length(a)); float px = dist * 2.0 / max(1.0, VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float r0 = 0.016 * (0.6 + 0.9 * UV2.x), r = max(r0, px * 0.6); vec3 st = mat3(VIEW_MATRIX) * vec3(0.0, 0.0, rush);
	vec3 s = normalize(cross(st, a) + vec3(0.0, 0.00001, 0.0)); vec3 e = normalize(cross(s, a)); if (dot(e, st) < 0.0) e = -e;
	vec3 at = a + st * (UV.y - 0.5) + s * r * (UV.x * 2.0 - 1.0) + e * r * (UV.y * 2.0 - 1.0);
	vec3 q = abs(u - 0.5) * 2.0; float len = length(cross(st, a / dist)); al = strength * (1.0 - smoothstep(0.7, 1.0, max(q.x, q.z))) * (1.0 - smoothstep(0.85, 1.0, q.y)) * sqrt(r * 2.0 / (r * 2.0 + len * 0.4)) * min(1.0, r0 * r0 / (r * r) * 2.0) * smoothstep(1.2, 5.0, -a.z);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
}
void fragment() { vec2 q = UV * 2.0 - 1.0; ALBEDO = tint; ALPHA = al * smoothstep(1.0, 0.1, dot(q, q)); }
