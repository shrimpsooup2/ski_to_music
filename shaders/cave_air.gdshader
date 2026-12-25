shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;
// Daylight you can see in the air.  kind 0: the shaft under a melt hole (UV.y 0 top, 1 floor)   1: glare in the mouth, seen from the dark; it thins out as you get close
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform int kind = 0; uniform vec3 tint = vec3(0.55, 0.80, 1.0); uniform float strength = 0.5;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 d = CAMERA_POSITION_WORLD - wp; float l = length(d); float a;
	if (kind == 0) {
		float f = abs(dot(normalize(wn.xz), normalize(d.xz + 0.0001))); float n = texture(noise, vec2(UV.x * 2.0, UV.y * 0.25 - TIME * 0.02)).g;
		a = pow(f, 1.8) * mix(1.0, 0.12, UV.y) * smoothstep(0.0, 0.06, UV.y) * (0.55 + 0.9 * n) * smoothstep(5.0, 22.0, l) * step(0.0, dot(wn, d));
	} else {
		vec2 q = (UV - vec2(0.5, 0.42)) * vec2(2.0, 2.2); a = smoothstep(1.0, 0.0, length(q)) * smoothstep(34.0, 170.0, l);
	}
	ALBEDO = tint; ALPHA = clamp(a * strength, 0.0, 1.0);
}
