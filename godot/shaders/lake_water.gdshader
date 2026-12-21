shader_type spatial;
render_mode cull_back;
// The lake in the valley below the lookout (build_road.py Vista_lake): open dark water that never froze over (a spring-fed
// lake), with a frozen shelf round its shore (Vista_shore). Lit by the engine so it mirrors what is round it: screen-space
// reflections (sky.gd) for the village, the groves and the far shore, the valley's ReflectionProbe (mountain_road.gd) for the
// sky and the ridges. Ripples that follow the weather's wind (water.gdshaderinc), catspaw gusts that roughen a patch for a while, deep teal-black in the
// middle and greyer shallows at the shore, a lip of slush along the shelf's edge, rings lapping round the dock posts. Hazed like the rest of the vista (vista.gdshader).

#include "res://shaders/water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
uniform vec2 centre = vec2(80.0, 166.0);   // build_road.py BASIN; the shore is lake_r() round it
uniform vec4 posts[3];                     // the dock's posts standing in the water (x, z pairs)
uniform float haze_k = 0.15;
uniform float haze_max = 0.5;
varying vec3 wp;

float vn(vec2 p) { return wq_noise(p).x + 0.5; }   // 0..1, for the shore's wobble and the gusts
float lake_r(float a) { return 23.0 + 2.5 * sin(a * 3.0 + 1.0) + 1.5 * sin(a * 5.0); }

float post_d(vec2 w) {
	float d = 1e3;
	for (int i = 0; i < 3; i++) {
		d = min(d, min(length(w - posts[i].xy), length(w - posts[i].zw)));
	}
	return d;
}
// rings lapping round the dock's posts (only their slope is used; the wind's ripples come from water.gdshaderinc)
float posts_h(vec2 w, float t) {
	float dp = post_d(w);
	return sin(dp * 9.0 - t * 2.2) * exp(-dp * 1.6) * 0.05;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 w = wp.xz;
	vec2 d = w - centre;
	float e = length(d) / lake_r(atan(d.x, d.y));   // 0 at the middle, 1 at the shore
	float wk = wq_wind_k();
	// catspaws wander over the lake with the wind, more of them the harder it blows
	float gust = smoothstep(0.6 - 0.2 * wk, 0.78 - 0.15 * wk, vn(w * 0.06 - ck_wind.xz * t * 0.02 + vec2(t * 0.03, -t * 0.02)));
	vec3 r = wq_ripples(w, t, 0.35, length(fwidth(w)));
	float s = 0.05;
	float p0 = posts_h(w, t);
	vec2 g = r.yz * (0.03 + 0.07 * wk + 0.05 * gust) + vec2(posts_h(w + vec2(s, 0.0), t) - p0, posts_h(w + vec2(0.0, s), t) - p0) / s * 0.035;
	float h0 = r.x + 0.5 + p0;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));   // calm: a mirror of the far shore; the wind and its catspaws break it up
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
	ROUGHNESS = mix(0.02 + 0.04 * wk + 0.05 * gust, 0.75, dry);
	SPECULAR = mix(0.45, 0.35, dry);   // less mirror: a pink dusk sky must not wash the dark water
	METALLIC = 0.0;
	EMISSION = vec3(0.004, 0.012, 0.024) * 0.3 * (1.0 - dry);   // holds a little light at night, as the pond does
	float k = ck_fog.a * ck_fog_drive.x * haze_k * max(length(VERTEX) - 320.0, 0.0);   // clear up close, like fog.gdshader
	// the haze takes the sky's colour only partly: a pink dusk must not turn the dark water pink
	vec3 fc = mix(ck_fog.rgb, vec3(0.02, 0.04, 0.07) + vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * 0.35, 0.65);
	FOG = vec4(fc, min(1.0 - exp(-k * k), haze_max));
}
