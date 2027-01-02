// The pond ice (1.0 iceMaterial): wind-streaked powder snow in soft patches, clear black ice between them (glossy, so the
// lantern and the moon glint in it), fine white cracks, frost toward the shore, grey wet slush round the fishing hole. The
// hole itself is cut in the shader (discard), so one flat mesh does for the whole sheet.

uniform vec4 uPond = vec4(-0.3, -9.6, 3.8, 2.45);
uniform vec3 uHole = vec3(-1.05, -8.85, 1.0);
uniform float uOpen = 1.0;    // 0: frozen over, no hole yet (scripts/pond_ice.gd)
uniform float uCrack = 0.0;   // how far the cracks have run from its middle, in hole radii
uniform vec2 uSeed[15];       // the middles of the plates it breaks into, in hole radii
uniform vec3 base_col : source_color = vec3(0.553, 0.706, 0.796);
varying vec3 vW;
#ifdef SHARD
uniform float uTop = 0.0;      // the water, in the world
uniform vec3 uFrom;           // where in the sheet this piece was: it keeps the very ice it is made of (scripts/pond_ice.gd)
varying float vSide;
#endif

float iH(vec2 p) {   // no sin: it came out differently for the same corner in two cells, and the whole sheet was drawn in blocks
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float iN(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(iH(i), iH(i + vec2(1.0, 0.0)), f.x), mix(iH(i + vec2(0.0, 1.0)), iH(i + vec2(1.0, 1.0)), f.x), f.y);
}
float iF(vec2 p) { return iN(p) * 0.55 + iN(p * 2.1 + 3.7) * 0.3 + iN(p * 4.7 - 1.3) * 0.15; }

// Old frozen seams: x how close to one, 0 on it; y a number of the pan it is in
vec2 pans(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0, id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			float d = length(c + 0.15 + 0.7 * vec2(iH(i + c), iH(i + c + 31.7)) - f);
			if (d < a) { b = a; a = d; id = iH(i + c + 9.3); } else { b = min(b, d); }
		}
	}
	return vec2(b - a, id);
}
// Bubbles frozen in, a ring of light round each
float bubbles(vec2 p) {
	vec2 i = floor(p);
	float r = 0.04 + 0.22 * iH(i + 5.1) * iH(i + 2.7);
	float d = length(fract(p) - 0.27 - 0.46 * vec2(iH(i), iH(i + 17.0)));
	return step(0.45, iH(i + 23.0)) * ((1.0 - smoothstep(0.0, 0.05, abs(d - r))) * 0.8 + (1.0 - smoothstep(r - 0.03, r, d))  * 0.35);
}

// The seams the sheet will break along (pond_ice.gd `plates` cuts the same ones): p in hole radii. x: how far from the nearest, y: a number of the plate.
vec2 warp(vec2 q) {   // the same sum as pond_ice.gd `warp`
	return (vec2(sin(q.y * 11.0 + 1.3) * 0.015 + sin(q.y * 37.0 + q.x * 9.0) * 0.011, sin(q.x * 12.0 + 4.1) * 0.015 + sin(q.x * 33.0 - q.y * 8.0 + 2.0) * 0.011))
			* (1.0 - smoothstep(0.8, 1.0, length(q)));
}
vec2 seams(vec2 p) {
	vec2 q = p - warp(p - warp(p));
	int near = 0;
	float best = 99.0;
	for (int i = 0; i < 15; i++) {
		float d = dot(q - uSeed[i], q - uSeed[i]);
		if (d < best) { best = d; near = i; }
	}
	float m = 9.0;
	for (int j = 0; j < 15; j++) {
		if (j != near) m = min(m, dot((uSeed[near] + uSeed[j]) * 0.5 - q, normalize(uSeed[j] - uSeed[near])));
	}
	return vec2(max(m, 0.0), float(near));
}
// The same, as far as the cracks have run (`k`); past the rim they wander on by themselves. x: how far to the nearest, y: its plate, z: how far open (1 in the middle, 0 where it ends).
vec3 web(vec2 p, float k) {
	float r = length(p);
	vec2 s = seams(p + (vec2(iN(p * 4.0 + 7.0), iN(p * 4.0 + 47.0)) - 0.5) * 0.3 * smoothstep(0.97, 1.35, r));
	float front = k * (1.0 + 0.45 * (iN(p * 1.3 + 4.0) - 0.5));
	return vec3(s.x + step(front, r) * 9.0, s.y, 1.0 - smoothstep(front * 0.2, front, r));
}

