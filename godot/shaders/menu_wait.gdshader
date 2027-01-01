shader_type canvas_item;
// The picture of the menu, alive while the real one loads (menu_wait.gd): seen from a camera that drifts as the menu's does, with snow,
// the chimney's smoke, flickering lamps, twinkling stars and northern lights. Snow's sizes are the picture's pixels; the rest is metres.

uniform float t = 0.0;
uniform float snow = 1.0;
uniform float wind = 12.0;
uniform float aurora = 0.0;
uniform bool deep = false;             // there are depths
uniform sampler2D picture1 : source_color, filter_linear;   // the two taken nearest: what one hides, the other shows
uniform sampler2D picture2 : source_color, filter_linear;
uniform sampler2D depths1 : filter_linear;   // 1 / metres
uniform sampler2D depths2 : filter_linear;
uniform float share = 0.0;             // how near the second one
uniform float lens = 0.6;              // tan of half the picture's height
uniform mat3 turn1 = mat3(1.0);        // the drifting camera, seen from where each was taken
uniform vec3 move1 = vec3(0.0);
uniform mat3 turn2 = mat3(1.0);
uniform vec3 move2 = vec3(0.0);
uniform mat3 turn = mat3(1.0);         // and from the middle one: lamps and stars keep their places in it
uniform vec3 move = vec3(0.0);
uniform sampler2D smoke : filter_linear;   // see-through viewport: its colour is already times its alpha
uniform float smoking = 0.0;

const int STEPS = 28;
const float NEAR = 0.34;               // 1 / metres: nothing in the picture is nearer

varying vec4 tint;   // the fade

void vertex() {
	tint = COLOR;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	return smooth_noise(p) * 0.55 + smooth_noise(p * 2.1 + 7.7) * 0.3 + smooth_noise(p * 4.3 + 3.1) * 0.15;
}

// one depth of flakes: one, or none, in each square of side `cell`
float flakes(vec2 p, float cell, float fall, float size, float seed) {
	vec2 q = p - vec2(t * wind * cell / 120.0, t * fall);
	q.x += sin(q.y / cell * 0.9 + seed) * cell * 0.18;
	vec2 id = floor(q / cell) + seed;
	vec2 at = vec2(hash(id), hash(id + 7.3)) * 0.6 + 0.2;
	return step(0.45, hash(id + 3.1)) * (0.5 + 0.5 * hash(id + 5.7)) * (1.0 - smoothstep(size * 0.3, size, distance(fract(q / cell), at) * cell));
}

// what the ray meets `d` (1 / metres) away from the drifting camera: where a picture taken `off` from it has that, and its 1 / metres from there
vec3 seen(vec3 ray, vec3 off, float d, float wide) {
	vec3 p = ray + off * d;
	vec2 at = p.xy / (-p.z * lens);
	return vec3(at.x / wide * 0.5 + 0.5, 0.5 - at.y * 0.5, d / -p.z);
}

// where a picture shows what this ray meets, its 1 / metres, and how sure that is: 0 where something hid it from there
vec4 find(sampler2D deeps, vec3 ray, vec3 off, float wide, vec2 px) {
	float near = NEAR, far = 0.0;
	for (int i = 1; i <= STEPS; i++) {   // from the nearest plane back, until the picture has something there
		far = NEAR * (1.0 - float(i) / float(STEPS));
		vec3 s = seen(ray, off, far, wide);
		if (textureLod(deeps, s.xy, 0.0).r >= s.z) {
			break;
		}
		near = far;
	}
	for (int i = 0; i < 6; i++) {
		float mid = (near + far) * 0.5;
		vec3 s = seen(ray, off, mid, wide);
		if (textureLod(deeps, s.xy, 0.0).r >= s.z) {
			far = mid;
		} else {
			near = mid;
		}
	}
	vec2 at = seen(ray, off, far, wide).xy;
	// how far this spot is pulled apart: a lot where the picture jumps from a near thing to a far one
	vec2 pull = (seen(ray, off, far + 0.05, wide).xy - at) / 0.05;
	vec2 along = pull / px;
	float len = max(length(along), 0.0001);
	vec2 e = along / len * 1.5;
	float jump = textureLod(deeps, at + e * px, 0.0).r - textureLod(deeps, at - e * px, 0.0).r;
	float stretch = 1.0 - jump * len / 3.0;
	return vec4(at, textureLod(deeps, at, 0.0).r, 1.0 - smoothstep(1.3, 2.2, stretch));
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	float wide = size.x / size.y;
	vec2 at = UV;
	float d = 1.0;
	vec4 c = textureLod(TEXTURE, UV, 0.0);
	vec3 ray = vec3(0.0, 0.0, -1.0);
	if (deep) {
		vec3 eye = vec3((UV.x * 2.0 - 1.0) * wide * lens, (1.0 - UV.y * 2.0) * lens, -1.0);
		ray = turn * eye;
		vec4 one = find(depths1, turn1 * eye, move1, wide, TEXTURE_PIXEL_SIZE);
		vec4 two = find(depths2, turn2 * eye, move2, wide, TEXTURE_PIXEL_SIZE);
		float a = (one.w + 0.01) * (1.0 - share);
		float b = (two.w + 0.01) * share;
		float k = b / (a + b);
		c.rgb = mix(textureLod(picture1, one.xy, 0.0).rgb, textureLod(picture2, two.xy, 0.0).rgb, k);
		d = k > 0.5 ? two.z : one.z;
		at = seen(ray, move, d, wide).xy;
	}
	float sky = deep ? 1.0 - smoothstep(0.0001, 0.0006, d) : 0.0;

	// lamps, windows and the light they throw
	float lit = smoothstep(0.08, 0.45, c.r - c.b) * smoothstep(0.25, 0.8, c.r);
	c.rgb *= 1.0 + lit * 0.16 * (smooth_noise(vec2(t * 2.6, 3.0) + at * vec2(9.0, 5.0)) + smooth_noise(vec2(t * 6.5, 9.0) + at * vec2(60.0, 30.0)) * 0.6 - 0.8);

	if (sky > 0.0) {
		float star = smoothstep(0.25, 0.6, min(c.r, c.b)) * sky;
		c.rgb *= 1.0 + star * 0.8 * (smooth_noise(vec2(t * 1.7) + floor(at * size / 9.0) * 1.37) - 0.5);
		if (aurora > 0.0) {
			float green = max(c.g - max(c.r, c.b) * 0.8, 0.0) * sky;
			float ray_ = clouds(vec2(at.x * 16.0 + t * 0.16, at.y * 1.2 - t * 0.07));
			c.rgb += vec3(0.1, 1.0, 0.6) * green * ((ray_ - 0.48) * 1.9 + 0.14 * sin(t * 0.5 + at.x * 6.0));
		}
	}

	if (smoking > 0.0) {
		vec4 s = texture(smoke, SCREEN_UV) * smoking;
		c.rgb = c.rgb * (1.0 - s.a) + s.rgb;
	}

	if (snow > 0.0) {
		vec2 p = UV * size;
		float s = flakes(p, 84.0, 60.0, 3.4, 1.0) * 0.35 + flakes(p, 150.0, 100.0, 5.5, 40.0) * 0.55 + flakes(p, 270.0, 170.0, 9.0, 90.0) * 0.7;
		if (snow > 1.5) {
			s += flakes(p, 120.0, 210.0, 6.0, 140.0) * 0.6 + flakes(p, 210.0, 330.0, 10.0, 190.0) * 0.7;
		}
		c.rgb = mix(c.rgb, vec3(0.86, 0.9, 1.0), min(s, 1.0) * 0.85);
	}
	COLOR = c * tint;
}
