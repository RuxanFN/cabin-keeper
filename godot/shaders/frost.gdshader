shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Frost on a window pane: each pane has its own pattern of small overlapping crystals (assets/frost_ferns.png, three side by side,
// drawn by tools/frost_ferns.py), shown where `cells` says there is frost. The ice is clear: what you see is the light on the slopes
// of its ridges (red, green) and the shade behind them. Alpha is how soon each crystal grows, so they come one by one, whole.
// `cells` is the 40x40 coverage map frost.gd keeps per window (grown from the frame, wiped under the cloth).
// `level` is only for a pane with no map: 0 = clear glass, 1 = frozen over.

uniform sampler2D ferns : filter_linear_mipmap, repeat_disable;   // read raw
uniform sampler2D cells : filter_linear, repeat_disable;
uniform bool use_cells = false;
uniform int pat = 0;
uniform float wide = 1.0;   // the pane's width over its height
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
	// a wide window has three panes across: a piece of its own for each, meeting behind the bars, not one picture pulled wide
	float col = wide > 1.3 ? min(floor(UV.x * 3.0), 2.0) : 0.0;
	float across = wide > 1.3 ? (UV.x - col / 3.0) * min(wide, 3.0) : UV.x;
	vec2 uv = vec2((clamp(across, 0.002, 0.998) + float((pat + int(col)) % 3)) / 3.0, UV.y);
	vec4 ice = texture(ferns, uv);   // slope across, slope down, thickness, how soon
	float from = 1.0 - cover * 1.05;
	float body = smoothstep(0.12, 0.40, ice.b) * smoothstep(from, from + 0.06, ice.a) * smoothstep(0.0, 0.08, cover);
	float lit = dot(ice.rg - 0.5, vec2(0.55, 0.84)) * 4.4;   // from above, to the left
	float up = clamp(lit, 0.0, 1.0);
	float down = clamp(-lit, 0.0, 1.0);
	ALBEDO = mix(mix(tint * 0.8, vec3(0.93, 0.97, 1.0), up), vec3(0.10, 0.17, 0.27), down * 0.85);
	ALPHA = min(1.0, body * (0.18 + 0.74 * up + 0.46 * down));
}
