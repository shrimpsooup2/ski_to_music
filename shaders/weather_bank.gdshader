shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, skip_vertex_transform;
// Mist lying between the trees, and curtains of driven snow further off. Upright sheets standing in the world; they thin out before we reach them.
// VERTEX.xy = corner -0.5..0.5, VERTEX.z = which sheet
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 spot[14]; uniform vec4 form[14];   // spot: where, w = strength.  form: width, height, 0 mist .. 1 driven snow, seed
uniform vec4 lit : source_color = vec4(1.0); uniform vec4 shade : source_color = vec4(0.7, 0.8, 1.0, 1.0); uniform float push = 0.0; uniform vec3 sun_dir = vec3(0.0, 0.5, -0.8);
varying float al; varying vec2 uv; varying vec4 f; varying float to;
void vertex() {
	int i = int(VERTEX.z + 0.5); vec4 s = spot[i]; f = form[i]; vec3 c = CAMERA_POSITION_WORLD; vec2 d = c.xz - s.xz; float l = max(0.5, length(d)); d /= l;
	vec3 w = s.xyz + vec3(d.y, 0.0, -d.x) * VERTEX.x * f.x + vec3(0.0, (VERTEX.y + 0.5) * f.y, 0.0);
	uv = VERTEX.xy + 0.5; al = s.w * smoothstep(mix(8.0, 14.0, f.z), mix(24.0, 40.0, f.z), l) * (1.0 - smoothstep(110.0, 150.0, l));
	to = pow(max(0.0, dot(normalize(w - c), normalize(sun_dir + vec3(0.0, 0.0001, 0.0)))), 4.0);
	if (al < 0.004) w = c + vec3(0.0, 9000.0, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 m = uv * f.xy; vec2 q = mix(m * vec2(0.012, 0.050), vec2(m.x + m.y * 0.9, m.y - m.x * 0.12) * vec2(0.010, 0.034), f.z) + f.w; float go = push * mix(0.0022, 0.020, f.z);
	float n = texture(noise, q - vec2(go, 0.0)).r * 0.62 + texture(noise, q * 2.7 - vec2(go * 2.2, go * 0.3)).g * 0.38;
	float x = uv.x * 2.0 - 1.0; float env = 1.0 - x * x; float y = mix(smoothstep(0.0, 0.30, uv.y) * smoothstep(1.0, 0.30, uv.y), smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.45, uv.y), f.z);
	ALBEDO = mix(shade.rgb, lit.rgb, clamp(0.30 + 0.25 * uv.y + to * 0.6, 0.0, 1.0)); ALPHA = clamp(al * env * y * smoothstep(0.30, 0.62, n + (env * y - 0.6) * 0.20), 0.0, 0.85);
}
