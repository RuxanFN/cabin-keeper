shader_type canvas_item;
// The splash's first frame brought to life while the title loads (curtain_show.gd): she breathes, swishes her tail, flicks an
// ear and blinks, snow falls past the window and in the globe, the flames waver. All of it from value noise, so nothing comes
// round again. `amount` goes to 0 as the film starts, and the picture is the film's first frame again. Positions are its pixels.

uniform float amount = 0.0;
uniform float t = 0.0;
uniform sampler2D blink : filter_linear, repeat_disable;   // her shut lids (cabin-keeper/blender/splash2/blink.py)

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);   // no sin(): that left seams in the noise
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y) * 2.0 - 1.0;
}

// orange fur, against the dark red of the curtain behind her tail
float fur(vec3 c) {
	return smoothstep(0.22, 0.34, c.g / max(c.r, 0.01));
}

float round_spot(vec2 p, vec2 at, float r) {
	return 1.0 - smoothstep(r * 0.45, r, distance(p, at));
}

vec2 turn(vec2 p, vec2 pivot, float a) {
	vec2 d = p - pivot;
	return pivot + vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
}

// one depth of falling flakes: one flake, or none, in each square of side `cell`
float flakes(vec2 p, float cell, float fall, float size, float seed) {
	vec2 q = p - vec2(noise(vec2(t * 0.25, seed)) * cell * 0.6, t * fall);
	q.x += sin(q.y / cell * 1.7 + seed) * cell * 0.12;
	vec2 id = floor(q / cell) + seed;
	vec2 at = vec2(hash(id), hash(id + 7.3)) * 0.6 + 0.2;
	return step(0.45, hash(id + 3.1)) * (1.0 - smoothstep(size * 0.4, size, distance(fract(q / cell), at) * cell));
}

// shut for a moment every few seconds, never on the beat
float lids() {
	float slot = floor(t / 3.1);
	float x = t - slot * 3.1 - 0.4 - hash(vec2(slot, 2.0)) * 2.0;
	float shut = 1.0 - smoothstep(0.05, 0.11, abs(x - 0.11));
	if (hash(vec2(slot, 9.0)) > 0.75) {
		shut = max(shut, 1.0 - smoothstep(0.05, 0.11, abs(x - 0.39)));   // twice
	}
	return shut;
}

void fragment() {
	if (amount > 0.0 && TEXTURE_PIXEL_SIZE.x < 1.0 / 2000.0) {   // the film's frame only, not the logo screen or the sides
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		vec2 q = p;
		// breathing: all of her above the paws rises and falls
		float body = smoothstep(150.0, 320.0, p.x) * (1.0 - smoothstep(870.0, 950.0, p.x)) * (1.0 - smoothstep(620.0, 920.0, p.y)) * smoothstep(20.0, 90.0, p.y);
		q.y += sin(t * 2.0) * 4.0 * body * amount;
		// her tail: a slow sway, now and then a flick
		float sway = noise(vec2(t * 0.55, 3.0)) * 0.07 + noise(vec2(t * 2.2, 11.0)) * 0.07 * smoothstep(0.1, 0.6, noise(vec2(t * 0.4, 17.0)));
		vec2 swung = turn(q, vec2(325.0, 835.0), sway * amount * round_spot(p, vec2(150.0, 730.0), 230.0));
		// only what is fur, before or after: the curtain stays put
		q = mix(q, swung, max(fur(texture(TEXTURE, q * TEXTURE_PIXEL_SIZE).rgb), fur(texture(TEXTURE, swung * TEXTURE_PIXEL_SIZE).rgb)));
		// the near ear
		float flick = pow(max(noise(vec2(t * 0.9, 23.0)) - 0.35, 0.0) / 0.65, 0.5) * sin(t * 26.0);
		q = turn(q, vec2(610.0, 215.0), flick * 0.11 * amount * round_spot(p, vec2(600.0, 130.0), 130.0));
		// the cocoa's steam drifts
		float steam = (1.0 - smoothstep(60.0, 120.0, abs(p.x - 2375.0))) * smoothstep(620.0, 720.0, p.y) * (1.0 - smoothstep(930.0, 995.0, p.y));
		q += vec2(noise(vec2(p.x * 0.018, p.y * 0.012 + t * 1.3)), 0.4 * noise(vec2(p.y * 0.02 + t * 1.1, p.x * 0.015))) * 14.0 * steam * amount * 0.65;
		// the flames lean
		float flames = round_spot(p, vec2(1993.0, 850.0), 55.0) + round_spot(p, vec2(2150.0, 915.0), 60.0);
		q.x += noise(vec2(t * 7.0, p.x * 0.01)) * 5.0 * flames * amount;

		vec4 c = texture(TEXTURE, q * TEXTURE_PIXEL_SIZE);
		vec2 lid = (q - vec2(690.0, 240.0)) / vec2(220.0, 130.0);
		if (lid == clamp(lid, 0.0, 1.0)) {
			vec4 shut = texture(blink, lid);
			c.rgb = mix(c.rgb, shut.rgb, shut.a * lids() * amount);
		}
		// their light
		float glow = noise(vec2(t * 5.0, 31.0)) * exp(-pow(distance(p, vec2(1995.0, 880.0)) / 190.0, 2.0))
				+ noise(vec2(t * 4.3, 41.0)) * exp(-pow(distance(p, vec2(2150.0, 930.0)) / 230.0, 2.0));
		c.rgb *= 1.0 + glow * 0.09 * amount;
		// the string lights twinkle
		const vec2 BULBS[7] = {vec2(45.0, 105.0), vec2(995.0, 210.0), vec2(1202.0, 190.0), vec2(1383.0, 155.0), vec2(2140.0, 105.0), vec2(2338.0, 150.0), vec2(2497.0, 178.0)};
		for (int i = 0; i < 7; i++) {
			float near = distance(p, BULBS[i]);
			if (near < 120.0) {
				c.rgb += c.rgb * noise(vec2(t * 1.6, float(i) * 9.0)) * 0.3 * exp(-near * near / 1800.0) * amount;
			}
		}
		// snow past the window: only where the night shows
		float night = smoothstep(0.05, 0.14, c.b - c.r) * (1.0 - smoothstep(850.0, 900.0, p.y));
		float globe = 1.0 - smoothstep(420.0, 455.0, distance(p, vec2(1436.0, 520.0)));
		if (night > 0.0 && globe < 1.0) {
			float s = flakes(p, 90.0, 55.0, 4.5, 1.0) * 0.55 + flakes(p, 55.0, 38.0, 3.0, 40.0) * 0.4;
			c.rgb = mix(c.rgb, vec3(0.85, 0.9, 1.0), s * night * (1.0 - globe) * amount);
		}
		// and in the globe
		if (globe > 0.0 && p.y < 900.0) {
			float s = flakes(p, 120.0, 30.0, 5.0, 80.0) * 0.7 + flakes(p, 75.0, 20.0, 3.2, 130.0) * 0.5;
			c.rgb = mix(c.rgb, vec3(0.95, 0.97, 1.0), s * globe * amount);
		}
		COLOR = c * tint;
	}
}
