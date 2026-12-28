// The one snow: how every snow surface outdoors is coloured, lit and dented. snow.gdshader draws the snow that is its own mesh with it,
// clay.gdshader and clay_vista.gdshader the snow painted into a clay model's map (`clay_snow`), so there is one snow whatever it lies on.
global uniform vec4 snow_lit;                      // x: the windows' glow, y: the open door (SnowLook sets it once a frame)
global uniform mat4 snow_inn_inv;                  // world -> the inn's own coordinates (the windows are in them)
global uniform sampler2DArray snow_trail;   // 64 chunks of 256x256: r = tile id + .5 + depth, g = the snow clock when pressed
global uniform vec4 snow_trail_info;        // tile metres, snow clock now, fill seconds, texels per tile side
global uniform sampler2D snow_ground;       // the window round the camera: r = height * mask, g = mask (snow here, rasterised)
global uniform sampler2D snow_ground_col;   // the same window: rgb = the snow's own colour (linear) * mask, a = mask
global uniform vec4 snow_ground_info;       // the window's origin x, z, 1 / width, 1 / depth in metres
global uniform sampler2D snow_bank;         // the rivers' banks round the camera, like snow_ground but every 12.5 cm
global uniform vec4 snow_bank_info;
global uniform sampler2D snow_noise : filter_nearest, repeat_enable;
global uniform vec4 snow_ring;              // centre x, z, half size with its apron, 1 while the ring is out
const float RING = 8.0;                     // the half size of the fine ring itself, and of the banks' (SnowTrails.HALF)

global uniform float snow_cheap;             // 1 on Low (Quality.renderer): one noise for the drifts of colour, no ripples or grain; trails stay

global uniform vec4 snow_state;             // the weather on it (SnowLook.weather): x fresh, y scoured, z crusted, w powder veils
global uniform vec4 snow_fire;              // the bonfire (Bonfire): world x, z, how far the snow round it has melted, how wet it is
global uniform float snow_dunes;            // 1 on the train ride (arrival.gd): the open fields in drifts you can see from far off
global uniform vec4 ck_alpen;                      // sky.gd: xyz the sun's direction, w alpenglow (0 to 1, after the sun has set behind the yard)
global uniform vec2 snow_blow;              // metres the wind has carried the veils so far

const vec3 SNOW = vec3(0.7913, 0.8308, 0.8963);   // SnowLook.SNOW, linear

// The prevailing wind (blowing toward +x a little toward +z, like Snowfall.wind's default): ripples run across it, scoured
// streaks along it, and SnowDress banks the drifts on its lee side.
const vec2 WIND = vec2(0.8, 0.6);

// The noise's random numbers come from a small picture (snow_noise.png, tools/bake_snow_noise.py), one read for a cell's four
// corners: worked out per pixel they were a sixth of the whole frame in fullscreen. It repeats every 256 cells.
// x: the noise, yz: its slope along p, so a bump needs no second and third look beside it
vec3 s_noise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	vec4 c = textureGather(snow_noise, (i + 1.0) / 256.0);   // w z the cell's near corners, x y its far ones
	float near = mix(c.w, c.z, u.x);
	float far = mix(c.x, c.y, u.x);
	return vec3(mix(near, far, u.y), du.x * mix(c.z - c.w, c.y - c.x, u.y), du.y * (far - near));
}
float s_noise(vec2 p) {
	return s_noise_d(p).x;
}

