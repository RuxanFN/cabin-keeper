shader_type spatial;
render_mode cull_disabled;
// Biscuit's coat, with eyelids that are part of it. `lids` holds her fur painted over each eye, and in its alpha how far the lids
// must close to cover that spot (.2 at the socket's edge, 1 where they meet, 0 away from the eyes). `lid` closes them.
// COLOR: the normal of the fur round the eye, so a shut lid is not lit as a ball; its alpha: how deep the eye lies under that fur.
// Baked by paint_lids in cabin-keeper/blender/build_cat_rigged.py; `lid` is set by CatRig.pose_lids.
uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D lids : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_metal : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float lid : hint_range(0.0, 1.0) = 0.0;
uniform mat3 head_turn = mat3(1.0);   // her head bone's turn: COLOR holds rest-pose normals
const float LID_FILL = .03;   // metres, as in build_cat_rigged.py
const vec3 LASH = vec3(.075, .028, .014);

void vertex() {   // a shut lid fills the hollow the eye lies in
	VERTEX += head_turn * (COLOR.rgb * 2.0 - 1.0) * (1.0 - COLOR.a) * LID_FILL * smoothstep(.5, 1.0, lid);
}

void fragment() {
	vec3 col = texture(coat, UV).rgb;
	vec3 nrm = texture(bumps, UV).rgb;
	vec4 rm = texture(rough_metal, UV);
	vec4 l = texture(lids, UV);
	float at = (l.a - .2) / .8;
	float aa = clamp(fwidth(at), .004, .04);
	float shows = step(.001, lid) * step(.02, l.a);
	float cover = shows * (1.0 - smoothstep(lid - aa, lid + aa, at));
	// the lid's soft shadow on the eye, and the lash line along its edge
	col *= 1.0 - .4 * shows * smoothstep(0.0, .25, lid) * smoothstep(lid + .16, lid, at);
	float line = smoothstep(lid - .05 - aa, lid - .05 + aa, at) * smoothstep(.05, .4, lid);
	col = mix(col, mix(l.rgb, LASH, line * .85), cover);
	ALBEDO = col;
	vec3 fur = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * (head_turn * (COLOR.rgb * 2.0 - 1.0)), 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, fur, cover));
	NORMAL_MAP = mix(nrm, vec3(.5, .5, 1.0), cover);
	ROUGHNESS = mix(rm.g, .85, cover);
	METALLIC = rm.b * (1.0 - cover);
}

// Lambert and a faint sheen, but never lit past 2.5: she sleeps half a metre from the hearth's light, which burnt her white
void light() {
	vec3 lit = ATTENUATION * LIGHT_COLOR / PI;
	float k = max(lit.r, max(lit.g, lit.b));
	lit *= k > 1.5 ? 2.5 / (k + 1.0) : 1.0;
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += lit * nl;
	float a = max(ROUGHNESS * ROUGHNESS, 0.01);
	float nh = clamp(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0, 1.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += lit * nl * 0.04 * SPECULAR_AMOUNT * a * a / (d * d) * 0.25;
}
