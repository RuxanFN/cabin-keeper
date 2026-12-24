shader_type canvas_item;
// The loading screen's valley (loading_train.gd): the picture, and the live train wherever the picture's alpha lets it show.
uniform sampler2D picture : filter_linear_mipmap;
uniform sampler2D train : filter_linear;   // see-through viewport: its colour is already times its alpha
uniform vec2 span = vec2(1.0);             // how much of the picture the window shows

const float LIFT = 1.3;   // the night's own light is dim for a picture

void fragment() {
	vec4 p = texture(picture, 0.5 + (UV - 0.5) * span);
	vec4 t = texture(train, UV) * p.a;
	COLOR.rgb = (p.rgb * (1.0 - t.a) + t.rgb) * LIFT;   // COLOR.a stays: the screen fades it
}