// The snow's own relief, in metres-ish: a long low swell, wind ripples across the wind (sharp crests, soft troughs, wavy
// with a domain warp) and, where the wind scoured it (`scour`), sastrugi streaks along it. `fine` fades the small ripples
// out where a pixel is too big to show them, so they never shimmer in the distance.
// Gives its slope along x and z; `rip` is how near a ripple's crest this is.
vec2 s_relief(vec2 xz, float scour, float fine, out float rip) {
	vec2 across = vec2(-WIND.y, WIND.x);
	vec2 wr = vec2(dot(xz, WIND), dot(xz, across));
	vec2 slope = s_noise_d(xz * 0.35).yz * 0.525 + s_noise_d(xz * 0.11 + 3.0).yz * 0.22;
	rip = 0.0;
	if (fine > 0.0) {
		vec3 w = s_noise_d(xz * 0.21 + 5.0) * 2.2;
		vec2 dw = w.yz * 0.21;
		vec3 r = s_noise_d(vec2(wr.x * 1.7 + w.x, wr.y * 0.32));
		vec2 dr = 2.0 * (r.y * (1.7 * WIND + dw) + r.z * 0.32 * across);
		float t = 2.0 * r.x - 1.0;
		rip = 1.0 - abs(t);
		dr *= -clamp(t / max(length(dr) * (0.025 + 0.12 * snow_state.y), 0.0001), -1.0, 1.0);   // the crest is a crease: rounded over 5 cm, wider where the wind builds it up, or it is a white thread
		vec3 st = s_noise_d(vec2(wr.x * 0.22, wr.y * 1.9 + w.x * 0.5));
		vec2 ds = st.y * 0.22 * WIND + st.z * (1.9 * across + 0.5 * dw);
		slope += (2.0 * rip * dr * (0.35 + 0.9 * scour) + ds * 0.8 * scour) * fine;
	}
	return slope;
}

// The open fields' big shapes, for the views from the train, where the ripples are too small to see: drifts 25 m apart that climb
// slowly and drop off sharply in the lee, coming and going in patches; wind-scoured crust between them; long streaks downwind.
// Gives the slope along x and z, and the snow's colour there.
vec2 s_dunes(vec2 xz, out vec3 tone) {
	vec2 across = vec2(-WIND.y, WIND.x);
	vec2 wr = vec2(dot(xz, WIND), dot(xz, across));
	vec3 w1 = s_noise_d(wr * vec2(0.011, 0.016) + 21.0);
	vec3 w2 = s_noise_d(wr * vec2(0.035, 0.05) + 47.0);
	float f = fract(wr.x * 0.04 + w1.x * 3.2 + w2.x * 0.55);
	float lee = smoothstep(0.66, 0.76, f) * (1.0 - smoothstep(0.9, 1.0, f));   // the short steep side
	float crest = smoothstep(0.4, 0.66, f) * (1.0 - smoothstep(0.66, 0.74, f));
	float on = smoothstep(0.38, 0.62, s_noise(wr * vec2(0.014, 0.021) + 80.0));
	float side = w1.z * 0.016 * 3.2 + w2.z * 0.05 * 0.55;   // how the crest line bends
	float up = (0.24 * smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(0.6, 0.7, f)) - 1.0 * lee) * on;
	vec3 roll = s_noise_d(xz * 0.022 + 60.0);
	float crust = smoothstep(0.52, 0.6, s_noise(wr * vec2(0.018, 0.045) + 5.0) * 0.7 + s_noise(wr * vec2(0.09, 0.26) + 33.0) * 0.3);
	float streak = s_noise(wr * vec2(0.05, 0.55) + 14.0) * 0.6 + s_noise(wr * vec2(0.14, 1.3) + 70.0) * 0.4;
	tone = mix(vec3(1.0), vec3(0.7, 0.81, 0.96), crust * (0.6 + 0.4 * streak));
	tone *= mix(vec3(1.0), vec3(0.72, 0.83, 0.98), lee * on) * (1.0 + 0.07 * crest * on);
	tone *= 0.91 + 0.18 * streak;
	// the land under it, 60-150 m across: swells that catch the sun, blue hollows between them, and here and there a field of fresh snow
	vec3 swell = s_noise_d(xz * 0.0085 + 11.0);
	tone *= mix(vec3(0.78, 0.87, 1.0), vec3(1.05, 1.03, 1.0), smoothstep(0.3, 0.68, swell.x));
	float fresh_k = smoothstep(0.6, 0.72, s_noise(xz * 0.013 + 140.0));
	tone = mix(tone, vec3(1.06, 1.05, 1.03), fresh_k * 0.7);
	return (WIND * up + across * (up * side * 12.0)) * (1.0 - 0.8 * fresh_k) + roll.yz * 0.6 + swell.yz * 0.55;
}

