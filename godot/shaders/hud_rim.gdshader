shader_type canvas_item;
render_mode unshaded;
// Over a CanvasGroup holding the HUD (ui/pixel_hud.gd `rimmed`): one art pixel of dark edge round every letter and picture, fainter at the
// corners and heavier below, and a soft shade beyond it. It follows whatever is drawn, so words need no outline of their own.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float art = 2.0;   // screen pixels per art pixel
uniform vec3 edge : source_color = vec3(0.169, 0.102, 0.125);
uniform float shade = 0.72;

float at(vec2 uv, vec2 d) {
	return textureLod(screen, uv + d, 0.0).a;
}

void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE * art;
	vec4 c = textureLod(screen, SCREEN_UV, 0.0);
	float lod = log2(art * 5.0);
	float soft = textureLod(screen, SCREEN_UV, lod).a * 0.28;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		soft += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * p * 5.0, lod).a * 0.12;
	}
	if (soft == 0.0 && c.a == 0.0) discard;   // nothing within reach: most of the screen, and the nine reads below are saved
	float near = max(max(at(SCREEN_UV, vec2(p.x, 0.0)), at(SCREEN_UV, vec2(-p.x, 0.0))), max(at(SCREEN_UV, vec2(0.0, p.y)), at(SCREEN_UV, vec2(0.0, -p.y))));
	float far = max(max(max(at(SCREEN_UV, p), at(SCREEN_UV, -p)), max(at(SCREEN_UV, vec2(p.x, -p.y)), at(SCREEN_UV, vec2(-p.x, p.y)))), at(SCREEN_UV, vec2(0.0, -2.0 * p.y)));
	float under = max(max(near * 0.86, far * 0.46), min(soft * 1.25, 1.0) * shade);
	float a = c.a + (1.0 - c.a) * under;
	COLOR *= vec4((c.rgb + edge * under * (1.0 - c.a)) / max(a, 0.0001), a);
}
