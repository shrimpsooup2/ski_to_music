shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear; uniform float t = 0.0; uniform vec3 accent : source_color; uniform float seed = 0.0;
void fragment() {   // UV.y 0 = where it came from, 1 = where it hit
	float x = abs(UV.x - 0.5) * 2.0; float len = smoothstep(t * 0.9, t * 0.9 + 0.45, UV.y); float w = len * (1.0 - t) * (0.55 + 0.45 * UV.y);
	float n = texture(noise, vec2(UV.x * 1.7 + seed, UV.y * 0.22 - t * 0.5)).b; float side = step(x, w * (0.45 + n * 1.1)); float core = smoothstep(w * 0.42, w * 0.18, x);
	ALBEDO = mix(accent * 1.5, vec3(2.6), core); ALPHA = side * mix(0.75, 1.0, core) * smoothstep(0.0, 0.25, UV.y);
}
