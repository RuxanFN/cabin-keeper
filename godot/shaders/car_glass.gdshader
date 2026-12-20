shader_type spatial;
render_mode cull_disabled;   // seen from the driver's seat too (car_cockpit.gd)
// The keeper's car glass (Windshield, RearGlass). Snow: `snow_map` is car_parts.gd's simulated depth on the pane (one
// float per 5 mm cell; flakes land, the blades scrape it and push a bank that rides ahead of them and is left as ridges
// where the stroke turns). Drawn in three stages by depth: single flakes 2-5 mm across (whole, each from the map's depth
// at its own centre), a slushy translucent layer once they touch, then packed snow, lumpy and lit from the map's slope.
// `wipe_map` holds when a blade last passed each cell: a streaky wet film along the stroke that beads up and dries off.
// Godot's glTF import puts UV.y = 0 at the top of the pane, as the maps' rows run.
// Frost creeps in from the frame and breath mists the inside (car_cockpit.gd); both are cleared by the heater, and a
// mitten wipes the mist off in smeary swipes (`mist_map`), which mist over again while the air is damp.

uniform vec3 glass : source_color = vec3(0.118, 0.165, 0.2);
uniform sampler2D snow_map : filter_linear, repeat_disable;
uniform sampler2D wipe_map : filter_linear, repeat_disable;
uniform sampler2D mist_map : filter_linear, repeat_disable;   // 1 misted, 0 where a mitten wiped the inside (car_parts Pane.rub)
uniform vec2 size = vec2(1.28, 0.58);   // the pane in metres (u, v)
uniform vec2 pivot_a = vec2(0.17, 0.079); // the wiper pivots on the pane, metres
uniform vec2 pivot_b = vec2(0.768, 0.079);
uniform vec2 reach = vec2(0.08, 0.48);   // the rubber, from and to, metres from the pivot
uniform float span = 1.833;               // rad the blades sweep from +u toward +v
uniform float now = 0.0;                 // car_parts.gd's clock, the one `wipe_map` is written in
uniform float wet_for = 9.0;             // s a swept band stays wet
uniform float frost = 0.0;          // feathery frost from the edges, 0..1
uniform float mist = 0.0;           // breath on the inside, cleared from the defroster vents up, 0..1
uniform float crack = 0.0;          // 1: a stone-star crack low on the passenger's side (car_dents.gd)

const float FLAKE_CELL = 0.005;     // m: one flake per cell at most
const float DROP_CELL = 0.0028;     // m: one bead of water per cell at most

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// The depth map through a cubic B-spline (four bilinear taps): round, soft contours, never the 5 mm cells' steps.
float depth_smooth(vec2 uv) {
	vec2 ts = vec2(textureSize(snow_map, 0));
	vec2 st = uv * ts - 0.5;
	vec2 i = floor(st);
	vec2 f = st - i;
	vec2 f2 = f * f, f3 = f2 * f;
	vec2 w0 = (-f3 + 3.0 * f2 - 3.0 * f + 1.0) / 6.0;
	vec2 w1 = (3.0 * f3 - 6.0 * f2 + 4.0) / 6.0;
	vec2 w2 = (-3.0 * f3 + 3.0 * f2 + 3.0 * f + 1.0) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 s0 = w0 + w1, s1 = w2 + w3;
	vec2 p0 = (i - 0.5 + w1 / s0) / ts, p1 = (i + 1.5 + w3 / s1) / ts;
	return s0.y * (s0.x * texture(snow_map, p0).r + s1.x * texture(snow_map, vec2(p1.x, p0.y)).r)
		+ s1.y * (s0.x * texture(snow_map, vec2(p0.x, p1.y)).r + s1.x * texture(snow_map, p1).r);
}

float mottle_at(vec2 m) { return noise(m * 55.0) * 0.6 + noise(m * 150.0) * 0.4; }

vec2 to_uv(vec2 m) { return vec2(m.x / size.x, 1.0 - m.y / size.y); }

// 1 inside a blade's fan (with its rubber reach), for the wet streaks' arcs: the radius from the pivot that swept here
float fan_r(vec2 m, vec2 pv) {
	vec2 d = m - pv;
	float a = atan(d.y, d.x);
	float r = length(d);
	return (r >= reach.x && r <= reach.y + 0.004 && a >= -0.05 && a <= span + 0.05) ? r : -1.0;
}

