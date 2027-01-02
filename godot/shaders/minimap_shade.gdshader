shader_type spatial;
render_mode unshaded, cull_disabled, blend_mul, depth_draw_never;
stencil_mode read, write, compare_not_equal, 1;   // once a spot, however many leaves throw it
#include "minimap_land.gdshaderinc"
// The shadow of a miniature (minimap_mini.gdshader's next pass): itself laid flat on the ground, away from the same sun,
// and darkening what is there: snow, asphalt or ice.
uniform vec3 sun = vec3(0.50, 0.76, -0.42);
uniform vec3 tone : source_color = vec3(0.66, 0.74, 0.91);

varying float over;   // m over its own ground: a part of a mini under it (the tunnel's hill) throws nothing

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	over = p.y - high(p.xz);
	p.xz -= sun.xz / sun.y * max(p.y - MODEL_MATRIX[3].y, 0.0);
	p.y = fold(high(p.xz), p.xz) + 0.36;
	POSITION = before(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(p, 1.0)).xyz, 3.1);
}

void fragment() {
	if (over < -0.6) {
		discard;
	}
	ALBEDO = tone;
}
