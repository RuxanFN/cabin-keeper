shader_type spatial;
render_mode cull_back;
// The valley's lake (build_road.py Vista_lake): open dark water that never froze over, with a frozen shelf round its shore (Vista_shore).
// Lit by the engine so it mirrors what is round it: screen-space reflections (sky.gd), the valley's ReflectionProbe (mountain_road.gd).
// Its shape is lake.gd's: the wind's wave trains (`waves`, one table and clock with what floats) everywhere, and round the keeper the
// simulated water on top (lake_sim.gd): wakes, splashes, echoes. There lake.gd lays a finer mesh (`fine`) and the coarse one is cut away.
// The look: a virtual bed of stones seen through the refracted water, which swallows the light by depth, red first; light caught in
// the crests; foam that breaks into lace; ripples too fine for a pixel turned into roughness, so far water smears its reflections.

#include "res://shaders/water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
const int WAVES = 8;
const int LONG = 4;                 // lake.gd LONG: these lift the coarse mesh too
instance uniform float fine = 0.0;
uniform float now = 0.0;            // lake.gd's clock: the boats and the water must agree
uniform float tick = 1.0;           // how far between the last two steps of the simulation
uniform float swell_amp = 0.03;
uniform vec4 waves[WAVES];          // wave number x and z, radians a second, share of the height
uniform vec4 grid;                  // the shore grid's corner x, z; its cell; its points a side
uniform sampler2D shore_tex : filter_linear, repeat_disable;   // metres from the shore
uniform vec3 win = vec3(0.0);       // the simulated window: corner x, z, metres across (0: none)
uniform sampler2D sim : filter_linear, repeat_disable, hint_default_black;   // lake_sim.glsl's texel
uniform float haze_k = 0.15;
uniform float haze_max = 0.5;
varying vec3 wp;

float vn(vec2 p) { return wq_noise(p).x + 0.5; }

float shore_at(vec2 w) { return textureLod(shore_tex, ((w - grid.xy) / grid.z + 0.5) / grid.w, 0.0).r; }

// 1 well inside the window, 0 at its rim and outside
float inside(vec2 w) {
	vec2 e = min(w - win.xy, win.xy + win.z - w);
	return win.z > 0.0 ? smoothstep(0.4, 4.0, min(e.x, e.y)) : 0.0;
}

// one train at w: x its height, y its slope along its heading. Crests narrower than the troughs, as on water.
vec2 train(vec4 k, vec2 w) {
	float a = dot(w, k.xy) - now * k.z;
	float e = exp(sin(a) - 1.0);
	return vec2(e - 0.466, e * cos(a)) * k.w * swell_amp * 2.0;
}

void vertex() {
	if (fine > 0.5) {
		VERTEX.xz = win.xy + UV * win.z;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = inside(wp.xz);
	float y = 0.0;
	for (int i = 0; i < WAVES; i++) {
		y += train(waves[i], wp.xz).x * (i < LONG ? 1.0 : near);
	}
	y *= smoothstep(1.5, 6.0, shore_at(wp.xz));
	if (fine > 0.5) {
		vec2 s = textureLod(sim, (wp.xz - win.xy) / win.z, 0.0).rg;
		y += mix(s.g, s.r, tick) * near;
	}
	y = max(y, -0.04 - 0.4 * smoothstep(1.8, 4.5, shore_at(wp.xz)));   // never through the lakebed (build_road.py)
	VERTEX.y += y;
	wp.y += y;
}

// how deep the bed lies
float bed_at(float shore) { return 0.12 + 0.75 * smoothstep(1.2, 4.0, shore) + 5.0 * smoothstep(3.0, 14.0, shore); }

// rounded stones on silt: x how light, y a gap's shade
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
	return vec2(id, smoothstep(0.02, 0.22, b - a));
}

