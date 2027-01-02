shader_type spatial;
render_mode unshaded, cull_disabled;
#include "minimap_land.gdshaderinc"
// The roads and water of the car's minimap: flat inks (the corners' colours) with the map's paper grain in them, laid on the snow. UV.x is the layer
// (m over the ground): the higher, the further in front, so no bump of the snow and no lower layer comes through.
// Asphalt (0.30) is well in front of every road's edge lines, or they would run across where two roads meet.
uniform vec3 hour : source_color = vec3(1.0);   // the hour (MinimapWorld.light)
varying vec3 at;

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 p = vec3(at.x, fold(at.y, at.xz), at.z);
	POSITION = before(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(p, 1.0)).xyz, 0.6 + UV.x * 7.0 - 0.6 * step(UV.x, 0.29));
}

void fragment() {
	ALBEDO = COLOR.rgb * (0.975 + 0.05 * grain(at.xz * 2.2)) * hour;
}