// The same within a stone's throw, everywhere (Kevin, 2026-12-28: "super flat"): drifts 6 m apart with a sharp lee side, and between them
// slabs of old wind crust with a broken edge. Gives the slope along x and z, and the snow's colour there.
vec2 s_drifts(vec2 xz, float fw, out vec3 tone) {
	vec2 across = vec2(-WIND.y, WIND.x);
	vec2 wr = vec2(dot(xz, WIND), dot(xz, across));
	vec3 w1 = s_noise_d(wr * vec2(0.05, 0.075) + 21.0);
	vec3 w2 = s_noise_d(wr * vec2(0.17, 0.24) + 47.0);
	float f = fract(wr.x * 0.16 + w1.x * 2.6 + w2.x * 0.55);
	vec2 bend = vec2(0.16 + w1.y * 0.13 + w2.y * 0.0935, w1.z * 0.195 + w2.z * 0.132) / 0.16;
	float on = smoothstep(0.38, 0.66, s_noise(wr * vec2(0.045, 0.065) + 80.0));
	float lee = smoothstep(0.62, 0.72, f) * (1.0 - smoothstep(0.86, 1.0, f)) * on;
	float up = 0.2 * smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(0.56, 0.66, f)) * on - 0.62 * lee;
	vec3 e = s_noise_d(wr * vec2(0.55, 1.1) + 9.0);
	float slab = s_noise(wr * vec2(0.1, 0.17) + 120.0) * 0.78 + e.x * 0.22;
	float crust = smoothstep(0.54, 0.58, slab) * (1.0 - on * 0.7);
	float rim = smoothstep(0.5, 0.54, slab) * (1.0 - smoothstep(0.54, 0.59, slab)) * (1.0 - on * 0.7);
	// a high sun hardly shades any of this: the hollows are painted in, blue as the sky (never grey: it reads as dirt)
	float rise = smoothstep(0.0, 0.6, f) * (1.0 - smoothstep(0.64, 0.8, f));   // how high on its drift
	tone = mix(vec3(1.0), vec3(0.76, 0.86, 0.985), crust * (0.75 + 0.5 * e.x)) * mix(vec3(1.0), vec3(0.66, 0.79, 0.97), max(lee, rim * 0.55));
	tone *= mix(vec3(1.0), mix(vec3(0.8, 0.88, 0.985), vec3(1.04, 1.03, 1.02), rise), on);
	vec2 sl = (WIND * bend.x + across * bend.y) * up * 1.35 + (WIND * e.y * 0.55 + across * e.z * 1.1) * crust * 0.14;
	float small = 1.0 - smoothstep(0.03, 0.12, fw);
	if (small > 0.0) {   // clods and dimples a hand across, in patches
		vec3 l = s_noise_d(xz * 2.6 + 33.0);
		float k = clamp((l.x - 0.66) / 0.24, 0.0, 1.0);
		float some = smoothstep(0.5, 0.68, s_noise(xz * 0.13 + 71.0)) * small;
		sl += l.yz * 2.6 * k * (1.0 - k) * 0.6 * some;
		tone *= 1.0 + (k * 0.05 - 0.02) * some;
	}
	return sl;
}

float win_lit(vec3 p, vec3 L, float wall, float c, float hw, float y0, float y1, float along_x, float bars) {
	float pa = along_x > 0.5 ? p.z : p.x;
	float la = along_x > 0.5 ? L.z : L.x;
	float s = (pa - wall) / (pa - la);
	if (s <= 0.0 || s >= 1.0) return 0.0;
	vec3 q = p + (L - p) * s;
	float u = (along_x > 0.5 ? q.x : q.z) - c;
	float d = distance(p, q);
	float soft = 0.08 + d * 0.11;
	float m = smoothstep(hw + soft, hw - soft, abs(u)) * smoothstep(y0 - soft, y0 + soft, q.y) * smoothstep(y1 + soft, y1 - soft, q.y);
	float bw = 0.03 + soft * 0.5;
	m *= mix(1.0, mix(0.3, 1.0, smoothstep(bw * 0.35, bw, abs(u))) * mix(0.3, 1.0, smoothstep(bw * 0.35, bw, abs(q.y - (y0 + y1) * 0.5))), bars);
	vec3 to_l = normalize(L - p);
	return m * to_l.y / (1.0 + d * d * 0.16);
}

