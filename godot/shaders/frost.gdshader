shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Frost on a window pane: each pane has its own pattern of feathery fronds (assets/frost_ferns.png, three side by side, drawn by
// tools/frost_ferns.py), shown where `cells` says there is frost. Its grey is how thick the ice is: the thickest shows first, so
// the fronds grow into the glass sharp-edged and the haze between them comes last.
// `cells` is the 40x40 coverage map frost.gd keeps per window (grown from the frame, wiped under the cloth).
// `level` is only for a pane with no map: 0 = clear glass, 1 = frozen over.

uniform sampler2D ferns : filter_linear_mipmap, repeat_disable;   // read raw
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
	float ice = texture(ferns, uv).r;
	float from = 1.0 - min(1.0, cover * 1.3);
	float a = smoothstep(from, from + 0.45, ice) * smoothstep(0.0, 0.12, cover);
	ALBEDO = mix(tint * 0.86, mix(tint, vec3(1.0), 0.55), smoothstep(0.45, 0.95, ice));   // thin ice blue, thick ice white
	ALPHA = a * mix(0.55, 0.95, ice);
}
