shader_type spatial;
// The flame's light on the lantern's own brass and enamel, added over its clay (Hands.glow_lantern). No lamp stands inside it: that one
// would be a hand away and burn the metal white (Hands.LAMP_LAYER).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform float level = 1.0;
uniform float phase = 0.0;
uniform sampler2D paint : source_color, filter_linear_mipmap;   // the clay under it
uniform vec3 foot = vec3(0.0, 0.074, 0.0);   // the wick's top, in the model
uniform float size = 1.0;
varying vec3 at;
varying vec3 out_;

void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}

void fragment() {
	vec3 way = (foot + vec3(0.0, 0.024 * size, 0.0) - at) / size;
	float d = length(way);
	float lit = max(dot(normalize(out_), way / d) + 0.12, 0.0) / (1.0 + pow(d / 0.030, 2.2));
	ALBEDO = (texture(paint, UV).rgb + 0.02) * vec3(3.2, 1.75, 0.80) * lit * level * (0.94 + 0.06 * sin((TIME + phase) * 7.3)) * 0.95;
}
