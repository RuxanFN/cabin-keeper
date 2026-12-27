// A clay model with snow on it (clay.gdshader, clay_vista.gdshader): its snow is the one snow (snow_core.gdshaderinc), not paint.
#include "res://shaders/snow_core.gdshaderinc"

const float LOW = 0.65;   // snow under this in the model's own space lies on the ground, not on a roof (tools/bake_clay_snow.py)

// Turns the painted colour c into that of the snow over it, by `k` = clay_snow(c). w: the world point, ground: LOW, n: the world normal, which
// comes back with the snow's relief in it.
void clay_to_snow(float k, vec3 w, bool ground, vec3 eye, inout vec3 c, inout vec3 n, inout float rgh, out vec3 glow) {
	vec3 sw = (snow_inn_inv * vec4(w, 1.0)).xyz;
	vec3 alb, tilt;
	float pressed, td;
	snow_surface(SNOW * mix(1.0, clamp(c.b / 0.9387, 0.0, 1.0), 0.6), w, sw, eye, ground, 1.0, 0.5, alb, tilt, pressed, td);
	n = normalize(n + tilt * k * (ground ? 1.0 : 0.35));   // the ground's wind ripples would fold a roof like cloth
	glow = snow_glow(alb, sw, n.y) * k;
	c = mix(c, alb, k);
	rgh = mix(rgh, mix(1.0, 0.5, pressed), k);
}

// How far a clay vertex at world w goes down with the trail there: only the snow does.
float clay_dent(sampler2D tex, vec2 uv, vec3 w) {
	float any = 0.0;
	float d = trail_at(w.xz, any);
	return d == 0.0 ? 0.0 : d * clay_snow(textureLod(tex, uv, 0.0).rgb);
}

// Godot's own Burley and GGX, for the clay: a shader with a light() of its own (the snow needs one) gets none of the built-in light.
void clay_light(vec3 n, vec3 v, vec3 l, vec3 albedo, float rgh, float metal, float f0d, out vec3 diff, out float spec_dg, out vec3 spec_f) {
	vec3 h = normalize(v + l);
	float nl = clamp(dot(n, l), 0.0, 1.0);   // never over 1: pow() of a negative below is NaN, and the bloom made a flare of that pixel
	float nv = clamp(dot(n, v), 0.0001, 1.0);
	float nh = clamp(dot(n, h), 0.0, 1.0);
	float lh = clamp(dot(l, h), 0.0, 1.0);
	float fd = 2.0 * lh * lh * rgh - 0.5;
	diff = vec3((1.0 + fd * pow(1.0 - nv, 5.0)) * (1.0 + fd * pow(1.0 - nl, 5.0)) * nl / PI * (1.0 - metal));
	float a = max(rgh * rgh, 0.001);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	spec_dg = nl * a * a / (PI * d * d) * 0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 0.0001);
	vec3 f0 = mix(vec3(f0d), albedo, metal);
	spec_f = f0 + (vec3(clamp(50.0 * f0.g, metal, 1.0)) - f0) * pow(1.0 - lh, 5.0);
}
