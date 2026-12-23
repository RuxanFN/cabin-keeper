shader_type spatial;
// The village's trodden paths (build_road.py Village_paths): snow packed grey-blue by boots, the middle hollowed and shinier, crumbs
// and a soft ragged edge into the untouched snow. UV.x runs across, UV.y is metres along.
render_mode cull_disabled, depth_draw_never;
#include "res://shaders/water.gdshaderinc"
varying vec3 wp;

// render_priority -1 (mountain_road.gd): over the valley's snow, which draws at -2
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float n = wq_noise(wp.xz * 1.3).x + wq_noise(wp.xz * 4.1).x * 0.5;
	float crumbs = wq_noise(wp.xz * 11.0).x;
	float worn = smoothstep(0.95, 0.35, x + n * 0.45);
	// boot prints: ovals, left and right of the middle, a pace apart
	vec2 c = vec2((UV.x - 0.5) * 5.0, UV.y / 0.62);
	float row = floor(c.y);
	vec2 f = vec2(c.x - (mod(row, 2.0) * 2.0 - 1.0) * 0.42 - (wq_hash(vec2(row, 3.0)) - 0.5) * 0.5, fract(c.y) - 0.5);
	float print_ = smoothstep(1.0, 0.55, length(f / vec2(0.26, 0.25)));
	vec3 col = mix(vec3(0.80, 0.85, 0.93), vec3(0.60, 0.66, 0.76), worn * 0.8);
	col *= 1.0 - print_ * 0.16 - max(crumbs, 0.0) * 0.14;
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.62, worn);
	vec3 g = vec3(wq_noise(wp.xz * 11.0).yz * 0.05 + wq_noise(wp.xz * 4.1).yz * 0.05, 0.0);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz);
	ALPHA = smoothstep(0.0, 0.5, worn) * 0.92 * smoothstep(1.0, 0.8, x);
}
