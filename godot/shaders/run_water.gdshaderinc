// The classic running water, shared by the town's (town_water.gdshader) and all of it outside the town (falls_water.gdshader), so it is one river.
// `down` is always measured downstream. The models' UVs are written that way in Blender, but glTF stores 1 - v: rw_down turns it back. Without that
// every river ran uphill and the falls rose (Christian, 2026-12-23: "make sure its all flowing in the right direction").
#include "res://shaders/water.gdshaderinc"
float rw_down(vec2 uv) { return 1.0 - uv.y; }

// p: metres / 6 across (or 0..1 over a narrow strip) and downstream, `run` how far it has flowed. The tone 0..1, and the ripples' slope.
vec3 rw_river(vec2 p, float run, float t) {
	vec2 q = vec2(p.x * 3.0, (p.y - run) * 6.0);
	vec3 a = wq_noise(q * vec2(1.0, 1.6));
	vec3 b = wq_noise(q * 2.3 + vec2(3.1, -t * 0.2));
	return vec3((a.x + 0.5) * 0.6 + (b.x + 0.5) * 0.4, a.yz * 0.06 + b.yz * 0.05);
}

// White streaks pouring down over a pale blue sheet: rgb, and the streak in a. p: streaks across and down, `run` how far they have fallen.
vec4 rw_falls(vec2 p, float run, float foam) {
	float s = (wq_noise(vec2(p.x * 16.0, (p.y - run) * 2.5)).x + 0.5) * 0.6 + (wq_noise(vec2(p.x * 37.0, (p.y - run * 0.65) * 6.0)).x + 0.5) * 0.4;
	return vec4(mix(vec3(0.62, 0.76, 0.84), vec3(0.96, 0.98, 1.0), clamp(smoothstep(0.38, 0.72, s) + foam, 0.0, 1.0)), s);
}
