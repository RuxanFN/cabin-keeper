shader_type spatial;
render_mode depth_draw_never, cull_back;
// The first night's dust on the inn's floor (scripts/floor_dust.gd). `map`: how much lies where (r, over 1 where the broom has banked it up), and when
// the broom was last there (g, s): the boards gleam for a moment behind it. `prints`: boots and paws in the film.
uniform sampler2D map : filter_linear, repeat_disable;
uniform sampler2D prints : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(8.0, 5.9);
uniform vec2 door;             // from the middle of the floor
uniform float now = 0.0;
uniform float wind = 0.0;      // 0 still .. 1 all out of the door
uniform vec2 ring_at;
uniform float ring = 0.0;      // m the gleam has run
uniform float ring_on = 0.0;
uniform vec4 rims[3];          // the heaps to sweep: middle, radius, how bright the rim is
varying vec2 at;

// the map, blurred a little: soft fluff, not the crumbs of its cells
float lies(vec2 uv) {
	uv += 0.4 * (vec2(textureLod(noise, uv * 11.0, 0.0).r, textureLod(noise, uv * 11.0 + 0.5, 0.0).r) - 0.5) * 0.014;
	vec2 c = 2.2 / vec2(textureSize(map, 0));
	float s = textureLod(map, uv, 0.0).r * 2.0;
	s += textureLod(map, uv + vec2(c.x, c.y), 0.0).r + textureLod(map, uv + vec2(-c.x, c.y), 0.0).r + textureLod(map, uv + vec2(c.x, -c.y), 0.0).r + textureLod(map, uv - c, 0.0).r;
	c *= 1.9;
	s += textureLod(map, uv + vec2(c.x, 0.0), 0.0).r + textureLod(map, uv - vec2(c.x, 0.0), 0.0).r + textureLod(map, uv + vec2(0.0, c.y), 0.0).r + textureLod(map, uv - vec2(0.0, c.y), 0.0).r;
	return s * 0.1;
}

float dust(vec2 p) {
	vec2 to = normalize(door - p + 1e-4);
	float d = lies((p - to * wind * 0.9) / size + 0.5);
	float turn = 0.9 - 0.55 * distance(p, door) / 7.0 + 0.3 * (textureLod(noise, p * 0.5, 0.0).r - 0.5);
	return d * (1.0 - smoothstep(turn - 0.3, turn, wind * 1.15));
}

float height(vec2 p) {
	float d = dust(p);
	float lump = textureLod(noise, p * 2.3, 0.0).r * 0.65 + textureLod(noise, p * 7.1 + 0.4, 0.0).r * 0.35;
	return max(0.0, d - 0.8) * (0.011 + 0.003 * lump);
}

void vertex() {
	at = VERTEX.xz;
	VERTEX.y += height(at);
}

void fragment() {
	float d = dust(at);
	float big = texture(noise, at * 0.45).r;
	float fine = texture(noise, at * 1.3 + 0.37).r;
	float fluff = texture(noise, at * 5.5 + 0.11).r;
	float print = texture(prints, at / size + 0.5).r * (1.0 - smoothstep(0.9, 1.5, d));
	// dust, not sand (Christian, 2026-12-28; a cool grey, as the fire's light turned plain grey sandy): a film the boards show through, hairs in it, and loose fluff where it is banked up
	float hair = max(smoothstep(0.035, 0.0, abs(texture(noise, at * vec2(1.9, 0.8) + big * 0.3).r - 0.5)), smoothstep(0.03, 0.0, abs(texture(noise, at.yx * vec2(2.3, 0.9) + fine * 0.2).r - 0.5)));
	float a = smoothstep(0.03, 1.15, d * (0.7 + 0.45 * big + 0.15 * fluff)) * (0.60 + 0.12 * fine + 0.10 * hair);   // a soft even veil
	float bank = smoothstep(0.8, 1.9, d);
	a = mix(a, 0.80 + 0.08 * fluff, bank) * (1.0 - 0.72 * print);
	vec3 c = mix(vec3(0.44, 0.51, 0.65), vec3(0.58, 0.67, 0.84), smoothstep(0.25, 0.8, fine * 0.4 + big * 0.6));
	c = mix(c, vec3(0.53, 0.61, 0.77) * (0.92 + 0.12 * fluff), bank) + 0.07 * hair;

	float e = 0.03;   // about a cell of the map, or its grid shows like a weave
	float h = height(at);
	vec2 slope = vec2(height(at + vec2(e, 0.0)) - h, height(at + vec2(0.0, e)) - h) / e;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);

	// the boards, just wiped
	float age = now - texture(map, at / size + 0.5).g;
	float glow = exp(-max(age, 0.0) * 1.7) * step(age, 20.0) * (1.0 - smoothstep(0.05, 0.3, d)) * (0.55 + 0.45 * fine);
	float away = distance(at, ring_at) - ring;
	float band = exp(-away * away * 34.0) * ring_on * (1.0 - smoothstep(0.35, 0.8, d));
	// a few glints in it, one to a hand's breadth of floor
	vec2 cell = floor(at / 0.11);
	vec2 spot = fract(sin(vec2(dot(cell, vec2(12.9, 78.2)), dot(cell, vec2(39.3, 11.1)))) * 43758.5);
	float glint = step(0.7, spot.x) * smoothstep(0.075, 0.0, length(fract(at / 0.11) - 0.2 - 0.6 * spot));
	vec3 warm = vec3(1.0, 0.78, 0.46);
	float shine = clamp(glow * 0.14 + band * 0.3, 0.0, 1.0);
	float total = 1.0 - (1.0 - a * 0.9) * (1.0 - shine);
	ALBEDO = mix(warm, c, clamp(a * 0.9 / max(total, 0.001), 0.0, 1.0));
	total = max(total, glint * band * 0.9);
	// a warm rim round each heap that has to go
	float rim = 0.0;
	for (int i = 0; i < 3; i++) {
		float off = distance(at, rims[i].xy) - rims[i].z * (1.28 + 0.16 * (big - 0.5));
		rim = max(rim, (exp(-off * off * 900.0) + 0.22 * smoothstep(0.12, -0.25, off)) * rims[i].w);
	}
	rim *= 0.75 + 0.25 * sin(now * 2.4);
	total = max(total, rim * 0.6);
	EMISSION = warm * (band * (0.05 + 1.2 * glint) + rim * 0.45);
	ROUGHNESS = mix(1.0, 0.3, shine * (1.0 - a));
	SPECULAR = 0.12;
	ALPHA = total;
}
