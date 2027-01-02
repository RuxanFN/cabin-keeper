shader_type spatial;
// The asphalt of the mountain road, its side roads and the town's streets (scripts/road_look.gd puts it on them).
#include "res://shaders/road_surface.gdshaderinc"
uniform bool lane = false;   // the mesh's UVs run along the road: x / 8 m, y / 8 m off the centreline (build_road.py sweep)

varying vec3 at;
varying vec3 w;

void vertex() {
	at = VERTEX;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float px = max(length(dFdx(w.xz)), length(dFdy(w.xz)));
	vec3 alb;
	vec2 slope;
	float rgh, height, d;
	road_surface(w.xz, at.xz, vec2(UV.x, UV.y - 1.0) * 8.0, lane, px, alb, slope, rgh, height, d);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz - vec3(slope.x, 0.0, slope.y));
	v_snow = 0.0;
	if (!town) {
		vec3 glow;
		v_snow = lay_snow(w, d, height, CAMERA_POSITION_WORLD, alb, n, rgh, glow);
		EMISSION = glow;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = alb;
	ROUGHNESS = rgh;
	SPECULAR = 0.4;
}
