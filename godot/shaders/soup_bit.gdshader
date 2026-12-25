shader_type spatial;
#include "clay_detail.gdshaderinc"
// A piece floating in the soup (scripts/soup_pot.gd): painted clay, wet, stained by the broth and shining where it stands out of it.
uniform vec4 tint : source_color = vec4(0.79, 0.47, 0.18, 1.0);

varying vec3 cp;
varying vec3 cn;

void vertex() {
	cp = VERTEX;
	cn = NORMAL;
}

void fragment() {
	vec3 col = COLOR.rgb, n = normalize(cn), was = n;
	clay_detail(cp, n, col, length(VERTEX), 1.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * (n - was), 0.0)).xyz);
	ALBEDO = mix(col, col * tint.rgb * 1.5, 0.28);
	ROUGHNESS = 0.42;
	SPECULAR = 0.5;
	EMISSION = ALBEDO * 0.10;
}
