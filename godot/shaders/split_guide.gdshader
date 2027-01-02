shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// What is drawn on the end of the log on the block (split_view.gd): a sage ring (a good split), a gold spot (a perfect one), the line
// the blade will come down on, and the crack the blows so far have opened. Lengths are in the log's radius; x to the right, y toward the keeper.
uniform vec2 spot = vec2(0.0);       // the gold spot's middle
uniform vec2 rings = vec2(0.2, 0.44); // how far round it is perfect, and good
uniform vec2 blade = vec2(0.0);
uniform float grain = 1.57;          // the way the blade's edge lies, radians
uniform float show = 0.0;            // the ring, the spot and the line
uniform float crack = 0.0;           // 0 none .. 1 right through
uniform float crack_turn = 1.57;
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.20);
uniform vec3 sage : source_color = vec3(0.57, 0.68, 0.47);
uniform vec3 cream : source_color = vec3(1.0, 0.93, 0.78);
uniform vec3 split : source_color = vec3(0.09, 0.05, 0.03);
const float EDGE = 1.05;             // split_view.gd: the plane is this much bigger than the log's end

void over(inout vec4 c, vec3 col, float a) {
	c = vec4(mix(c.rgb, col, a / max(a + c.a * (1.0 - a), 1e-4)), a + c.a * (1.0 - a));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * EDGE;
	float px = fwidth(p.x) + 0.004;
	float on = 1.0 - smoothstep(0.93 - px, 0.93 + px, length(p));
	vec4 c = vec4(0.0);
	// the crack: open at the middle, a hair at both ends, wandering with the grain
	vec2 w = vec2(cos(crack_turn), sin(crack_turn));
	float u = dot(p, w);
	float v = dot(p, vec2(-w.y, w.x)) + 0.035 * sin(u * 9.0) + 0.018 * sin(u * 23.0 + 1.0);
	float half_len = crack * 0.95;
	float wide = 0.085 * crack * (1.0 - smoothstep(0.0, 1.0, abs(u) / max(half_len, 1e-3)));
	over(c, split, step(0.01, crack) * (1.0 - smoothstep(wide, wide + px, abs(v))) * step(abs(u), half_len));
	if (show > 0.0) {
		float d = length(p - spot);
		float pulse = 0.5 + 0.5 * sin(TIME * 4.0);
		over(c, sage, 0.20 * show * (1.0 - smoothstep(rings.y - px, rings.y + px, d)));
		over(c, sage, 0.95 * show * (1.0 - smoothstep(0.022, 0.022 + px, abs(d - rings.y))));
		over(c, gold, (0.25 + 0.2 * pulse) * show * (1.0 - smoothstep(rings.x, rings.x * 1.45, d)));
		over(c, gold, 0.95 * show * (1.0 - smoothstep(rings.x - px, rings.x + px, d)));
		vec2 g = vec2(cos(grain), sin(grain));
		float along = dot(p - blade, g) / 0.42;
		float off = abs(dot(p - blade, vec2(-g.y, g.x)));
		float taper = max(0.0, 1.0 - along * along);
		float near = length(blade - spot);
		vec3 line = near <= rings.x ? vec3(1.0) : cream;
		over(c, split, 0.75 * show * step(0.001, taper) * (1.0 - smoothstep(0.065 * taper, 0.065 * taper + px, off)));
		over(c, line, show * step(0.001, taper) * (1.0 - smoothstep(0.030 * taper, 0.030 * taper + px, off)));
	}
	ALBEDO = c.rgb;
	ALPHA = c.a * on;
}
