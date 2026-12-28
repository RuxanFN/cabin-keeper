shader_type spatial;
render_mode unshaded, cull_disabled;
// The water in the ice hole (1.0 WATER_MAT): ripples that follow the weather's wind (water.gdshaderinc), lapping rings at the dock posts and stones, rings from
// the bobber and from fish rises (uRings), navy depth looking down, Fresnel mirror of the sky, spruce line and moon at a
// glancing angle, warm glints from the dock lantern and the brazier, a dark wet rim with a lip of grey slush.

#include "res://shaders/water.gdshaderinc"
uniform float uTime = 0.0;
uniform vec3 uBob = vec3(0.0, -9.0, 0.0);
uniform float uBobAmp = 0.0;
uniform vec3 uGlow : source_color = vec3(1.0, 0.6, 0.29);
uniform float uGlowAmt = 0.0;
uniform vec3 uLamp = vec3(0.0, -50.0, 0.0);
uniform vec3 uBrz = vec3(0.0, -50.0, 0.0);
uniform vec3 uHole = vec3(0.0, 0.0, 1.0);
uniform vec3 uMoon = vec3(-0.5, 0.7, 0.5);
uniform vec3 uSky = vec3(0.067, 0.1, 0.18);
uniform vec4 uPosts = vec4(0.0, -50.0, 0.0, -50.0);
uniform vec4 uRocks = vec4(0.0, -50.0, 0.0, -50.0);
uniform vec2 uRockR = vec2(0.1, 0.1);
uniform vec4 uRings[6];
global uniform vec4 ck_fog;   // 1.0 WATER_MAT has fog:true; transparent, so it fogs itself (see fog.gdshader)
#include "mist.gdshaderinc"
varying vec3 vW;
varying vec3 vCam;   // the camera in the pond's own space (the cabin's coordinates)

