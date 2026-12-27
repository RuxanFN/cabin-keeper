shader_type spatial;
// The mouth of the mine's shaft (crystal_mine.gd): the ground is one sheet with no hole in it, so this disc lies just over it and wipes it out of the
// picture there. What is nearer than the disc stays; the shaft's boards and the cage are drawn after it, down into the hole.
render_mode unshaded, cull_back, depth_test_disabled, depth_draw_always, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void fragment() {
	if (texture(depth_tex, SCREEN_UV).r > FRAGCOORD.z + 0.00002) {
		discard;
	}
	ALBEDO = vec3(0.004, 0.004, 0.008);
	ALPHA = 1.0;
	DEPTH = 0.0;
	FOG = vec4(0.0);
}