void vertex() {
	vW = VERTEX;   // the pond's own space = the cabin's coordinates
#ifdef SHARD
	vW += uFrom;
	vSide = 1.0 - step(0.5, NORMAL.y);
#endif
}
void fragment() {
	vec2 w = vW.xz;
	vec2 hv = w - uHole.xy;
	float ha = atan(hv.y, hv.x);
	if (uOpen > 0.5 && length(hv) < uHole.z * (1.0 + sin(ha * 5.0) * 0.06)) {
		discard;
	}
	float e = length((w - uPond.xy) / uPond.zw);
	float dh = uOpen > 0.5 ? length(hv) / uHole.z : 9.0;   // no slush round a hole that is not there
	float powder = smoothstep(0.56, 0.74, iF(vec2(w.x * 0.5, w.y * 1.8) + 2.0)) * (0.55 + 0.45 * smoothstep(0.3, 0.9, e));
	powder *= smoothstep(1.25, 1.9, dh);
	float frost = smoothstep(0.84, 1.0, e + (iN(w * 3.0) - 0.5) * 0.1);
	float clear = (1.0 - powder) * (1.0 - frost) * smoothstep(0.15, 0.55, iF(w * 0.9 + 9.0));
	vec2 bent = w + (vec2(iF(w * 1.7), iF(w * 1.7 + 21.0)) - 0.5) * 0.45;
	vec2 pan = pans(bent * 0.62 + 3.0);
	float crk = (1.0 - smoothstep(0.004, 0.022, pan.x)) + (1.0 - smoothstep(0.0, 0.16, pan.x)) * 0.22;   // the seam, and the milky ice by it
	crk = max(crk, (1.0 - smoothstep(0.004, 0.03, pans(bent * 1.9 + 8.0).x)) * 0.45 * smoothstep(0.5, 0.7, iN(w * 0.8 + 4.0)));
	crk *= 1.0 - powder * 0.85;
	mat2 turn = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));   // two sizes, askew to each other, so no rows show
	float bub = max(bubbles(turn * w * 6.0), bubbles(w.yx * 13.0 + 4.0)) * smoothstep(0.52, 0.70, iF(w * 1.1 + 14.0)) * (1.0 - powder) * (1.0 - frost);
	float slush = smoothstep(1.45, 1.05, dh);
	vec3 ice = base_col;
	ice *= 0.90 + 0.18 * pan.y;   // every pan froze a little differently
	ice = mix(ice, vec3(0.055, 0.185, 0.275), clear * 0.85);
	ice = mix(ice, vec3(0.62, 0.80, 0.90), bub * 0.42);
	ice = mix(ice, vec3(0.78, 0.87, 0.93), frost * 0.8);
	ice = mix(ice, vec3(0.9, 0.94, 0.98), crk * 0.55);
	ice = mix(ice, vec3(0.6, 0.66, 0.72), slush * 0.7);
	ice = mix(ice, vec3(0.9, 0.93, 0.97), powder * 0.85);
	float rough = mix(mix(0.12, 0.05, clear), 0.95, max(max(powder, frost * 0.7), slush * 0.5));
	float shine = 0.2 * (1.0 - max(powder, frost * 0.6));
	vec3 glow = vec3(0.00605, 0.0212, 0.0423) * 0.35;   // 1.0 emissive 0x12283A (linear) at .35
	vec2 p = hv / uHole.z;
	float pr = length(p);
	if (uCrack > 0.0 && pr < uCrack * 1.5) {
		float fresh = uOpen > 0.5 ? 0.45 : 1.0;   // round the open hole they have begun to heal
		float jolt = (1.0 - smoothstep(uCrack * 0.35, uCrack * 1.3, pr)) * fresh;
		ice = mix(ice, vec3(0.050, 0.150, 0.215), jolt * 0.8);   // the struck ice is jolted clear, its powder shaken off, so you see down into it
		rough = mix(rough, 0.07, jolt);
		vec3 w0 = web(p, uCrack);
		float e_ = 0.004;
		vec2 away = clamp(vec2(web(p + vec2(e_, 0.0), uCrack).x - w0.x, web(p + vec2(0.0, e_), uCrack).x - w0.x) / e_, vec2(-1.0), vec2(1.0));
		vec2 tilt = vec2(0.0);
		float star = iN(vec2(ha * 9.0 + 40.0, pr * 2.0)) * 0.6 + iN(vec2(ha * 23.0 + 80.0, pr * 5.0)) * 0.4;   // streaks out from the blow
#ifndef SHARD
		// down into it: each crack leans under one of its plates, a sheet of trapped air that catches the light and frays out with depth
		vec3 dir = inverse(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
		vec2 slide = dir.xz / max(-dir.y, 0.25) * 0.05 / uHole.z;   // the light bends in the ice: lower down shows further off
		float air = 0.0;
		for (int i = 0; i < 4; i++) {
			float z = float(i) / 3.0;
			vec2 q = p + slide * z;
			vec3 w = web(q, uCrack);
			float lean = iH(vec2(w.y, 11.0));
			float wide = (0.015 + 0.15 * lean * lean) * (0.35 + 0.65 * w.z) * (1.0 - 0.45 * z);
			vec2 along = vec2(-away.y, away.x);
			float frays = iN(vec2(dot(q, along) * 46.0, w.x * 9.0 + w.y * 7.0)) * 0.6 + iN(vec2(dot(q, along) * 17.0 + 9.0, w.x * 5.0)) * 0.4;
			air += (1.0 - smoothstep(wide * (0.15 + 0.3 * frays), wide * (0.5 + 0.9 * frays), w.x)) * (0.35 + 0.65 * frays) * (1.0 - 0.6 * z) * smoothstep(0.0, 0.2, w.z);
		}
		air *= 0.34;
		// hairlines, close together by the blow and fewer further out
		float near_ = 1.0 - smoothstep(uCrack * 0.15, uCrack * 0.75, pr);
		vec2 h = p + slide * 0.5 + (vec2(iN(p * 13.0), iN(p * 13.0 + 31.0)) - 0.5) * 0.05;
		vec2 shard = pans(h * 7.0 + 5.0);
		float hair = (1.0 - smoothstep(0.004, 0.036, shard.x)) * smoothstep(0.0, 0.35, near_ * 1.3 - iH(vec2(shard.y, 2.0)));
		vec2 dust_ = pans(h * 17.0 + 11.0);
		hair = max(hair, (1.0 - smoothstep(0.01, 0.08, dust_.x)) * smoothstep(0.0, 0.3, near_ * near_ - iH(vec2(dust_.y, 4.0))) * 0.6);
		air = max(air, hair * 0.62);
		air = max(air, (1.0 - smoothstep(0.0, 0.16 + 0.30 * uCrack, pr)) * smoothstep(0.35, 0.85, star) * 0.9);   // the white bruise round it
		ice = mix(ice, vec3(0.66, 0.82, 0.91), min(air, 0.85) * fresh);
		rough = mix(rough, 0.3, min(air, 1.0) * 0.6);
		glow += vec3(0.020, 0.034, 0.048) * min(air, 1.0) * fresh;
#endif
		// its top: a dark gap, thin at the ends and wider where it was hit, between two broken edges that catch the light
		float gap = (0.0012 + 0.0062 * w0.z * w0.z * smoothstep(0.25, 0.85, uCrack)) * mix(0.35, 1.5, iN(p * 7.0 + 3.0));
		float lip = gap + 0.004 + 0.012 * iN(p * 21.0);
		float cut = (1.0 - smoothstep(gap * 0.5, gap + 0.0006, w0.x)) * fresh;
		float edge = (1.0 - smoothstep(gap, lip, w0.x)) * (1.0 - cut) * fresh;
		tilt = -away * edge * 0.8;
		if (uOpen < 0.5) {   // every plate has tipped a little its own way, and the lantern shines off each differently
			float loose = smoothstep(0.45, 0.8, uCrack) * step(pr, 1.0) * w0.z;
			tilt += (vec2(iH(vec2(w0.y, 1.0)), iH(vec2(w0.y, 2.0))) - 0.5) * 0.22 * loose;
			ice *= 1.0 + (iH(vec2(w0.y, 5.0)) - 0.5) * 0.6 * loose;
			// where the point went in: a small pit of crushed ice, all facets
			float pit = (0.045 + 0.05 * uCrack) * (0.7 + 0.7 * star);
			float hit = 1.0 - smoothstep(pit * 0.8, pit, pr);
			vec2 facet = pans(p * 52.0);
			ice = mix(ice, mix(vec3(0.34, 0.50, 0.60), vec3(0.94, 0.97, 1.0), iH(vec2(facet.y, 3.0))) * (0.25 + 0.75 * smoothstep(pit * 0.1, pit * 0.9, pr)) * (0.6 + 0.4 * smoothstep(0.0, 0.12, facet.x)), hit);
			tilt = mix(tilt, (vec2(iH(vec2(facet.y, 7.0)), iH(vec2(facet.y, 8.0))) - 0.5) * 1.4 - p / pit * 0.7, hit);
			rough = mix(rough, 0.30, hit);
			cut *= 1.0 - hit;
		}
		ice = mix(ice, vec3(0.84, 0.93, 0.98), edge * 0.8);
		ice = mix(ice, vec3(0.008, 0.026, 0.040), cut);
		glow = mix(glow + vec3(0.05, 0.075, 0.105) * edge, vec3(0.0), cut);
		rough = mix(rough, 0.18, edge);
		shine *= 1.0 - cut;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz * (FRONT_FACING ? 1.0 : 0.0));
	}
	ALBEDO = ice;
	ROUGHNESS = rough;
	METALLIC = shine;
	EMISSION = glow;
#ifdef SHARD
	ALBEDO = mix(ALBEDO, vec3(0.62, 0.78, 0.88), vSide * 0.75);   // broken edges, pale and cloudy
	ROUGHNESS = mix(ROUGHNESS, 0.35, vSide);
	// The pond's water is a disc with a black one just under it, so what is below is drawn on the water itself, where you look through it, bluer and fainter the deeper it is
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	float deep = uTop - at.y;
	ALPHA = 1.0;
	vec4 clip = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	if (deep > 0.0 && eye.y > uTop) {
		vec3 cut = mix(eye, at, (eye.y - uTop) / (eye.y - at.y));
		clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(cut, 1.0));
		float murk = 1.0 - exp(-deep * 2.2);
		ALBEDO = mix(ALBEDO * vec3(0.62, 0.84, 1.0), vec3(0.03, 0.07, 0.13), murk);
		EMISSION *= 1.0 - murk;
		ALPHA = 0.80 * (1.0 - smoothstep(0.0, 1.7, deep));
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
	DEPTH = clip.z / clip.w;
#endif
}
