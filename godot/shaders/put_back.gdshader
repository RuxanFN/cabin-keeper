shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// A tool's shape where it goes back (scripts/put_back.gd): buttery gold at its edges, hardly there in the middle, breathing slowly.
uniform vec3 gold : source_color = vec3(0.91, 0.725, 0.42);

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	ALBEDO = gold;
	ALPHA = (0.16 + 0.55 * edge) * (0.8 + 0.2 * sin(TIME * 2.6));
}
