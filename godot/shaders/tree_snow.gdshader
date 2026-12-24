shader_type spatial;
// The snow lying on a tree (TreeSnow, Pines.dress): the one snow's colour and light (snow_core.gdshaderinc), swaying with the
// needles so it never parts from its boughs.
#include "res://shaders/tree_sway.gdshaderinc"
#include "res://shaders/snow_core.gdshaderinc"

uniform float height = 5.0;   // the model's height, metres before scale (the same as the needles get)

void vertex() {
	VERTEX = tree_sway(VERTEX, MODEL_MATRIX, TIME, height);
}

void fragment() {
	ALBEDO = bough_snow(COLOR.b);
	ROUGHNESS = 1.0;
	EMISSION = snow_glow(ALBEDO, vec3(1000.0), normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
}

void light() {
	DIFFUSE_LIGHT += snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR);
}
