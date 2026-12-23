shader_type spatial;
render_mode cull_back;
// The valley's lake (build_road.py Vista_lake): open dark water that never froze over, with a frozen shelf round its shore (Vista_shore).
// Lit by the engine so it mirrors what is round it: screen-space reflections (sky.gd), the valley's ReflectionProbe (mountain_road.gd).
// The mesh is a 1.25 m grid, so a low swell really lifts it; lake.gd `height` is the same sum, which is how the boats ride it.
// UV.x is metres from the shore / 100. On top of the swell: wind ripples (water.gdshaderinc), catspaw gusts, rings (a bite, a bobber,
// the pier's piles), and the wake behind a boat: two spreading crests with foam between, laid along the points in `wake`.

#include "res://shaders/water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
const int RINGS = 8;
const int WAKE = 32;
const int POSTS = 12;
uniform float now = 0.0;            // lake.gd's clock: the boats and the water must agree
uniform float swell_amp = 0.02;
uniform vec4 rings[RINGS];          // x, z, when, how strong
uniform vec4 wake[WAKE];            // x, z, when, how strong (0: a gap); the newest last
uniform vec4 wake_box = vec4(0.0);  // min x, min z, max x, max z of the live ones
uniform vec4 posts[POSTS];          // piles standing in the water: x, z, 1
uniform float haze_k = 0.15;
uniform float haze_max = 0.5;
varying vec3 wp;
varying float shore;

float vn(vec2 p) { return wq_noise(p).x + 0.5; }

// x the height, yz its slope (lake.gd `swell`)
vec3 swell(vec2 w) {
	const vec2 A = vec2(0.42, 0.26), B = vec2(-0.31, 0.66), C = vec2(1.07, -0.48);
	float a = dot(w, A) - now * 0.9, b = dot(w, B) - now * 1.15, c = dot(w, C) - now * 1.6;
	return swell_amp * vec3(0.5 * sin(a) + 0.32 * sin(b) + 0.18 * sin(c), 0.5 * cos(a) * A + 0.32 * cos(b) * B + 0.18 * cos(c) * C);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = UV.x * 100.0;
	VERTEX.y += swell(wp.xz).x * smoothstep(1.5, 5.0, shore);
}

// the ring round each pile and each splash: its slope
vec2 ring_slope(vec2 w) {
	vec2 g = vec2(0.0);
	for (int i = 0; i < POSTS; i++) {
		vec2 d = w - posts[i].xy;
		float r = length(d);
		if (posts[i].z > 0.5 && r < 2.6) {
			g += d / max(r, 0.01) * cos(r * 11.0 - now * 2.6) * exp(-r * 2.0) * 0.22;
		}
	}
	for (int i = 0; i < RINGS; i++) {
		float age = now - rings[i].z;
		if (rings[i].w <= 0.0 || age > 6.0) {
			continue;
		}
		vec2 d = w - rings[i].xy;
		float r = length(d);
		float front = age * 0.75;
		if (r < front + 0.6) {
			g += d / max(r, 0.01) * cos((r - front) * 16.0) * exp(-pow((r - front * 0.8) * 1.6, 2.0)) * exp(-age * 0.7) * rings[i].w * 0.5;
		}
	}
	return g;
}

// the wake at w: xy its slope, z the foam
vec3 wake_at(vec2 w) {
	if (w.x < wake_box.x || w.y < wake_box.y || w.x > wake_box.z || w.y > wake_box.w) {
		return vec3(0.0);
	}
	float best = 1e6, age = 0.0, str = 0.0;
	vec2 dir = vec2(0.0);
	for (int i = 1; i < WAKE; i++) {
		vec4 p = wake[i - 1], q = wake[i];
		if (p.w <= 0.0 || q.w <= 0.0) {
			continue;
		}
		vec2 s = q.xy - p.xy;
		float k = clamp(dot(w - p.xy, s) / max(dot(s, s), 1e-4), 0.0, 1.0);
		vec2 d = w - (p.xy + s * k);
		float l = dot(d, d);
		if (l < best) {
			best = l;
			dir = d;
			age = now - mix(p.z, q.z, k);
			str = mix(p.w, q.w, k);
		}
	}
	if (best > 1e5) {
		return vec3(0.0);
	}
	float lat = sqrt(best);
	float live = str * exp(-age * 0.34) * smoothstep(0.0, 0.25, age);
	float arm = 0.55 + age * 0.62;                       // how far out the crests have run
	float x = (lat - arm) * 4.2 / (1.0 + age * 0.12);
	float crest = exp(-x * x);
	vec2 out_ = dir / max(lat, 0.02);
	vec2 g = out_ * (-x * crest * 1.5 + cos((lat - arm) * 9.0) * exp(-abs(lat - arm) * 1.6) * 0.35 * step(lat, arm)) * live;
	float churn = vn(w * 5.0 + vec2(now * 0.6, -now * 0.4)) * 0.6 + vn(w * 13.0 - vec2(now * 0.9)) * 0.4;
	float mid = exp(-pow(lat / (0.34 + age * 0.16), 2.0)) * exp(-age * 0.55);   // the prop's boil down the middle
	float foam = smoothstep(0.42, 0.8, churn + mid * 0.5) * mid * 1.25 + smoothstep(0.5, 0.85, churn + crest * 0.25) * crest * exp(-age * 0.8) * 0.55;
	return vec3(g, clamp(foam * str, 0.0, 1.0));
}

