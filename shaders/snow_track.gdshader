shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_never, cull_disabled;
// a groove pressed into the snow with the pushed-up edges beside it. COLOR.r how deep in the groove, COLOR.g loose snow, COLOR.a cover
uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform vec3 snow_col : source_color = vec3(0.86, 0.895, 0.94);
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	float n = texture(noise, wp.xz * vec2(0.9, 0.55)).g; float n2 = texture(noise, wp.xz * vec2(2.6, 1.7)).g;
	vec3 nn = normalize(wn + vec3(n - 0.5, 0.0, n2 - 0.5) * (0.35 + COLOR.g * 1.5));
	float a = smoothstep(0.18, 0.62, COLOR.a + (n - 0.5) * 0.5 * COLOR.g + (n2 - 0.5) * 0.35 * COLOR.g);
	ALBEDO = snow_col * mix(vec3(1.03), vec3(0.60, 0.72, 0.90), COLOR.r) * mix(1.0, 0.90 + n2 * 0.22, COLOR.g);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz); ROUGHNESS = mix(0.8, 0.42, COLOR.r); SPECULAR = 0.3; BACKLIGHT = vec3(0.10, 0.13, 0.17); ALPHA = a;
}
