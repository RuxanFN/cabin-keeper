shader_type spatial;
// The village's lit things (fishing_village.gd): the rooms behind the windows (painted per vertex), the lamps' flames, the embers.
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float level = 1.0;
#include "mist.gdshaderinc"

void fragment() {
	ALBEDO = COLOR.rgb * tint * level;
	ALPHA = 1.0;
	FOG = vec4(ck_mist.rgb, 0.85 * mist_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y));   // lit: it carries a little farther
}
