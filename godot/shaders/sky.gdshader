shader_type sky;
render_mode use_quarter_res_pass;   // the clouds: 40 steps a pixel, 3 ms at 1080p, and soft enough that nobody sees the difference
// The 1.0 skyDome (cabin-keeper.html, "The sky by the hour"): hour colours, stars wheeling round SKY_POLE, a moon with a phase
// and a dusk/dawn sun. Colours are linear and come from sky.gd (SKY_KEYS). The radiance pass is only the ambient: 1.0's
// HemisphereLight, sky colour above and ground colour below (Godot convolves that to three's (1 + n.y) / 2 mix; tools/render_calib.gd).
uniform vec3 uTop = vec3(0.01, 0.02, 0.05);
uniform vec3 uHor = vec3(0.02, 0.03, 0.08);
uniform vec3 uSun = vec3(0.0, -1.0, 0.0);
uniform vec3 uMoon = vec3(0.0, 1.0, 0.0);
uniform vec3 uGlow = vec3(0.0);
uniform float uStars = 1.0;
uniform float uPhase = 3.14159;
uniform float uCloud = 0.0;
uniform vec4 uMist = vec4(0.0);   // the fog along the horizon and thinly overhead (ck_mist)
global uniform vec4 ck_white;   // a blizzard's whiteout (mist.gdshaderinc)
uniform float uDay = 0.0;   // the day look (sky.gd) with the sun high: fair-weather clouds, pale underneath
uniform float uTimeS = 0.0;
uniform float uRot = 0.0;
uniform float uMoonK = 1.0;
uniform vec3 uHemiTop = vec3(0.0);
uniform vec3 uHemiGround = vec3(0.0);
uniform float uCover = 0.42;   // how much of the sky the clouds fill (sky.gd: 0.42 fair, up to 0.8 in a storm)
uniform float uAurora = 0.0;   // northern lights (sky.gd aurora_tonight), 0 to 1
uniform vec4 uFallA[2];   // shooting stars (shooting_stars.gd): xyz where it starts, w how far along it is, 0 to 1
uniform vec4 uFallB[2];   // xyz where it ends, w its brightness (0: none)

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// A shooting star: a bright head on the arc from a to b, its tail thinning out behind it; it flares up and dies away.
vec3 falling(vec3 v, vec4 a, vec4 b) {
	vec3 n = normalize(cross(a.xyz, b.xyz));
	float along = atan(dot(v, cross(n, a.xyz)), dot(v, a.xyz));
	float head = acos(clamp(dot(a.xyz, b.xyz), -1.0, 1.0)) * a.w;
	float s = (along - head) / min(0.16 + 0.06 * b.w, head + 0.01) + 1.0;   // 0 at the tail's end, 1 at the head
	if (s < 0.0 || s > 1.03) return vec3(0.0);
	float w = (0.0006 + 0.0011 * s) * sqrt(max(b.w, 0.8));   // a wish star is wider and longer, not only brighter
	float d = dot(v, n) / w;
	float body = exp(-d * d) * s * s * smoothstep(1.03, 1.0, s);
	return mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.93, 0.8), s) * body * sin(a.w * PI) * b.w * 1.6;
}

float hash1(float x) { x = fract(x * 0.1031); x *= x + 33.33; x *= x + x; return fract(x); }   // no sin: its rounding left hard seams between cells
float noise1(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash1(i), hash1(i + 1.0), f); }

// Northern lights in the north (behind the cabin, -Z, where the stars' pole is). Each curtain is a tall sheet standing on the
// line `foot` (the tangent of its height above the horizon, all along the compass), so h is how far up its rays a pixel is,
// 1 at the foot. Worked out per pixel, not marched: no steps, no grain. Where a sheet swings toward or away from you it is seen
// along its length and burns brighter. Green, as over snow country: only the tips of the rays turn teal, then faintly violet.
float drift(float x) { return noise1(x) * 0.65 + noise1(x * 2.17 + 31.0) * 0.35; }

// Here and there a fold sweeps up toward you, 0 to 1 (never on the lowest sheet).
float aurora_curl(float a, float fi, float t) {
	return fi < 0.5 ? 0.0 : smoothstep(0.5, 1.0, noise1(a * 2.2 + fi * 23.0 - t * 0.014 + 5.0));
}

float aurora_foot(float a, float fi, float t) {
	float f = 0.2 + fi * 0.13 + 0.16 * (drift(a * (1.5 + fi * 0.3) + fi * 17.0 + t * 0.011) - 0.5) + 0.05 * sin(a * 4.2 - t * 0.03 + fi * 2.4);
	return max(f, 0.07) + 0.35 * aurora_curl(a, fi, t);
}

