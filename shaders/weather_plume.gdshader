shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_mix;
// Snow blowing off a summit. UV.x 0 at the peak, 1 far downwind
uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform float amount = 1.0; uniform vec3 lit : source_color = vec3(1.0); uniform vec3 haze : source_color = vec3(0.8); uniform float haze_amt = 0.3;
void fragment() {
	vec2 q = vec2(UV.x * 0.50 - TIME * 0.055, UV.y * 0.30) + UV2.x; float n = texture(noise, q).r * 0.55 + texture(noise, q * vec2(2.3, 3.1) - vec2(TIME * 0.05, 0.0)).g * 0.45;
	float spread = mix(0.05, 0.40, sqrt(clamp(UV.x, 0.0, 1.0))); float y = (UV.y - 0.42 - (n - 0.5) * 0.35 * UV.x) / spread; float body = exp(-y * y * 2.2) * smoothstep(0.0, 0.035, UV.x) * pow(clamp(1.0 - UV.x, 0.0, 1.0), 1.15);
	ALBEDO = mix(lit, haze, clamp(haze_amt * 0.8, 0.0, 0.8)); ALPHA = clamp(amount * body * smoothstep(0.24, 0.58, n + 0.16 * (1.0 - UV.x)) * 1.3, 0.0, 0.85) * smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
}
