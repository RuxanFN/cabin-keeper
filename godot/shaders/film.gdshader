shader_type canvas_item;
// 1.0's filmPass (cabin-keeper.html "Film look"): chromatic fringe, amber split tone, cold tint, black lift, vignette, grain.
// Runs after the 3D tonemap like 1.0's pass ran after OutputPass. uCold and uWarm follow the keeper's warmth (film.gd).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float uTime = 0.0;
uniform float uGrain = 0.05;
uniform float uVignette = 0.38;
uniform float uWarm = 0.6;
uniform float uCold = 0.0;
uniform vec2 uRes = vec2(1280.0, 720.0);
// 2.0 grade by the hour (film.gd from NightSky): dusk warms the highlights and lilacs the shadows, night cools the shadows
// and deepens them a touch; a soft S-curve for all. Frost on the screen only while a blizzard freezes you (Kevin, 2026-12-29).
uniform float uFrost = 0.0;
uniform sampler2D ferns : filter_linear_mipmap, repeat_disable;   // the windows' crystals (frost.gdshader): slopes, thickness, how soon
uniform float uDusk = 0.0;
uniform float uNight = 0.0;
uniform int uLook = 0;   // photo mode's filter (PhotoMode.FILTERS)
uniform float uDay = 0.0;   // the day look (sky.gd day_k): hardly any grain, light corners, clean colour

float hash(vec2 p) {   // Hoskins' hash12: the one before it repeated every 26 rows, a woven grid over the dark at 1440p
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = dot(c, c);
	vec2 off = c * r * 0.006 * (1.0 - uDay);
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
	col = max(col, vec3(0.018, 0.014, 0.016));
	if (uLook > 0) {
		float g1 = dot(col, vec3(0.299, 0.587, 0.114));
		if (uLook == 1) col = mix(vec3(g1), col, 1.1) * vec3(1.12, 1.0, 0.8) + vec3(0.025, 0.012, 0.0);   // golden
		else if (uLook == 2) col = mix(vec3(g1), col, 0.72) * vec3(0.88, 1.0, 1.2) + vec3(0.0, 0.008, 0.025);   // frosty
		else if (uLook == 3) col = mix(vec3(g1), col, 0.72) * 0.8 + vec3(0.105, 0.085, 0.08);   // faded
		else if (uLook == 4) col = clamp((col - 0.5) * 1.1 + 0.5 + (col - g1) * 0.22, 0.0, 1.0);   // vivid
		else if (uLook == 5) col = pow(vec3(g1), vec3(0.92, 1.05, 1.32)) * vec3(1.02, 0.94, 0.82) + vec3(0.035, 0.022, 0.01);   // old photo
		else col = vec3(mix(g1, g1 * g1 * (3.0 - 2.0 * g1), 0.45) * 1.06);   // black and white
	}
	col *= 1.0 - uVignette * (1.0 - uDay * 0.7) * smoothstep(0.12, 0.62, r * 1.6);
	if (uFrost > 0.0) {   // in from the edges, crystal by crystal; the middle stays clear
		float edge = length(c * vec2(1.75, 2.0));
		float cover = clamp(uFrost * 1.0 - (1.05 - edge) * 1.6, 0.0, 0.85);
		vec4 ice = texture(ferns, uv);
		float from = 1.0 - cover * 1.05;
		float body = smoothstep(0.12, 0.4, ice.b) * smoothstep(from, from + 0.06, ice.a) * smoothstep(0.0, 0.08, cover);
		float lit = dot(ice.rg - 0.5, vec2(0.55, 0.84)) * 4.4;
		float dark = 0.35 + 0.65 * smoothstep(0.0, 0.4, l);   // no brighter than the night round you
		vec3 rime = mix(vec3(0.5, 0.62, 0.8), vec3(0.93, 0.97, 1.0), clamp(lit, 0.0, 1.0)) * mix(1.0, 0.45, clamp(-lit, 0.0, 1.0)) * dark;
		col = mix(col, rime, min(1.0, body * smoothstep(0.0, 0.5, cover) * (0.4 + 0.5 * abs(lit))));
	}
	float g = hash(floor(uv * uRes / 1.0) + fract(uTime * 7.31) * 91.7) - 0.5;
	col += g * uGrain * (1.0 - uDay * 0.8) * (1.15 - l * 0.6);
	COLOR = vec4(col, 1.0);
}
