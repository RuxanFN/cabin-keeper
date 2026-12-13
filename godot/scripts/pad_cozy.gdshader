// The cozy pass over a PadArt pad (art PR A): PadArt still paints 1.0's pad pixel for pixel into its image (tools/pad_shots.gd
// compares that), and this shader restyles it on screen, one pad pixel at a time:
//   card     1.0's flat dark card becomes a warm one: firelight from the left, cool plum toward the bottom right, a dithered
//            vignette, a cream rim with a lit top edge.
//   palette  every colour is pulled part way to one shared warm palette, so all the pads look like one set.
//   outlines near-black outlines turn deep plum, and solid shapes get a soft plum outline onto the card.
//   light    one light from the top left: lit edges facing it, cool violet shade on the edges away from it.
shader_type canvas_item;

const vec3 PLUM = vec3(0.24, 0.12, 0.20);
const vec3 LIT = vec3(1.0, 0.93, 0.78);
const vec3 SHADE = vec3(0.62, 0.58, 0.82);
const vec3 PAL[24] = vec3[](
	vec3(0.165, 0.106, 0.180), vec3(0.271, 0.161, 0.247), vec3(0.353, 0.227, 0.192), vec3(0.541, 0.353, 0.235),
	vec3(0.753, 0.522, 0.322), vec3(0.949, 0.769, 0.427), vec3(1.000, 0.847, 0.420), vec3(1.000, 0.945, 0.839),
	vec3(1.000, 0.976, 0.933), vec3(0.910, 0.510, 0.541), vec3(0.957, 0.702, 0.659), vec3(0.784, 0.322, 0.290),
	vec3(0.941, 0.478, 0.180), vec3(0.969, 0.659, 0.420), vec3(0.431, 0.604, 0.310), vec3(0.659, 0.788, 0.541),
	vec3(0.184, 0.294, 0.341), vec3(0.369, 0.549, 0.576), vec3(0.663, 0.827, 0.839), vec3(0.890, 0.933, 0.941),
	vec3(0.557, 0.510, 0.475), vec3(0.788, 0.741, 0.702), vec3(0.290, 0.251, 0.282), vec3(0.180, 0.149, 0.161));
uniform float pal_mix = 0.6;
uniform vec4 card;   // 1.0's card as PadArt.open stores it (two overlapping rgba(26,17,13,.8) rects)

varying vec4 tint;   // the draw's modulate (the pad's fade and slide-in)

void vertex() {
	tint = COLOR;
}

bool is_card(vec4 c) {
	return all(lessThan(abs(c - card), vec4(0.012)));
}

bool is_bg(vec4 c) {
	return c.a < 0.05 || is_card(c);
}

bool is_solid(vec4 c) {
	return c.a > 0.85 && !is_card(c);
}

float bayer(ivec2 p) {   // 4x4 ordered dither, 0..1
	int i = (p.x & 3) + (p.y & 3) * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 card_col(ivec2 p, ivec2 sz) {
	vec2 uv = (vec2(p) + 0.5) / vec2(sz);
	vec3 c = mix(vec3(0.24, 0.15, 0.11), vec3(0.14, 0.09, 0.13), clamp(uv.x * 0.55 + uv.y * 0.45, 0.0, 1.0));
	float d = bayer(p);
	float fire = pow(1.0 - uv.x, 2.0) * (1.0 - abs(uv.y - 0.55)) * 0.9;   // firelight from the left, in dithered steps
	c = mix(c, vec3(0.42, 0.22, 0.12), floor(fire * 4.0 + d) / 4.0 * 0.45);
	vec2 e = abs(uv - 0.5) * 2.0;
	float vig = smoothstep(0.55, 1.05, max(e.x, e.y * 0.95));
	c *= 1.0 - floor(vig * 3.0 + d) / 3.0 * 0.28;
	return c;
}

void fragment() {
	ivec2 sz = textureSize(TEXTURE, 0);
	ivec2 p = clamp(ivec2(UV * vec2(sz)), ivec2(0), sz - 1);
	vec4 c = texelFetch(TEXTURE, p, 0);
	vec4 o = c;
	bool frame = p.x == 0 || p.y == 0 || p.x == sz.x - 1 || p.y == sz.y - 1
		|| ((p.x == 1 || p.x == sz.x - 2) && (p.y == 1 || p.y == sz.y - 2));
	// the four neighbours (TEXTURE can't be passed to a function), see-through past the edge
	vec4 l = p.x > 0 ? texelFetch(TEXTURE, p + ivec2(-1, 0), 0) : vec4(0.0);
	vec4 r = p.x < sz.x - 1 ? texelFetch(TEXTURE, p + ivec2(1, 0), 0) : vec4(0.0);
	vec4 u = p.y > 0 ? texelFetch(TEXTURE, p + ivec2(0, -1), 0) : vec4(0.0);
	vec4 d = p.y < sz.y - 1 ? texelFetch(TEXTURE, p + ivec2(0, 1), 0) : vec4(0.0);
	if (frame) {
		if (c.a > 0.05)   // the card's rim (only the base layer has one): cream, brightest along the top
			o = vec4(mix(vec3(0.55, 0.40, 0.34), LIT, p.y == 0 ? 0.75 : (p.y == sz.y - 1 ? 0.15 : 0.4)), 0.88);
	} else if (is_bg(c)) {
		bool near = is_solid(l) || is_solid(r) || is_solid(u) || is_solid(d);
		if (is_card(c))
			o = vec4(card_col(p, sz), 0.86);
		if (near)   // a soft plum outline round solid shapes
			o = vec4(mix(o.rgb, PLUM, c.a < 0.05 ? 1.0 : 0.75), max(o.a, 0.7));
	} else {
		vec3 col = c.rgb;
		float y = lum(col);
		if (y < 0.16)   // 1.0's near-black outlines: deep plum instead
			col = mix(col, PLUM, (1.0 - y / 0.16) * 0.85);
		vec3 best = PAL[0];
		float bd = 9.0;
		for (int i = 0; i < 24; i++) {
			vec3 q = PAL[i] - col;
			float dd = dot(q * vec3(0.30, 0.59, 0.11), q);
			if (dd < bd) { bd = dd; best = PAL[i]; }
		}
		col = mix(col, best, pal_mix);
		if (c.a > 0.85 && y >= 0.16) {   // one light from the top left
			if (is_bg(u) || is_bg(l))
				col = mix(col, LIT, 0.38);
			else if (is_bg(d) || is_bg(r))
				col = mix(col, col * SHADE, 0.85);
		}
		vec2 uv = (vec2(p) + 0.5) / vec2(sz);
		col *= mix(vec3(1.05, 1.02, 0.97), vec3(0.95, 0.94, 1.03), (uv.x + uv.y) * 0.5);
		o = vec4(col, c.a);
	}
	COLOR = o * tint;
}
