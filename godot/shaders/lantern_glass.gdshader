shader_type spatial;
// The storm lantern's globe (LanternGlobe, Hands.glow_lantern): clear, so you see the flame, its wick and the far side through it. It shows
// at its edges and in two soft shines; lit, the air round the flame glows, a ball of light in the lantern's own space, the same from every side.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://shaders/mist.gdshaderinc"
uniform float level = 1.0;   // 0: not lit
uniform float phase = 0.0;
uniform vec3 foot = vec3(0.0, 0.074, 0.0);   // the wick's top, in the model
uniform float size = 1.0;
uniform float shines = 1.0;
varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.6);
	float off = length(cross(foot + vec3(0.0, 0.022 * size, 0.0) - eye, normalize(at - eye))) / size;   // how far from the flame you look past it
	float t = TIME + phase;
	float glow = (0.34 * exp(-off * off / 0.00045) + 0.10 * exp(-off * off / 0.0022)) * min(level, 2.2) * (0.94 + 0.06 * sin(t * 7.3));
	float shine = smoothstep(0.05, 0.0, abs(n.x + 0.50)) * smoothstep(0.30, 0.10, abs(n.y - 0.05)) * 0.34;   // long and thin, as a window lies on it
	shine += smoothstep(0.03, 0.0, abs(n.x - 0.62)) * smoothstep(0.22, 0.05, abs(n.y + 0.05)) * 0.18;
	shine *= shines;
	float rim = edge * 0.42;
	vec3 warm = mix(vec3(0.30, 0.34, 0.38), vec3(1.10, 0.62, 0.24), min(level, 1.0));
	float a = glow + rim + shine;
	ALBEDO = (vec3(1.5, 0.56, 0.11) * glow + warm * rim + mix(vec3(0.55, 0.60, 0.66), vec3(1.25, 1.0, 0.72), min(level, 1.0)) * shine) / max(a, 0.001);
	ALPHA = clamp(a, 0.0, 0.85);
	FOG = whited((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
}
