shader_type spatial;
// The hot tub's water (hot_tub.gd): milky, so nothing under it has to be there, with small rings where it bubbles and laps of its own.
// The engine lights it: the lantern, the stove, the moon and the northern lights glint in the ripples.
#include "res://shaders/water.gdshaderinc"
uniform float heat = 0.0;   // 0 cold .. 1 hot: more bubbles, a greener blue
uniform float radius = 0.95;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

// one bubble's ring at a time in each cell: the slope it gives the water
vec2 rings(vec2 p, float t) {
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		float f = t * (0.45 + 0.07 * float(i)) + float(i) * 0.37;
		float n = floor(f), age = fract(f);
		vec2 c = (vec2(wq_hash(vec2(n, float(i))), wq_hash(vec2(float(i) + 7.0, n))) - 0.5) * 1.3 * radius;
		vec2 d = p - c;
		float r = length(d) + 1e-4, w = (r - age * 0.5) / 0.035;
		sum += d / r * w * exp(-w * w) * (1.0 - age) * (1.0 - age);
	}
	return sum;
}

void fragment() {
	vec2 p = at.xz;
	float t = TIME;
	float px = length(fwidth(p));
	vec3 a = wq_noise(p * 3.2 + vec2(t * 0.16, -t * 0.11));
	vec3 b = wq_noise(p * 7.5 + vec2(-t * 0.28, t * 0.21));
	vec2 slope = (a.yz * 0.10 + b.yz * 0.065) * (1.0 - smoothstep(0.02, 0.10, px)) + rings(p, t) * 0.30 * heat;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	float rim = smoothstep(radius * 0.72, radius, length(p));
	vec3 milk = mix(vec3(0.20, 0.42, 0.47), vec3(0.24, 0.52, 0.52), heat);
	ALBEDO = mix(milk, milk * vec3(0.62, 0.55, 0.48), rim * 0.7) * (1.0 + 0.35 * a.x);   // the cedar's shade round the edge
	EMISSION = vec3(0.030, 0.085, 0.085) * heat * (1.0 - 0.55 * rim) * (1.0 + 0.9 * a.x);   // it holds the lantern's light as milk does
	ROUGHNESS = 0.24;
	SPECULAR = 0.3;
}
