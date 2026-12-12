// Shared by every open water (pond_water, lake_water, town_water): ripples that follow the weather's wind (ck_wind, set by
// snowfall.gd, the same wind the pines sway in and the flakes blow with). Calm nights lie nearly still, a steady wind runs
// long crests across the water downwind, and gusts roughen it.
// The ripples are gradient noise with exact slopes. The old value noise (sin hash, finite differences) broke into squares
// at a glancing angle, worst on the valley lake, whose world coordinates are large enough for the sin hash to lose precision.

global uniform vec4 ck_wind;   // x, z: the wind now in m/s (zero where nothing sets it)

float wq_hash(vec2 p) {   // no sin: stays random far from the origin
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// gradient noise: x the value (about -0.5..0.5), yz its slope
vec3 wq_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float ha = wq_hash(i) * 6.2831853, hb = wq_hash(i + vec2(1.0, 0.0)) * 6.2831853;
	float hc = wq_hash(i + vec2(0.0, 1.0)) * 6.2831853, hd = wq_hash(i + vec2(1.0, 1.0)) * 6.2831853;
	vec2 ga = vec2(cos(ha), sin(ha)), gb = vec2(cos(hb), sin(hb)), gc = vec2(cos(hc), sin(hc)), gd = vec2(cos(hd), sin(hd));
	float va = dot(ga, f), vb = dot(gb, f - vec2(1.0, 0.0)), vc = dot(gc, f - vec2(0.0, 1.0)), vd = dot(gd, f - vec2(1.0, 1.0));
	float k = va - vb - vc + vd;
	float v = va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * k;
	vec2 d = ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd) + du * (u.yx * k + vec2(vb, vc) - va);
	return vec3(v, d);
}

// 0 on a calm night .. 1 in a strong wind (5 m/s and up)
float wq_wind_k() {
	return smoothstep(0.3, 5.0, length(ck_wind.xz));
}

// Wind ripples on the water at world point w (metres) and time t. `scale` is the largest ripple's frequency per metre.
// x the height (about -0.5..0.5), yz its slope normalised so a typical slope is about 1 whatever the scale: each shader
// multiplies it by its own strength. Crests lie across the wind and run downwind, faster and stretched as it rises; with
// no wind they drift slowly and every way. `px` is the metres one pixel covers there (length(fwidth(w))): ripples finer
// than a pixel or two fade out instead of shimmering into a moire at a glancing angle.
vec3 wq_ripples(vec2 w, float t, float scale, float px) {
	vec2 wv = ck_wind.xz;
	float ws = length(wv);
	vec2 dir = ws > 0.05 ? wv / ws : vec2(0.8, 0.6);
	float k = wq_wind_k();
	// into the wind's frame (x downwind), squeezed along the wind so the crests run across it
	mat2 J = mat2(vec2(dir.x, -dir.y), vec2(dir.y, dir.x)) * scale;
	J = mat2(vec2(1.0 + 0.9 * k, 0.0), vec2(0.0, 1.0)) * J;
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * 2.03;   // each octave turned and twice as fine: no grid lines
	vec3 acc = vec3(0.0);
	float a = 0.5;
	float f = 1.0;
	for (int o = 0; o < 5; o++) {
		float sp = (0.04 + 0.9 * k) * inversesqrt(f);   // m/s downwind: finer ripples travel slower, as on real water
		vec2 side = vec2(-dir.y, dir.x) * (0.03 * (1.0 - k) * float(o % 2 * 2 - 1));   // calm: octaves wander apart
		vec3 n = wq_noise(J * (w - (dir * sp + side) * t) + float(o) * 17.3);
		float fade = 1.0 - smoothstep(0.2, 0.5, px * scale * f * (1.0 + 0.9 * k));
		acc.x += n.x * a * fade;
		acc.yz += transpose(J) * n.yz * a * fade;
		J = TURN * J;
		a *= 0.5;
		f *= 2.03;
	}
	acc.yz /= scale * 1.6;
	return acc;
}
