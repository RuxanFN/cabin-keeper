shader_type spatial;
#include "clay_detail.gdshaderinc"
// The inside of cut food (scripts/mesh_cut.gd): UV.x is 0 in the middle of the face and 1 at the skin, UV2 the way from the middle in metres.
// Each food has its own, pressed into the clay as well as coloured (`high`, in metres).
uniform int kind = 0;   // as in CutBoard.FOOD: 0 carrot, 1 potato, 2 onion, 3 turnip, 4 mushroom, 5 fish, 6 corn
uniform vec3 flesh : source_color = vec3(1.0, 0.62, 0.31);
uniform vec3 heart : source_color = vec3(1.0, 0.85, 0.63);
uniform vec3 skin : source_color = vec3(0.72, 0.28, 0.10);
uniform vec4 broth : source_color = vec4(0.0);   // in the pot: what stains it, and how much (soup_pot.gd)
varying vec3 cp;

void vertex() {
	cp = VERTEX;
}

float line_(float v, float w) {   // 1 on the line where v is 0
	return 1.0 - smoothstep(w * 0.4, w, abs(v));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float dots(vec2 p, float size, float few) {   // little round flecks strewn about, a cell each
	vec2 c = floor(p);
	vec2 at = 0.3 + 0.4 * vec2(hash(c), hash(c + 7.3));
	return (1.0 - smoothstep(size * 0.6, size, length(fract(p) - at))) * step(few, hash(c + 3.1));
}

// Rays from the middle that run all the way round without a seam: `n` of them, each with its own strength.
float rays(float a, float n, float seed) {
	float k = a / 6.28318 * n + n, i = floor(k);
	return line_(fract(k) - 0.3 - 0.4 * hash(vec2(mod(i, n), seed)), 0.22) * hash(vec2(mod(i, n), seed + 2.0));
}

void fragment() {
	vec2 q = UV2;
	float r = UV.x, a = atan(q.y, q.x);
	float wob = sin(a * 3.0 + 1.0) * 0.03 + sin(a * 7.0) * 0.02;   // pressed by hand, nothing quite round
	float mottle = noise(q * 260.0) * 0.6 + noise(q * 700.0) * 0.4;
	vec3 col = flesh;
	float high = mottle * 0.00025, rim = 0.94, wet = 0.0;
	if (kind == 0) {          // a pale star of a core, a dark ring, fibres out to the skin
		float core = 0.43 + sin(a * 8.0) * 0.05 + wob;
		float in_ = 1.0 - smoothstep(core - 0.03, core + 0.03, r);
		float ray = rays(a, 34.0, 1.0);
		col = mix(col, mix(flesh, heart, 0.45), ray * smoothstep(core, core + 0.1, r) * (1.0 - smoothstep(0.75, 0.92, r)) * 0.8);
		col = mix(col, flesh * vec3(0.97, 0.80, 0.70), smoothstep(0.72, 0.92, r) * 0.6);
		col = mix(col, mix(heart, flesh, 0.45 * rays(a, 16.0, 5.0) * smoothstep(0.08, 0.2, r)), in_);
		col = mix(col, flesh * vec3(1.0, 0.92, 0.65), (1.0 - smoothstep(0.07, 0.12, r)) * 0.8);
		float ring = line_(r - core - 0.03, 0.05);
		col = mix(col, skin, 0.55 * ring);
		high += in_ * 0.0005 - ring * 0.0006 + ray * 0.0002;
	} else if (kind == 1) {   // waxy and wet: a watery middle with arms, a ring under the peel, starch grains and an odd fleck
		float arms = 0.24 + 0.13 * sin(a * 5.0 + 0.7) + 0.10 * sin(a * 3.0 + 2.0) + (mottle - 0.5) * 0.10;
		float pith = 1.0 - smoothstep(arms - 0.06, arms + 0.10, r);
		col = mix(mix(heart, flesh, smoothstep(0.2, 0.8, r)), flesh * vec3(0.93, 0.86, 0.62), pith * 0.75);
		float ring = line_(r - 0.80 - wob - (noise(q * 180.0) - 0.5) * 0.05, 0.045);
		col = mix(col, flesh * vec3(0.84, 0.72, 0.46), ring * 0.8);
		col = mix(col, vec3(1.0, 0.98, 0.88), dots(q * 520.0, 0.30, 0.45) * 0.55);
		float fleck = dots(q * 150.0 + 3.0, 0.16, 0.82) * step(r, 0.9);
		col = mix(col, vec3(0.55, 0.38, 0.20), fleck * 0.75);
		high += -pith * 0.0005 - ring * 0.0004 - fleck * 0.0006;
		wet = pith;
	} else if (kind == 2) {   // coats within coats, each with a fine skin and veins, round a small green heart off the middle
		float k = (r + wob * 0.7 + (noise(q * 120.0) - 0.5) * 0.03) * 5.4, coat = fract(k), nth = floor(k);
		float seam = line_(coat - 0.5, 0.11) * step(0.5, k);
		col = mix(flesh, heart, 0.15 + 0.55 * smoothstep(0.5, 1.0, abs(coat - 0.5) * 2.0));
		col = mix(col, vec3(0.90, 0.92, 0.78), 0.5 * (1.0 - smoothstep(0.5, 1.6, k)));
		col = mix(col, vec3(0.60, 0.38, 0.64), 0.6 * seam);
		float vein = rays(a + nth * 0.37, 30.0 + nth * 6.0, nth) * step(0.5, k) * (1.0 - seam);
		col = mix(col, vec3(0.80, 0.68, 0.84), vein * 0.55);
		high += -seam * 0.0004;
		wet = 1.0;
		rim = 0.955;
	} else if (kind == 3) {   // crisp: fine rays, a woody ring, water-clear patches, violet bleeding in from the skin
		float ray = rays(a, 46.0, 2.0) * smoothstep(0.12, 0.3, r);
		col = mix(heart, flesh, smoothstep(0.0, 0.7, r));
		col = mix(col, vec3(0.84, 0.80, 0.72), ray * 0.65 * (1.0 - smoothstep(0.7, 0.86, r)));
		col = mix(col, vec3(0.86, 0.85, 0.76), smoothstep(0.5, 0.75, noise(q * 130.0 + 9.0)) * 0.55);
		for (int i = 1; i < 4; i++) {
			col = mix(col, vec3(0.80, 0.74, 0.70), 0.35 * line_(r - 0.19 * float(i) - wob, 0.02));
		}
		float ring = line_(r - 0.82 - wob, 0.035);
		col = mix(col, vec3(0.70, 0.52, 0.64), 0.75 * ring);
		col = mix(col, vec3(0.72, 0.42, 0.66), 0.65 * smoothstep(0.80 + 0.06 * noise(vec2(a * 9.0, 1.0)), 0.96, r));
		high += -ring * 0.0006 + ray * 0.0003;
		wet = 0.6;
	} else if (kind == 4) {   // pale threads down the stalk and fanning into the cap, dark gills in two combs under it
		float cap_ = smoothstep(0.040, 0.043, cp.y);
		float gill = cap_ * (1.0 - smoothstep(0.048, 0.051, cp.y)) * smoothstep(0.013, 0.016, abs(cp.z));
		float comb = smoothstep(-0.3, 0.3, sin(cp.z * 2600.0));
		float thread = noise(mix(vec2(cp.z * 1100.0, cp.y * 90.0), vec2(atan(cp.z, cp.y - 0.02) * 26.0, length(vec2(cp.z, cp.y - 0.02)) * 130.0), cap_));
		col = mix(mix(flesh, heart, thread), flesh * vec3(0.84, 0.74, 0.62), smoothstep(0.55, 0.9, thread) * 0.6);
		col = mix(col, flesh * vec3(0.80, 0.66, 0.50), smoothstep(0.66, 0.92, r) * 0.55);
		col = mix(col, mix(vec3(0.34, 0.19, 0.11), vec3(0.66, 0.46, 0.29), comb), gill * 0.95);
		high += thread * 0.0004 + gill * (comb - 1.0) * 0.0010;
		rim = mix(0.985, 0.93, cap_);
	} else if (kind == 5) {   // salmon flakes in chevrons, a dark seam down each side, a backbone with its marrow, ribs round the belly
		float v = abs(q.x) + abs(q.y) * 0.55 + (noise(q * 190.0) - 0.5) * 0.0022;
		float flake = line_(fract(v * 175.0) - 0.5, 0.17) * smoothstep(0.16, 0.3, r);
		col = mix(flesh, flesh * vec3(1.0, 0.82, 0.78), noise(q * 230.0));
		col = mix(col, heart, 0.9 * flake);
		float blood = line_(q.y, 0.0030) * smoothstep(0.18, 0.3, r) * (1.0 - smoothstep(0.75, 0.95, r));
		col = mix(col, vec3(0.62, 0.20, 0.18), 0.65 * blood);
		float rib = line_(abs(fract(a * 2.2) - 0.5) - 0.1, 0.07) * smoothstep(0.24, 0.3, r) * (1.0 - smoothstep(0.56, 0.62, r));
		col = mix(col, vec3(1.0, 0.95, 0.88), 0.55 * rib);
		float d = length(q), bone = 1.0 - smoothstep(0.0038, 0.0045, d);
		col = mix(col, vec3(0.60, 0.22, 0.20), line_(d - 0.0050, 0.0013) * 0.8);
		col = mix(col, vec3(0.99, 0.95, 0.86), bone);
		col = mix(col, vec3(0.74, 0.34, 0.28), 1.0 - smoothstep(0.0011, 0.0017, d));
		col = mix(col, vec3(0.97, 0.92, 0.88), 0.8 * smoothstep(0.84, 0.90, r));   // the fat under the skin
		high += -flake * 0.0006 + bone * 0.0010 - (1.0 - smoothstep(0.0011, 0.0017, d)) * 0.0010;
		wet = 1.0;
	} else {                  // a pithy cob in its woody ring, and a row of fat kernels set in it, each with its skin and pale germ
		float cob = 0.50 + wob * 0.6, n = 14.0;
		float k = a / 6.28318 * n + n, row = abs(fract(k) - 0.5), deep = clamp((r - cob) / (0.95 - cob), 0.0, 1.0);
		float gap = smoothstep(0.34, 0.46, row + 0.10 * (1.0 - smoothstep(0.0, 0.25, deep)) + 0.10 * smoothstep(0.75, 1.0, deep));
		float germ = (1.0 - smoothstep(0.10, 0.17, row)) * smoothstep(0.04, 0.10, deep) * (1.0 - smoothstep(0.42, 0.55, deep));
		vec3 kern = mix(flesh * vec3(1.0, 0.90, 0.70), flesh, smoothstep(0.0, 0.6, deep)) * (0.94 + 0.12 * hash(vec2(mod(floor(k), n), 4.0)));
		kern = mix(kern, vec3(1.0, 0.96, 0.80), germ * 0.9);
		kern = mix(kern, skin, gap * 0.7);
		vec3 pith = mix(vec3(0.97, 0.93, 0.80), vec3(0.86, 0.78, 0.58), dots(q * 420.0, 0.34, 0.35) * 0.8);
		pith = mix(pith, vec3(0.74, 0.60, 0.38), 0.75 * line_(r - cob * 0.62, 0.05));
		pith = mix(pith, vec3(0.90, 0.80, 0.60), smoothstep(cob * 0.66, cob * 0.8, r) * 0.7);
		float out_ = smoothstep(cob - 0.02, cob + 0.03, r);
		col = mix(pith, kern, out_);
		high += out_ * ((1.0 - gap) * 0.0016 - germ * 0.0004) - dots(q * 420.0, 0.34, 0.35) * (1.0 - out_) * 0.0004;
		wet = out_;
	}
	float peel = smoothstep(rim - 0.015, rim + 0.015, r);
	col = mix(col * (0.95 + 0.10 * mottle), skin, peel);
	high += peel * 0.0006;
	vec3 n = normalize(NORMAL);
	// the relief, straight from how `high` changes across the screen
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec3 ax = cross(py, n), ay = cross(n, px);
	float det = dot(px, ax);
	float near = 1.0 - smoothstep(0.9, 1.6, length(VERTEX));   // further off it would only sparkle, and edge on
	near *= smoothstep(0.15, 0.5, dot(n, VIEW));
	n = normalize(abs(det) * n - sign(det) * (dFdx(high) * ax + dFdy(high) * ay) * near + vec3(0.0, 0.0, 1e-12));
	vec3 own = vec3(1.0, 0.0, 0.0), was = own;
	clay_detail(cp, own, col, length(VERTEX), 0.9);
	vec3 round_ = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, q.y, q.x, 0.0)).xyz;   // softly rounded over toward the skin
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * (own - was), 0.0)).xyz + normalize(round_ + vec3(1e-6)) * 0.5 * smoothstep(0.90, 1.0, r));
	ALBEDO = mix(col, col * broth.rgb * 1.5, broth.a);
	ROUGHNESS = mix(0.55, 0.32, wet);   // freshly cut
	SPECULAR = 0.45;
}
