shader_type spatial;
// Kevin's Tripo pine and the ones modelled beside it (pines_tripo.glb, Pines.look): their paint as it is, with pine.gdshader's wrap light, cold night glow
// and wind sway, and only a slight light/dark difference from tree to tree.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_far : source_color, filter_linear_mipmap_anisotropic;   // the far pine's paint: its UVs start at 4 (Pines._with_far)
uniform float height = 5.0;
#include "res://shaders/tree_sway.gdshaderinc"
#include "res://shaders/snow_core.gdshaderinc"

varying float v_tone;
varying vec3 v_pos;
varying float v_snow;   // how much of this pixel is snow, for light()
varying float v_bark;   // and how much is bark

void vertex() {
	v_tone = 0.9 + h1(MODEL_MATRIX[3].xz) * 0.18;
	v_pos = VERTEX;
	VERTEX = tree_sway(VERTEX, MODEL_MATRIX, TIME, height);
	// the boughs bob in the gusts, most at their tips, each side of the tree on its own beat
	float r = max(length(v_pos.xz) - 0.25, 0.0);   // not the trunk: it came off the log the axe cuts (trunk_cut.gd) in a strong wind
	float beat = TIME * 1.7 + h1(MODEL_MATRIX[3].xz) * 40.0 + v_pos.y * 1.3;
	VERTEX.y += (sin(beat + v_pos.x * 1.6) + sin(beat * 1.37 + v_pos.z * 1.9)) * 0.014 * min(length(ck_wind.xz), 6.0) * r * smoothstep(0.1, 0.2, v_pos.y / height);
}

void fragment() {
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 c = UV.x > 2.0 ? textureGrad(tex_far, UV - vec2(4.0, 0.0), ux, uy).rgb : textureGrad(tex, UV, ux, uy).rgb;
	float lying = smoothstep(0.28, 0.42, min(c.r, min(c.g, c.b)));
	float shade = c.b / 0.82;
	v_bark = smoothstep(0.004, 0.02, c.r - c.g * 1.15) * (1.0 - lying);   // the trunk between foot and crown is trunk_cut.gdshader's: lit any other way here, it shows a seam
	c += vec3(0.010, 0.024, 0.017) * (1.0 - lying) * (1.0 - v_bark);   // his darkest needles are so near black that no light shows on them
	v_snow = lying;
	ALBEDO = mix(c * v_tone, bough_snow(shade), lying);   // his painted snow was pinker than the ground's
	ROUGHNESS = 0.92;
	SPECULAR = 0.2 * (1.0 - lying);
	EMISSION = mix(ALBEDO * vec3(0.04, 0.06, 0.1), snow_glow(ALBEDO, vec3(1000.0), normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y), lying);
}

void light() {
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	DIFFUSE_LIGHT += mix(wrap * ATTENUATION * LIGHT_COLOR / PI, snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR), v_snow);
	if (LIGHT_IS_DIRECTIONAL) {   // the sun (or the moon) through the needles: the side turned away from it was a black hole by day
		float through = (0.30 + 0.55 * pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 4.0)) * (1.0 - v_bark);
		DIFFUSE_LIGHT += through * (0.4 + 0.6 * ATTENUATION) * LIGHT_COLOR / PI * mix(vec3(0.75, 1.0, 0.9), vec3(0.6, 0.76, 1.0), v_snow);
	}
}
