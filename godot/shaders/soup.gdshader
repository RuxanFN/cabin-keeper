shader_type spatial;
// The soup in the hearth pot (scripts/soup_pot.gd, which moves it): a unit disc drawn `radius` wide. `field` is the simulation, one texel a cell:
// r the height (m), g how fast it turns there (rad/s), b and a how far the broth there has turned past `turn` in two overlapping spells,
// so the pattern on it shears into spirals without ever winding up for good.
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 tint : source_color = vec4(0.79, 0.47, 0.18, 1.0);
uniform float radius = 0.2;
uniform float cells = 28.0;
uniform float turn = 0.0;
uniform float blend = 0.0;            // 0 the first spell, 1 the second
uniform float hot = 1.0;
uniform float rich = 0.0;             // 0 thin broth, 1 well stirred: deeper, with golden eyes of fat
uniform float milky = 0.0;            // porridge and chowder: thick and matt, no fat eyes
uniform vec3 cue = vec3(0.0);         // the arrow that shows the pace: where its head is (rad, clockwise from above), how clear, which way it runs
uniform float gold = 0.0;             // the golden swirl
varying vec2 disc;

// A smooth (B-spline) read of the coarse field, from four bilinear ones.
vec4 smooth_field(vec2 p) {
	vec2 uv = (p * 0.5 + 0.5) * cells - 0.5;
	vec2 i = floor(uv), f = uv - i;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = 2.0 / 3.0 - f * f * (1.0 - f * 0.5), w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3;
	vec2 a = w0 + w1, b = w2 + w3;
	vec2 pa = (i - 0.5 + w1 / a) / cells, pb = (i + 1.5 + w3 / b) / cells;
	return (textureLod(field, vec2(pa.x, pa.y), 0.0) * a.x + textureLod(field, vec2(pb.x, pa.y), 0.0) * b.x) * a.y
		+ (textureLod(field, vec2(pa.x, pb.y), 0.0) * a.x + textureLod(field, vec2(pb.x, pb.y), 0.0) * b.x) * b.y;
}

void vertex() {
	disc = VERTEX.xz;
	VERTEX = vec3(disc.x * radius, smooth_field(disc).r, disc.y * radius);
}

