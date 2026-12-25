shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, shadows_disabled;   // never lost in the shade, so you can always see yourself. Any shape works: it bends from its feet, `height` is how tall it is
uniform vec3 color : source_color = vec3(1.0, 0.33, 0.05);
uniform vec2 bend = vec2(0.0);      // metres the top leans over (x sideways, y forwards/back)
uniform vec2 curl = vec2(0.0);      // the middle swings one way while the head swings the other
uniform vec2 ripple = vec2(0.0);    // how strong, how long ago: a bulge that runs up the body after a hit
uniform float squash = 1.0; uniform float height = 0.98; uniform float fill = 0.05;
uniform vec3 flash : source_color = vec3(1.0); uniform float flash_amt = 0.0;
void vertex() {
	float t = clamp(VERTEX.y / height, 0.0, 1.0); float w = 1.0 / sqrt(max(squash, 0.2));
	VERTEX.xz *= w * mix(1.0 + (1.0 - squash) * 0.35, 1.0, t);     // weight sinks towards the feet
	VERTEX.xz *= 1.0 + ripple.x * sin(t * 7.5 - ripple.y * 34.0) * smoothstep(0.0, 0.25, t + 0.1);
	VERTEX.y *= squash; VERTEX.xz += curl * sin(t * 4.4) * smoothstep(0.0, 0.3, t);
	VERTEX.xz += bend * t * t; NORMAL = normalize(vec3(NORMAL.x, NORMAL.y - dot(bend, NORMAL.xz) * 2.0 * t / height, NORMAL.z));
}
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color, flash, flash_amt); ROUGHNESS = 0.38; SPECULAR = 0.5; CLEARCOAT = 0.35; CLEARCOAT_ROUGHNESS = 0.2;
	float dark = 1.0 - smoothstep(0.0, 0.10, dot(color, vec3(0.2, 0.7, 0.1)));      // black ones get a brighter rim, or they are only a hole at night
	EMISSION = color * fill + vec3(0.55, 0.68, 0.9) * (f * mix(0.10, 0.45, dark) + 0.018 * dark) + flash * flash_amt * 2.2;
}
