shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Frost on a window pane, as 1.0 draws it (makeFrost/frostPattern/drawFrost): each pane has its own fern pattern
// (assets/frost_ferns.png, three 128 px patterns side by side, baked from 1.0's own canvas code by tools/frost_ferns.html:
// fine branching ferns grown in from the frame over a faint .35 haze), shown where `cells` says there is frost.
// `cells` is the 40x40 coverage map frost.gd keeps per window (grown from the frame, wiped under the cloth).
// `level` is only for a pane with no map: 0 = clear glass, 1 = frozen over.

uniform sampler2D ferns : filter_linear_mipmap, repeat_disable;   // grey = 1.0's canvas alpha, read raw
uniform sampler2D cells : filter_linear, repeat_disable;
uniform bool use_cells = false;
uniform int pat = 0;
uniform float level : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tint : source_color = vec3(0.62, 0.75, 1.0);   // 1.0 0xEEF5FF, as it ends up on screen there (cool blue-white) after 2.0's warm grading

void fragment() {
	float cover;
	if (use_cells) {
		cover = texture(cells, UV).r;
	} else {   // the same ragged rim-in as frost.gd's cells, for panes with no map
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)) * 2.0;
		cover = clamp((level - edge * 0.9) * 3.0, 0.0, 1.0);
	}
	vec2 uv = vec2((clamp(UV.x, 0.002, 0.998) + float(pat % 3)) / 3.0, UV.y);
	ALBEDO = tint;
	ALPHA = texture(ferns, uv).r * min(1.0, cover * 1.4);
}
