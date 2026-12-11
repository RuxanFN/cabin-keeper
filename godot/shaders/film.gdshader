shader_type canvas_item;
// 1.0's filmPass (cabin-keeper.html "Film look"): chromatic fringe, amber split tone, cold tint, black lift, vignette, grain.
// Runs after the 3D tonemap like 1.0's pass ran after OutputPass. uCold and uWarm follow the keeper's warmth (film.gd).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float uTime = 0.0;
uniform float uGrain = 0.075;
uniform float uVignette = 0.38;
uniform float uWarm = 0.6;
uniform float uCold = 0.0;
uniform vec2 uRes = vec2(1280.0, 720.0);
// 2.0 grade by the hour (film.gd from NightSky): dusk warms the highlights and lilacs the shadows, night cools the shadows
// and deepens them a touch; a soft S-curve for all. uFrost: rime creeping in from the screen's edges in the cold.
uniform float uDusk = 0.0;
uniform float uNight = 0.0;
uniform float uFrost = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += vnoise(p) * a; p = p * 2.03 + 7.1; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = dot(c, c);
	vec2 off = c * r * 0.006;
	vec3 col = vec3(texture(screen_tex, uv + off).r, texture(screen_tex, uv).g, texture(screen_tex, uv - off).b);
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, col * vec3(1.06, 0.98, 0.88), uWarm * (1.0 - l) * 0.6);
	col += vec3(0.018, 0.012, 0.0) * uWarm;
	col = mix(col, col * vec3(0.86, 0.95, 1.12) + vec3(0.0, 0.01, 0.03), uCold);
	// the hour's grade
	col = mix(col, col * vec3(1.07, 0.98, 0.88), uDusk * smoothstep(0.25, 0.9, l));
	col = mix(col, col * vec3(1.0, 0.94, 1.06), uDusk * (1.0 - smoothstep(0.0, 0.4, l)) * 0.7);
	col = mix(col, col * vec3(0.9, 0.96, 1.1), uNight * (1.0 - smoothstep(0.05, 0.5, l)));
	col *= 1.0 - uNight * 0.06 * (1.0 - smoothstep(0.0, 0.25, l));
	vec3 sc = clamp(col, 0.0, 1.0);
	col = mix(col, sc * sc * (3.0 - 2.0 * sc), 0.12);
	// frost on the edges: feathery rime from the corners in, frosted glass blurs and whitens what is behind it. Matte, no sparkle.
	if (uFrost > 0.001) {
		vec2 a = c * vec2(uRes.x / uRes.y, 1.0);
		float fern = fbm(uv * vec2(uRes.x / uRes.y, 1.0) * 16.0) * 0.6 + fbm(uv * 60.0) * 0.4;
		// a thin feathered rim, thickest in the corners (16:9 corner ~1.02, side middles ~.89)
		float f = smoothstep(0.97 - uFrost * 0.2, 1.06 - uFrost * 0.16, length(a) + (fern - 0.5) * 0.22);
		if (f > 0.0) {
			vec2 px = 1.0 / uRes * 3.0;
			vec3 bl = (texture(screen_tex, uv + px).rgb + texture(screen_tex, uv - px).rgb + texture(screen_tex, uv + vec2(px.x, -px.y)).rgb + texture(screen_tex, uv + vec2(-px.x, px.y)).rgb) * 0.25;
			vec3 rime = mix(bl, vec3(0.72, 0.79, 0.88) * (0.55 + 0.35 * fern), 0.4);
			col = mix(col, rime, f * 0.6);
		}
	}
	col = max(col, vec3(0.018, 0.014, 0.016));
	col *= 1.0 - uVignette * smoothstep(0.12, 0.62, r * 1.6);
	float g = hash(floor(uv * uRes / 1.5) + fract(uTime * 7.31) * 91.7) - 0.5;
	col += g * uGrain * (1.15 - l * 0.6);
	COLOR = vec4(col, 1.0);
}
