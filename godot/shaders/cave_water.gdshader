shader_type spatial;
// The lake under Glimmer Hollow: still, dark and clear, with slow rings from the drips. The crystals' light comes up out of it.
render_mode cull_disabled;
uniform vec3 deep : source_color = vec3(0.03, 0.10, 0.17);
uniform vec3 shine : source_color = vec3(0.25, 0.55, 0.75);
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float drip(vec2 p, vec2 at, float period, float off) {
	float t = fract(TIME / period + off);
	float d = length(p - at);
	float r = t * 4.5;
	return sin((d - r) * 9.0) * exp(-pow((d - r) * 2.2, 2.0)) * (1.0 - t);
}

float height(vec2 p) {
	vec2 q = fract(p / 9.0) * 9.0;
	return drip(q, vec2(2.0, 6.5), 5.3, 0.1) + drip(q, vec2(6.2, 3.0), 7.1, 0.45) + drip(q, vec2(4.6, 7.4), 9.7, 0.8) + 0.12 * sin(p.x * 1.7 + TIME * 0.5) * sin(p.y * 2.1 - TIME * 0.4);
}

void fragment() {
	vec2 e = vec2(0.03, 0.0);
	float h = height(w.xz);
	vec3 n = normalize(vec3((h - height(w.xz + e.xy)) * 0.7, 1.0, (h - height(w.xz + e.yx)) * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = deep;
	EMISSION = shine * (0.04 + 0.22 * f);
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
	ALPHA = mix(0.55, 0.92, f);
}
