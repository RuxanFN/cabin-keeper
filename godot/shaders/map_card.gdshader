shader_type canvas_item;
// The tourist map at the wheel (tourist_map.gd _show_card): the picture, its shut shops dimmed.
#include "res://shaders/map_shut.gdshaderinc"

void fragment() {
	COLOR.rgb = dim_shut(COLOR.rgb, UV);
}
