shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, particle_trails;
// A fire spark (fx.gd `sparks`): a thin glowing trail, white-gold as it leaves the logs, cooling to red, its tail dimmer than its
// head, guttering a little on the way. Colours go over 1 so the glow pass blooms them.
varying flat float v_flick;

void vertex() {
	float id = float(INSTANCE_ID);
	v_flick = 0.7 + 0.3 * sin(TIME * (19.0 + fract(id * 0.618) * 17.0) + id * 2.4);
}

void fragment() {
	float head = 1.0 - UV.y;
	ALBEDO = COLOR.rgb * v_flick * (0.25 + 0.75 * head * head);
	ALPHA = COLOR.a;
}