void fragment() {
	vec2 w = wp.xz;
	float wk = wq_wind_k();
	// catspaws wander over the lake with the wind, more of them the harder it blows
	float gust = smoothstep(0.6 - 0.2 * wk, 0.78 - 0.15 * wk, vn(w * 0.06 - ck_wind.xz * now * 0.02 + vec2(now * 0.03, -now * 0.02)));
	vec3 r = wq_ripples(w, now, 0.35, length(fwidth(w)));
	vec3 wv = wake_at(w);
	vec3 sw = swell(w) * smoothstep(1.5, 5.0, shore);
	vec2 g = r.yz * (0.03 + 0.07 * wk + 0.05 * gust) + ring_slope(w) * 0.3 + wv.xy * 0.42 + sw.yz * 1.3;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));   // calm: a mirror of the far shore; the wind and its catspaws break it up
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// body: deep teal-black, a greener shelf in the shallows, light held in the swell's crests
	float edge = shore + (vn(w * 0.7) - 0.5) * 1.2;
	vec3 deep = vec3(0.010, 0.034, 0.050);
	vec3 mid = vec3(0.022, 0.070, 0.082);
	vec3 shallow = vec3(0.075, 0.140, 0.135);
	vec3 col = mix(mix(shallow, mid, smoothstep(1.2, 5.0, edge)), deep, smoothstep(4.0, 13.0, edge));
	col *= 0.9 + r.x * 0.3 + clamp(sw.x / max(swell_amp, 0.001), -1.0, 1.0) * 0.12;
	// stones and drowned ice showing dimly under the shelf's edge
	col = mix(col, vec3(0.13, 0.17, 0.17), smoothstep(0.58, 0.72, vn(w * 1.7 + 3.0)) * smoothstep(4.2, 1.8, edge) * 0.45);
	// slush along the shelf's edge, broken into pans that ride the ripples
	float pans = vn(w * 2.3 + vec2(sin(now * 0.12), cos(now * 0.1)) * 0.3);
	float lip = smoothstep(2.3, 1.75, shore + (pans - 0.5) * 1.1);
	float loose = smoothstep(0.66, 0.74, pans) * smoothstep(4.0, 2.2, shore) * 0.7;
	float ice = max(lip, loose);
	col = mix(col, vec3(0.62, 0.72, 0.8), ice * 0.85);
	col = mix(col, vec3(0.78, 0.87, 0.9), wv.z * 0.8);
	ALBEDO = col;
	float dry = max(ice, wv.z * 0.8);
	ROUGHNESS = mix(0.02 + 0.04 * wk + 0.05 * gust, 0.75, dry);
	SPECULAR = mix(0.45, 0.35, dry);   // less mirror: a pink dusk sky must not wash the dark water
	METALLIC = 0.0;
	EMISSION = vec3(0.004, 0.012, 0.024) * 0.3 * (1.0 - dry);   // holds a little light at night, as the pond does
	float k = ck_fog.a * ck_fog_drive.x * haze_k * max(length(VERTEX) - 320.0, 0.0);   // clear up close, like fog.gdshader
	// the haze takes the sky's colour only partly: a pink dusk must not turn the dark water pink
	vec3 fc = mix(ck_fog.rgb, vec3(0.02, 0.04, 0.07) + vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * 0.35, 0.65);
	FOG = vec4(fc, min(1.0 - exp(-k * k), haze_max));
}
