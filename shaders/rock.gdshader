shader_type spatial;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float snowy = 1.0;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz)))); }
void fragment() {
	vec3 n = normalize(wn); vec3 aw = pow(abs(n), vec3(4.0)); aw /= aw.x + aw.y + aw.z; float k = 0.30;
	vec3 c = texture(rock_a, wp.zy * k).rgb * aw.x + texture(rock_a, wp.xy * k).rgb * aw.z + texture(rock_a, wp.xz * k).rgb * aw.y;
	vec2 bx = texture(rock_n, wp.zy * k).xy * 2.0 - 1.0, bz = texture(rock_n, wp.xy * k).xy * 2.0 - 1.0;
	vec3 rn = normalize(n + vec3(0.0, bx.y, bx.x) * aw.x + vec3(bz.x, bz.y, 0.0) * aw.z);
	float m = texture(noise, wp.xz * 0.21).g;
	float s = smoothstep(0.50, 0.68, rn.y * 0.7 + n.y * 0.35 + (m - 0.5) * 0.6) * snowy;
	ALBEDO = mix(c * vec3(0.72, 0.75, 0.83), vec3(0.90, 0.935, 0.98), s);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(rn, n, s * 0.7), 0.0)).xyz);
	ROUGHNESS = mix(0.85, 0.7, s); SPECULAR = 0.25;
}