vec3 aurora(vec3 v, float t) {
	float a = atan(v.x, -v.z);   // 0 is north
	float side = smoothstep(2.1, 1.0, abs(a)) * smoothstep(-0.15, 0.03, v.y) * smoothstep(0.85, 0.45, v.y);
	if (side <= 0.0) return vec3(0.0);
	float up = v.y / length(v.xz);
	vec3 sum = vec3(0.01, 0.075, 0.06) * exp(-up * 1.9) * (0.5 + drift(a * 1.3 + t * 0.02));   // the air between them glows too
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float foot = aurora_foot(a, fi, t);
		float bend = (aurora_foot(a + 0.02, fi, t) - foot) / (0.02 * foot);
		float h = up / foot - 1.0;
		float s = a * 9.0 + foot * 14.0 + fi * 41.0;   // along the sheet: the rays bunch up in its folds
		float ray = noise1(s * 0.8 + t * 0.05) * 0.55 + noise1(s * 2.3 - t * 0.09) * 0.3 + noise1(s * 6.1 + t * 0.16) * 0.15;
		float tall = noise1(a * 3.1 + fi * 7.0 + t * 0.025);
		float reach = 0.2 + 1.3 * tall * tall * tall * (0.4 + ray);   // how high the rays go
		float soft = 0.1 + 0.25 * noise1(a * 2.3 + fi * 11.0 - t * 0.02);
		float body = smoothstep(-soft, soft * 0.7, h) * exp(-max(h, 0.0) / reach);
		float streak = mix(1.0, 0.3 + 2.2 * ray * ray, smoothstep(-0.1, 0.8, h) * 0.65 + 0.1);   // an even foot, breaking into rays above
		float glow = 0.09 * exp(-abs(h) * 1.7);
		float lit = smoothstep(0.32, 0.85, drift(a * 1.25 - t * 0.03 + fi * 13.0));   // bright stretches wander along it
		float way = mod(fi, 2.0) < 0.5 ? bend : -bend;
		lit *= mix(1.0, smoothstep(-2.0, 1.2, way), smoothstep(0.0, 0.45, aurora_curl(a, fi, t)));   // a curl thins out past its top: a hook, not a tent
		vec3 c = mix(vec3(0.16, 0.92, 0.36), vec3(0.08, 0.6, 0.46), smoothstep(0.1, 1.3, h));
		c = mix(c, vec3(0.3, 0.25, 0.6), smoothstep(1.0, 2.8, h) * 0.6);
		sum += c * (body * streak * min(sqrt(1.0 + bend * bend * 0.12), 2.2) + glow) * lit * (1.0 - fi * 0.14);
	}
	return sum * side * 0.17;
}


// Clouds, day and night. A cumulus slab 1.4 to 2.8 km up, raymarched in 28 steps, finer inside a cloud (capped at 6 km of slab, so low rays
// never smear into streaks). Where the clouds are: wide clusters times single 2 km clouds, domain-warped so they never line
// up, with a little extra cover overhead so looking up always finds some. The billows are carved out of that cover by a
// warped 3-octave noise (rounded lobes, flat bases, big clouds tower), and the finest octaves fray the edges. Each step is
// lit by a 4-step march toward the light (the sun, or the moon at night) with a firmer light/shade line than a soft
// airbrush, cool shade underneath and the sky's colour as ambient. A patchy wisp layer rides above and drifts faster.
float vnoise3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

const float CB = 1400.0;   // cloud base and top, m
const float CT = 2800.0;

float puff(vec3 p) { return abs(vnoise3(p) * 2.0 - 1.0); }   // round lobes with creases between them

