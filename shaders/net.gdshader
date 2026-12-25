shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_opaque;
uniform vec3 color : source_color = vec3(0.85, 0.16, 0.03);
void fragment() {   // diamond mesh that turns into a tint before it can shimmer
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) * 9.0; vec2 w = fwidth(q); vec2 d = abs(fract(q) - 0.5); float fade = clamp(1.6 - max(w.x, w.y) * 2.4, 0.0, 1.0);
	float line = max(smoothstep(0.40 - w.x, 0.44, d.x), smoothstep(0.40 - w.y, 0.44, d.y)); float hem = max(smoothstep(0.07, 0.05, UV.y), smoothstep(0.045, 0.03, abs(UV.y - 0.9)));
	ALBEDO = color; ALPHA = max(mix(0.30, line * 0.92, fade), hem * 0.95) * smoothstep(1.5, 5.0, length(VERTEX)); ROUGHNESS = 0.8; BACKLIGHT = color * 0.5;
}
