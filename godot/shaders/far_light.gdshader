shader_type spatial;
// A light far off on the mountains (peak_life.gd): a lookout's lamp, a cabin window, a car's headlights. A few pixels across
// whatever the distance (size_px), additive, soft at the edge.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.7, 0.35);
uniform float energy = 1.0;
uniform float size_px = 5.0;
uniform float halo_m = 0.0;   // close by, where this is wider than size_px, a soft halo this many metres across round the light
uniform float halo = 0.2;     // and how much of the energy it has
uniform float over_m = 0.0;   // from far off, drawn as if this many metres nearer: over a guardrail that would hide it (the highway's cars)
#include "mist.gdshaderinc"
varying float near;
varying float seen;           // through the fog
varying float wide;           // the quad, in lights

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float px = halo_m * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5 / max(-at.z, 0.01);   // the halo's height on the screen
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	seen = (1.0 - 0.85 * fog_at(w, length(at), CAMERA_POSITION_WORLD.y)) * max(1.0 - white_at(w, length(at), CAMERA_POSITION_WORLD) / 0.95, 0.0);   // a blizzard hides it
	near = smoothstep(1.0, 3.0, px / size_px);
	wide = max(1.0, px / size_px);
	if (halo_m > 0.0) {
		at *= 1.0 - min((0.6 + over_m * smoothstep(60.0, 160.0, length(at))) / length(at), 0.5);   // nearer along the same line of sight, or the wall behind cuts it
	}
	vec4 c = PROJECTION_MATRIX * vec4(at, 1.0);
	c.xy += VERTEX.xy * 2.0 * max(size_px, px) / VIEWPORT_SIZE * c.w;
	POSITION = c;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float d = r * wide;
	ALBEDO = color * energy * seen * COLOR.rgb;   // COLOR: a light's own, in a MultiMesh with colours (highway_traffic.gd); white otherwise
	ALPHA = min(1.0, smoothstep(1.0, 0.0, d) * (0.35 + 0.65 * smoothstep(0.5, 0.0, d)) + near * halo * pow(max(1.0 - r, 0.0), 2.0));
}
