shader_type spatial;
// The village's lit things (fishing_village.gd): the rooms behind the windows (painted per vertex), the lamps' flames, the embers.
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float level = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb * tint * level;
	ALPHA = 1.0;
	FOG = vec4(0.0);
}
