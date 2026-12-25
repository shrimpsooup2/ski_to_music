shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// a ski that bends: flex > 0 means weight in the middle, so tip and tail come up. Dark top, pale base and sidewalls, so you can read which edge it is on
uniform float flex = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.33, 0.05);
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; float z = VERTEX.z / 1.2; VERTEX.y += flex * z * z; NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z - NORMAL.y * 2.0 * flex * z / 1.2)); }
void fragment() {
	float top = smoothstep(0.45, 0.65, ln.y);
	vec3 deck = mix(vec3(0.035, 0.040, 0.050), tint, smoothstep(-0.93, -0.95, lp.z));
	ALBEDO = mix(vec3(0.74, 0.77, 0.80), deck, top); ROUGHNESS = mix(0.45, 0.28, top); SPECULAR = 0.55;
}
