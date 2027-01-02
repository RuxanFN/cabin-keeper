shader_type spatial;
render_mode unshaded, cull_disabled, blend_mul, depth_draw_never;
stencil_mode read, write, compare_not_equal, 1;   // once a spot, however many leaves throw it
// The shadow of a miniature (minimap_mini.gdshader's next pass): itself laid flat on the ground, away from the same sun,
// and darkening what is there: snow, asphalt or ice.
uniform vec3 sun = vec3(0.50, 0.76, -0.42);
uniform vec3 tone : source_color = vec3(0.66, 0.74, 0.91);

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p.xz -= sun.xz / sun.y * max(p.y, 0.0);
	p.y = 0.36;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = tone;
}
