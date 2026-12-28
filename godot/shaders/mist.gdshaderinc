// The weather's fog (freezing fog, and a thinner one in a snowstorm), the same for everything it lies on: fog.gdshader's quad and the
// far scenery that draws after it. Clear round the eye, then thicker with every metre; it lies low, so the peaks stand out of it,
// and it never hides anything whole: subtle and cozy (Kevin, 2026-12-28).
global uniform vec4 ck_mist;   // sky.gd: its colour (linear), and how much there is, 0 to 1
const float MIST_CLEAR = 45.0;   // m round you that stay clear
const float MIST_DEEP = 210.0;   // and how many more until most of it is gone

// How much of it lies between the eye and world point w, `far` m away.
float mist_at(vec3 w, float far, float eye_y) {
	if (ck_mist.a <= 0.0) return 0.0;
	float d = max(far - MIST_CLEAR, 0.0) / MIST_DEEP;
	float low = exp(-max(w.y - eye_y - 6.0, 0.0) / 45.0);
	d *= mix(0.45, 1.0, low);   // smooth, with no drifting patches: they read as glitches in motion (PR 194)
	return (1.0 - exp(-pow(d, 1.35) * ck_mist.a * 1.6)) * mix(0.42, 0.76, low) * smoothstep(0.0, 0.25, ck_mist.a);
}

// A surface's own haze (FOG: colour, amount) with the mist in front of it.
vec4 misted(vec4 haze, vec3 w, float far, float eye_y) {
	float m = mist_at(w, far, eye_y);
	float a = 1.0 - (1.0 - haze.a) * (1.0 - m);
	return vec4(mix(haze.rgb, ck_mist.rgb, a > 0.0 ? m / a : 0.0), a);
}
