shader_type spatial;
// The snow (TreeSnow) and the bark (Bark, BirchBark) of the trees (Pines.dress): their own colours, the vertex colour
// (build_trees.py) times the material's, lit like the imported materials were, and swaying with the needles.
#include "res://shaders/tree_sway.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform float height = 5.0;   // the model's height, metres before scale (the same as the needles get)
uniform float roughness = 0.9;

void vertex() {
	VERTEX = tree_sway(VERTEX, MODEL_MATRIX, TIME, height);
}

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = roughness;
}
