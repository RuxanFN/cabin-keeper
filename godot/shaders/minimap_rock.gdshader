shader_type spatial;
render_mode unshaded, cull_disabled;
#include "minimap_land.gdshaderinc"
// The cliffs, crags and mountains of the car's minimap: the real ones cut down to flat faces (build_minimap_land.py), an ink a face in the
// corners' colours, its dark side gone violet like the minis' (minimap_mini.gdshader).
uniform vec3 sun = vec3(0.50, 0.76, -0.42);
uniform vec3 hour : source_color = vec3(1.0);   // the hour (MinimapWorld.light)
varying vec3 at;
varying flat vec3 ink;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ink = COLOR.rgb;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at.x, fold(at.y, at.xz), at.z, 1.0);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(at), dFdy(at)));   // the real face's, not the folded one's
	n *= sign(dot(n, (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - at));
	float s = dot(n, normalize(sun));
	ALBEDO = ink * mix(vec3(0.60, 0.57, 0.84), vec3(1.0), 0.45 * step(0.02, s) + 0.55 * step(0.38, s)) * hour;
}
