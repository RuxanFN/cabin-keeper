shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// The truck's headlights on the minimap (MinimapWorld._headlights): the corners' colour, as strong as their alpha, on only after dark.
uniform float lit = 0.0;
#include "minimap_land.gdshaderinc"

void vertex() {   // along the ground, up hill and down
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p.y = fold(high(p.xz), p.xz) + 0.42;
	POSITION = before(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(p, 1.0)).xyz, 3.5);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * COLOR.a * lit;
}