// A star of cracks from CRACK_AT: wandering rays of uneven length, joined near the middle by broken rings. 0..1
const vec2 CRACK_AT = vec2(0.98, 0.2);
float crack_at(vec2 m) {
	vec2 d = m - CRACK_AT;
	float r = length(d), px = fwidth(r) + 0.0006;
	float a = atan(d.y, d.x) / 6.28318 * 13.0 + (noise(vec2(r * 22.0, 4.0)) - 0.5) * 0.5;
	float ray = floor(a + 0.5), id = mod(ray, 13.0);
	float off = abs(a - ray) / 13.0 * 6.28318 * r;            // metres to the nearest ray
	float len = 0.1 + 0.26 * hash(vec2(id, 2.7));
	float line = smoothstep(0.0008 + px, 0.0, off) * smoothstep(len, len * 0.6, r);
	for (float k = 1.0; k < 4.0; k++) {
		float at = k * 0.026 * (0.85 + 0.35 * hash(vec2(floor(a), k)));   // each ring steps between rays
		line = max(line, smoothstep(0.0007 + px, 0.0, abs(r - at)) * step(0.35, hash(vec2(floor(a), k + 9.0))));
	}
	return max(line, smoothstep(0.012, 0.004, r) * 0.8);
}

void fragment() {
	vec2 m = vec2(UV.x, 1.0 - UV.y) * size;
	vec2 px = 1.0 / vec2(textureSize(snow_map, 0));
	float d = depth_smooth(UV);
	// grain: flakes clump, the edge of a scraped band is ragged, packed snow is mottled
	float n = noise(m * 240.0) * 0.45 + noise(m * 85.0) * 0.35 + noise(m * 28.0) * 0.2;
	float clump = noise(m * 70.0) * 0.55 + noise(m * 170.0) * 0.3 + noise(m * 420.0) * 0.15;   // pushed snow breaks into 1-2 cm clumps
	float dn = d + (n - 0.5) * 0.16 + (clump - 0.5) * 0.7 * smoothstep(0.35, 1.1, d);

	// single flakes: one per 5 mm cell, there with a chance that grows with the map's depth at its own centre, so a
	// blade takes a flake whole. Lobed like a clump of crystals, 2-5 mm across, a denser core and a lacy rim
	vec2 fc = m / FLAKE_CELL;
	vec2 fi = floor(fc);
	float aa = max(length(fwidth(fc)) * 0.75, 0.03);
	float flakes = 0.0;
	float fcore = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = fi + vec2(float(i), float(j));
		vec2 at = c + 0.5 + (vec2(hash(c + 17.3), hash(c + 41.9)) - 0.5) * 0.7;
		float here = texture(snow_map, to_uv(at * FLAKE_CELL)).r;
		if (hash(c) >= clamp(here * 2.6, 0.0, 0.96)) continue;
		vec2 q = fc - at;
		float ang = atan(q.y, q.x);
		float lobe = 1.0 + 0.2 * hash(c + 5.7) * sin(ang * 6.0 + hash(c + 3.3) * 6.283) + 0.12 * sin(ang * 3.0 + hash(c + 9.1) * 6.283);
		float l = length(q) / lobe;
		float r = mix(0.16, 0.5, pow(hash(c + 7.1), 1.6));   // mostly small, a few big clumps
		float s = smoothstep(r + aa, r - aa, l) * mix(0.7, 1.0, hash(c + 2.9));
		flakes = max(flakes, s);
		fcore = max(fcore, s * smoothstep(r * 0.75, r * 0.15, l));
	}
	float slush = smoothstep(0.22, 0.6, dn);            // the flakes have run together into a wet layer
	float packed = smoothstep(0.55, 1.05, dn);          // a solid layer you can't see through
	float heap = smoothstep(0.9, 1.4, dn);              // pushed up: the banks and ridges
	float cover = max(slush, flakes * 0.9);
	// the haze: melted and refrozen crystals between the flakes, so snowy glass goes milky as it builds and a swept fan
	// shows as clear glass against it
	float veil = smoothstep(0.04, 0.38, d + (n - 0.5) * 0.08) * (0.75 + 0.25 * mottle_at(m));

	// lumps: the slope of the smoothed map, in the pane's tangent space (u right, v up); a scraped edge stands up as a lip
	float dxs = depth_smooth(UV + vec2(px.x, 0.0)) - depth_smooth(UV - vec2(px.x, 0.0));
	float dys = depth_smooth(UV - vec2(0.0, px.y)) - depth_smooth(UV + vec2(0.0, px.y));
	float lip = clamp(length(vec2(dxs, dys)) * 2.5, 0.0, 1.0) * slush * (1.0 - packed);
	vec3 bump = normalize(vec3(-dxs * 3.0 - (noise(m * 160.0) - 0.5) * 0.25 * packed, -dys * 3.0 - (noise(m * 160.0 + 7.0) - 0.5) * 0.25 * packed, 1.0));

	// wet glass behind the blades: first a film with streaks along the stroke (worn rubber, grit), then it beads up and dries
	float age = now - texture(wipe_map, UV).r;
	float wet = 0.0 * age;   // snow only: no wet film or beads behind the blades (Kevin's brief)
	float film = wet * exp(-max(age, 0.0) / 2.2);
	float ra = fan_r(m, pivot_a), rb = fan_r(m, pivot_b);
	float rr = (ra >= 0.0 && (rb < 0.0 || ra < rb)) ? ra : rb;
	float streaks = rr >= 0.0 ? noise(vec2(rr * 900.0, 0.5)) * 0.6 + noise(vec2(rr * 260.0, 3.5)) * 0.4 : 0.5;
	streaks = smoothstep(0.35, 0.85, streaks);
	// beads: tiny drops left as the film breaks up, a bright rim on the top edge where they catch the light
	vec2 bc = m / DROP_CELL;
	vec2 bi = floor(bc);
	float beads = 0.0;
	float bead_rim = 0.0;
	float bead_on = wet * smoothstep(0.3, 1.6, age);
	if (bead_on > 0.01) {
		for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
			vec2 c = bi + vec2(float(i), float(j));
			if (hash(c + 3.1) > 0.42) continue;
			vec2 at = c + 0.5 + (vec2(hash(c + 11.7), hash(c + 29.3)) - 0.5) * 0.8;
			vec2 q = bc - at;
			float r = mix(0.14, 0.42, hash(c + 5.3) * hash(c + 8.9));   // mostly fine mist, a few bigger
			float s = smoothstep(r + aa * 0.6, r - aa * 0.6, length(q));
			beads = max(beads, s);
			bead_rim = max(bead_rim, s * smoothstep(-0.2, 0.9, q.y / max(r, 0.01)) * smoothstep(r * 0.3, r, length(q)));
		}
		beads *= bead_on;
		bead_rim *= bead_on;
	}

	// frost: feathers in from the frame, thickest in the corners, never far into the view
	float edge = min(min(m.x, size.x - m.x), min(m.y, size.y - m.y));
	float corner = length(max(vec2(0.12) - min(m, size - m), vec2(0.0)));
	float fn = noise(m * 31.0) * 0.55 + noise(m * 67.0) * 0.3 + noise(m * 140.0) * 0.15;
	float reach_f = frost * (0.07 + 0.6 * corner) * (0.55 + 0.9 * fn);
	float fr = smoothstep(reach_f, reach_f * 0.35, edge) * frost * (0.55 + 0.45 * fn) * (1.0 - cover);
	vec3 frost_col = vec3(0.86, 0.91, 0.97);
	float mottle = mottle_at(m);

	if (!FRONT_FACING) {
		// the cabin side: snow pressed flat on the glass with the night behind it. Flakes are bright lace, slush a grey-blue
		// veil you half see through, packed snow glows dimly where thin and goes dark where it is heaped; breath mists the foot
		float clear_r = (1.0 - mist) * 1.3;
		float fog = mist * smoothstep(clear_r - 0.25, clear_r + 0.25, length(m - vec2(size.x * 0.5, -0.1))) * (0.75 + 0.25 * noise(m * 5.0));
		// a mitten's swipe: clear in the middle, smeared at its edge in streaks along the rub, a few beads left behind
		float mm = texture(mist_map, UV).r;
		float smear = (noise(m * vec2(140.0, 28.0)) - 0.5) * 0.6 * mm * (1.0 - mm) * 4.0;
		float bead = step(0.985, hash(floor(m * 400.0))) * (1.0 - mm) * mist;
		fog = fog * clamp(mm + smear, 0.0, 1.0) + bead * 0.5;
		vec3 flake_col = mix(vec3(0.72, 0.78, 0.86), vec3(0.93, 0.95, 0.99), fcore);
		vec3 slush_col = mix(vec3(0.52, 0.59, 0.68), vec3(0.68, 0.73, 0.81), mottle);
		// thick snow from inside: lighter where thin at its edges, greyer in the core where less light gets through, and
		// shaded a little by its own lumps so a ridge reads as a heap, not a painted band
		float relief = clamp(0.85 + dot(bump.xy, vec2(-0.45, 0.8)) * 1.6, 0.6, 1.15);
		vec3 pack_col = mix(vec3(0.62, 0.67, 0.76), vec3(0.86, 0.89, 0.94), clump) * (1.0 - 0.22 * heap) * relief;
		vec3 col = mix(flake_col, slush_col, slush * (1.0 - flakes * 0.5));
		col = mix(col, pack_col, packed);
		col = mix(col, vec3(0.86, 0.89, 0.94), lip * 0.35);   // packed hard against the glass where the blade cut it
		col = mix(glass, col, cover);
		col = mix(col, vec3(0.74, 0.79, 0.86), veil * (1.0 - cover) * 0.55);
		// the wet film: a faint sheen in streaks; the beads catch light on their rims
		col = mix(col, vec3(0.6, 0.66, 0.75), film * (0.25 + 0.75 * streaks) * (1.0 - cover));
		col = mix(col, vec3(0.8, 0.85, 0.92), bead_rim * 0.8);
		col = mix(col, vec3(0.8, 0.83, 0.86), fog);
		col = mix(col, frost_col, fr);
		float snowy = max(max(cover, veil * 0.6), bead_rim);
		ALBEDO = col * mix(1.0, 0.55, snowy);   // less of the warm dash light on it, more of its own cool glow
		float lit = cover * (1.0 - packed * 0.45) + lip * 0.2;
		BACKLIGHT = vec3(0.35) * max(max(lit, fog), fr);
		EMISSION = col * (0.34 * max(max(max(cover * (1.0 - heap * 0.3), fr), bead_rim * 0.8), veil * 0.5) + 0.12 * film * streaks) + vec3(0.62, 0.66, 0.72) * fog * 0.22;   // breath mist holds the dash's glow
		ROUGHNESS = mix(mix(0.04, 0.02, wet), 0.9, max(max(cover, fog), fr));
		SPECULAR = mix(0.35, 0.6, wet * (1.0 - cover));
		float a_snow = flakes * mix(0.55, 0.92, fcore) * (1.0 - slush) + slush * mix(0.6, 0.86, mottle * 0.5 + slush * 0.5);
		a_snow = mix(a_snow, mix(0.86, 0.96, heap), packed);
		ALPHA = clamp(0.07 + veil * 0.26 * (1.0 - cover) + a_snow + lip * 0.1 + film * (0.05 + 0.28 * streaks) + beads * 0.14 + bead_rim * 0.35 + fog * 0.62 + fr * 0.3, 0.0, 1.0);
	} else {
		// outside: bright and lumpy where it is heaped (matte, no sparkle); thin and wet it looks grey-blue; the swept glass gleams
		vec3 flake_col = mix(vec3(0.82, 0.86, 0.92), vec3(0.96, 0.97, 1.0), fcore);
		vec3 slush_col = mix(vec3(0.66, 0.72, 0.8), vec3(0.8, 0.84, 0.9), mottle);
		vec3 pack_col = mix(vec3(0.86, 0.89, 0.95), vec3(0.98, 0.99, 1.0), clump);
		vec3 col = mix(flake_col, slush_col, slush * (1.0 - flakes * 0.5));
		col = mix(col, pack_col, packed);
		ALBEDO = mix(mix(mix(glass, slush_col, veil * 0.5), col, cover), frost_col, fr);
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), bump * 0.5 + 0.5, cover);
		ROUGHNESS = mix(mix(0.05, 0.015, wet), mix(0.6, 0.85, packed), max(cover, fr));
		SPECULAR = mix(mix(0.6, 0.8, film * streaks), 0.25, cover);
		ALPHA = mix(0.62, 1.0, max(max(cover * (0.7 + 0.3 * packed), fr * 0.8), veil * 0.35));   // the bare glass is as see-through as the model's CarGlass
	}
	if (crack > 0.5) {
		float c = crack_at(m);
		ALBEDO = mix(ALBEDO, vec3(0.9, 0.95, 0.97), c);
		ALPHA = max(ALPHA, c * 0.85);
		ROUGHNESS = mix(ROUGHNESS, 0.3, c);
	}
	METALLIC = 0.0;
}
