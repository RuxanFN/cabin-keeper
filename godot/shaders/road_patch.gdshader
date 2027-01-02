shader_type spatial;
render_mode cull_back, depth_draw_opaque;
#include "res://shaders/mist.gdshaderinc"
#include "res://shaders/water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec4 ck_alpen;
#include "res://shaders/mirror.gdshaderinc"
// Patches on the mountain road (road_patches.gd): black ice, slush and meltwater puddles, each a thin mesh laid on the
// asphalt. UV runs -1..1 across the patch's ellipse; the edge is ragged (noise), and each kind draws itself:
//   ice (kind 0)    a clear glaze: the road shows through darker and glossy, with frozen cracks (no sparkles: matte, never glittery)
//   slush (kind 1)  grey-brown wet snow in lumps, pushed into two tyre ruts, darker and wetter where it is thin
//   puddle (kind 2) black water with the sky's sheen, rings that ripple out, and a slushy rim at its edge
//   damp (kind 3)   under a lamp (reflections.gd): the paving darkened by wet, small puddles in it that mirror the sky and that lamp
uniform int kind = 0;
uniform float seed = 0.0;
uniform float wake = 0.0;          // 0..1, a car just went through: the puddle rocks, rings run out
uniform vec2 wake_at = vec2(0.0);  // where, in the patch's UV

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.2; }

varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	FOG = whited((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
	vec2 q = UV * 2.0 - 1.0;
	vec2 w = wpos.xz;
	float edge = length(q) + (fbm(q * 2.6 + seed) - 0.5) * 0.55;   // a ragged ellipse
	if (kind == 3) {
		edge = length(q);   // its own outline, below
	}
	float inside = smoothstep(1.0, 0.82, edge);
	if (inside < 0.01) discard;
	if (kind == 0) {
		// a clear glaze: the asphalt darker and glossy through it, a few fine frozen cracks, frost dusting its edge
		float crack = smoothstep(0.012, 0.0, abs(noise(w * 2.3 + seed) - 0.5)) * smoothstep(0.55, 0.85, noise(w * 0.7 + seed));
		float frost = smoothstep(0.55, 0.95, edge) * (0.5 + 0.5 * noise(w * 9.0));
		ALBEDO = mix(vec3(0.1, 0.13, 0.17), vec3(0.8, 0.86, 0.92), max(crack * 0.35, frost * 0.7));
		ROUGHNESS = mix(0.04, 0.6, max(crack, frost));
		METALLIC = 0.35;
		SPECULAR = 0.9;
		ALPHA = inside * mix(0.3, 0.75, max(crack * 0.5, frost));   // faint: a dark glossy sheet reads as water
	} else if (kind == 1) {
		float lump = fbm(w * 3.2 + seed);
		float rut = 1.0 - smoothstep(0.08, 0.28, abs(abs(q.x) - 0.5));   // two tyre ruts along the patch
		float thick = clamp(lump * 1.2 - rut * 0.55, 0.0, 1.0) * inside;
		vec3 wet = vec3(0.52, 0.52, 0.53);   // packed grey snow, never dark: dark and glossy read as a puddle
		vec3 snow = vec3(0.78, 0.8, 0.83);
		ALBEDO = mix(wet, snow, smoothstep(0.15, 0.6, thick)) * (0.9 + 0.1 * noise(w * 18.0));
		ROUGHNESS = mix(0.7, 0.95, thick);
		SPECULAR = 0.25;
		float e = 0.04;
		float dx = fbm((w + vec2(e, 0)) * 3.2 + seed) - lump;
		float dy = fbm((w + vec2(0, e)) * 3.2 + seed) - lump;
		NORMAL_MAP = normalize(vec3(-dx * 6.0, -dy * 6.0, 1.0)) * 0.5 + 0.5;
		ALPHA = inside * mix(0.85, 1.0, thick);
	} else if (kind == 3) {
		float low = 0.52 - edge * 0.95 + wq_noise(q * 1.5 + seed).x * 0.8 + wq_noise(q * 3.7 + seed * 1.3).x * 0.22;   // how deep the water stands
		float pool = smoothstep(0.0, 0.035 + fwidth(low), low) * inside;
		float damp = smoothstep(-0.42, 0.0, low) * inside;
		vec2 g = vec2(noise(w * 7.0 + TIME * 0.4), noise(w * 7.0 - TIME * 0.35 + 5.0)) - 0.5;
		vec3 n = normalize(vec3(g.x * 0.04, 1.0, g.y * 0.04));
		ALBEDO = vec3(0.022, 0.024, 0.028);
		ROUGHNESS = mix(0.4, 0.06, pool);
		SPECULAR = mix(0.25, 0.5, pool);
		ALPHA = damp * mix(0.45, 0.94, pool);
		vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
		vec3 r = reflect(-v, n);
		float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
		EMISSION = mirror_sky(r * vec3(1.0, 0.5, 1.0)) * mix(0.10, 0.75, f) * pool + mirror_lamps(wpos, r, mix(vec2(30.0, 3.0), vec2(420.0, 5.0), pool)) * mix(0.05, 0.9, pool);   // long warm streaks, as on wet asphalt
	} else {
		float r = length(q - wake_at);
		float rings = sin(r * 40.0 - TIME * 9.0) * exp(-r * 3.0) * wake;
		float drift = noise(w * 0.8 + TIME * 0.05) - 0.5;
		vec2 n = vec2(cos(TIME * 0.7 + w.x * 3.0), sin(TIME * 0.6 + w.y * 3.0)) * 0.03 + (q - wake_at) / max(r, 0.001) * rings * 0.5;
		NORMAL_MAP = normalize(vec3(n + drift * 0.04, 1.0)) * 0.5 + 0.5;
		float rim = smoothstep(0.72, 0.95, edge);
		// meltwater: mirror-dark, it shows the sky and the snowbanks (metallic so the reflections carry), a slushy rim
		ALBEDO = mix(vec3(0.16, 0.19, 0.23), vec3(0.72, 0.74, 0.78), rim * (0.6 + 0.4 * fbm(w * 7.0)));
		METALLIC = mix(0.75, 0.0, rim);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION = vec3(0.3, 0.36, 0.45) * (0.18 + 0.5 * fres) * (1.0 - rim);   // the sky's sheen, even where nothing bright is near to mirror
		ROUGHNESS = mix(0.03, 0.8, rim);
		SPECULAR = mix(1.0, 0.4, rim);
		ALPHA = inside;
	}
}
