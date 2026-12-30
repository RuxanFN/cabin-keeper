shader_type canvas_item;
render_mode unshaded;
// A breath of dusk along the top or the bottom of the picture, so the HUD's words stand clear of a bright sky or snow. Nothing over a dim room.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform bool foot = false;
uniform vec3 tint : source_color = vec3(0.13, 0.085, 0.17);

varying flat float dusk_a;

// the same for every pixel, so read at the corners: 8 screen reads a pixel over half the screen
void vertex() {
	float bright = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 at = vec2((float(i) + 0.5) / 8.0, foot ? 0.9 : 0.1);
		bright += dot(textureLod(screen, at, 0.0).rgb, vec3(0.3, 0.6, 0.1));
	}
	dusk_a = mix(0.08, 0.36, smoothstep(0.22, 0.6, bright / 8.0));
}

void fragment() {
	float d = foot ? UV.y : 1.0 - UV.y;
	COLOR *= vec4(tint, pow(d, 1.7) * dusk_a);
}
