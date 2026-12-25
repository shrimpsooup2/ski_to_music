shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear; uniform float t = 0.0; uniform vec3 accent : source_color; uniform float seed = 0.0;
void fragment() {   // a blade of light: sweeps round, then its tail catches up
	float head = 1.0 - pow(1.0 - clamp(t * 1.9, 0.0, 1.0), 2.5); float tail = pow(clamp(t * 1.35 - 0.25, 0.0, 1.0), 1.3); float x = (UV.x - tail) / max(head - tail, 0.001);
	float inside = step(0.0, x) * step(x, 1.0); float w = pow(clamp(x, 0.0, 1.0), 0.75) * pow(clamp(1.0 - x, 0.0, 1.0), 0.28) * 1.35;
	float y = 1.0 - UV.y; float n = texture(noise, vec2(UV.x * 1.6 + seed, UV.y * 1.4)).b;
	float body = inside * step(y, w * (0.55 + 0.75 * n)); float core = smoothstep(0.42, 0.10, y / max(w, 0.01));
	ALBEDO = mix(accent * 1.4, vec3(2.4), core); ALPHA = body * mix(0.80, 1.0, core) * (1.0 - smoothstep(0.85, 1.0, t));
}
