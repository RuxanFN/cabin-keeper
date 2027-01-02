shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A hooked fish seen from above through the water (fish_fight.gd): nose toward +U, its tail beating.

uniform float beat = 0.0;
uniform float near = 0.0;    // 0 deep and far .. 1 at the top
uniform float gold = 0.0;
uniform float light = 1.0;   // the lake is brighter than the pond under its ice

void fragment() {
	vec2 q = vec2(UV.x - 0.5, (UV.y - 0.5) * 0.5);
	float t = clamp(0.48 - q.x, 0.0, 1.0);        // 0 the nose .. 1 past the tail
	q.y += sin(beat - t * 5.0) * 0.075 * t * t;
	float soft = mix(0.030, 0.012, near);
	float wide = 0.095 * pow(max(sin(pow(min(t / 0.78, 1.0), 0.62) * 3.05), 0.0), 0.75) + 0.006;
	float body = (1.0 - smoothstep(wide - soft, wide + soft, abs(q.y))) * smoothstep(0.0, 0.03, t) * smoothstep(0.80, 0.76, t);
	float fork = (t - 0.72) * 0.55 + 0.008;
	float tail = smoothstep(0.71, 0.75, t) * smoothstep(0.96, 0.92, t - abs(q.y) * 0.5) * (1.0 - smoothstep(fork - soft, fork + soft, abs(q.y)));
	float fins = smoothstep(0.05, 0.02, length(vec2(q.x - 0.14, abs(q.y) - 0.11) * vec2(0.6, 1.0)));
	float a = max(body, max(tail, fins * 0.8));
	float back = body * (1.0 - smoothstep(0.0, wide, abs(q.y)));
	vec3 dark = vec3(0.004, 0.012, 0.018);
	vec3 pale = mix(vec3(0.16, 0.26, 0.27), vec3(0.75, 0.42, 0.08), gold);
	ALBEDO = mix(pale * light * (0.6 + 0.5 * near), dark, back * 0.5);   // its flanks catch the light, its back is dark
	ALPHA = a * mix(0.7, 0.95, near);
}