vec3 snow_spill(vec3 p) {
	if (snow_cheap > 0.5 && dot(p.xz, p.xz) > 900.0) return vec3(0.0);   // 30 m off the windows light next to nothing
	float w = win_lit(p, vec3(-1.7, 2.3, 1.6), 3.1, -1.7, 0.65, 1.0, 2.05, 1.0, 1.0)
		+ win_lit(p, vec3(-2.6, 2.3, 0.3), -4.1, 0.3, 0.65, 1.0, 2.05, 0.0, 1.0)
		+ win_lit(p, vec3(2.6, 2.2, -1.9), 4.1, -1.9, 0.5, 1.1, 1.95, 0.0, 1.0);
	float dr = win_lit(p, vec3(2.0, 1.8, 1.55), 3.08, 2.0, 0.55, 0.0, 2.15, 1.0, 0.0);
	return vec3(1.0, 0.5, 0.2) * (w * snow_lit.x + dr * snow_lit.y * 1.3) * 0.55;   // was 1.9: in Godot's light the pools read as pale patches on the snow
}

const vec2 TRAIL_FADE = vec2(50.0, 80.0);   // m from the eye: tracks thin out between these. It was 30 to 40, and they came up out of the snow ahead of you

// one texel of the trail map, faded by its age: 0 if it was written for another tile (the map wraps over the world)
float trail_texel(vec2 cell, inout float any) {
	float n = snow_trail_info.w;
	vec2 tile = floor(cell / n);
	float id = mod(tile.x, 32.0) + mod(tile.y, 32.0) * 32.0;
	ivec2 c = ivec2(mod(cell, n));
	vec2 v = texelFetch(snow_trail, ivec3(c.x % 256, c.y % 256, c.y / 256 * 8 + c.x / 256), 0).rg;
	float sid = floor(v.r);
	if (abs(sid - id) > 0.5) return 0.0;
	float f = clamp(1.0 - (snow_trail_info.y - v.g) / snow_trail_info.z, 0.0, 1.0);
	any = max(any, max(f, 0.0001));   // how fresh the freshest texel round here is: new snow drifts over the packed look as it fills
	return (v.r - sid - 0.5) * f;
}

// the trail depth at world xz (negative: pressed, positive: the rim), bilinear by hand (the r channel also holds the tile)
float trail_at(vec2 xz, inout float any) {
	vec2 p = xz / snow_trail_info.x * snow_trail_info.w - 0.5;
	vec2 b = floor(p);
	vec2 f = p - b;
	float a = trail_texel(b, any);
	float c = trail_texel(b + vec2(1.0, 0.0), any);
	float d = trail_texel(b + vec2(0.0, 1.0), any);
	float e = trail_texel(b + vec2(1.0), any);
	return mix(mix(a, c, f.x), mix(d, e, f.x), f.y);
}

// The bowl a burning bonfire melts, metres down (<= 0); k: 1 on its floor .. 0 past its ragged edge. No deeper than the fire's stones reach
// into the snow, and shallower under its spare logs, which lie on top: they would float.
const float MELT_DEEP = 0.045;
float melt_at(vec2 xz, out float k) {
	k = 0.0;
	vec2 d = xz - snow_fire.xy;
	if (snow_fire.z <= 0.0 || dot(d, d) > 5.0) return 0.0;
	float r = length(d) + (s_noise(xz * 2.3 + 5.0) - 0.5) * 0.5 + (s_noise(xz * 7.0) - 0.5) * 0.12;
	k = 1.0 - smoothstep(mix(0.5, 1.08, snow_fire.z), mix(0.6, 1.42, snow_fire.z), r);
	float logs = 1.0 - smoothstep(0.35, 0.6, distance(d, vec2(0.46, -0.8)));
	return -MELT_DEEP * k * snow_fire.z * (1.0 - 0.6 * logs);
}

