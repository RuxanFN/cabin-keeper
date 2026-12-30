shader_type canvas_item;
// Frosted glass for a page the scene shows through (ui/upgrade_board.gd): the picture behind, softly blurred, under a warm dark tint,
// so words stay easy to read over a busy rug or bright snow. Needs a BackBufferCopy of the whole screen before it.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(0.149, 0.094, 0.118, 0.8);
uniform float reach = 60.0;   // screen pixels the blur spreads
uniform float lod = 4.0;
uniform vec2 size = vec2(274.0, 332.0);   // art pixels
uniform float corner = 9.0;               // round corners, art pixels, stepped as ShopRow.inset does

void fragment() {
	vec2 at = floor(UV * size);
	vec2 far = min(at, size - 1.0 - at);   // whole pixels from the nearest sides
	float up = corner - far.y - 0.5;
	bool cut = far.y < corner && far.x < corner - floor(sqrt(corner * corner - up * up) + 0.5);
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int i = 0; i < 24; i++) {   // a sunflower of soft samples
		float r = sqrt((float(i) + 0.5) / 24.0);
		float a = float(i) * 2.39996;
		float w = 1.0 - 0.7 * r * r;
		sum += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * r * reach * SCREEN_PIXEL_SIZE, lod).rgb * w;
		all += w;
	}
	COLOR = vec4(mix(sum / all, tint.rgb, tint.a), cut ? 0.0 : 1.0);
}
