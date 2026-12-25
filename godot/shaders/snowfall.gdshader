shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
// 1.0's falling snow (Particles section, SNOW_L), grown: five layers in one mesh of quads, animated entirely here.
// Vertex VERTEX = the flake's fixed 0..1 spot in its layer's tile, UV = the quad corner (-1..1),
// CUSTOM0 = (scale, seed, layer, speed). Layers: 0 near, 1 mid, 2 far, 3 ground wisps (wind only), 4 flakes melting on the lens.
// The CPU only integrates the wind (wind_acc) and the fall (fall_acc) and hands over the lights; everything else is here.
// Every layer is a tile that repeats round the camera (flakes stay put in the world, the window follows the keeper),
// so the snow is as thick at the pond or out on the road as in the yard. Seeds under a layer's density draw, so weather thins
// or thickens the fall without moving anything.

uniform sampler2D flakes : source_color, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 dens = vec3(0.4);        // near, mid, far
uniform float wisp = 0.0;             // ground wisps: how much blows along the yard
uniform float lens = 0.0;             // flakes landing on the lens
uniform vec3 tint = vec3(1.0);        // the sky's light on the snow (NightSky.snow_light)
uniform float size = 0.07;
uniform float t = 0.0;
uniform float fall_acc = 0.0;
uniform vec3 wind_acc = vec3(0.0);
uniform vec3 wind_now = vec3(1.0, 0.0, 0.0);   // m/s, inn space
uniform float fall_now = 1.0;
uniform vec3 cam_vel = vec3(0.0);     // the camera's own speed, inn space: driving through the fall streaks it
uniform float wind_speed = 1.0;
uniform mat4 inn_xf;                  // world -> inn space (the cabin box is in the inn's own coordinates)
uniform vec3 mid_size = vec3(40.0, 14.0, 36.0);
uniform vec3 far_size = vec3(96.0, 22.0, 96.0);
uniform vec2 near_box = vec2(4.2, 2.6);
uniform float yard_k = 1.0;           // 1 by the inn, 0 out on the road: the cabin's eddies and the yard's wisps
// lights near the camera (snowfall.gd picks the nearest): pos.xyz + range, colour * energy, spot dir + cos(cone) (-2 = omni)
uniform int lcount = 0;
uniform vec4 lpos[8];
uniform vec4 lcol[8];
uniform vec4 ldir[8];
// the keeper's car: flakes never drift through its cabin
uniform mat4 car_xf;
uniform vec3 car_c = vec3(0.0);
uniform vec3 car_half = vec3(0.0);
// rooms seen through windows (the town's homes): no flake inside
uniform int rcount = 0;
uniform mat4 room_xf[10];
uniform vec3 room_half[10];

varying float v_near;
varying float v_a;
varying float v_rot;
varying float v_b;
varying vec3 v_light;
varying float v_px;
varying float v_tum;
varying float v_far;
varying float v_depth;
varying float v_streak;
varying float v_lens;
varying vec2 v_cell;
varying vec2 v_uv;

float hash(float n) { return fract(sin(n) * 43758.5453); }

vec2 to_px(vec4 c, vec2 vs) { return c.xy / max(c.w, 0.01) * vs * 0.5; }

