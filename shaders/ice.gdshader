shader_type spatial;
// Loose ice: icicles and fallen blocks. Instance colour: r daylight, g blue light through the roof where it stands, b how much snow lies on it
#include "res://shaders/cave_ice.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp), n = normalize(wn); vec4 a = texture(noise, wp.zy * vec2(0.9, 0.35) + wp.x * 0.7);
	n = normalize(n + (a.rgb - 0.5) * 0.5); float nv = clamp(dot(n, v), 0.0, 1.0); float f = pow(1.0 - nv, 3.0);
	vec3 r = refract(-v, n, 0.76); vec3 sky = vec3(0.80, 0.93, 1.0) * COLOR.r + through(2.5, 0.4) * COLOR.g;                            // what you see through it is bent: bright above, dark below
	vec3 e = sky * mix(0.06, 0.62, smoothstep(-0.7, 0.8, r.y - r.z * 0.5)) * mix(0.5, 1.1, a.g) + sky * f * 0.55;
	e += vec3(0.85, 0.95, 1.0) * (COLOR.r + 0.25) * pow(max(0.0, dot(reflect(-v, n), normalize(vec3(0.1, 0.45, -1.0)))), 40.0) * 1.2;
	float snow = COLOR.b * smoothstep(0.15, 0.45, n.y + (a.g - 0.5) * 0.8); e = mix(e, vec3(0.80, 0.90, 0.95) * COLOR.r * 0.5 + through(4.0, 0.4) * COLOR.g * 0.5, snow);
	EMISSION = depth(e, OUTPUT_IS_SRGB); ALBEDO = mix(vec3(0.10, 0.17, 0.20), vec3(0.86, 0.90, 0.95), snow); ROUGHNESS = mix(0.12, 0.75, snow); SPECULAR = 0.4;
}
