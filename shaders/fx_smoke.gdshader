shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform sampler2D noise : repeat_enable, filter_linear; uniform vec3 lit : source_color = vec3(1.0); uniform vec3 shade : source_color = vec3(0.6, 0.72, 0.9); uniform float hard = 0.38;
varying float life; varying float sd;
void vertex() {
	life = INSTANCE_CUSTOM.y; sd = fract(float(INSTANCE_ID) * 0.6180339); float a = INSTANCE_CUSTOM.x + sd * TAU; float k = length(MODEL_MATRIX[0].xyz);
	mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m * mat4(vec4(cos(a) * k, -sin(a) * k, 0.0, 0.0), vec4(sin(a) * k, cos(a) * k, 0.0, 0.0), vec4(0.0, 0.0, k, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {   // a snow plume that erodes from the inside instead of fading
	vec2 p = UV * 2.0 - 1.0; float r2 = dot(p, p); float n = textureLod(noise, UV * 0.22 + sd * 7.3 + vec2(0.0, life * 0.06), 2.6).g; float n2 = textureLod(noise, UV * 0.6 + sd * 3.1, 2.4).g;
	float d = (1.0 - r2) * 1.0 + (n - 0.5) * 0.95 + (n2 - 0.5) * 0.16; float cut = mix(0.20, 1.30, pow(clamp(life, 0.0, 1.0), 0.8));
	vec3 nrm = normalize(vec3(p + (vec2(n, n2) - 0.5) * 0.9, 0.8)); float l = smoothstep(-0.05, 0.25, nrm.y * 0.7 + nrm.x * 0.35 + 0.15);
	ALBEDO = mix(shade, lit, l); ALPHA = smoothstep(cut, cut + hard, d) * 0.90 * (1.0 - smoothstep(0.72, 1.0, r2));
}
