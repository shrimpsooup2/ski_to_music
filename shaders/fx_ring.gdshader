shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear; uniform float t = 0.0; uniform vec3 accent : source_color; uniform float seed = 0.0; uniform float wide = 0.30;
void fragment() {   // hard outer edge, torn streaks dragging behind it
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x) / TAU;
	float R = mix(0.12, 0.96, 1.0 - pow(1.0 - t, 3.2)); float th = wide * pow(1.0 - t, 1.15) + 0.004;
	float s = texture(noise, vec2(a * 5.0 + seed, 0.37)).b * 0.75 + texture(noise, vec2(a * 17.0 - seed, 0.71)).b * 0.5; float d = (R - r) / th;
	float body = step(0.0, d) * step(d, 0.12 + pow(s, 2.0) * 1.7);
	ALBEDO = mix(vec3(1.0), accent, smoothstep(0.10, 0.42, d)) * mix(2.2, 1.3, smoothstep(0.0, 0.5, d)); ALPHA = body * (1.0 - smoothstep(0.75, 1.0, t));
}
