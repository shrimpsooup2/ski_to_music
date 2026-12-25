shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float outside_snow = 0.0; uniform float base = 1.0;
global uniform float beat_pulse;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 n = normalize(wn); 
	vec4 a = texture(noise, wp.zx * 0.05 + wp.y * 0.03); vec4 b = texture(noise, wp.zy * 0.17 + wp.x * 0.1);
	vec2 sn = texture(snow_n, wp.zx * 0.13 + wp.y * 0.08).xy * 2.0 - 1.0;
	vec3 nn = normalize(n + vec3(sn.x, sn.y * 0.4, sn.y) * 0.8);
	float vein = pow(1.0 - abs(a.g * 2.0 - 1.0), 6.0);
	vec3 vn = (VIEW_MATRIX * vec4(nn, 0.0)).xyz; if (!FRONT_FACING) vn = -vn;
	float f = pow(1.0 - clamp(dot(normalize(VIEW), vn), 0.0, 1.0), 2.5);
	ALBEDO = mix(0.3, 1.0, base) * mix(vec3(0.05, 0.24, 0.40), vec3(0.45, 0.76, 0.90), b.g * 0.6 + vein * 0.4);
	EMISSION = vec3(0.025, 0.18, 0.30) * (0.5 * base + vein * (0.9 + beat_pulse * 3.0)) + vec3(0.12, 0.38, 0.5) * f * 0.45 * base;
	ROUGHNESS = 0.14; SPECULAR = 0.6;
	if (!FRONT_FACING && outside_snow > 0.5) { ALBEDO = vec3(0.9, 0.935, 0.98); EMISSION = vec3(0.0); ROUGHNESS = 0.75; }
	NORMAL = normalize(vn);
}
