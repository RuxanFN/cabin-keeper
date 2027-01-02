shader_type spatial;
// One burst of a firework (scripts/fireworks.gd), all of its stars in one mesh. Each star is a ribbon whose every point works out for itself where the star was
// `along` of its tail ago: thrown out, slowed by the air, falling. VERTEX is the speed it was thrown at, UV (across, along), COLOR (chance, late / 2, size / 2, inner).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float age = 0.0;
uniform vec3 outer : source_color = vec3(1.0);
uniform vec3 inner : source_color = vec3(1.0);
uniform float drag = 1.7;
uniform float fall = 1.6;
uniform float tail = 0.3;
uniform float life = 2.6;
uniform float thick = 0.05;
uniform float crackle = 0.0;
uniform float power = 5.0;
varying vec3 v_col;
varying float v_on;

vec3 went(vec3 v, float t) {
	float e = (1.0 - exp(-drag * t)) / drag;
	return v * e + vec3(0.0, -fall, 0.0) * (t - e) / drag;
}

float chance(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	float seed = COLOR.r;
	float mine = life * (0.78 + 0.30 * seed);
	float t = age - COLOR.g * 2.0;
	float s = max(t - UV.y * tail * (0.7 + 0.5 * seed), 0.0);
	vec3 p = went(VERTEX, s);
	vec3 at = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 way = normalize(went(VERTEX, s + 0.03) - p + vec3(0.0001));
	vec3 eye = CAMERA_POSITION_WORLD - at;
	float w = COLOR.b * 2.0 * max(thick, length(eye) * 0.0040) * (1.0 - UV.y * 0.8);
	at += normalize(cross(way, eye)) * (UV.x * 2.0 - 1.0) * w;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float q = t / mine;
	float on = step(0.0, t) * (1.0 - smoothstep(0.62, 1.0, q));
	float pop = step(0.62, chance(seed * 7.0 + floor(age * 24.0))) * 5.0 * smoothstep(0.30, 0.42, q) * (1.0 - smoothstep(0.92, 1.0, q));
	on = mix(on, on * (1.0 - smoothstep(0.28, 0.45, q)) + pop, crackle);
	vec3 c = mix(outer, inner, step(0.5, COLOR.a));
	v_col = mix(vec3(1.0, 0.94, 0.82), c, smoothstep(0.0, 0.16, t) * (1.0 - 0.7 * crackle * smoothstep(0.3, 0.4, q)));
	v_on = on * power * (0.75 + 0.5 * seed);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float back = 1.0 - UV.y;
	ALBEDO = v_col * v_on * exp(-x * x * 4.0) * (1.0 - x * x) * back * (0.35 + 0.65 * back * back);
}
