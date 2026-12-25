shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 accent : source_color = vec3(1.0, 0.33, 0.03); uniform float power = 1.0; uniform float gone = 0.0;
global uniform float beat_pulse;
void fragment() {   // a tube of light: white core, coloured rim, two bright runs chasing round it
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0); float run = pow(fract(UV.x * 2.0 - TIME * 0.9), 5.0);
	ALBEDO = mix(accent * 1.25, vec3(1.7), smoothstep(0.45, 0.95, f) * (0.40 + 0.60 * run)) * (0.85 + 0.55 * beat_pulse) * power; ALPHA = 1.0 - gone;
}
