shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// COLOR.r groomed piste, .g rock wall, .b ice cave, .a ridge.  UV.x metres from the middle, UV.y metres down the hill
// UV2: in the cave x daylight, y blue light through the roof.  On crevasse walls x is the daylight left, 1 at the lip
#include "res://shaders/cave_ice.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cup : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 snow_col : source_color = vec3(0.86, 0.895, 0.94);
uniform float glow = 0.0; uniform vec3 heaven = vec3(0.4);   // heaven: how much light the sky sends down into a crevasse
global uniform float beat_pulse;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
vec3 nm(vec4 t) { return vec3(t.xy * 2.0 - 1.0, 1.0); }
void fragment() {
	vec3 n = normalize(wn);
	float dist = length(VERTEX);
	vec4 big = texture(noise, wp.xz * 0.011);
	vec4 mid = texture(noise, wp.xz * 0.07);
	float groom = COLOR.r;
	// ---- snow
	vec2 s1 = texture(snow_n, wp.xz * 0.16).xy * 2.0 - 1.0;
	vec2 s2 = texture(snow_n, wp.xz * 0.037 + 0.3).xy * 2.0 - 1.0;
	vec2 bump = s1 * mix(0.85, 0.30, groom) + s2 * mix(0.9, 0.35, groom);
	float cord = sin(UV.x * 44.0) * groom * smoothstep(20.0, 4.0, dist) * smoothstep(0.34, 0.58, mid.g + big.r * 0.4);
	bump.x += cord * 0.20;
	bump += (texture(snow_n, wp.xz * 0.95).xy * 2.0 - 1.0) * 0.55 * smoothstep(16.0, 3.0, dist);            // crust you only see up close
	vec2 wd = vec2(wp.x * 0.86 + wp.z * 0.5, wp.z * 0.86 - wp.x * 0.5); vec4 sas = texture(noise, wd * vec2(0.30, 0.055)); vec4 sas2 = texture(noise, wd * vec2(0.30, 0.055) + vec2(0.012, 0.0));
	bump.x += (sas2.g - sas.g) * 5.5 * (1.0 - groom) * smoothstep(70.0, 12.0, dist);                       // wind-carved ridges off the piste
	vec3 sn = normalize(n + vec3(bump.x, 0.0, -bump.y) * 0.55);
	vec3 col = snow_col * mix(0.93, 1.03, big.r) * mix(0.97, 1.02, mid.g);
	col = mix(col, col * vec3(0.93, 0.965, 1.01), groom * 0.6);
	float edge = smoothstep(0.55, 0.95, groom) * smoothstep(0.62, 0.42, mid.b * 0.6 + big.b * 0.4);             // skied-off, slightly glazed patches
	col *= mix(vec3(1.0), vec3(0.90, 0.95, 1.0), edge); float rough = mix(0.74, 0.46, edge);
	// ---- rock, on anything steep
	vec3 aw = pow(abs(n), vec3(4.0)); aw /= aw.x + aw.y + aw.z;
	float k = 0.115;
	vec3 rx = texture(rock_a, wp.zy * vec2(k, -k)).rgb, rz = texture(rock_a, wp.xy * vec2(k, -k)).rgb, ry = texture(rock_a, wp.xz * k).rgb;
	vec3 rc = rx * aw.x + rz * aw.z + ry * aw.y;
	vec2 bx = texture(rock_n, wp.zy * vec2(k, -k)).xy * 2.0 - 1.0, bz = texture(rock_n, wp.xy * vec2(k, -k)).xy * 2.0 - 1.0;
	vec3 rn = normalize(n + (vec3(0.0, bx.y, bx.x) * aw.x + vec3(bz.x, bz.y, 0.0) * aw.z) * 1.15);
	rc *= mix(0.62, 1.12, big.g) * vec3(0.80, 0.84, 0.92);
	float ledge = rn.y * 0.8 + n.y * 0.55 + (mid.r - 0.5) * 0.7 + (mid.b - 0.5) * 0.25;
	float snow = smoothstep(0.42, 0.60, ledge);
	snow = max(snow, groom);
	// ---- blue glacier ice: crevasse walls, and glazed patches on the cave floor
	float cave = COLOR.b; float ice = smoothstep(0.25, 0.75, cave + (mid.g - 0.5) * 0.9 * step(cave, 0.98)) * (1.0 - groom); vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz; vec3 emi = vec3(0.0);
	if (cave > 0.01) {
		vec2 cq = mix(wp.zy, wp.xy, smoothstep(0.35, 0.65, aw.z)); vec2 cs = cup_slope(texture(cup, cq.yx / CUP)) * 0.6; vec2 bed = beds(noise, wp.y, cq.x);
		vec3 cn = normalize(n + (aw.z > aw.x ? vec3(-cs.y, -cs.x, 0.0) : vec3(0.0, -cs.x, -cs.y)));
		float fres = pow(1.0 - clamp(dot(vw, cn), 0.0, 1.0), 4.0);
		float down = (1.0 - clamp(UV2.x, 0.0, 1.0)) * 48.0; float layer = texture(noise, vec2(wp.y * 0.16 + bed.y * 0.05, cq.x * 0.006)).g;      // metres below the lip; every winter left a layer
		vec3 lit = through(0.8 + 0.85 * down + 5.0 * (layer - 0.4), 0.3) * (0.55 + 0.9 * smoothstep(-0.5, 0.6, cn.y - n.y)) * (1.0 - 0.75 * bed.x);
		rc = mix(rc, mix(vec3(0.10, 0.22, 0.28), vec3(0.03), bed.x * 0.8), ice); rn = normalize(mix(rn, cn, ice)); snow *= 1.0 - ice * smoothstep(0.75, 0.45, n.y);
		emi = ice * (1.0 - snow) * heaven * (lit * 1.1 + vec3(0.3, 0.6, 0.8) * fres * 0.5 * exp(-down * 0.08));
		// the piste: snow, but wind and meltwater have left bare blue ice showing through, mostly towards the edges
		float bare = smoothstep(0.575, 0.625, big.g * 0.40 + mid.g * 0.36 + (texture(noise, wp.xz * 0.31).b - 0.5) * 0.10 + smoothstep(2.0, 6.5, abs(UV.x)) * 0.25) * smoothstep(0.55, 0.9, cave) * snow * step(0.7, n.y);
		vec3 blue = through(3.5, 0.4) * UV2.y, day = vec3(0.80, 0.93, 1.0) * UV2.x; vec3 gn = normalize(n + vec3(bump.x, 0.0, -bump.y) * 0.10); vec3 refl = reflect(-vw, gn);
		vec3 rough_n = normalize(n + vec3(bump.x, 0.0, -bump.y) * 1.1); float rake = 0.35 + 1.1 * clamp(dot(rough_n, normalize(vec3(0.0, 0.5, -1.0))), 0.0, 1.0);          // light comes in low, along the cave
		col *= mix(vec3(1.0), vec3(0.62, 0.66, 0.70), cave * snow); col = mix(col, vec3(0.13, 0.28, 0.35), bare * 0.85); rough = mix(rough, 0.10, bare); sn = normalize(mix(sn, gn, bare));
		emi += snow * cave * (col * (day * 0.90 * rake + blue * 1.0 * (0.6 + 0.4 * rake)) + bare * blue * 0.14 + bare * (0.07 + 0.75 * pow(1.0 - clamp(dot(vw, gn), 0.0, 1.0), 3.0)) * (blue * 1.1 + day * 0.7) * smoothstep(-0.3, 0.5, refl.y));
		emi = depth(emi, OUTPUT_IS_SRGB);
	}
	ALBEDO = mix(rc, col, snow);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(rn, sn, snow), 0.0)).xyz);
	ROUGHNESS = mix(mix(0.86, 0.16, ice), rough, snow);
	SPECULAR = mix(mix(0.25, 0.6, ice), 0.26, snow);
	// light bleeds through snow: soft blue in the hollows, a glow when you look towards the sun
	BACKLIGHT = vec3(0.10, 0.13, 0.17) * snow;
	// snow sparkle: single crystals catching the light as you move
	float sp = texture(noise, wp.xz * 1.7 + normalize(VIEW).xy * 0.35).a * texture(noise, wp.xz * 0.9).a;
	emi += vec3(1.0) * smoothstep(0.93, 0.99, sp) * snow * smoothstep(26.0, 4.0, dist) * 0.9 * (1.0 - COLOR.b);
	emi += snow * col * glow * vec3(0.10, 0.16, 0.30);
	EMISSION = emi;
}
