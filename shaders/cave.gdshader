shader_type spatial;
render_mode cull_disabled;
// The inside of the glacier. UV: metres along / around the wall.  UV2: x height above the piste, y 1 = outside the mouth, in the open air
// COLOR: r how thin the ice overhead is, g ash and dirt (on a pillar: 1 where it turns into the roof), b open sky (top of a melt shaft), a drifted snow
#include "res://shaders/cave_ice.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D cup : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 holes[8]; uniform int hole_n = 0;     // where daylight gets in: place, strength (negative: a melt shaft, which reaches less far)
uniform float deep = 0.55;                         // how far the cups are cut into the wall, metres
uniform float frost = 0.0; uniform float tight = 1.0; uniform vec3 flow = vec3(0.12, -0.3, -1.0);   // pillars: milky, smaller cups, running downwards
global uniform float beat_pulse;
varying vec3 wp; varying vec3 wn; varying vec2 cuv; varying vec3 day; varying float dayl; varying vec3 mirror; varying float mirrorl;
void vertex() {
	vec2 w = textureLod(noise, UV * 0.0052, 0.0).rg - 0.5; cuv = UV * tight / CUP + w * (tight > 1.0 ? 0.0 : 0.26);     // a pillar has to close on itself
	VERTEX -= NORMAL * deep * (1.0 - textureLod(cup, cuv, 1.0).b) * smoothstep(0.2, 1.6, UV2.x) * (1.0 - COLOR.b);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	day = vec3(0.0, 0.05, 0.0); dayl = 0.0; mirror = vec3(0.0, 0.001, 0.0); mirrorl = 0.0;
	for (int i = 0; i < hole_n; i++) {
		vec3 d = holes[i].xyz - wp; float r = holes[i].w > 0.0 ? 17.0 : 8.0; float a = abs(holes[i].w) / (1.0 + dot(d, d) / (r * r)); day += normalize(d) * a; dayl += a;
		float s = min(1.2, abs(holes[i].w)) / (1.0 + dot(d, d) / 3600.0); mirror += normalize(d) * s * s; mirrorl += s;     // in a reflection a far mouth is small, not dim
	}
}
void fragment() {
	vec3 n0 = normalize(wn), v = normalize(CAMERA_POSITION_WORLD - wp); if (!FRONT_FACING) n0 = -n0;
	vec3 t = normalize(flow - n0 * dot(flow, n0)), b = cross(n0, t);
	float grime = frost > 0.0 ? 0.0 : COLOR.g, milky = frost * (1.0 - COLOR.g);
	vec4 big = texture(noise, UV * 0.011), mid = texture(noise, UV * 0.05);
	// ---- shape: cups two metres long, smaller ones inside them where the wind was quicker
	vec4 c1 = texture(cup, cuv), c2 = texture(cup, cuv * 3.3 + 0.37); float fine = smoothstep(0.40, 0.62, big.g);
	vec2 sl = (cup_slope(c1) * deep * 1.25 + cup_slope(c2) * 3.3 * deep * 0.11 * fine) * tight;
	vec3 n = normalize(n0 - t * sl.x - b * sl.y); float nv = clamp(dot(n, v), 0.0, 1.0);
	// ---- what is frozen in: slides against the surface as you pass, because it is deeper
	vec2 vt = vec2(dot(v, t), dot(v, b)) / max(0.30, dot(v, n)); vec2 iuv = UV - vt * 0.7;
	float q = wp.y - wp.z * 0.10; vec2 bed = beds(noise, q - vt.y * 0.5 * (1.0 - abs(n0.y)), -wp.z); bed.x *= (1.0 - 0.75 * smoothstep(0.55, 0.95, abs(n0.y))) * (1.0 - 0.8 * milky);
	float swirl = texture(noise, iuv * vec2(0.022, 0.13) + sl * 0.05).g; float specks = smoothstep(0.80, 0.90, texture(noise, iuv * vec2(0.25, 0.55)).b * 0.8 + mid.b * 0.25);
	// ---- light from outside, through the ice
	float hue = 0.62 * smoothstep(0.32, 0.66, texture(noise, vec2(UV.x * 0.0031, UV.y * 0.0012)).r);
	float thin = clamp(COLOR.r * (0.45 + big.r * 1.15) + (mid.g - 0.5) * 0.30 * COLOR.r, 0.0, 1.0);
	float m = 0.8 + 25.0 * pow(1.0 - thin, 2.0); m *= mix(1.30, 0.80, 1.0 - c1.b) * mix(0.75, 1.35, swirl);
	vec3 up = normalize(vec3(0.0, 0.75, 0.45) + day * 0.8); float turn = dot(n - n0, up);                      // one side of every cup leans towards the light
	vec3 glow = through(m, hue) * mix(0.40, 1.65, smoothstep(-0.75, 0.70, turn)) * (1.0 + 0.7 * smoothstep(0.70, 0.95, c1.b) * thin);
	glow *= 1.0 - 0.88 * clamp(bed.x + grime * 0.5, 0.0, 1.0); glow *= 1.0 - specks * 0.6; glow += through(m * 0.35, hue) * bed.y * 0.10 * (0.3 + thin);
	glow = mix(glow, through(1.5 + 0.7 * max(0.0, -UV2.x), hue) * (0.35 + 0.5 * smoothstep(-0.6, 0.6, turn)) * (1.0 - 0.7 * bed.x) * 0.6, smoothstep(-0.1, -1.4, UV2.x));   // side walls of a crevasse in the floor
	glow *= 1.0 + beat_pulse * 0.22;
	// ---- daylight from the mouths and shafts, and the wet shine of everything
	vec3 dl = normalize(day); float dirt = clamp(bed.x * 0.8 + grime, 0.0, 1.0) * smoothstep(-3.0, -0.5, UV2.x);
	float milk = milky * smoothstep(0.35, 0.75, COLOR.r); vec3 body = mix(vec3(0.20, 0.36, 0.42), vec3(0.050, 0.054, 0.060), dirt); body = mix(body, vec3(0.52, 0.62, 0.66), max(bed.y * 0.35, milk));
	vec3 skyc = vec3(0.80, 0.93, 1.0); float wrap = clamp(dot(n, dl) * 0.6 + 0.4, 0.0, 1.0);
	vec3 e = glow + body * skyc * dayl * wrap * wrap * 1.3 + body * vec3(0.10, 0.20, 0.27);
	vec3 r = reflect(-v, n); float to = max(dot(r, normalize(mirror)), 0.0);
	vec3 shine = skyc * mirrorl * (pow(to, 60.0) * 3.4 + pow(to, 9.0) * 0.38) + through(4.0, hue) * smoothstep(-0.1, 0.9, r.y) * (0.25 + 0.6 * COLOR.r) + vec3(0.03, 0.06, 0.08);
	e += shine * (0.05 + 0.62 * pow(1.0 - nv, 4.0) * smoothstep(-0.25, 0.20, dot(n, v))) * (1.0 - 0.5 * grime) * (1.0 - 0.7 * smoothstep(0.25, 0.7, n0.y));
	// ---- snow: blown in at the mouths, lying on ledges, and the whole outside
	vec3 sn = normalize(n0 + (texture(snow_n, wp.xz * 0.16).xyz * 2.0 - 1.0).xzy * vec3(0.5, 0.0, -0.5));
	float snow = smoothstep(0.50, 0.66, n0.y * 0.85 + n.y * 0.25 + COLOR.a * 0.9 + (mid.g - 0.5) * 0.7 - 0.15); if (!FRONT_FACING) snow = 1.0;
	float open = UV2.y;
	e = mix(e, vec3(0.80, 0.88, 0.95) * (skyc * dayl * (0.10 + 0.65 * clamp(dot(sn, dl) * 0.7 + 0.3, 0.0, 1.0)) + through(4.0, hue) * 0.16 * (0.4 + 0.6 * sn.y)), snow);
	float sky = smoothstep(0.42, 0.58, COLOR.b);
	EMISSION = mix(depth(e * mix(1.0, 0.45, open), OUTPUT_IS_SRGB), vec3(0.86, 0.95, 1.0) * 2.6, sky);
	vec3 face = mix(vec3(0.30, 0.50, 0.60), vec3(0.58, 0.72, 0.78), smoothstep(0.35, 0.65, mid.g) * 0.6 + bed.y * 0.4) * (1.0 - 0.65 * bed.x) * mix(1.15, 0.75, c1.b);
	ALBEDO = mix(mix(body * 0.25, face, open), vec3(0.86, 0.90, 0.95), snow) * (1.0 - sky);
	ROUGHNESS = mix(0.16, 0.75, snow); SPECULAR = mix(0.4, 0.25, snow);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(n, sn, snow), 0.0)).xyz);
}
