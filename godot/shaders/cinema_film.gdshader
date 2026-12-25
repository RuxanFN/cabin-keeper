shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Snowed In, on the screen of the Falls Picture House (cinema.gd): an old warm-grey film of a moose walking past a lit cabin in the snow.

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float blob(vec2 p, vec2 c, vec2 r) { return length((p - c) / r) - 1.0; }
float bar(vec2 p, vec2 a, vec2 b, float w) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - w; }
float hill(float x, float s) { return 0.10 * sin(x * 1.7 + s) + 0.05 * sin(x * 4.1 + s * 2.3); }

float moose(vec2 p, float t) {   // facing right, its feet at y 0
	float d = min(blob(p, vec2(0.0, 0.30), vec2(0.19, 0.10)), blob(p, vec2(0.12, 0.36), vec2(0.10, 0.09)));
	d = min(d, min(bar(p, vec2(0.14, 0.36), vec2(0.25, 0.44), 0.040), bar(p, vec2(0.25, 0.45), vec2(0.35, 0.39), 0.034)));
	for (int i = 0; i < 4; i++) {
		float x = -0.13 + 0.085 * float(i);
		float s = 0.045 * sin(t * 4.0 + float(i) * 2.4);
		d = min(d, bar(p, vec2(x, 0.27), vec2(x + s, 0.0), 0.017));
	}
	for (int i = 0; i < 4; i++) { d = min(d, bar(p, vec2(0.22, 0.50), vec2(0.11 + 0.065 * float(i), 0.62 + 0.015 * float(i % 2)), 0.014)); }
	return min(d, bar(p, vec2(0.12, 0.555), vec2(0.30, 0.565), 0.018));
}

void fragment() {
	float t = floor(TIME * 18.0) / 18.0;   // eighteen frames a second
	vec2 p = vec2((UV.x - 0.5) * 2.2, 1.0 - UV.y);
	p.y += 0.003 * (hash(vec2(t, 1.0)) - 0.5);
	float e = fwidth(p.y) * 1.5;
	float v = mix(0.62, 0.34, p.y);
	v = mix(v, 0.90, smoothstep(0.075 + e, 0.075, length(p - vec2(-0.62, 0.80))));
	v = mix(v, 0.50, smoothstep(e, -e, p.y - 0.52 - hill(p.x + t * 0.02, 1.0)));
	v = mix(v, 0.68, smoothstep(e, -e, p.y - 0.36 - hill(p.x + t * 0.05, 4.0)));
	vec2 c = vec2(mod(1.6 - t * 0.09, 3.4) - 1.7, 0.24);   // the cabin drifts by
	vec2 q = p - c;
	float roof = max(abs(q.x) * 0.62 + q.y - 0.40, 0.20 - q.y);
	v = mix(v, 0.20, smoothstep(e, -e, max(abs(q.x) - 0.20, max(-q.y, q.y - 0.22))));
	v = mix(v, 0.93, smoothstep(e, -e, roof));
	float window_ = smoothstep(e, -e, max(abs(abs(q.x) - 0.09) - 0.035, abs(q.y - 0.12) - 0.04));
	v = mix(v, 1.0, window_);
	v = mix(v, 0.86, smoothstep(e, -e, p.y - 0.20 - 0.4 * hill(p.x + t * 0.09, 2.0)));
	v = mix(v, 0.10, smoothstep(e * 1.2, -e * 1.2, moose((p - vec2(0.05, 0.11 + 0.008 * abs(sin(t * 4.0)))) / 0.85, t)));
	for (int l = 0; l < 3; l++) {   // snow
		float s = 9.0 + 5.0 * float(l);
		vec2 g = p * s + vec2(t * 0.8 + float(l) * 3.7, t * (3.4 - 0.5 * float(l)));
		vec2 id = floor(g);
		vec2 o = vec2(hash(id), hash(id + 7.3)) * 0.6 + 0.2;
		v = mix(v, 1.0, 0.8 * smoothstep(0.10, 0.05, length(fract(g) - o)) * step(0.45, hash(id + 3.1)));
	}
	v *= 0.94 + 0.08 * hash(vec2(t, 5.0));                                                         // the lamp's flicker
	v += 0.06 * (hash(floor(UV * vec2(440.0, 200.0)) + t) - 0.5);                                 // grain
	v += 0.25 * smoothstep(0.0012, 0.0, abs(UV.x - hash(vec2(floor(t * 3.0), 2.0)))) * step(0.6, hash(vec2(floor(t * 3.0), 9.0)));   // a scratch
	v *= smoothstep(0.0, 0.03, UV.x) * smoothstep(1.0, 0.97, UV.x) * smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.95, UV.y);
	vec3 col = v * mix(vec3(0.80, 0.84, 0.95), vec3(1.0, 0.93, 0.80), clamp(v, 0.0, 1.0));
	ALBEDO = mix(col, vec3(1.0, 0.72, 0.34), 0.7 * window_ * step(0.0, moose((p - vec2(0.05, 0.11)) / 0.85, t))) * 0.95;
}
