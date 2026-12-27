shader_type canvas_item;
// The film pass, after 1.0's (cabin-keeper.html "Film look"): amber split tone, cold tint, a faint vignette, and just enough grain to keep the
// night sky from banding. Relit 2026-12-27: the colour fringe, the heavy grain and the dark corners lay over every picture like a dirty lens.
// Runs after the 3D tonemap like 1.0's pass ran after OutputPass. uCold and uWarm follow the keeper's warmth (film.gd).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float uTime = 0.0;
uniform float uGrain = 0.008;
uniform float uVignette = 0.14;
uniform float uWarm = 0.6;
uniform float uCold = 0.0;
uniform vec2 uRes = vec2(1280.0, 720.0);
// 2.0 grade by the hour (film.gd from NightSky): dusk warms the highlights and lilacs the shadows, night cools the shadows
// and deepens them a touch; a soft S-curve for all. No frost on the screen (Kevin, 2026-12-11).
uniform float uDusk = 0.0;
uniform float uNight = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = dot(c, c);
	vec3 col = texture(screen_tex, uv).rgb;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, col * vec3(1.06, 0.98, 0.88), uWarm * (1.0 - l) * 0.3);
	col = mix(col, col * vec3(0.92, 0.97, 1.06), uCold);
	// the hour's grade
	col = mix(col, col * vec3(1.07, 0.98, 0.88), uDusk * smoothstep(0.25, 0.9, l));
	col = mix(col, col * vec3(1.0, 0.94, 1.06), uDusk * (1.0 - smoothstep(0.0, 0.4, l)) * 0.7);
	col = mix(col, col * vec3(0.9, 0.96, 1.1), uNight * (1.0 - smoothstep(0.05, 0.5, l)));
	col *= 1.0 - uVignette * smoothstep(0.12, 0.62, r * 1.6);
	float g = hash(floor(uv * uRes / 1.0) + fract(uTime * 7.31) * 91.7) - 0.5;
	col += g * uGrain * (1.15 - l * 0.6);
	COLOR = vec4(col, 1.0);
}
