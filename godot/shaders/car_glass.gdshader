shader_type spatial;
// Godot's glTF import puts UV.y = 0 at the top of the pane, so `vu` (1 - UV.y) runs up it.
// The keeper's car glass (Windshield, RearGlass) with snow settling on it (car_parts.gd). UV: u across, v up the pane.
// Each wiper (up to two) clears a fan round its pivot: inside it the snow is `fresh` (what has fallen since the last
// stroke) where the blade has already passed this stroke (angle < `sweep`), `old` where it has not yet.

uniform vec3 glass : source_color = vec3(0.118, 0.165, 0.2);
uniform float snow = 0.0;          // 0..1 on the unwiped glass
uniform vec2 size = vec2(1.28, 0.58);   // the pane in metres (u, v)
uniform vec2 pivot0 = vec2(0.08, 0.04); // wiper pivots in metres on the pane
uniform vec2 pivot1 = vec2(0.61, 0.04);
uniform int wipers = 2;
uniform float blade = 0.40;
uniform float fresh = 0.0;
uniform float old = 0.0;
uniform float sweep = 0.0;          // how far round the blade has gone this stroke (rad from +u toward +v)
uniform float span = 1.6;           // the whole fan

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float wiped(vec2 m, vec2 pv) {   // -1 outside the fan, else the snow there
	vec2 d = m - pv;
	float a = atan(d.y, d.x);
	if (length(d) > blade + 0.02 || a < -0.05 || a > span + 0.05) return -1.0;
	return a < sweep ? fresh : old;
}

void fragment() {
	float vu = 1.0 - UV.y;
	vec2 m = vec2(UV.x, vu) * size;
	float amt = snow;
	float w = wiped(m, pivot0);
	if (wipers > 1) { float w1 = wiped(m, pivot1); if (w1 >= 0.0) w = w < 0.0 ? w1 : min(w, w1); }
	if (w >= 0.0) amt = w;
	amt *= 1.0 + 0.6 * (1.0 - vu);             // it banks up at the foot of the pane
	float n = noise(m * 9.0) * 0.6 + noise(m * 23.0) * 0.4;
	float cover = smoothstep(n - 0.12, n + 0.12, amt * 1.1);
	ALBEDO = mix(glass, vec3(0.93, 0.95, 0.98), cover);
	ROUGHNESS = mix(0.05, 0.85, cover);
	SPECULAR = mix(0.6, 0.3, cover);
	METALLIC = 0.0;
	ALPHA = mix(0.62, 1.0, cover);   // the bare glass is as see-through as the model's CarGlass
}