vec4 ground_raw(vec2 xz) {
	vec2 uv = (xz - snow_ground_info.xy) * snow_ground_info.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(0.0);
	return texture(snow_ground, uv);
}

vec4 ground_col(vec2 xz) {
	vec2 uv = (xz - snow_ground_info.xy) * snow_ground_info.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(0.0);
	return texture(snow_ground_col, uv);
}

float ground_h(vec2 xz) {
	vec4 g = ground_raw(xz);
	return g.x / max(g.y, 0.001);
}

// the same for the ring's vertices, which reach a little past the snow: there, the height of the nearest snow. They read
// 0 and hung down to it, so along a road that climbs the edge tore open and showed the valley under the world
float ground_near(vec2 xz) {
	vec4 g = ground_raw(xz);
	if (g.y > 0.1) return g.x / g.y;
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		sum += ground_raw(xz + vec2(cos(a), sin(a)) * 0.3).xy;
	}
	return sum.y > 0.05 ? sum.x / sum.y : 0.0;
}

vec4 bank_raw(vec2 xz) {
	vec2 uv = (xz - snow_bank_info.xy) * snow_bank_info.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(0.0);
	return texture(snow_bank, uv);
}

// ...and for the banks' ring
float bank_near(vec2 xz) {
	vec4 g = bank_raw(xz);
	if (g.y > 0.1) return g.x / g.y;
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		sum += bank_raw(xz + vec2(cos(a), sin(a)) * 0.15).xy;
	}
	return sum.y > 0.05 ? sum.x / sum.y : 0.0;
}

// 1 at least `r` inside a bank, less nearer its rim: the ring stops short of it, its grid would tear the steep lip
float bank_in(vec2 xz, float r) {
	return min(min(bank_raw(xz + vec2(r, r)).y, bank_raw(xz + vec2(-r, r)).y), min(bank_raw(xz + vec2(r, -r)).y, bank_raw(xz - r).y));
}

float ring_d(vec2 xz) {
	vec2 d = abs(xz - snow_ring.xy);
	return max(d.x, d.y);
}

// Lies ground snow at world point w on the ground map's snow, so the ring draws it (dents and all) and it must step aside?
bool under_ring(vec3 w, float above) {
	if (snow_ring.w < 0.5 || ring_d(w.xz) > snow_ring.z - 0.9 || ground_raw(w.xz).y < 0.75) return false;
	float any = 0.0;
	float h = ground_h(w.xz);
	return w.y > h + trail_at(w.xz, any) - 0.01 && w.y < h + above;
}

// How much of a clay model's painted colour (linear) is snow: cold and bright. The shade baked into it scales all three channels alike, so
// the ratios tell it from cream and white paint (red over blue) and from ice (bluer still), the brightness from steel and slate. tools/bake_clay_snow.py has the same numbers.
float clay_cold(vec3 c) {
	float b = max(c.b, 0.0001);
	return smoothstep(0.74, 0.78, c.r / b) * (1.0 - smoothstep(0.945, 0.98, c.r / b)) * smoothstep(0.85, 0.87, c.g / b);
}
float clay_snow(vec3 c) {
	return clay_cold(c) * smoothstep(0.54, 0.66, c.b);
}
// The same on a cliff, where only rock (dark) and ice (blue) are not snow: also the darker snow along the rock's edges, and the blocks
// of mixed colour that fill the small holes in the bake (they were cream flecks all over it)
float cliff_snow(vec3 c) {
	float b = max(c.b, 0.0001);
	return smoothstep(0.62, 0.67, c.r / b) * smoothstep(0.74, 0.78, c.g / b) * smoothstep(0.26, 0.4, c.b);
}

