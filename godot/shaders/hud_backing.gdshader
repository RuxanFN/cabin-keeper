shader_type canvas_item;
// The soft dark pool behind a block of HUD (ui/pixel_hud.gd). It looks at a dozen points of the scene under itself and
// only comes up where that is bright (snow, a lamp), so over a dim room there is nothing. Stepped on the art-pixel grid.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 size = vec2(64.0);   // screen pixels
uniform float art = 2.0;          // screen pixels per art pixel

void fragment() {
	vec2 corner = SCREEN_UV - UV * size * SCREEN_PIXEL_SIZE;
	float bright = 0.0;
	for (int x = 0; x < 4; x++) {
		for (int y = 0; y < 3; y++) {
			vec2 at = vec2((float(x) + 0.5) / 4.0, (float(y) + 0.5) / 3.0);
			at = mix(vec2(0.15), vec2(0.85), at);
			bright += dot(textureLod(screen, corner + at * size * SCREEN_PIXEL_SIZE, 0.0).rgb, vec3(0.3, 0.6, 0.1));
		}
	}
	bright /= 12.0;
	vec2 q = (floor(UV * size / art) + 0.5) * art / size * 2.0 - 1.0;   // -1..1, an art pixel at a time
	float d = length(vec2(pow(abs(q.x), 2.2), pow(abs(q.y), 2.2)));
	float pool = floor((1.0 - smoothstep(0.05, 1.05, d)) * 20.0 + 0.5) / 20.0;
	COLOR = vec4(0.07, 0.045, 0.03, pool * 0.5 * smoothstep(0.34, 0.66, bright));
}
