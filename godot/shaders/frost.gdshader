shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Frost on a window pane (1.0's makeFrost/frostPattern/drawFrost, as a shader). `cells` is the 40x40 coverage map frost.gd
// keeps per window (grown from the frame, wiped under the cloth); the shader adds milky haze, crystals and sparkle on top.
// `level` is only for a pane with no map: 0 = clear glass, 1 = frozen over.

uniform sampler2D cells : filter_linear, repeat_disable;
uniform bool use_cells = false;
uniform float level : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tint : source_color = vec3(0.93, 0.96, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p *= 2.1;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	float cover;
	if (use_cells) {
		cover = clamp(texture(cells, UV).r * 1.4, 0.0, 1.0);
	} else {
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)) * 2.0;
		float e = edge + (fbm(UV * 9.0) - 0.5) * 0.5;
		cover = (1.0 - smoothstep(level * 1.15 - 0.1, level * 1.15, e)) * step(0.001, level);
	}
	float ridge = 1.0 - abs(2.0 * fbm(UV * 16.0) - 1.0);   // thin bright veins: the ferns
	float body = 0.4 + 0.6 * smoothstep(0.72, 0.95, ridge);
	body *= 0.55 + 0.45 * vnoise(UV * 70.0);
	ALBEDO = tint;
	ALPHA = cover * body * 0.9;
}
