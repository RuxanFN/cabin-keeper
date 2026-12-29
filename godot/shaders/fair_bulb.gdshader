shader_type spatial;
// The carnival's and the balloon field's bulbs (fair_kit.py's FairBulb: colour per bulb, its turn in the chase in alpha). A bulb never
// gets smaller than a pixel or so, so the wheel still shows from the far side of the valley; its haze is clay_vista.gdshader's.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
uniform float level = 1.0;     // by the hour (fair.gd)
uniform float chase = 0.35;    // how far a bulb dims as the wave goes by
uniform float speed = 0.35;    // waves a second: slow, nothing flashes
uniform float grow = 0.0020;   // m a bulb gains for every metre away

void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * min(max(d - 25.0, 0.0) * grow, 0.45);
}

void fragment() {
	float wave = 0.5 + 0.5 * cos(TAU * (COLOR.a - TIME * speed));
	// never below 0: at the edge of a far-off flame the blend between its colours runs past the darkest one, pow() of that is NaN, and the bloom
	// made a white flash of that one pixel, over the whole balloon (Kevin, 2026-12-28)
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.7)) * level * (1.0 - chase * wave);
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float haze = ck_fog.a * ck_fog_drive.x * 0.10 * length(VERTEX);
	FOG = misted(vec4(fogc, min(1.0 - exp(-haze * haze), 0.6)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y);
}
