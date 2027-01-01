// The shops that are shut, dimmed on the tourist map (TouristMap.show_shut): `shops_tex` says which of the map's pixels are which shop
// (bake_tourist_map.py SHOPS, 10 per step), `shut` has 1 for each that is closed. Used by the paper map and the one at the wheel.
uniform sampler2D shops_tex : filter_nearest, hint_default_black;
uniform float shut[16];

vec3 dim_shut(vec3 c, vec2 uv) {
	int i = int(round(textureLod(shops_tex, uv, 0.0).r * 25.5));
	if (i == 0 || i > 16) return c;
	vec3 grey = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.15) * vec3(0.44, 0.47, 0.62);
	return mix(c, grey, shut[i - 1]);
}
