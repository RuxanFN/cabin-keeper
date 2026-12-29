shader_type canvas_item;
// Your own eyelids closing (bed_climb.gd): two soft curved edges meeting a little under the middle.

uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dark : source_color = vec3(0.03, 0.03, 0.06);

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float open = 1.35 * (1.0 - shut) * (1.0 - 0.5 * x * x) - 0.06 * shut;
	float y = abs(UV.y - 0.54);
	float soft = 0.05 + 0.10 * shut;
	COLOR = vec4(dark, max(smoothstep(open - soft, open + 0.01, y) * smoothstep(0.0, 0.08, shut), smoothstep(0.9, 1.0, shut)));
}
