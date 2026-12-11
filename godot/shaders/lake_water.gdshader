shader_type spatial;
render_mode cull_back;
// The lake in the valley below the lookout (build_road.py Vista_lake): open dark water that never froze over (a spring-fed
// lake), with a frozen shelf round its shore (Vista_shore). Lit by the engine so it mirrors what is round it: screen-space
// reflections (sky.gd) for the village, the groves and the far shore, the valley's ReflectionProbe (mountain_road.gd) for the
// sky and the ridges. Slow wind ripples in two layers, catspaw gusts that roughen a patch for a while, deep teal-black in the
// middle and greyer shallows at the shore, a lip of slush along the shelf's edge, rings lapping round the dock posts. Hazed like the rest of the vista (vista.gdshader).

global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
uniform vec2 centre = vec2(80.0, 166.0);   // build_road.py BASIN; the shore is lake_r() round it
uniform vec4 posts[3];                     // the dock's posts standing in the water (x, z pairs)
uniform float haze_k = 0.15;
uniform float haze_max = 0.5;
varying vec3 wp;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
float lake_r(float a) { return 23.0 + 2.5 * sin(a * 3.0 + 1.0) + 1.5 * sin(a * 5.0); }

float post_d(vec2 w) {
	float d = 1e3;
	for (int i = 0; i < 3; i++) {
		d = min(d, min(length(w - posts[i].xy), length(w - posts[i].zw)));
	}
	return d;
}
// the water's height field (only its slope is used): long swell, short chop, gusts, rings at the posts
float wave(vec2 w, float t, float gust) {
	float h = vn(w * 0.35 + vec2(t * 0.06, t * 0.025)) * 0.5;
	h += vn(w * 1.1 - vec2(t * 0.11, -t * 0.07)) * 0.28;
	h += vn(w * 2.9 + vec2(-t * 0.21, t * 0.17)) * 0.14 * (0.4 + gust);
	h += vn(w * 7.3 - vec2(t * 0.38, t * 0.3)) * 0.06 * (0.3 + gust * 1.4);
	float dp = post_d(w);
	h += sin(dp * 9.0 - t * 2.2) * exp(-dp * 1.6) * 0.05;
	return h;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 w = wp.xz;
	vec2 d = w - centre;
	float e = length(d) / lake_r(atan(d.x, d.y));   // 0 at the middle, 1 at the shore
	float gust = smoothstep(0.55, 0.85, vn(w * 0.06 + vec2(t * 0.03, -t * 0.02)));   // catspaws wander over the lake
	float s = 0.05;
	float h0 = wave(w, t, gust);
	vec2 g = vec2(wave(w + vec2(s, 0.0), t, gust) - h0, wave(w + vec2(0.0, s), t, gust) - h0) / s;
	float calm = 0.035 + 0.035 * gust;   // calm enough to mirror the far shore; catspaws break it up
	vec3 n = normalize(vec3(-g.x * calm, 1.0, -g.y * calm));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// body: deep teal-black, greyer and a touch greener in the shallows, darker in the ripples' troughs
	vec3 deep = vec3(0.012, 0.03, 0.045);
	vec3 shallow = vec3(0.06, 0.1, 0.11);
	vec3 col = mix(deep, shallow, smoothstep(0.62, 0.97, e + (vn(w * 0.5) - 0.5) * 0.1));
	col *= 0.85 + h0 * 0.3;
	// slush along the shelf's edge
	float lip = smoothstep(0.9, 0.955, e + (vn(w * 2.0) - 0.5) * 0.04);
	col = mix(col, vec3(0.62, 0.72, 0.8), lip * 0.85);
	ALBEDO = col;
	float dry = lip;
	ROUGHNESS = mix(0.02 + 0.05 * gust, 0.75, dry);
	SPECULAR = mix(0.45, 0.35, dry);   // less mirror: a pink dusk sky must not wash the dark water
	METALLIC = 0.0;
	EMISSION = vec3(0.004, 0.012, 0.024) * 0.3 * (1.0 - dry);   // holds a little light at night, as the pond does
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	// the haze takes the sky's colour only partly: a pink dusk must not turn the dark water pink
	vec3 fc = mix(ck_fog.rgb, vec3(0.02, 0.04, 0.07) + vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * 0.35, 0.65);
	FOG = vec4(fc, min(1.0 - exp(-k * k), haze_max));
}
