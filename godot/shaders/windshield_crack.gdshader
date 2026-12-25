shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// The break in the keeper's windshield, a second skin over car_glass.gdshader, on only while it is broken (CarParts.crack).
// `crack_map` is drawn by tools/bake_windshield.py: R the crack line, G crushed glass and the broken faces behind the
// line, BA their tilt. The faces bend what is behind them and glint as the light finds them; the lines are white, frosted.

uniform sampler2D crack_map : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform sampler2D snow_map : filter_linear, repeat_disable;   // the pane's snow: from outside it lies over the break
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec4 k = texture(crack_map, UV);
	vec2 tilt = (k.ba * 2.0 - 1.0) * smoothstep(0.02, 0.12, k.g);
	float line = smoothstep(0.08, 0.75, k.r);
	float face = k.g * (1.0 - line);
	float seen = max(line * 0.92, smoothstep(0.03, 0.3, k.g) * 0.85);
	if (FRONT_FACING) seen *= 1.0 - smoothstep(0.2, 0.7, texture(snow_map, UV).r);
	vec3 behind = texture(screen, SCREEN_UV + tilt * vec2(0.02, -0.02)).rgb;
	// a broken face sends the light off elsewhere: some go dark against the snow, some pick up the sky
	float turned = 0.5 + 0.5 * dot(tilt, vec2(0.75, 0.65));
	ALBEDO = vec3(0.86, 0.92, 0.94) * max(line, face * 0.4 * turned);
	if (!FRONT_FACING) ALBEDO *= 0.5;   // against the snow outside a crack reads grey, against the trees pale
	EMISSION = behind * (1.0 - line * 0.7) * mix(1.0, mix(0.28, 1.15, turned), smoothstep(0.03, 0.4, k.g));
	NORMAL_MAP = vec3(tilt * 0.45 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	BACKLIGHT = vec3(0.55, 0.6, 0.62) * max(line, face);   // the light outside carries through to the seat
	ROUGHNESS = mix(0.12, 0.45, line);
	SPECULAR = 0.7;
	ALPHA = seen;
}
