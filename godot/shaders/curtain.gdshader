shader_type spatial;
render_mode cull_disabled;
// The inn curtains: Curtain/CurtainD's flat wool, plus a draught sway. No rim light: it took every lamp near at full strength, so they shone in the dark. `draught` (-1..1, from CurtainStir) swings the cloth into the
// room; the hem moves most and the rod end not at all, with a slow ripple along the width so it hangs in folds, not as a board.
uniform vec4 base_color : source_color = vec4(.39, .056, .028, 1.0);
uniform sampler2D tone : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;   // the clay's creases and lumps (clay_cabin.glb)
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int pat = 0;           // 8 = plaid (DecorData.PATS), the one pattern curtains are sold in
uniform float amt = 0.0;
uniform vec4 sec : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float draught = 0.0;
instance uniform float tied = 0.0;   // 1 = drawn back: gathered to its tie, toward the rod's end (Decor)
uniform float flutter = 0.0;   // how much the cloth ripples (the pulse's size)

varying vec2 cloth;

void vertex() {
	cloth = VERTEX.xy;   // before the draught: the checks move with the cloth
	float h = clamp(-VERTEX.y / 1.22, 0.0, 1.0);
	float w = h * h;
	float g = (VERTEX.y + .74) / .26;
	VERTEX.x *= 1.0 - .46 * tied * exp(-g * g);   // never pow(): of a number below 0 it is NaN, and the cloth under the tie was gone
	VERTEX.z += (draught * .16 + sin(VERTEX.x * 5.0 + TIME * 3.1) * .035 * flutter) * w;
	VERTEX.x += sin(TIME * 2.3 + VERTEX.y * 2.0) * .012 * flutter * w;
}

void fragment() {
	vec3 col = base_color.rgb;
	if (pat == 8) {
		vec2 b = step(0.5, fract(cloth / 0.11));
		float k = b.x * b.y;
		col = mix(col, sec.rgb, (k + ((b.x + b.y) * 0.5 - k) * 0.45) * amt);
	}
	ALBEDO = col * texture(tone, UV).rgb;
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = .95;
	SPECULAR = .2;
}
