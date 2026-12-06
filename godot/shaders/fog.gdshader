shader_type spatial;
// 1.0's scene.fog (THREE.FogExp2): 1 - exp(-(density * view depth)^2) towards the horizon colour, in linear light before the
// tonemap. Godot's own fog is plain exponential, so NightSky draws this on a full-screen quad first in the transparent pass:
// it fogs the opaque scene and leaves the sky clear like 1.0's dome (fog:false). ck_fog (project.godot): rgb linear, a density.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;   // x density scale, y most fog (world.gd / mountain_road.gd thin it on the drive; 1, 1 in the inn)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float k = ck_fog.a * ck_fog_drive.x * (-v.z / v.w);
	ALBEDO = ck_fog.rgb;
	ALPHA = d > 0.0 ? min(1.0 - exp(-k * k), ck_fog_drive.y) : 0.0;   // reverse z: the sky is at 0
}