void vertex() {
	float scale = CUSTOM0.x;
	float seed = CUSTOM0.y;
	float layer = CUSTOM0.z;
	float spd = CUSTOM0.w;
	v_uv = UV;
	v_lens = 0.0;
	v_streak = 0.0;
	v_light = vec3(0.0);
	v_far = 0.0;
	v_near = 1.0;
	v_depth = 0.0;
	v_rot = seed * 40.0 + t * (fract(seed * 7.1) - 0.5) * 1.6;
	v_b = 0.9 + 0.14 * fract(seed * 31.7);
	v_tum = 1.0;
	if (layer > 3.5) {
		// a flake lands on the lens, blurs and melts away; a new one comes somewhere else
		float life = 2.4 + fract(seed * 3.1) * 1.8;
		float cyc = t / life + seed * 7.0;
		float id = floor(cyc);
		float ph = fract(cyc);
		float h = hash(id * 1.37 + seed * 91.0);
		vec2 at = vec2(hash(id * 3.1 + seed * 17.0), hash(id * 5.7 + seed * 29.0)) * 2.0 - 1.0;
		float px = VIEWPORT_SIZE.y * (0.03 + 0.045 * hash(id + seed * 7.7)) * mix(1.0, 1.3, ph);
		// not step(): the hash is often exactly 0, which let a flake through indoors, where lens is 0
		v_a = (h < lens ? 1.0 : 0.0) * smoothstep(0.0, 0.04, ph) * (1.0 - smoothstep(0.2, 1.0, ph)) * 0.3;
		vec4 z = PROJECTION_MATRIX * vec4(0.0, 0.0, -0.2, 1.0);
		POSITION = vec4(at * vec2(0.85, 0.8) + UV * px / VIEWPORT_SIZE * step(0.001, v_a), z.z / z.w, 1.0);
		v_lens = 1.0;
		v_px = px;
		v_cell = vec2(1.0);
	} else {
		float ph = fract(seed * 91.7) * 6.283;
		float fq = 0.45 + fract(seed * 53.1) * 1.1;
		float sw = layer < 0.5 ? 0.3 + fract(seed * 17.3) * 0.35 : (layer < 1.5 ? 0.12 + fract(seed * 17.3) * 0.4 : 0.1 + fract(seed * 17.3) * 0.25);
		float wr = layer > 2.5 ? 2.6 : (layer > 1.5 ? 0.8 : 1.0);
		vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 cam_inn = (inn_xf * vec4(cam, 1.0)).xyz;
		vec3 sz;
		vec3 o;
		if (layer < 0.5) {
			sz = vec3(near_box.x * 2.0, near_box.y * 2.0, near_box.x * 2.0);
			o = cam_inn - vec3(near_box.x, near_box.y, near_box.x);
		} else if (layer < 1.5 || layer > 2.5) {
			sz = mid_size;
			o = cam_inn - vec3(sz.x * 0.5, 1.6, sz.z * 0.5);
		} else {
			sz = far_size;
			o = cam_inn - vec3(sz.x * 0.5, 1.6, sz.z * 0.5);
		}
		vec3 mv = wind_acc * wr + vec3(sin(t * fq + ph) * sw, -spd * fall_acc, cos(t * fq * 0.73 + ph * 1.7) * sw * 0.8);
		if (layer > 2.5) {   // wisps skim the snow: no fall, fast along the wind, a low hop now and then
			mv.y = 0.0;
			sz.y = 1.0;
			o.y = 0.0;
		}
		vec3 inn = o + mod(VERTEX * sz + mv - o, sz);
		float ed = min(1.2, wind_speed) * 0.3;
		inn.x += sin(inn.y * 0.45 + t * 0.7 + inn.z * 0.3) * ed;
		if (layer > 2.5)
			inn.y = 0.02 + pow(fract(seed * 61.3), 3.0) * 0.45 + abs(sin(t * (1.5 + fract(seed * 4.1)) + seed * 30.0)) * 0.12;
		// eddies: round the cabin's corners and over the roof the wind curls the flakes about
		vec2 dq = max(abs(inn.xz - vec2(0.0, 1.05)) - vec2(4.5, 4.35), 0.0);
		float e = exp(-length(dq) / 1.8) * clamp(wind_speed / 3.0, 0.0, 1.0) * yard_k * step(layer, 1.5);
		float ea = t * (1.1 + fract(seed * 3.3) * 1.4) + seed * 20.0;
		inn += vec3(cos(ea), 0.55 * sin(ea * 1.3) + 0.35, sin(ea)) * e * 0.7;
		vec3 world = (inverse(inn_xf) * vec4(inn, 1.0)).xyz;

		bool in_cabin = inn.x > -4.5 && inn.x < 4.5 && inn.z > -3.7 && inn.z < 3.5 && inn.y < 4.6;
		bool in_porch = inn.x > -4.6 && inn.x < 4.6 && inn.z >= 3.5 && inn.z < 5.45 && inn.y < 2.62 + (5.45 - inn.z) * 0.55;
		float dn = layer < 0.5 ? dens.x : (layer < 1.5 ? dens.y : (layer < 2.5 ? dens.z : wisp));
		v_a = clamp((dn - seed) * 30.0, 0.0, 1.0) * (layer < 0.5 ? 0.3 : (layer > 2.5 ? 0.55 : (layer > 1.5 ? 0.75 : 1.0)));
		if (in_cabin || in_porch) v_a = 0.0;
		if (layer < 0.5 && inn.y < 0.0) v_a = 0.0;
		// the tiles fade at their edges, and the far ring only shows past the mid tile, so no line shows where they meet
		vec2 rel = abs(inn.xz - cam_inn.xz);
		float em = max(rel.x / (mid_size.x * 0.5), rel.y / (mid_size.z * 0.5));
		float ef = max(rel.x / (far_size.x * 0.5), rel.y / (far_size.z * 0.5));
		if (layer > 0.5 && layer < 1.5 || layer > 2.5) v_a *= 1.0 - smoothstep(0.8, 1.0, em);
		if (layer > 1.5 && layer < 2.5) v_a *= smoothstep(0.8, 1.0, em) * (1.0 - smoothstep(0.85, 1.0, ef));
		vec3 cp = (car_xf * vec4(world, 1.0)).xyz - car_c;
		if (all(lessThan(abs(cp), car_half))) v_a = 0.0;
		for (int i = 0; i < rcount; i++)
			if (all(lessThan(abs((room_xf[i] * vec4(world, 1.0)).xyz), room_half[i]))) v_a = 0.0;

		float pk = fract(seed * 13.37);
		v_cell = layer < 0.5 ? vec2(1.0) : (pk < 0.5 ? vec2(0.0) : (pk < 0.78 ? vec2(1.0, 0.0) : vec2(0.0, 1.0)));
		v_tum = 0.55 + 0.45 * abs(sin(t * (0.7 + fract(seed * 5.3) * 1.6) + seed * 21.0));
		// the lamps, windows, lantern and headlights on the flakes; inside a spot's cone the flakes catch the beam
		for (int i = 0; i < lcount; i++) {
			vec3 d = inn - lpos[i].xyz;
			float l = length(d);
			float att = pow(clamp(1.0 - l / lpos[i].w, 0.0, 1.0), 2.0);
		att *= smoothstep(2.2, 0.6, d.y);   // lamps hang under eaves and roofs: the flakes high above them stay in the dark
			if (ldir[i].w > -1.5)
				att *= smoothstep(ldir[i].w, ldir[i].w + 0.05, dot(d / max(l, 0.001), ldir[i].xyz)) * 2.2;
			v_light += lcol[i].rgb * att;
		}
		v_light = min(v_light, vec3(3.0));

		vec4 vp = VIEW_MATRIX * vec4(world, 1.0);
		float depth = max(0.05, -vp.z);
		v_depth = depth;
		v_near = smoothstep(0.35, 1.1, depth);
		float ps = min(size * scale * (layer > 2.5 ? 0.6 : 1.0) * VIEWPORT_SIZE.y * 0.5 / depth, VIEWPORT_SIZE.y * 0.02);   // three.js points: size * (height / 2) / depth; a flake brushing the lens stays a flake
		v_px = ps;
		v_far = smoothstep(8.0, 30.0, depth);
		vec4 clip = PROJECTION_MATRIX * vp;
		// streaks: stretch the quad along the flake's path on screen over a short exposure (wind, gusts, driving through it)
		vec3 vel = wind_now * wr + vec3(0.0, layer > 2.5 ? 0.0 : -spd * fall_now, 0.0) - cam_vel;
		vec3 w2 = (inverse(inn_xf) * vec4(inn + vel * 0.014, 1.0)).xyz;
		vec4 clip2 = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w2, 1.0));
		vec2 sv = clip2.w > 0.05 ? to_px(clip2, VIEWPORT_SIZE) - to_px(clip, VIEWPORT_SIZE) : vec2(0.0);
		float L = min(length(sv), ps * 4.0 + 4.0);
		L = L > ps * 0.35 ? L : 0.0;
		vec2 a = L > 0.0 ? sv / max(length(sv), 0.0001) : vec2(0.0, 1.0);
		vec2 b = vec2(-a.y, a.x);
		v_streak = L / (ps + L);
		v_a *= mix(1.0, ps / (ps + L), 0.6);
		vec2 off = b * UV.x * ps * mix(1.0, 0.55, v_streak) + a * UV.y * (ps + L);   // a streak is a thinner line
		clip.xy += off / VIEWPORT_SIZE * clip.w * step(0.001, v_a);
		POSITION = clip;
	}
}