// Powder the wind drives low over the ground, 0..1: long thin streaks along it, in patches that pass like gusts. `expose`: how much the
// ground faces the wind (0.5 on the flat), so it streams up a dune's long side to the crest. The pattern only ever travels: turned or
// stretched by the wind of the moment it would swing about the world's middle.
float snow_veil(vec2 xz, float expose, float fw) {
	vec2 p = xz - snow_blow;
	vec2 bend = (vec2(s_noise(p * 0.31 + 3.0), s_noise(p * 0.31 + 27.0)) - 0.5) * 1.6;
	float gust = s_noise((xz - snow_blow * 0.8) * vec2(0.07, 0.11) + 13.0);
	float a = s_noise((p + bend) * vec2(0.45, 2.3));
	float b = mix(s_noise((xz - snow_blow * 1.25 + bend) * vec2(0.9, 5.5) + 41.0), 0.5, smoothstep(0.05, 0.2, fw));
	float s = smoothstep(0.4, 0.72, a * 0.65 + b * 0.35 + (expose - 0.5) * 0.5);
	return s * smoothstep(0.62 - 0.45 * snow_state.w, 0.95 - 0.35 * snow_state.w, gust + (expose - 0.5) * 0.6) * smoothstep(0.0, 0.3, snow_state.w);
}

