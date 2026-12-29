// The weather's fog (freezing fog, and a thinner one in a snowstorm), the same for everything it lies on: fog.gdshader's quad and the
// far scenery that draws after it. Clear round the eye, then thicker with every metre; it lies low, so the peaks stand out of it,
// and it never hides anything whole: subtle and cozy (Kevin, 2026-12-28).
global uniform vec4 ck_mist;   // sky.gd: its colour (linear), and how much there is, 0 to 1
// A blizzard's whiteout (sky.gd): x how much of it (0 or 1), y how many metres you can see, z metres that stay clear round the eye
// (the camera behind the car, a town room). This one is harsh on purpose (Kevin, 2026-12-29).
global uniform vec4 ck_white;
const vec3 CABIN_LOW = vec3(-4.15, -1.0, -3.3);   // Fire.outside_at: no snow blows between you and the far wall
const vec3 CABIN_TOP = vec3(4.15, 5.2, 3.15);
const float MIST_CLEAR = 45.0;   // m round you that stay clear
const float MIST_DEEP = 210.0;   // and how many more until most of it is gone

// How much of it lies between the eye and world point w, `far` m away.
float fog_at(vec3 w, float far, float eye_y) {
	if (ck_mist.a <= 0.0) return 0.0;
	float d = max(far - MIST_CLEAR, 0.0) / MIST_DEEP;
	float low = exp(-max(w.y - eye_y - 6.0, 0.0) / 45.0);
	d *= mix(0.45, 1.0, low);   // smooth, with no drifting patches: they read as glitches in motion (PR 194)
	return (1.0 - exp(-pow(d, 1.35) * ck_mist.a * 1.6)) * mix(0.42, 0.76, low) * smoothstep(0.0, 0.25, ck_mist.a);
}

float white_at(vec3 w, float far, vec3 eye) {
	if (ck_white.x <= 0.0) return 0.0;
	vec3 way = w - eye;
	way += vec3(equal(way, vec3(0.0))) * 0.0001;
	vec3 a = (CABIN_LOW - eye) / way;
	vec3 b = (CABIN_TOP - eye) / way;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float inside = max(min(min(hi.x, min(hi.y, hi.z)), 1.0) - max(max(lo.x, max(lo.y, lo.z)), 0.0), 0.0);
	float d = max(far * (1.0 - inside) - ck_white.z, 0.0) / ck_white.y;
	return ck_white.x * 0.97 * (1.0 - exp(-pow(d, 2.2) * 2.0));
}

// Only the whiteout, for see-through things near you that draw after fog.gdshader's quad (smoke, the car's glass).
vec4 whited(vec3 w, float far, vec3 eye) {
	return vec4(ck_mist.rgb, white_at(w, far, eye));
}

float mist_at(vec3 w, float far, vec3 eye) {
	return 1.0 - (1.0 - fog_at(w, far, eye.y)) * (1.0 - white_at(w, far, eye));
}

// A surface's own haze (FOG: colour, amount) with the mist in front of it.
vec4 misted(vec4 haze, vec3 w, float far, vec3 eye) {
	float m = mist_at(w, far, eye);
	float a = 1.0 - (1.0 - haze.a) * (1.0 - m);
	return vec4(mix(haze.rgb, ck_mist.rgb, a > 0.0 ? m / a : 0.0), a);
}