void fragment() {
	vec2 pc = v_uv * 0.5;
	float a;
	vec3 base = vec3(0.918, 0.949, 1.0) * v_b;
	if (v_lens > 0.5) {
		// a melting flake on the lens: a soft blur with a brighter wet rim
		float r = length(v_uv);
		a = smoothstep(1.0, 0.45, r) * 0.5 + smoothstep(0.72, 0.88, r) * smoothstep(1.0, 0.9, r) * 0.22;
		ALBEDO = base * (tint * 1.1 + 0.05);
		ALPHA = a * v_a;
	} else {
		if (dot(v_uv, v_uv) > 1.0) discard;
		float cr = cos(v_rot);
		float sr = sin(v_rot);
		pc = vec2(cr * pc.x - sr * pc.y, sr * pc.x + cr * pc.y);
		vec4 fl = texture(flakes, (v_cell + clamp(vec2(pc.x, pc.y) + 0.5, 0.03, 0.97)) * 0.5);
		a = 0.92 * mix(1.0, fl.a, smoothstep(3.0, 9.0, v_px) * (1.0 - v_streak));
		vec2 po = vec2(pc.x / mix(1.0, v_tum, smoothstep(2.5, 6.0, v_px) * (1.0 - v_streak)), pc.y);
		a *= smoothstep(0.5, 0.36, length(mix(po, v_uv * 0.5, v_streak))) * v_a;
		a *= 1.0 - v_far * 0.35;
		// soft against the world: a flake fades as it meets the ground, a roof or a tree instead of cutting off
		float dz = texture(depth_tex, SCREEN_UV).r;
		vec4 vv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
		float scene = -vv.z / vv.w;
		a *= clamp((scene - v_depth) / 0.3, 0.0, 1.0);
		vec3 c = base * (tint + v_light * 0.8);
		c *= mix(vec3(1.0), vec3(0.82, 0.88, 1.0), v_far);
		ALBEDO = c;
		ALPHA = a * v_near;
	}
}
