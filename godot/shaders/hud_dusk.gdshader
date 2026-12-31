shader_type canvas_item;
render_mode unshaded;
// A breath of dusk along the top or the bottom of the picture, so the HUD's words stand clear of a bright sky or snow. Nothing over a dim room.

uniform bool foot = false;
uniform vec3 tint : source_color = vec3(0.13, 0.085, 0.17);

uniform float day = 0.0;   // 0..1, hud.gd. Never read off the picture: every tree and snowy peak that crossed the dots it looked at made the top of the screen flicker dark

void fragment() {
	float d = foot ? UV.y : 1.0 - UV.y;
	COLOR *= vec4(tint, pow(d, 1.7) * mix(0.08, 0.34, day));
}
