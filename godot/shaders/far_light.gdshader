shader_type spatial;
// A light far off on the mountains (peak_life.gd): a lookout's lamp, a cabin window, a car's headlights. A few pixels across
// whatever the distance (size_px), additive, soft at the edge.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.7, 0.35);
uniform float energy = 1.0;
uniform float size_px = 5.0;

void vertex() {
	vec4 c = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0));
	c.xy += VERTEX.xy * 2.0 * size_px / VIEWPORT_SIZE * c.w;
	POSITION = c;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = color * energy;
	ALPHA = smoothstep(1.0, 0.0, r) * (0.35 + 0.65 * smoothstep(0.5, 0.0, r));
}
