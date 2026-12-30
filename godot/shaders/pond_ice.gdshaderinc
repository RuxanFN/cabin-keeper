// The pond ice (1.0 iceMaterial): wind-streaked powder snow in soft patches, clear black ice between them (glossy, so the
// lantern and the moon glint in it), fine white cracks, frost toward the shore, grey wet slush round the fishing hole. The
// hole itself is cut in the shader (discard), so one flat mesh does for the whole sheet.

uniform vec4 uPond = vec4(-0.3, -9.6, 3.8, 2.45);
uniform vec3 uHole = vec3(-1.05, -8.85, 1.0);
uniform float uOpen = 1.0;    // 0: frozen over, no hole yet (scripts/pond_ice.gd)
uniform float uCrack = 0.0;   // how far the cracks have run from its middle, in hole radii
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

// Cracks from the middle, `k` hole radii long: nine crooked ones that fork, and once they are long, broken rings between them. x: the white of them, y: how close by.
vec2 cracks(vec2 p, float k) {
	float r = length(p);
	if (k <= 0.0 || r > k * 1.3) {
		return vec2(0.0);
	}
	float a = atan(p.y, p.x);
	float m = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float len = k * (0.62 + 0.55 * iH(vec2(fi, 3.0)));
		float q = r / len;
		float at = fi * TAU / 9.0 + (iH(vec2(fi, 7.0)) - 0.5) * 0.5 + (iN(vec2(r * 7.0 + fi * 11.0, fi * 5.0)) - 0.5) * 0.50;
		float w = mix(0.021, 0.004, clamp(q, 0.0, 1.0)) * (0.7 + 0.5 * k);
		float fork = max(q - 0.42, 0.0) * 0.62;
		for (int j = -1; j <= 1; j++) {
			float d = abs(mod(a - at - float(j) * fork + PI, TAU) - PI) * r;
			float on = j == 0 ? 1.0 : step(0.42, q) * step(0.35, iH(vec2(fi, 20.0 + float(j))));
			m = max(m, (1.0 - smoothstep(w * 0.45, w, d)) * step(q, 1.0) * on);
		}
	}
	for (int i = 0; i < 2; i++) {
		float at = (0.34 + 0.36 * float(i)) + (iN(vec2(a * 2.2 + 9.0, float(i) * 4.0)) - 0.5) * 0.16;
		float on = step(at * 1.25, k) * step(0.38, iN(vec2(a * 2.6 + 3.0, float(i) * 9.0 + 1.0)));
		m = max(m, (1.0 - smoothstep(0.006, 0.015, abs(r - at))) * on);
	}
	m = max(m, 1.0 - smoothstep(0.07, 0.13, r + (iN(p * 26.0) - 0.5) * 0.09));   // crushed white where the point goes in
	return vec2(m, (1.0 - smoothstep(k * 0.35, k * 1.2, r)) * 0.55);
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
	vec2 cr = uOpen > 0.5 ? vec2(0.0) : cracks(hv / uHole.z, uCrack);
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
	ice = mix(ice, vec3(0.10, 0.22, 0.30), cr.y * (1.0 - powder * 0.5));   // the struck ice is jolted clear, so its cracks show
	ice = mix(ice, vec3(0.93, 0.97, 1.0), cr.x);
	ALBEDO = ice;
	ROUGHNESS = mix(mix(0.12, 0.05, clear), 0.95, max(max(powder, frost * 0.7), slush * 0.5));
	METALLIC = 0.2 * (1.0 - max(powder, frost * 0.6));
	EMISSION = vec3(0.00605, 0.0212, 0.0423) * 0.35   // 1.0 emissive 0x12283A (linear) at .35
			+ vec3(0.13, 0.19, 0.27) * cr.x;   // the fresh cracks stay white in the lantern's yellow light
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
