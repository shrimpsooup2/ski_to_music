shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear; uniform vec3 accent : source_color; uniform float power = 0.0;
void fragment() {   // air tearing past in a dive. UV.y 0 = nose, 1 = trailing edge
	float n = texture(noise, vec2(UV.x * 3.0, UV.y * 0.18 - TIME * 2.6)).b; float m = texture(noise, vec2(UV.x * 9.0, UV.y * 0.10 - TIME * 4.1)).b;
	float s = smoothstep(0.60, 0.66, n * 0.65 + m * 0.5); float edge = smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.35, 1.0, UV.y));
	float nose = smoothstep(0.16, 0.05, abs(UV.y - 0.06)) * 0.55;
	ALBEDO = mix(accent * 1.5, vec3(2.0), smoothstep(0.66, 0.80, n * 0.65 + m * 0.5)); ALPHA = clamp(s * edge + nose, 0.0, 1.0) * power;
}
