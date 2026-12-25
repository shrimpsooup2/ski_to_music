shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap;
varying float tone; varying float is_bark; varying float depth_in;
void vertex() {
	is_bark = COLOR.r; depth_in = COLOR.g;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 43758.5); tone = ph;
	float gust = 0.5 + 0.5 * sin(TIME * 0.55 + o.z * 0.03); float h2 = VERTEX.y * VERTEX.y;      // unit-height tree, so this bends the crown only
	VERTEX.x += (sin(TIME * (1.1 + ph * 0.6) + ph * 6.28) * 0.010 + 0.012) * gust * h2; VERTEX.z += sin(TIME * (0.9 + ph) + ph * 9.0) * 0.006 * h2;
	VERTEX.y += sin(TIME * 5.0 + VERTEX.x * 30.0 + VERTEX.z * 25.0 + ph * 20.0) * 0.0016 * gust * COLOR.g * (1.0 - COLOR.r);
}
void fragment() {
	if (is_bark > 0.5) { ALBEDO = texture(bark, UV * vec2(1.0, 4.0)).rgb * 0.55; }
	else {
		vec4 t = texture(tex, UV);
		ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.20, smoothstep(12.0, 110.0, length(VERTEX)));   // mipmaps thin the needles out, so ask for less
		ALBEDO = t.rgb * mix(0.34, 1.0, depth_in) * mix(vec3(0.82, 0.88, 0.92), vec3(1.06, 1.03, 0.97), tone);
		BACKLIGHT = vec3(0.16, 0.20, 0.14) * depth_in;
	}
	ROUGHNESS = 0.9;
}
