// Clay water (Christian, 2026-12-22): fat rolled bands of colour, cream foam pressed along the banks, falls in thick ropes.
// Shared by the town's water (town_water.gdshader) and the far falls, wild rivers and village water (falls_water.gdshader).
float cw_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float cw_n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cw_h(i), cw_h(i + vec2(1, 0)), f.x), mix(cw_h(i + vec2(0, 1)), cw_h(i + vec2(1, 1)), f.x), f.y);
}
const vec3 CW_DEEP = vec3(0.075, 0.215, 0.29);
const vec3 CW_MID = vec3(0.15, 0.36, 0.45);
const vec3 CW_PALE = vec3(0.37, 0.62, 0.70);
const vec3 CW_FOAM = vec3(0.90, 0.95, 0.97);

vec3 cw_tone(float h) {   // three clays, their edges soft as a thumb's
	return mix(mix(CW_DEEP, CW_MID, smoothstep(0.40, 0.52, h)), CW_PALE, smoothstep(0.66, 0.74, h));
}

// A river: uv.x 0..1 across `wide` metres, uv.y metres / 6 downstream. rgb, and the height of its bands in a.
vec4 cw_river(vec2 uv, float wide, float bank, float t, float speed) {
	float x = uv.x * wide, y = uv.y * 6.0 - t * speed;
	float h = cw_n(vec2(x * 1.1 + 0.5 * cw_n(vec2(y * 0.5, 3.0)), y * 0.38)) * 0.65 + cw_n(vec2(x * 2.3 + 7.0, y * 0.8 - t * 0.2)) * 0.35;
	float d = min(uv.x, 1.0 - uv.x) * wide - bank;   // metres in from the bank you see
	float side = uv.x < 0.5 ? 0.0 : 9.0;
	float foam = smoothstep(0.10, -0.02, d - 0.42 * cw_n(vec2(uv.y * 6.0 * 1.4 - t * speed * 0.45, side)));
	foam = max(foam, smoothstep(0.80, 0.86, h) * 0.8);
	return vec4(mix(cw_tone(h), CW_FOAM, foam), h + foam * 0.5);
}

// Still water: slow blobs, and rings spreading from where the falls land (centre.z > 0: how far they reach).
vec4 cw_still(vec2 w, vec3 centre, float t) {
	float h = cw_n(w * 0.55 + vec2(t * 0.10, -t * 0.07)) * 0.6 + cw_n(w * 1.2 - vec2(t * 0.12, t * 0.05)) * 0.4;
	float foam = 0.0;
	if (centre.z > 0.0) {
		float r = distance(w, centre.xy), k = 9.0 / centre.z;
		float ring = sin(r * 3.0 * k - t * 2.4 + 2.0 * cw_n(w * 0.6 * k));
		foam = smoothstep(0.72, 0.92, ring) * smoothstep(centre.z, centre.z * 0.35, r) * 0.85;
	}
	return vec4(mix(cw_tone(h), CW_FOAM, foam), h + foam * 0.5);
}

// Falls: p.x metres across, p.y metres down, both over `grain` (the size of a rope); speed in the same metres.
vec4 cw_falls(vec2 p, float t, float speed) {
	float y = p.y - t * speed;
	float wob = 0.35 * cw_n(vec2(p.x * 0.7, y * 0.18));
	float rope = 0.5 + 0.5 * sin((p.x + wob) * 4.2);
	float h = cw_n(vec2((p.x + wob) * 1.9, y * 0.30)) * 0.6 + cw_n(vec2(p.x * 4.1, y * 0.55 - t * speed * 0.25)) * 0.4;
	h = h * 0.75 + rope * 0.25;
	vec3 c = mix(vec3(0.42, 0.66, 0.76), vec3(0.68, 0.85, 0.91), smoothstep(0.30, 0.42, h));
	return vec4(mix(c, CW_FOAM, smoothstep(0.44, 0.54, h)), h);
}
