// The weather's fog (freezing fog, and a thinner one in a snowstorm), the same for everything it lies on: fog.gdshader's quad and the
// far scenery that draws after it. Clear round the eye, then thicker with every metre; it lies low, so the peaks stand out of it.
global uniform vec4 ck_mist;   // sky.gd: its colour (linear), and how much there is, 0 to 1
const float MIST_CLEAR = 28.0;   // m round you that stay clear
const float MIST_DEEP = 125.0;   // and how many more until most of it is gone

float mist_n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// How much of it lies between the eye and world point w, `far` m away.
float mist_at(vec3 w, float far, float eye_y) {
	if (ck_mist.a <= 0.0) return 0.0;
	float d = max(far - MIST_CLEAR, 0.0) / MIST_DEEP;
	float low = exp(-max(w.y - eye_y - 6.0, 0.0) / 45.0);
	vec2 drift = vec2(TIME * 0.9, TIME * 0.35);
	float bank = mist_n((w.xz - drift) * 0.021) * 0.65 + mist_n((w.xz - drift * 1.6) * 0.06) * 0.35;   // it drifts in banks, never one even sheet
	d *= mix(0.45, 1.0, low) * (0.6 + 0.8 * bank);
	return (1.0 - exp(-pow(d, 1.35) * ck_mist.a * 1.6)) * mix(0.62, 0.96, low) * smoothstep(0.0, 0.25, ck_mist.a);
}

// A surface's own haze (FOG: colour, amount) with the mist in front of it.
vec4 misted(vec4 haze, vec3 w, float far, float eye_y) {
	float m = mist_at(w, far, eye_y);
	float a = 1.0 - (1.0 - haze.a) * (1.0 - m);
	return vec4(mix(haze.rgb, ck_mist.rgb, a > 0.0 ? m / a : 0.0), a);
}
