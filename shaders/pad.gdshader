shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.33, 0.03);
global uniform float beat_pulse;
void fragment() {   // three clean chevrons of light sweeping downhill
	float v = fract(UV.y * 3.0 + abs(UV.x - 0.5) * 1.5 - TIME * 1.9); float w = fwidth(UV.y * 3.0) + 0.01;
	float ch = smoothstep(0.0, w, v) * (1.0 - smoothstep(0.30 - w, 0.30, v)); float lead = smoothstep(0.20, 0.30, v) * ch;
	float side = smoothstep(0.02, 0.05, UV.x) * (1.0 - smoothstep(0.95, 0.98, UV.x)); float ends = smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.80, 1.0, UV.y));
	ALBEDO = tint * mix(1.25, 2.4, lead) * (1.0 + beat_pulse * 0.4); ALPHA = side * ends * (ch * 0.88 + 0.05);
}
