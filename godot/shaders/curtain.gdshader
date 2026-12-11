shader_type spatial;
render_mode cull_disabled;
// The inn curtains: Curtain/CurtainD's flat wool, plus a draught sway. `draught` (-1..1, from CurtainStir) swings the cloth into the
// room; the hem moves most and the rod end not at all, with a slow ripple along the width so it hangs in folds, not as a board.
uniform vec4 base_color : source_color = vec4(.39, .056, .028, 1.0);
uniform float draught = 0.0;
uniform float flutter = 0.0;   // how much the cloth ripples (the pulse's size)

void vertex() {
	float h = clamp(-VERTEX.y / 1.22, 0.0, 1.0);
	float w = h * h;
	VERTEX.z += (draught * .16 + sin(VERTEX.x * 5.0 + TIME * 3.1) * .035 * flutter) * w;
	VERTEX.x += sin(TIME * 2.3 + VERTEX.y * 2.0) * .012 * flutter * w;
}

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = .95;
	SPECULAR = .2;
	RIM = .3;
	RIM_TINT = .7;
}