float cloud_density(vec3 p, float t, int oct) {
	vec3 w = vec3(t * 4.0, -t * 0.5, t * 1.6);   // drift with the wind, and boil slowly
	p.x += 37000.0;   // the noise is the same with x and z swapped: keep that mirror line far from the valley
	vec2 g = p.xz + w.xz;
	g += (vec2(vnoise3(vec3(g * 0.0002, 1.0)), vnoise3(vec3(g * 0.0002, 7.0))) - 0.5) * 900.0;   // warp: no rows, no grid
	float clump = vnoise3(vec3(g * 0.00011, 3.0));
	float cell = vnoise3(vec3(g * 0.00048, 11.0)) * 0.7;
	float over = (1.0 - smoothstep(600.0, 3200.0, length(p.xz - vec2(37000.0, 0.0)))) * 0.05;   // a little more overhead
	float lo = 0.84 - uCover * 0.3;
	if ((cell + 0.3) * 0.7 + clump * 0.5 + over <= lo) return 0.0;   // even a full second octave leaves no cover
	cell += vnoise3(vec3(g * 0.0011, 17.0)) * 0.3;
	float cov = cell * 0.7 + clump * 0.5 + over;
	cov = smoothstep(lo, lo + 0.18, cov);   // gaps of clear sky between them
	if (cov <= 0.0) return 0.0;
	float h = clamp((p.y - CB) / (CT - CB), 0.0, 1.0);
	float top = 0.28 + 0.72 * cov;   // big clouds tower, small ones stay flat puffs
	float shape = smoothstep(0.0, 0.07, h) * (1.0 - smoothstep(top * 0.4, top, h));
	if (cov * shape <= 0.03) return 0.0;   // the noise below only takes away: nothing would be left (most steps, over a small cloud's top)
	vec3 q = (p + w) * 0.0015;
	q += (vec3(vnoise3(q * 1.3 + 4.0), vnoise3(q * 1.3 + 9.0), vnoise3(q * 1.3 + 15.0)) - 0.5) * 0.35;
	float b = puff(q) * 0.5 + puff(q * 2.1 + 5.1) * 0.32 + puff(q * 4.3 + 1.7) * 0.18;   // cauliflower heads, big and small
	b = smoothstep(0.02, 0.6, b);
	float d = cov * shape - (1.0 - b) * 0.6;   // the noise carves rounded lobes out of the cover
	if (oct > 1 && d > 0.0) {   // fray the edges, never the cores
		float e = vnoise3(q * 6.0 + 2.0) * 0.65 + vnoise3(q * 13.0 + 7.3) * 0.35;
		d -= e * 0.16 * (1.0 - clamp(d * 5.0, 0.0, 1.0));
	}
	return clamp((d - 0.03) * 3.5, 0.0, 1.0);   // no thin veils: a cloud or clear sky
}

float hg(float c, float g) { return (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c, 1.5) * 0.0796; }

// Lcol: light on the tops; shade: the cool underside; amb: the sky's own colour; vis: how much cloud shows (less at night).
vec4 clouds(vec3 v, vec3 L, vec3 Lcol, vec3 shade, vec3 amb, float t, float vis, float jit) {
	if (v.y < 0.012 || vis <= 0.0) return vec4(0.0);
	if (CB / v.y >= 19000.0) return vec4(0.0);   // `far`, at the end, would be 0
	float t0 = CB / v.y, t1 = min(CT / v.y, t0 + 6000.0);
	float dt = (t1 - t0) / 28.0;
	float s = t0 + dt * jit, st = dt;
	bool inside = false;
	float trans = 1.0;
	vec3 light = vec3(0.0);
	float cs = dot(v, L);
	float phase = 0.6 + hg(cs, 0.5) * 1.2 + hg(cs, -0.2) * 0.4;   // soft forward glow round the light, a little back-scatter
	for (int i = 0; i < 44 && s < t1; i++) {
		vec3 p = v * s;
		float d = cloud_density(p, t, 2);
		if (d > 0.01 && !inside) {   // the first touch: back to the cloud's own surface, or each pixel's dither shows as hatching
			inside = true;
			float lo = max(s - dt, t0), hi = s;
			for (int k = 0; k < 5; k++) {
				float mid = (lo + hi) * 0.5;
				if (cloud_density(v * mid, t, 2) > 0.01) hi = mid; else lo = mid;
			}
			st = dt * 0.4;
			s = hi + st * 0.5;
			p = v * s;
			d = cloud_density(p, t, 2);
		} else if (d <= 0.01) {
			inside = false;
			st = dt;
		}
		if (d > 0.01) {
			float sh = 0.0;
			for (int k = 1; k < 5; k++) sh += cloud_density(p + L * (float(k * k) * 40.0), t, 1);
			float beer = max(exp(-sh * 1.3), 0.45 * exp(-sh * 0.35));   // what goes in comes out again elsewhere: no black holes
			float powder = 1.0 - exp(-d * 4.0);
			float h = clamp((p.y - CB) / (CT - CB), 0.0, 1.0);
			vec3 sc = Lcol * beer * phase * mix(1.0, powder, 0.35) * mix(0.55, 1.0, h) + mix(shade, amb, h * h) * mix(0.75, 1.0, powder) * (1.0 - 0.3 * d * (1.0 - h));   // cool shade underneath, sky light on top
			float a = 1.0 - exp(-d * st * 0.009);
			light += trans * a * sc;
			trans *= 1.0 - a;
			if (trans < 0.02) break;
		}
		s += st;
	}
	// wisps high above: patchy, warped, only gently drawn out along the wind, never long streaks
	vec2 cq = (v.xz * (8000.0 / v.y) + vec2(t * 9.0, t * 3.0)) * 0.00016 + vec2(9.0, 0.0);
	cq += (vec2(vnoise3(vec3(cq * 1.7, 40.0)), vnoise3(vec3(cq * 1.7, 47.0))) - 0.5) * 0.55;
	float pk = smoothstep(0.55, 0.75, vnoise3(vec3(cq * 0.35, 50.0)));
	float ci = 0.0;
	if (pk > 0.0 && v.y > 0.03) {   // else the wisps come to nothing
		ci = vnoise3(vec3(cq.x * 1.2, cq.y * 2.2, 20.0)) * 0.5 + vnoise3(vec3(cq.x * 3.1, cq.y * 7.3, 31.0)) * 0.3 + vnoise3(vec3(cq.x * 6.0, cq.y * 17.0, 12.0)) * 0.2;
		ci = smoothstep(0.52, 0.8, ci) * pk * 0.2 * smoothstep(0.03, 0.3, v.y);
	}
	light += trans * ci * (Lcol * 0.5 + amb * 0.75);
	trans *= 1.0 - ci;
	float far = (1.0 - smoothstep(7000.0, 19000.0, t0)) * smoothstep(0.012, 0.1, v.y) * vis;   // into the haze with distance
	return vec4(light * far, (1.0 - trans) * far);
}

