shader_type canvas_item;
// Snow falling over the picture of the menu while the real one loads (menu_wait.gd). Sizes are the picture's pixels.

uniform float t = 0.0;
uniform float snow = 1.0;
uniform float wind = 12.0;

varying vec4 tint;   // the fade

void vertex() {
	tint = COLOR;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// one depth of flakes: one, or none, in each square of side `cell`
float flakes(vec2 p, float cell, float fall, float size, float seed) {
	vec2 q = p - vec2(t * wind * cell / 120.0, t * fall);
	q.x += sin(q.y / cell * 0.9 + seed) * cell * 0.18;
	vec2 id = floor(q / cell) + seed;
	vec2 at = vec2(hash(id), hash(id + 7.3)) * 0.6 + 0.2;
	return step(0.45, hash(id + 3.1)) * (0.5 + 0.5 * hash(id + 5.7)) * (1.0 - smoothstep(size * 0.3, size, distance(fract(q / cell), at) * cell));
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (snow > 0.0) {
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float s = flakes(p, 84.0, 60.0, 3.4, 1.0) * 0.35 + flakes(p, 150.0, 100.0, 5.5, 40.0) * 0.55 + flakes(p, 270.0, 170.0, 9.0, 90.0) * 0.7;
		if (snow > 1.5) {
			s += flakes(p, 120.0, 210.0, 6.0, 140.0) * 0.6 + flakes(p, 210.0, 330.0, 10.0, 190.0) * 0.7;
		}
		c.rgb = mix(c.rgb, vec3(0.86, 0.9, 1.0), min(s, 1.0) * 0.85);
	}
	COLOR = c * tint;
}