// sunlight gathered by the waves into a moving net
float caustic(vec2 p) {
	vec2 q = p + 0.35 * wq_noise(p * 0.9 + vec2(now * 0.07, -now * 0.05)).yz;
	float a = abs(wq_noise(q * 1.7 + vec2(now * 0.06, 0.0)).x), b = abs(wq_noise(q * 2.3 - vec2(0.0, now * 0.08) + 9.0).x);
	return pow(clamp(1.0 - 3.2 * min(a, b) - 0.6 * max(a, b), 0.0, 1.0), 4.0);
}

void fragment() {
	vec2 w = wp.xz;
	float near = inside(w);
	vec2 e = min(w - win.xy, win.xy + win.z - w);
	bool here = win.z > 0.0 && min(e.x, e.y) > 0.5;
	if (here != (fine > 0.5)) {
		discard;
	}
	float shore = shore_at(w);
	if (shore <= 0.02) {
		discard;
	}
	float foam = 0.0, lift = 0.0;
	vec2 sg = vec2(0.0);
	if (here) {
		vec2 uv = (w - win.xy) / win.z;
		vec2 px = 1.0 / vec2(textureSize(sim, 0));
		vec4 s = textureLod(sim, uv, 0.0);
		if (s.a > 0.6) {   // inside a hull
			discard;
		}
		vec2 l = textureLod(sim, uv - vec2(px.x, 0.0), 0.0).rg, r = textureLod(sim, uv + vec2(px.x, 0.0), 0.0).rg;
		vec2 u = textureLod(sim, uv - vec2(0.0, px.y), 0.0).rg, d = textureLod(sim, uv + vec2(0.0, px.y), 0.0).rg;
		sg = vec2(mix(r.g - l.g, r.r - l.r, tick), mix(d.g - u.g, d.r - u.r, tick)) / (2.0 * px * win.z) * near;
		lift = mix(s.g, s.r, tick) * near;
		foam = s.b * near;
	}
	float wk = wq_wind_k();
	float dist = length(VERTEX);
	vec2 fw = fwidth(w);
	float px_ = length(fw);
	float calm = smoothstep(1.5, 6.0, shore);
	// the wind's trains; one too short for a pixel goes into the roughness instead
	vec2 g = vec2(0.0);
	float h = 0.0, rough = 0.0;
	for (int i = 0; i < WAVES; i++) {
		vec2 t = train(waves[i], w);
		float k = length(waves[i].xy);
		float seen = 1.0 - smoothstep(0.8, 2.4, px_ * k);
		g += t.y * waves[i].xy * seen * calm;
		h += t.x * calm;
		rough += pow(waves[i].w * swell_amp * k, 2.0) * (1.0 - seen);
	}
	// catspaws wander over the lake with the wind, more of them the harder it blows
	float gust = smoothstep(0.62 - 0.2 * wk, 0.82 - 0.12 * wk, vn((w - ck_ripple * 1.6) * 0.055) * 0.7 + vn((w - ck_ripple * 1.2) * 0.17 + 7.0) * 0.3);
	vec3 r1 = wq_ripples(w, now, 0.9, px_);
	float fuzz = 0.022 + 0.045 * wk + 0.05 * gust * (0.3 + wk);
	g += r1.yz * fuzz * (0.5 + 0.5 * calm) + sg;
	rough += fuzz * fuzz * smoothstep(0.02, 0.5, px_);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// down through the water to the bed: the ray bends at the surface, and the bed slopes, so step to it
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec3 ray = refract(view, normalize(vec3(-g.x * 1.6, 1.0, -g.y * 1.6)), 0.75);
	ray.y = min(ray.y, -0.25);
	float deep = bed_at(shore);
	vec2 b = w;
	for (int i = 0; i < 3; i++) {
		b = w + ray.xz / -ray.y * deep;
		deep = bed_at(shore_at(b));
	}
	float path = (deep + lift + h) / -ray.y;
	vec3 through = exp(-vec3(1.15, 0.46, 0.40) * max(path, 0.0));
	vec3 body = vec3(0.008, 0.036, 0.046);   // what the depths give back
	if (through.g > 0.02) {
		vec2 st = stones(b * 2.6), sm = stones(b * 6.5 + 3.0);
		float silt = smoothstep(0.42, 0.62, vn(b * 0.55 + 5.0));
		vec3 bed = mix(vec3(0.13, 0.13, 0.12), vec3(0.33, 0.31, 0.27), st.x) * (0.35 + 0.65 * st.y);
		bed = mix(bed, mix(vec3(0.16, 0.15, 0.13), vec3(0.30, 0.28, 0.24), sm.x) * (0.5 + 0.5 * sm.y), 0.5 * (1.0 - st.y) + 0.25);
		bed = mix(bed, vec3(0.20, 0.19, 0.155) * (0.85 + 0.3 * vn(b * 9.0)), silt * 0.8);
		bed *= 0.8 + 1.1 * caustic(b) * smoothstep(0.1, 0.5, deep);
		body = mix(body, bed, through);
	}
	// light held in the crests, most where you look through one
	float crest = clamp((h + lift * 1.5) / max(swell_amp * 1.4, 0.02), 0.0, 1.0);
	body += vec3(0.010, 0.048, 0.046) * crest * crest * (0.4 + 0.6 * (1.0 - abs(view.y)));

	// slush along the shelf's edge, broken into pans that ride the ripples
	float pans = vn(w * 2.3 + vec2(sin(now * 0.05), cos(now * 0.04)) * 0.3);
	float lip = smoothstep(2.3, 1.75, shore + (pans - 0.5) * 1.1);
	float loose = smoothstep(0.66, 0.72, pans) * smoothstep(4.0, 2.2, shore);
	float ice = max(lip, loose * 0.8);
	// foam is never a solid sheet: thick lace round small holes at its freshest, then threads, then flecks
	float lace = 1.0;
	if (foam > 0.01) {
		vec2 q = w * 3.4 + 0.5 * wq_noise(w * 1.3 + now * 0.05).yz;
		float cells = min(abs(wq_noise(q).x), abs(wq_noise(q * 2.3 + 4.0).x) * 0.8 + 0.03);
		lace = 1.0 - smoothstep(0.0, 0.34, cells);
		lace = lace * 0.8 + 0.2 * vn(w * 19.0);
	}
	float white = smoothstep(0.0, 0.3, min(foam, 0.75) - (1.0 - lace) * 0.85) * smoothstep(0.02, 0.3, foam);
	body = mix(body, vec3(0.10, 0.21, 0.22), clamp(foam, 0.0, 1.0) * 0.45);   // air under the surface
	body = mix(body, vec3(0.62, 0.72, 0.8), ice * 0.85);
	body = mix(body, vec3(0.80, 0.88, 0.91), white * 0.8);
	ALBEDO = body;
	float dry = max(ice, white * 0.9);
	ROUGHNESS = mix(clamp(sqrt(0.0006 + rough * 1.6), 0.02, 0.32), 0.8, dry);
	SPECULAR = mix(0.4, 0.3, dry);
	METALLIC = 0.0;
	EMISSION = (vec3(0.0025, 0.0085, 0.0145) + body * 0.02 + vec3(0.002, 0.008, 0.012) * crest) * (1.0 - dry);   // holds a little light at night, as the pond does
	float k = ck_fog.a * ck_fog_drive.x * haze_k * max(dist - 320.0, 0.0);   // clear up close, like fog.gdshader
	// the haze takes the sky's colour only partly: a pink dusk must not turn the dark water pink
	vec3 fc = mix(ck_fog.rgb, vec3(0.02, 0.04, 0.07) + vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * 0.35, 0.65);
	FOG = misted(vec4(fc, min(1.0 - exp(-k * k), haze_max)), wp, length(VERTEX), CAMERA_POSITION_WORLD.y);
}