// The snow at world point w (sw: the same in the inn's space), of colour bc. alb: its colour, tilt: what to add to the normal (world),
// pressed: 0 loose .. 1 packed by a foot or a tyre, td: how deep the trail here is (0 without `trails` or far off). rip_k: how strong the wind's ripples are. expose: see snow_veil.
void snow_surface(vec3 bc, vec3 w, vec3 sw, vec3 eye, bool trails, float rip_k, float expose, out vec3 alb, out vec3 tilt, out float pressed, out float td) {
	vec2 xz = sw.xz;
	float n1 = s_noise(xz * 0.06 + 11.0);
	bool cheap = snow_cheap > 0.5;
	float n2 = 0.5, n3 = 0.5;   // their middles, so the snow is as bright either way
	vec3 gn = vec3(0.5, 0.0, 0.0);   // the grain and its slope
	if (!cheap) {
		n2 = s_noise(xz * 0.15 - 4.0);
		n3 = s_noise(xz * 0.42 + 2.0);
		gn = s_noise_d(xz * 3.1 + 7.0) * vec3(0.5, 1.55, 1.55) + s_noise_d(xz * 7.3 - 2.0) * vec3(0.5, 3.65, 3.65);
	}
	float grain = gn.x;
	float fresh = snow_state.x, wind_k = snow_state.y, crusted = snow_state.z;
	rip_k *= 0.95 - 0.75 * fresh * (1.0 - wind_k) + 1.1 * wind_k * wind_k + 0.7 * crusted;   // new snow buries the ripples, wind cuts them again
	// 1.0's snow textures (snowTextures): sRGB .9-1 crust tinted (.97, .985, 1), or .93-1 powder; in linear light about .85
	vec3 crust = (0.9 + grain * 0.1) * vec3(0.97, 0.985, 1.0);
	crust = pow((crust + 0.055) / 1.055, vec3(2.4));
	vec3 cast = mix(vec3(0.95, 0.97, 1.0), vec3(0.99, 0.955, 1.0), smoothstep(0.4, 0.8, n1));   // cool blue into a little lavender
	cast = mix(cast, vec3(0.935, 0.958, 0.99), smoothstep(0.55, 0.85, n2) * 0.55);              // and a paler blue in places (grey read as dirt by day)
	alb = bc * cast * (0.985 + n3 * 0.03) * crust;
	// trails: pressed snow a little darker and bluer and smoother, the rim a touch brighter, the normal bent along the
	// dent; two layers of noise shift the read so the edges look ragged, not like a stamp
	pressed = 0.0;
	td = 0.0;
	vec3 tg = vec3(0.0);
	if (trails) {
		float far = 1.0 - smoothstep(TRAIL_FADE.x, TRAIL_FADE.y, distance(w, eye));
		if (far > 0.0) {
			vec2 rx = w.xz;
			if (!cheap) rx += (1.0 - 0.6 * crusted) * ((vec2(s_noise(w.xz * 7.0), s_noise(w.xz * 7.0 + 19.0)) - 0.5) * 0.035
				+ (vec2(s_noise(w.xz * 23.0 + 3.0), s_noise(w.xz * 23.0 - 8.0)) - 0.5) * 0.012);   // a crust breaks clean
			float any = 0.0;
			td = trail_at(rx, any);
			if (any > 0.0) {
				float e = clamp(length(fwidth(w.xz)) * 0.5, 0.025, 0.12);   // far off a pixel is wider than a texel: a wider look, or the tracks sparkle
				float tx = trail_at(rx + vec2(e, 0.0), any) - td;
				float tz = trail_at(rx + vec2(0.0, e), any) - td;
				tg = vec3(-tx / e, 0.0, -tz / e) * far * (1.0 + 0.35 * crusted);
				pressed = smoothstep(0.0, 0.03, -td) * far * smoothstep(0.0, 0.3, any);   // filling in: fresh snow over the packed bottom, only near the end
				// a deep hole's steep walls are broken powder, not packed: only its floor is
				pressed *= 1.0 - smoothstep(0.6, 2.0, length(tg)) * smoothstep(0.06, 0.12, -td);
				alb = mix(alb, alb * vec3(0.8, 0.87, 1.0), pressed * 0.75) * (1.0 + smoothstep(0.0, 0.01, td) * 0.04 * far);
				// contact shade: the dent's steep side walls (a big slope tg) sit in their own shadow, a little darker and bluer; matte, no specular
				float wall = smoothstep(0.2, 1.0, length(tg)) * smoothstep(-0.002, -0.012, td);
				alb *= mix(vec3(1.0), vec3(0.8, 0.86, 0.97), wall * 0.7);
			}
		}
	}
	float mk = 0.0;
	if (trails) {
		float m = melt_at(w.xz, mk);
		if (mk > 0.0) {
			float u;
			tg += vec3(m - melt_at(w.xz + vec2(0.04, 0.0), u), 0.0, m - melt_at(w.xz + vec2(0.0, 0.04), u)) / 0.04;
			mk *= snow_fire.w;
			alb *= mix(vec3(1.0), vec3(0.42, 0.47, 0.56), smoothstep(0.35, 0.9, mk));   // slush on the floor
			// and bare wet earth by the stones, with crumbs of snow left on it
			float r = distance(w.xz, snow_fire.xy) + (s_noise(w.xz * 3.7 + 9.0) - 0.5) * 0.42 + (s_noise(w.xz * 13.0) - 0.5) * 0.16;
			float earth = (1.0 - smoothstep(0.0, 0.07, r - 0.98 * snow_fire.z)) * snow_fire.w;
			alb = mix(alb, vec3(0.075, 0.052, 0.036) * (0.7 + 0.6 * s_noise(w.xz * 31.0)), earth);
			pressed = max(pressed, mk);
		}
	}
	// wind: scoured fields (bigger relief, a little greyer-blue, crests whiter) next to soft deep powder
	float fw = length(fwidth(w.xz));
	float fine = cheap ? 0.0 : 1.0 - smoothstep(0.04, 0.16, fw);
	float scour = cheap ? 0.18 : smoothstep(0.54 - 0.4 * wind_k, 0.84 - 0.4 * wind_k, s_noise(xz * 0.045 + vec2(31.0, -7.0)));
	float crest;
	vec2 relief = s_relief(xz, scour, fine, crest) * rip_k;
	alb *= mix(vec3(1.0), mix(vec3(0.95, 0.965, 0.99), vec3(0.8, 0.86, 0.96), wind_k), scour * 0.8);
	alb *= 1.0 + (crest * crest - 0.35) * (0.04 + 0.08 * scour) * (1.0 + 1.5 * smoothstep(0.0, 0.3, ck_alpen.y)) * min(rip_k, 1.0) * fine * (1.0 - pressed);
	alb *= mix(vec3(1.0), vec3(0.8, 0.89, 1.0), crusted * 0.85) * (1.0 + 0.08 * (fresh - 0.4));
	// grain as a bump too: crusty powder, not paint (fades sooner than the ripples, it is finer)
	float gfine = 1.0 - smoothstep(0.012, 0.05, fw);
	// the relief into the normal: the trails' own slope, the wind's ripples and the grain (packed trails are smooth)
	float smooth_t = 1.0 - pressed * 0.8;
	vec2 sl = -(relief * 0.12 + gn.yz * 0.022 * gfine * (1.2 - 0.5 * fresh + 0.5 * crusted)) * smooth_t;
	tilt = vec3(sl.x, 0.0, sl.y) + tg;
	if (trails && !cheap) {
		vec3 tone;
		float open_ = 1.0 - pressed;
		float dk = max(snow_dunes, 0.65 * open_);
		vec2 du = s_dunes(xz, tone);
		tilt -= vec3(du.x, 0.0, du.y) * dk;
		alb *= mix(vec3(1.0), tone, dk);
		float near = (1.0 - smoothstep(0.25, 1.0, fw)) * open_ * (1.0 - 0.45 * fresh * (1.0 - wind_k)) * (1.0 - snow_dunes);   // new snow rounds them off
		if (near > 0.0) {
			du = s_drifts(xz, fw, tone);
			tilt -= vec3(du.x, 0.0, du.y) * near;
			alb *= mix(vec3(1.0), tone * sqrt(tone), near);
			near *= 0.6 * (1.0 - smoothstep(0.08, 0.35, fw));   // and small ones between them, 2 m apart
			if (near > 0.0) {
				du = s_drifts(xz * 2.7 + 17.0, fw * 2.7, tone);
				tilt -= vec3(du.x, 0.0, du.y) * near;
				alb *= mix(vec3(1.0), tone, near);
			}
		}
	}
	if (trails && !cheap && snow_state.w > 0.01) {
		float v = snow_veil(w.xz, expose, fw) * (1.0 - smoothstep(60.0, 110.0, distance(w, eye))) * (1.0 - mk);   // none settles on the melted ground
		alb = mix(alb, SNOW * 1.2, v * 0.9);
		tilt *= 1.0 - v * 0.7;   // it hangs over the ripples and hides them
	}
	td *= 1.0 - smoothstep(TRAIL_FADE.x, TRAIL_FADE.y, distance(w, eye));
}

