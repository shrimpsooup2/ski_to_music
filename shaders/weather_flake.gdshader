shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_mix;
// Airborne snow and ice crystals. One mesh of loose quads, wrapped in a box that travels with the camera: every flake hangs in the world and streaks by the speed it passes us.
// VERTEX = place in the box 0..1, UV = corner, UV2 = two random numbers
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 box = vec3(80.0, 44.0, 110.0); uniform vec3 shift = vec3(0.0); uniform vec3 rush = vec3(0.0, 0.0, 45.0);   // rush: how the air moves past the camera, m/s
uniform float amount = 1.0; uniform float shutter = 0.016; uniform float size = 0.019; uniform float strength = 0.9; uniform float glint = 0.0; uniform float focus = 0.7;
uniform vec4 lit : source_color = vec4(1.0); uniform vec4 shade : source_color = vec4(0.7, 0.8, 1.0, 1.0); uniform vec3 sun_dir = vec3(0.0, 0.5, -0.8);
varying float al; varying vec3 col;
void vertex() {
	vec3 p = mod(VERTEX * box + shift, box) - box * 0.5; vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 a = (VIEW_MATRIX * vec4(w, 1.0)).xyz; vec3 t = mat3(VIEW_MATRIX) * (rush * shutter * (0.7 + 0.6 * UV2.y)); vec3 b = a + t;
	float dist = max(0.1, length(a)); float px = dist * 2.0 / max(1.0, VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));   // size of one pixel out there
	float r0 = size * (0.55 + 0.9 * UV2.x); float r1 = max(r0, px * 0.62);
	vec3 side = cross(t, a); side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0); vec3 e = normalize(cross(side, a) + vec3(0.0, 0.00001, 0.0)); if (dot(e, t) < 0.0) e = -e;
	vec3 v = mix(a, b, UV.y) + side * r1 * (UV.x * 2.0 - 1.0) + e * r1 * (UV.y * 2.0 - 1.0);
	// thick and thin: the snow comes in curtains
	float curtain = textureLod(noise, (w.xz - vec2(TIME * 9.0, 0.0)) * vec2(0.0075, 0.0045) + w.y * 0.004, 1.0).r; float keep = step(UV2.x * 0.999, amount * mix(clamp(0.35 + (curtain - 0.36) * 3.2, 0.12, 1.35), 1.0, glint));
	vec3 q = abs(p) / (box * 0.5); float edge = (1.0 - smoothstep(0.72, 1.0, q.x)) * (1.0 - smoothstep(0.72, 1.0, q.y)) * (1.0 - smoothstep(0.72, 1.0, q.z));
	float len = length(cross(t, a / dist)); float smear = r1 * 2.0 / (r1 * 2.0 + len * 0.42); float area = min(1.0, (r0 * r0) / (r1 * r1) * 1.6);   // a long streak is a faint streak
	vec2 s = a.xy / max(0.3, -a.z) * vec2(abs(PROJECTION_MATRIX[1][1])); float mid = mix(1.0, smoothstep(0.10, 0.75, length(s * vec2(0.8, 1.0))), focus * (1.0 - smoothstep(25.0, 60.0, dist)));          // the line ahead stays readable
	al = strength * keep * edge * sqrt(smear) * sqrt(area) * mid * smoothstep(1.2, 5.0, -a.z) * step(0.3, -b.z);
	float to = max(0.0, dot(normalize(w - CAMERA_POSITION_WORLD), normalize(sun_dir + vec3(0.0, 0.0001, 0.0))));
	col = mix(shade.rgb, lit.rgb, 0.45 + 0.55 * pow(to, 3.0));
	if (glint > 0.5) {   // ice crystals: dark until a face catches the sun
		float f = pow(max(0.0, sin(TIME * (3.0 + 5.0 * UV2.y) + UV2.x * 90.0)), 14.0); al *= f * (0.10 + 1.9 * pow(to, 5.0)) * 2.2; col = lit.rgb * 1.35;
	}
	al = clamp(al, 0.0, 1.0); if (al < 0.004) v = vec3(0.0, 0.0, 10.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float d = q.x * q.x + q.y * q.y * q.y * q.y; ALBEDO = col; ALPHA = al * smoothstep(1.0, 0.15, d);
}
