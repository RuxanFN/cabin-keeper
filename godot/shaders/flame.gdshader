shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// 1.0's hearth flame: a teardrop shell bent by noise, stretched by flicker, white-gold root to deep orange tip.
uniform float uPower = 1.0;
uniform float uSeed = 0.0;
uniform float uCore = 0.0;
varying float vH;
varying float vEdge;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise3(vec3 x) {
	vec3 p = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n = p.x + p.y * 57.0 + 113.0 * p.z;
	return mix(mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y),
			mix(mix(hash(n + 113.0), hash(n + 114.0), f.x), mix(hash(n + 170.0), hash(n + 171.0), f.x), f.y), f.z);
}

void vertex() {
	vec3 p = VERTEX;
	float h = clamp(p.y, 0.0, 1.0);
	vH = h;
	float t = TIME * (1.8 + fract(uSeed * 3.7));
	p.x += (noise3(vec3(h * 2.5 - t * 1.6, uSeed * 7.0, t * 0.5)) - 0.5) * 0.9 * h * h;
	p.z += (noise3(vec3(uSeed * 3.0, h * 2.5 - t * 1.3, t * 0.4)) - 0.5) * 0.6 * h * h;
	float w = 1.0 + (noise3(vec3(h * 4.0 - t * 2.5, uSeed, 0.0)) - 0.5) * 0.5 * h;
	p.xz *= w;
	p.y *= (0.75 + noise3(vec3(t * 1.7, uSeed * 11.0, 1.0)) * 0.5) * uPower;
	vec3 mv = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 n = MODELVIEW_NORMAL_MATRIX * NORMAL;
	float ln = length(n);
	float lv = length(mv);
	vEdge = (ln > 1e-5 && lv > 1e-5) ? clamp(abs(dot(n / ln, -mv / lv)), 0.0, 1.0) : 0.0;
	VERTEX = p;
}

void fragment() {
	vec3 root = vec3(1.0, 0.8, 0.38);
	vec3 mid = vec3(1.0, 0.5, 0.12);
	vec3 tip = vec3(0.8, 0.18, 0.04);
	vec3 c = mix(root, mid, smoothstep(0.0, 0.45, vH));
	c = mix(c, tip, smoothstep(0.45, 1.0, vH));
	c = mix(c, vec3(1.0, 0.9, 0.6), uCore * (1.0 - vH) * 0.8);
	float a = pow(max(vEdge, 1e-4), 1.6) * (1.0 - smoothstep(0.5, 1.0, vH)) * smoothstep(0.0, 0.08, vH);
	a = clamp(a * (0.7 + uCore * 0.25), 0.0, 1.0);
	ALBEDO = clamp(c * 1.1, 0.0, 2.0) * a;
	ALPHA = 1.0;
}