// The snow's own faint cold light, the window spill and the sky's bounce in the shade. up: the finished normal's world y
vec3 snow_glow(vec3 alb, vec3 sw, float up) {
	return vec3(0.00334, 0.00605, 0.016) + alb * (snow_spill(sw) + vec3(0.012, 0.017, 0.034) * (0.55 + 0.45 * up));   // emissive 0x0B1222, then the spill and sky bounce 1.0 adds to indirectDiffuse
}

// One lamp (or the moon) on snow, nl = dot(NORMAL, LIGHT)
vec3 snow_light(float nl, float atten, vec3 color) {
	float soft = mix(0.3, 0.1, smoothstep(0.0, 0.3, ck_alpen.y));   // less of it under the sun, which washed every shape out of the snow
	float wrap = clamp((nl + soft) / (1.0 + soft), 0.0, 1.0);   // the terminator sinks into the snow
	float core = clamp(nl, 0.0, 1.0);
	core = mix(core, smoothstep(0.0, 0.8, core), smoothstep(0.0, 0.3, ck_alpen.y));   // the sun's grazing light is still cold: warm, it muddied the slopes
	vec3 into = mix(vec3(0.6, 0.76, 1.0), vec3(1.02, 1.0, 0.97), core);   // where it only wraps, the light comes back cold blue; full on, a hair warm
	return wrap * 0.82 * into * atten * color / PI;   // the wrap adds light at grazing angles: keep the moonlit yard as dim as 1.0
}

// Snow lying on boughs, `shade` the 0..1 light and dark painted or modelled into it: snow_surface's colour at its middle, without the
// noise (a bough is too small to show the drifts of colour, and a forest of them too many to work it out for).
vec3 bough_snow(float shade) {
	return SNOW * vec3(0.799, 0.830, 0.886) * mix(1.0, clamp(shade, 0.0, 1.0), 0.6);
}
