shader_type canvas_item;
// A CSS radial-gradient(ellipse RX RY at CX CY, c0, c1 s1, c2 s2) over the control: 1.0's `.gm`, `.title`, `.convo::before` washes.
// Stops are fractions of the ellipse radius; past the last stop the colour stays at c2. `linear_*` adds a 180deg gradient from
// transparent at `lin_from` (0..1 of the height) to `lin_to_col` at the bottom (the title's `linear-gradient(180deg, transparent 55%, rgba(...))`).
uniform vec2 center = vec2(0.5, 0.48);
uniform vec2 radii = vec2(0.6, 0.85);
uniform vec4 c0 : source_color = vec4(0.055, 0.035, 0.027, 0.86);
uniform vec4 c1 : source_color = vec4(0.055, 0.035, 0.027, 0.66);
uniform vec4 c2 : source_color = vec4(0.055, 0.035, 0.027, 0.42);
uniform float s1 = 0.55;
uniform float s2 = 1.0;
uniform float lin_from = 1.0;
uniform vec4 lin_col : source_color = vec4(0.043, 0.031, 0.039, 0.55);

varying vec4 tint;   // the fade

void vertex() {
	tint = COLOR;
}

void fragment() {
	float d = length((UV - center) / radii);
	vec4 c = d < s1 ? mix(c0, c1, d / s1) : mix(c1, c2, clamp((d - s1) / max(s2 - s1, 0.0001), 0.0, 1.0));
	// premultiplied-style blend of the two layers (radial on top of the linear one)
	vec4 lin = vec4(lin_col.rgb, lin_col.a * clamp((UV.y - lin_from) / max(1.0 - lin_from, 0.0001), 0.0, 1.0));
	float a = c.a + lin.a * (1.0 - c.a);
	vec3 rgb = a > 0.0 ? (c.rgb * c.a + lin.rgb * lin.a * (1.0 - c.a)) / a : vec3(0.0);
	COLOR = vec4(rgb, a) * tint;
}
