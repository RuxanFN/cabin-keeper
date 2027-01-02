shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// The truck's headlights on the minimap (MinimapWorld._headlights): the corners' colour, as strong as their alpha, on only after dark.
uniform float lit = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * COLOR.a * lit;
}