vec2 unturn(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

// x: cloudy tone, y: fine tone, z: fat eyes, w: their bright rims. q in disc radii, carried along by the broth.
vec4 pattern(vec2 q) {
	float cloud = texture(noise, q * 0.055 + 0.13).r, fine = texture(noise, q * 0.15 + 0.51).r;
	vec2 g = q * 8.5 + (cloud - 0.5) * 2.0, c = floor(g);
	float eye = 0.0, rim = 0.0;
	for (int k = 0; k < 9; k++) {
		vec2 o = c + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
		vec3 h = fract(sin(vec3(dot(o, vec2(127.1, 311.7)), dot(o, vec2(269.5, 183.3)), dot(o, vec2(419.2, 371.9)))) * 43758.5453);
		float size = mix(0.07, 0.40, h.z * h.z) * step(0.86 - 0.55 * rich, fract(h.z * 7.3));
		float d = length(g - o - 0.2 - 0.6 * h.xy) - size, w = 0.05;
		if (size > 0.0) {
			eye = max(eye, 1.0 - smoothstep(-w, w, d));
			rim = max(rim, 1.0 - smoothstep(0.0, w * 1.6, abs(d + w)));
		}
	}
	return vec4(cloud, fine, eye, rim);
}

void fragment() {
	float r = length(disc), e = 0.6 / cells;
	vec4 f = smooth_field(disc);
	vec4 now = mix(pattern(unturn(disc, turn + f.b)), pattern(unturn(disc, turn + f.a)), blend);
	float spin = clamp(abs(f.g) / 7.0, 0.0, 1.0);
	// streaks the stirring draws out along its circles
	float ang = atan(-disc.y, disc.x) - turn;
	vec2 on = vec2(cos(ang), sin(ang)) * 0.05;
	float streak = texture(noise, on + vec2(r * 0.22, r * 0.08)).r;
	float tone = mix(now.x * 0.85 + now.y * 0.15, streak, spin * 0.40);

	vec3 broth = tint.rgb * mix(vec3(1.0), vec3(0.86, 0.72, 0.58), rich * (1.0 - milky));
	vec3 col = broth * mix(0.80, 1.20, smoothstep(0.25, 0.75, tone));
	float slope = clamp(f.r / 0.014, -1.0, 1.0);
	col *= 1.0 + 0.20 * slope;                                       // thin on a crest and light through it, deep in a trough
	col = mix(col, broth * vec3(0.50, 0.36, 0.26), smoothstep(0.86, 1.0, r + (now.y - 0.5) * 0.10) * 0.75);   // the caramel line against the iron
	float froth = smoothstep(0.50, 0.66, now.y * 0.7 + now.x * 0.3 + 0.16 * smoothstep(0.70, 0.93, r) + 0.07 * spin - 0.09) * hot * smoothstep(0.55, 0.9, r);
	col = mix(col, mix(broth, vec3(1.0, 0.90, 0.72), 0.55), froth * 0.30);
	float eyes = now.z * (1.0 - milky) * (0.35 + 0.65 * rich);
	col = mix(col, broth * 1.25 + vec3(0.20, 0.10, 0.0), eyes * 0.45);
	col += vec3(0.30, 0.17, 0.03) * now.w * (1.0 - milky) * (0.25 + 0.55 * rich);

	float wind = atan(disc.y, disc.x);
	if (gold > 0.0) {                                                // three ribbons winding in with the broth
		float rib = sin(3.0 * (wind + turn) + r * 9.0 + (now.x - 0.5) * 3.0);
		float g = smoothstep(0.35, 0.80, rib) * smoothstep(0.06, 0.25, r) * (1.0 - smoothstep(0.84, 0.96, r)) * gold;
		col = mix(col, vec3(1.0, 0.70, 0.18) * (0.9 + 0.5 * smoothstep(0.7, 1.0, rib)), g * 0.85);
	}
	if (cue.y > 0.0) {                                               // a brush stroke of cream with a pointed head
		float back = mod((cue.x - wind) * cue.z, 6.28318);           // rad behind its head
		float wide = back < 0.34 ? 0.17 * back / 0.34 : 0.07 * (1.0 - smoothstep(0.34, 2.3, back) * 0.7);
		float on_ = (1.0 - smoothstep(wide - 0.02, wide + 0.01, abs(r - 0.66 + (now.y - 0.5) * 0.03))) * (1.0 - smoothstep(0.9, 2.3, back));
		col = mix(col, vec3(1.0, 0.93, 0.76), on_ * cue.y * 0.9);
		EMISSION = vec3(1.0, 0.85, 0.6) * on_ * cue.y * 0.10;       // seen by a low fire too
	}

	float hx = smooth_field(disc + vec2(e, 0.0)).r - smooth_field(disc - vec2(e, 0.0)).r;
	float hz = smooth_field(disc + vec2(0.0, e)).r - smooth_field(disc - vec2(0.0, e)).r;
	vec2 grad = vec2(hx, hz) / (2.0 * e * radius);
	float t = TIME * 0.012;                                           // a simmer's fine shiver
	vec2 a = disc * 0.16 + vec2(t, 0.3), b = disc * 0.16 + vec2(0.7, -t);
	vec2 shiver = vec2(texture(noise, a).r - texture(noise, a + vec2(0.02, 0.0)).r, texture(noise, b).r - texture(noise, b + vec2(0.0, 0.02)).r);
	grad += shiver * (0.1 + 0.35 * hot);
	grad += vec2(dFdx(now.w), dFdy(now.w)) * 0.12 * (1.0 - milky);
	vec3 n = normalize(vec3(-grad.x, 1.0, -grad.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.24, 0.10, eyes), 0.42, max(milky, froth * 0.7));
	SPECULAR = 0.55;

	float z = texture(depth_tex, SCREEN_UV).r;                       // the broth is cloudy: what lies in it fades out over a centimetre
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	ALPHA = 1.0 - exp(-max(0.0, VERTEX.z - behind.z / behind.w) * mix(190.0, 420.0, milky));
}
