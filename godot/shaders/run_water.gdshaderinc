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

// The falls are the very same water as the river (Christian, 2026-12-23: "make it the same exact water"): rw_river's pattern and colours, only standing
// up, its ripples drawn out long by the drop. A real mirror there shows the dark rock behind it, not the sky the river shows, so the share of sky the
// river has from its bank is painted in (w: rw_river's). Light it as if it lay flat (rw_flat) and without a mirror of its own.
vec3 rw_standing(vec3 w, vec3 deep, vec3 shallow) {
	return mix(mix(deep, shallow, w.x * 0.35), vec3(0.37, 0.54, 0.74), 0.06 + 0.10 * smoothstep(-0.05, 0.12, w.y));
}
vec3 rw_flat(mat4 view_matrix) { return normalize((view_matrix * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }
