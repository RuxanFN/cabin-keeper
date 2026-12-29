shader_type spatial;
render_mode cull_disabled;
// The water in the ice hole (pond.gd). The engine lights it: the dock lantern, the brazier, the moon, the sun and whatever you carry all fall on it,
// and glint in its ripples. You look down into it, the ray bent by those same ripples: the ice's thickness round the hole, stones on the bottom where the
// light through the hole reaches them, and Ada's trout circling in between. The water swallows all of it by depth, red first.
// At a glancing angle it mirrors the night: sky, spruce line and moon (RADIANCE; the lantern and the dock come from the screen, sky.gd's SSR).

#include "res://shaders/water.gdshaderinc"
#include "res://shaders/mist.gdshaderinc"
global uniform vec4 ck_fog;
uniform float uTime = 0.0;
uniform vec3 uHole = vec3(0.0, 0.0, 1.0);
uniform vec3 uBob = vec3(0.0, -9.0, 0.0);
uniform float uBobAmp = 0.0;
uniform vec4 uPosts = vec4(0.0, -50.0, 0.0, -50.0);
uniform vec4 uRocks = vec4(0.0, -50.0, 0.0, -50.0);
uniform vec2 uRockR = vec2(0.1, 0.1);
uniform vec4 uRings[6];       // x, z, when, how strong
uniform vec4 uFish[3];        // x, z, heading, 1 when there
uniform vec3 uMoon = vec3(-0.5, 0.7, 0.5);
uniform vec3 uSky = vec3(0.067, 0.1, 0.18);
const float BED = 1.15;       // m to the bottom
const float THICK = 0.20;     // m of ice round the hole
varying vec3 vW;              // the pond's own space (the cabin's coordinates)
varying vec3 vCam;

float vn(vec2 p) { return wq_noise(p).x + 0.5; }
float rockD(vec2 w) { return min(length(w - uRocks.xy) - uRockR.x, length(w - uRocks.zw) - uRockR.y); }

// Lapping at the posts and stones, and the rings, in metres
float wave(vec2 w) {
	float h = 0.0;
	float dp = min(length(w - uPosts.xy), length(w - uPosts.zw));
	h += sin(dp * 44.0 - uTime * 2.4) * exp(-dp * 6.5) * 0.0010;
	float dr = max(rockD(w), 0.0);
	h += sin(dr * 50.0 - uTime * 2.1) * exp(-dr * 9.0) * 0.0009;
	float db = length(w - uBob.xz);
	h += cos(db * 52.0 - uTime * 7.0) * exp(-db * 3.5) * uBobAmp * 0.0022;
	for (int i = 0; i < 6; i++) {
		vec4 R = uRings[i];
		float age = uTime - R.z;
		if (age > 0.0 && age < 4.0) {
			float f = length(w - R.xy) - age * 0.3;
			h += sin(f * 60.0) * exp(-f * f * 110.0) * exp(-age * 1.2) * R.w * 0.0045;
		}
	}
	return h;
}

// rounded stones: x how light, y the shade in the gaps
vec2 stones(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0, id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			float h = wq_hash(i + c), g = wq_hash(i + c + 41.7);
			float d = length((c + 0.2 + 0.6 * vec2(h, g) - f) * vec2(1.0, 0.8 + 0.5 * h));
			if (d < a) { b = a; a = d; id = h; } else { b = min(b, d); }
		}
	}
	return vec2(id, smoothstep(0.02, 0.25, b - a));
}

// light gathered by the ripples into a slow net
float caustic(vec2 p) {
	vec2 q = p + 0.35 * wq_noise(p * 0.9 + vec2(uTime * 0.07, -uTime * 0.05)).yz;
	float a = abs(wq_noise(q * 1.7 + vec2(uTime * 0.06, 0.0)).x), b = abs(wq_noise(q * 2.3 - vec2(0.0, uTime * 0.08) + 9.0).x);
	return pow(clamp(1.0 - 3.2 * min(a, b) - 0.6 * max(a, b), 0.0, 1.0), 4.0);
}

// the hole's edge at angle a (pond_ice.gdshader)
float rim(vec2 p) { return uHole.z * (1.0 + sin(atan(p.y, p.x) * 5.0) * 0.06); }

// A trout seen from above: x how much of it is here, y how near its back
vec2 trout(vec2 p, vec4 F, float k) {
	vec2 q = p - F.xy;
	q = vec2(dot(q, vec2(cos(F.z), sin(F.z))), dot(q, vec2(-sin(F.z), cos(F.z)))) / k;   // x toward its nose
	float t = clamp((0.17 - q.x) / 0.34, 0.0, 1.0);   // 0 the nose .. 1 the tail's root
	q.y += sin(uTime * 5.0 - t * 4.0) * 0.022 * t * t;
	float half_ = 0.040 * pow(max(sin(pow(t, 0.62) * 3.05), 0.0), 0.75) + 0.004;
	float body = (1.0 - smoothstep(half_ - 0.007, half_ + 0.007, abs(q.y))) * step(-0.17, q.x) * smoothstep(0.176, 0.166, q.x);
	float tail = smoothstep(-0.255, -0.24, q.x) * step(q.x, -0.165) * (1.0 - smoothstep(-0.006, 0.006, abs(q.y) - (-0.165 - q.x) * 0.55 - 0.004));
	float fins = smoothstep(0.018, 0.006, length((vec2(q.x - 0.055, abs(q.y) - 0.048)) * vec2(0.55, 1.0)));
	return vec2(max(body, max(tail, fins) * 0.8), body * (1.0 - smoothstep(0.0, half_, abs(q.y))));
}

void vertex() {
	vW = VERTEX;
	vCam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 w = vW.xz;
	vec2 p = w - uHole.xy;
	float px = length(fwidth(w));
	float wk = wq_wind_k();

	// the surface
	const float e = 0.004;
	float h = wave(w);
	vec2 g = vec2(wave(w + vec2(e, 0.0)) - h, wave(w + vec2(0.0, e)) - h) / e * (1.0 - smoothstep(0.02, 0.05, px));
	float fuzz = 0.026 + 0.034 * wk;   // sheltered by the ice: small ripples even in a wind
	vec3 rp = wq_ripples(w, uTime, 1.5, px);
	g += rp.yz * fuzz;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);

	// down through it
	vec3 view = normalize(vW - vCam);
	vec3 ray = refract(view, normalize(vec3(-g.x * 2.4, 1.0, -g.y * 2.4)), 0.75);
	ray.y = min(ray.y, -0.3);
	vec2 run = ray.xz / -ray.y;        // m sideways for each m down
	float slant = 1.0 / -ray.y;
	const vec3 DRINK = vec3(1.75, 0.86, 0.46);   // what a metre of it takes
	vec3 deepc = vec3(0.008, 0.034, 0.068);

	vec2 b = p + run * BED;
	vec2 st = stones(b * 3.1 + 2.0), sm = stones(b * 7.5 + 3.0);
	float silt = smoothstep(0.40, 0.62, vn(b * 0.9 + 5.0));
	vec3 bed = mix(vec3(0.16, 0.17, 0.19), vec3(0.62, 0.60, 0.58), st.x) * (0.18 + 0.82 * st.y);
	bed = mix(bed, mix(vec3(0.17, 0.17, 0.18), vec3(0.42, 0.41, 0.40), sm.x) * (0.4 + 0.6 * sm.y), 0.5 * (1.0 - st.y) + 0.1);
	bed = mix(bed, vec3(0.31, 0.30, 0.29) * (0.85 + 0.3 * vn(b * 9.0)), silt * 0.5);
	bed *= 0.92 + mix(0.35, 1.3, smoothstep(0.02, 0.25, dot(uSky, vec3(0.3, 0.6, 0.1)))) * caustic(b * 1.4);   // the sun draws it, a lantern hardly
	bed *= 1.0 - 0.94 * smoothstep(0.55, 1.75, length(b));   // the light only comes in by the hole
	vec3 body = mix(deepc, bed, exp(-DRINK * BED * slant));

	for (int i = 0; i < 3; i++) {
		if (uFish[i].w < 0.5) {
			continue;
		}
		float at = 0.34 + 0.13 * float(i);
		vec2 sh = trout(b - vec2(0.05, 0.08) + uHole.xy, uFish[i], 1.25);   // its shadow on the stones
		body *= 1.0 - 0.45 * sh.x * smoothstep(1.4, 0.5, length(b));
		vec2 f = trout(w + run * at, uFish[i], 1.0 + 0.12 * float(i));
		float spots = smoothstep(0.62, 0.72, vn((w + run * at - uFish[i].xy) * 60.0));
		vec3 skin = mix(vec3(0.34, 0.30, 0.17), vec3(0.075, 0.085, 0.055), f.y) * (1.0 - 0.45 * spots);
		body = mix(body, mix(deepc, skin, exp(-DRINK * at * slant)), f.x);
	}

	// the ice's own thickness, where the ray goes in under it
	float wall = 9.0;
	{
		float a = dot(run, run), bb = dot(p, run), r = rim(p + run * THICK * 0.5);
		float c = dot(p, p) - r * r;
		wall = c >= 0.0 ? 0.0 : (a > 1e-5 ? (-bb + sqrt(max(bb * bb - a * c, 0.0))) / a : 9.0);
	}
	vec2 hit = p + run * wall;
	float thick = THICK * (0.85 + 0.3 * vn(vec2(atan(hit.y, hit.x) * 4.0, 2.0)));
	float in_ice = 1.0 - smoothstep(thick - 0.02, thick + 0.012, wall);
	float cloud = vn(vec2(atan(hit.y, hit.x) * 9.0, wall * 14.0));
	vec3 icy = mix(vec3(0.42, 0.62, 0.68), vec3(0.13, 0.34, 0.40), clamp(wall / thick, 0.0, 1.0)) * (0.75 + 0.5 * cloud);
	body = mix(body, icy * exp(-DRINK * wall * slant * 0.6), in_ice * 0.9);
	body *= 1.0 - 0.35 * exp(-max(wall - thick, 0.0) * 9.0) * (1.0 - in_ice);   // the dark under the shelf
	body *= mix(0.6, 1.0, smoothstep(0.0, 0.10, rockD(w)));                      // and at the foot of the stones

	// the ripples themselves: bright along the slopes that lean to the light, dim in the troughs
	float lean = clamp(0.5 + (rp.y * 0.8 + rp.z * 0.6) * 0.42 + dot(g - rp.yz * fuzz, vec2(0.8, 0.6)) * 4.0, 0.0, 1.0);
	float glint = smoothstep(0.55, 1.1, lean) * smoothstep(0.55, 1.1, lean);
	body *= 0.80 + 0.40 * lean;
	body += vec3(0.10, 0.17, 0.24) * glint * 0.45;
	ALBEDO = body;
	METALLIC = 0.0;
	SPECULAR = 0.8;
	ROUGHNESS = clamp(sqrt(0.0025 + fuzz * fuzz * smoothstep(0.004, 0.06, px)), 0.05, 0.3);
	EMISSION = body * 0.03 + vec3(0.0010, 0.0050, 0.0120) * (1.0 - in_ice) + dot(uSky, vec3(0.3, 0.5, 0.2)) * vec3(0.7, 0.95, 1.25) * glint * 0.08;   // holds a little of the night

	// what it mirrors
	vec3 m = reflect(view, n);
	float up = max(m.y, 0.0);
	float warm = smoothstep(0.0, 0.04, uSky.r - uSky.b);   // a pink dawn mirrored whole turned the water yellow: then only its brightness, in blue
	vec3 sk = mix(uSky, min(dot(uSky, vec3(0.3, 0.5, 0.2)), 0.11) * vec3(0.75, 0.95, 1.35), warm);
	vec3 sky = mix(sk * 3.4, sk * 1.8, smoothstep(0.15, 0.9, up));
	float az = atan(m.z, m.x);
	float line = 0.30 + 0.16 * vn(vec2(az * 5.0, 1.0)) + 0.07 * vn(vec2(az * 19.0, 4.0));
	sky = mix(sky * 0.10, sky, smoothstep(line - 0.05, line + 0.05, up));
	sky += vec3(0.75, 0.84, 1.0) * pow(max(dot(m, normalize(uMoon)), 0.0), 420.0) * 1.6;
	RADIANCE = vec4(sky, 1.0);

	float fk = ck_fog.a * max(-VERTEX.z - 320.0, 0.0);   // clear up close, like fog.gdshader
	FOG = misted(vec4(ck_fog.rgb, 1.0 - exp(-fk * fk)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y);
}