float wH(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wN(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wH(i), wH(i + vec2(1.0, 0.0)), f.x), mix(wH(i + vec2(0.0, 1.0)), wH(i + vec2(1.0, 1.0)), f.x), f.y);
}
float rockD(vec2 w) { return min(length(w - uRocks.xy) - uRockR.x, length(w - uRocks.zw) - uRockR.y); }
// the lapping and the rings (the wind's ripples come from water.gdshaderinc, with their exact slope)
float wave(vec2 w) {
	float t = uTime;
	float h = 0.0;
	float dp = min(length(w - uPosts.xy), length(w - uPosts.zw));
	h += sin(dp * 44.0 - t * 2.4) * exp(-dp * 6.5) * 0.06;
	float dr = max(rockD(w), 0.0);
	h += sin(dr * 50.0 - t * 2.1) * exp(-dr * 9.0) * 0.05;
	float db = length(w - uBob.xz);
	h += cos(db * 52.0 - t * 7.0) * exp(-db * 3.5) * uBobAmp * 0.28;
	for (int i = 0; i < 6; i++) {
		vec4 R = uRings[i];
		float age = t - R.z;
		if (age > 0.0 && age < 4.0) {
			float f = length(w - R.xy) - age * 0.3;
			h += sin(f * 60.0) * exp(-f * f * 110.0) * exp(-age * 1.2) * R.w;
		}
	}
	return h;
}
void vertex() {
	vW = VERTEX;
	vCam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	vec2 w = vW.xz;
	float r = length(w - uHole.xy) / uHole.z;
	float e = 0.012;
	float x0 = wave(w);
	vec3 rp = wq_ripples(w, uTime, 2.4, length(fwidth(w)));
	float h0 = (rp.x + 0.5) * 0.55 + x0;
	vec2 g = rp.yz * (3.2 + 4.0 * wq_wind_k()) + vec2(wave(w + vec2(e, 0.0)) - x0, wave(w + vec2(0.0, e)) - x0) / e;
	vec3 n = normalize(vec3(-g.x * 0.15, 1.0, -g.y * 0.15));
	vec3 v = normalize(vCam - vW);
	float nv = max(dot(n, v), 0.0);
	float F = 0.34 + 0.66 * pow(1.0 - nv, 3.0);
	float vr = wN(w * 1.2 + 7.0) * 0.6 + wN(w * 3.1 - 2.0) * 0.4;
	vec3 body = mix(vec3(0.003, 0.008, 0.02), vec3(0.01, 0.024, 0.046), vr * 0.7 + smoothstep(0.3, 0.85, r) * 0.45);
	body *= 0.8 + h0 * 0.5;
	body = mix(body, vec3(0.028, 0.055, 0.075), smoothstep(0.72, 0.95, r) * (0.55 + 0.45 * wN(w * 6.0 + 3.0)) * (1.0 - F));
	float dl = dot(uLamp.xz - w, uLamp.xz - w);
	body += vec3(1.0, 0.58, 0.28) * 0.028 / (1.0 + dl * 2.2);
	body += uGlow * uGlowAmt * 0.02 / (1.0 + dot(uBrz.xz - w, uBrz.xz - w) * 0.8);
	vec3 Rv = reflect(-v, n);
	float el = Rv.y;
	float az = atan(Rv.z, Rv.x);
	// a warm dawn fog mirrored 4-6x turned the open water pink-yellow ("like urine"): when the sky is warmer than blue,
	// mirror a cool grey of its brightness instead, no brighter than the night's navy
	float warm = smoothstep(0.0, 0.04, uSky.r - uSky.b);
	float lum = min(dot(uSky, vec3(0.3, 0.5, 0.2)), 0.11);
	vec3 sk = mix(uSky, lum * vec3(0.75, 0.95, 1.35), warm);
	vec3 sky = mix(sk * 4.0 + vec3(0.012, 0.014, 0.016), sk * 1.5, smoothstep(0.3, 1.2, el));
	float tl = 0.36 + wN(vec2(az * 7.0, 1.0)) * 0.3 + wN(vec2(az * 26.0, 4.0)) * 0.07;
	vec3 trees = vec3(0.004, 0.008, 0.01) + vec3(0.035, 0.042, 0.055) * smoothstep(0.6, 0.78, wN(vec2(az * 40.0, el * 30.0)));
	vec2 sg = vec2(az * 70.0, el * 70.0);
	float star = step(0.982, wH(floor(sg))) * smoothstep(0.4, 0.1, length(fract(sg) - 0.5));
	sky += vec3(0.45, 0.5, 0.65) * star * 0.5;
	sky = mix(mix(trees, sky, 0.3), sky, smoothstep(tl - 0.05, tl + 0.05, el));
	float md = max(dot(Rv, normalize(uMoon)), 0.0);
	sky += vec3(0.7, 0.78, 0.9) * (pow(md, 900.0) * 1.2 + pow(md, 120.0) * 0.015);
	vec3 col = mix(body, sky * 1.5, F);
	vec3 L = uLamp - vW;
	float ld = length(L);
	L /= ld;
	float nh = max(dot(n, normalize(L + v)), 0.0);
	col += vec3(1.0, 0.66, 0.33) * (pow(nh, 500.0) + pow(nh, 60.0) * 0.07 + pow(nh, 14.0) * 0.012) / (1.0 + ld * ld * 0.18);
	vec3 B = uBrz - vW;
	float bdist = length(B);
	B /= bdist;
	float nb = max(dot(n, normalize(B + v)), 0.0);
	col += vec3(1.0, 0.6, 0.28) * (pow(nb, 200.0) * 1.6 + pow(nb, 50.0) * 0.05) / (1.0 + bdist * bdist * 0.12) * uGlowAmt * 2.0;
	float nm = max(dot(n, normalize(normalize(uMoon) + v)), 0.0);
	col += vec3(0.55, 0.65, 0.82) * (pow(nm, 320.0) * 0.5 + pow(nm, 24.0) * 0.006);
	float rr = r + h0 * 0.02 + (wN(w * 13.0) - 0.5) * 0.035;
	col *= 1.0 - smoothstep(0.82, 0.95, rr) * 0.35;
	float lip = smoothstep(0.945, 0.995, rr);
	col = mix(col, vec3(0.055, 0.07, 0.085), lip * 0.85);
	float rd = rockD(w);
	col *= mix(0.55, 1.0, smoothstep(0.0, 0.14, rd));
	col = mix(col, vec3(0.09, 0.11, 0.13), (1.0 - smoothstep(0.0, 0.025, abs(rd - 0.01))) * 0.5);
	float fk = ck_fog.a * max(-VERTEX.z - 320.0, 0.0);   // clear up close, like fog.gdshader: a foggy night greyed the water out
	vec4 veil = misted(vec4(ck_fog.rgb, 1.0 - exp(-fk * fk)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y);
	ALBEDO = mix(col, veil.rgb, veil.a);
	ALPHA = mix(0.86, 1.0, max(F, lip));
}
