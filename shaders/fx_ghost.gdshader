shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;
uniform float t = 0.0; uniform vec3 accent : source_color; uniform vec2 bend; uniform float squash = 1.0; uniform float height = 0.98;
void vertex() { float k = clamp(VERTEX.y / height, 0.0, 1.0); VERTEX.xz *= 1.0 / sqrt(max(squash, 0.2)); VERTEX.y *= squash; VERTEX.xz += bend * k * k; }
void fragment() { float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = accent * (1.0 + f); ALPHA = (0.18 + 0.75 * smoothstep(0.35, 0.95, f)) * pow(1.0 - t, 1.4); }