// The clouds as they are lit at this hour, drawn at a quarter of the size (AT_QUARTER_RES_PASS).
vec4 cloud_layer(vec3 v, vec2 px) {
	float illum = 0.5 - 0.5 * cos(uPhase);
	// cloud light through the day: white noon, warmer afternoon, peach and pink at sunset with lavender shade,
	// then the moon's cool light on dim blue-purple silhouettes that leave the stars room
	float sy = uSun.y;
	float day = smoothstep(-0.12, 0.08, sy);
	vec3 sunC = mix(vec3(1.0, 0.98, 0.95), vec3(1.0, 0.9, 0.78), 1.0 - smoothstep(0.25, 0.75, sy));
	sunC = mix(sunC, vec3(1.0, 0.62, 0.52), 1.0 - smoothstep(0.0, 0.22, sy));
	sunC = mix(sunC, vec3(0.9, 0.46, 0.42), 1.0 - smoothstep(-0.1, 0.0, sy));
	float dusk = 1.0 - smoothstep(0.02, 0.3, sy);
	vec3 skyA = mix(uTop, uHor, 0.5);
	vec3 shadeDay = mix(skyA * 0.55 + vec3(0.03, 0.04, 0.06), vec3(0.33, 0.35, 0.5) * (0.4 + 0.6 * day), dusk);
	shadeDay = mix(shadeDay, vec3(0.42, 0.5, 0.6), uDay);
	vec3 moonC = vec3(0.1, 0.11, 0.18) * (0.35 + 0.65 * illum) * smoothstep(-0.05, 0.1, uMoon.y);
	vec3 L = mix(uMoon, uSun, day);   // the light swings from moon to sun with no jump
	vec3 Lcol = mix(moonC, sunC * mix(1.05, 1.7, uDay), day);
	vec3 shade = mix(skyA, shadeDay, day);   // at night the clouds take the sky's own colour: no dark outline
	vec3 amb = mix(skyA * 1.1, skyA * 1.15 + uGlow * 0.25, day) * (1.0 - uCloud * 0.35);
	return clouds(v, normalize(L), Lcol, shade, amb, uTimeS, mix(0.3 * (1.0 - uAurora), 1.0, day), fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))));   // even dither, no clumpy grain
}

