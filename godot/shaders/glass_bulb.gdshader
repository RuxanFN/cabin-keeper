shader_type spatial;
// The bulbs of the bridge's string lights (valley_train.gd): round clear glass, amber at its edge, two hairpin filaments glowing inside.
// The filament is drawn on the disc the bulb makes on the screen, so it needs a bulb with a ball's normals (build_viaduct.py).
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
#include "res://shaders/mist.gdshaderinc"
uniform vec3 hot : source_color = vec3(1.0, 0.9, 0.66);
uniform vec3 amber : source_color = vec3(1.0, 0.6, 0.2);
uniform float level = 1.0;   // 0 by day, 1 by night

void fragment() {
	vec3 n = normalize(NORMAL);
	float face = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), VIEW));
	vec2 p = vec2(dot(n, right), dot(n, cross(VIEW, right)));   // where on the disc
	float u = p.y > -0.25 ? abs(p.x) : length(p + vec2(0.0, 0.25));   // from the middle of a U
	float d = min(abs(u - 0.27), abs(u - 0.1));
	float wire = smoothstep(0.035 + fwidth(d), 0.015, d) * smoothstep(0.72, 0.6, p.y);
	float edge = pow(1.0 - face, 2.5);
	vec3 lit = mix(amber * 0.7, hot * 0.95, smoothstep(0.25, 1.0, face)) + hot * wire * 2.0;
	vec3 off = mix(vec3(0.5, 0.42, 0.32), vec3(0.85, 0.88, 0.92), edge) * (1.0 - 0.75 * wire);
	float glint = smoothstep(0.17, 0.08, length(p - vec2(-0.45, 0.5)));
	ALBEDO = mix(off, lit, level) + glint * mix(0.6, 0.35, level);
	ALPHA = mix(clamp(0.28 + edge * 0.6 + wire * 0.6 + glint, 0.0, 1.0), 0.97, level);
	FOG = whited((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);   // no other weather dims it
}
