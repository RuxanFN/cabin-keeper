shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Frost on a window pane: grows in from the frame, ragged and sparkly (1.0's makeFrost/frostPattern, simplified).
// `level` 0 = clear glass, 1 = frozen over. Wiping (a later PR) will drive `level` per window.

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
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)) * 2.0;
	float e = edge + (fbm(UV * 9.0) - 0.5) * 0.5;
	float reach = level * 1.15;
	float a = 1.0 - smoothstep(reach - 0.1, reach, e);
	a *= 0.55 + 0.45 * vnoise(UV * 70.0);
	ALBEDO = tint;
	ALPHA = a * 0.88 * step(0.001, level);
}