void sky() {
	vec3 v = normalize(EYEDIR);
	float hz = pow(1.0 - clamp(v.y, 0.0, 1.0), 3.2);
	vec3 col = mix(uTop, uHor, hz);
	if (AT_CUBEMAP_PASS) {
		COLOR = v.y >= 0.0 ? uHemiTop : uHemiGround;
	} else if (AT_QUARTER_RES_PASS) {
		vec4 cl = cloud_layer(v, FRAGCOORD.xy);
		COLOR = cl.rgb;
		ALPHA = cl.a;
	} else {
		float sd = max(dot(v, uSun), 0.0);
		col += uGlow * (pow(sd, 5.0) * 0.8 + pow(sd, 1.6) * 0.18) * (hz * 0.75 + 0.25);   // the bright side of the sky round the sun
		col += (vec3(1.6, 1.1, 0.6) * smoothstep(0.9993, 0.9996, sd) + vec3(1.0, 0.6, 0.3) * pow(sd, 400.0) * 0.5) * step(-0.03, uSun.y) * (1.0 - uCloud);   // a warm disc and a halo
		float dark = clamp(1.0 - dot(col, vec3(0.3, 0.55, 0.15)) * 4.5, 0.0, 1.0);
		// stars, turning about a pole up behind the cabin
		vec3 A = normalize(vec3(0.0, 0.8, -0.6));
		float c = cos(uRot), s = sin(uRot);
		vec3 r = v * c + cross(A, v) * s + A * dot(A, v) * (1.0 - c);
		float st = 0.0;
		for (int k = 0; k < 2 && uStars > 0.0 && dark > 0.0 && uCloud < 1.0 && v.y > -0.02; k++) {   // only where a star can show
			float sc = k == 0 ? 150.0 : 290.0;
			vec3 p = r * sc;
			vec3 cell = floor(p);
			float h = hash(cell + float(k) * 31.0);
			float th = k == 0 ? 0.975 : 0.955;
			if (h > th) {
				vec3 cen = cell + 0.5 + (vec3(hash(cell + 1.7), hash(cell + 3.1), hash(cell + 5.3)) - 0.5) * 0.5;
				float b = (h - th) / (1.0 - th);
				float tw = 0.7 + 0.3 * sin(uTimeS * (1.5 + h * 6.0) + h * 50.0);
				st += smoothstep(0.34, 0.04, length(p - cen)) * (k == 0 ? 0.35 + b * b * 1.6 : 0.22 + b * 0.4) * tw;
			}
		}
		col += vec3(0.86, 0.9, 1.0) * st * uStars * dark * (1.0 - uCloud) * smoothstep(-0.02, 0.2, v.y);
		for (int k = 0; k < 2; k++) {
			if (uFallB[k].w > 0.0) col += falling(v, uFallA[k], uFallB[k]) * dark * (1.0 - uCloud);
		}
		if (uAurora > 0.0) {
			col += aurora(v, uTimeS) * uAurora * dark * (0.8 + 0.2 * sin(uTimeS * 0.13));
		}
		// the moon: a disc lit from the side that faces the sun, with faint seas, and a halo
		float md = dot(v, uMoon);
		float mr = 0.03;
		vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), uMoon));
		vec3 my = cross(uMoon, mx);
		vec2 q = vec2(dot(v, mx), dot(v, my)) / mr;
		float r2 = dot(q, q);
		float mk = uMoonK * (1.0 - uCloud * 0.92) * smoothstep(-0.06, 0.02, uMoon.y);
		if (md > 0.0 && r2 < 1.0) {
			vec3 n = vec3(q, sqrt(1.0 - r2));
			vec3 L = vec3(sin(uPhase), 0.0, -cos(uPhase));
			float lit = smoothstep(-0.06, 0.08, dot(n, L));
			float sea = 0.84 + 0.16 * sin(q.x * 6.3 + 1.0) * sin(q.y * 7.7 - q.x * 2.0);
			vec3 mc = mix(col + vec3(0.012, 0.016, 0.026), vec3(1.0, 0.97, 0.9) * sea * mix(1.0, 0.75, 1.0 - dark), lit);
			col = mix(col, mc, smoothstep(1.0, 0.9, r2) * mk);
		}
		float illum = 0.5 - 0.5 * cos(uPhase);
		col += vec3(0.5, 0.58, 0.78) * (pow(max(md, 0.0), 900.0) * 0.5 + pow(max(md, 0.0), 60.0) * 0.05) * illum * mk;
		col += vec3(0.16, 0.18, 0.24) * pow(max(md, 0.0), 14.0) * illum * uCloud * uMoonK * smoothstep(-0.1, 0.05, uMoon.y);   // glow through the cloud
		vec4 cl = QUARTER_RES_COLOR;
		col = col * (1.0 - cl.a) + cl.rgb;
		col = mix(col, uMist.rgb, uMist.a * mix(0.62, 0.8, exp(-max(v.y - 0.04, 0.0) * 4.5)));
		col = mix(col, uMist.rgb, ck_white.x * mix(0.8, 0.97, exp(-max(v.y, 0.0) * 3.0)));
		COLOR = col;
	}
}
