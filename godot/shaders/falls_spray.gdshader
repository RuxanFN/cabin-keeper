shader_type spatial;
// Drops and mist off the falls (falls_spray.gd): soft round puffs that face you, lit like the water they come from, so they dim with the night.
// `streak` draws a drop out along the way it flies. They fade where they meet the rock or the water: no hard lines.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
#include "res://shaders/mist.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 tint : source_color = vec4(0.86, 0.93, 0.97, 1.0);
uniform float streak = 0.0;
uniform float soft_m = 0.3;   // metres it takes to fade in front of something
varying float life;

void vertex() {
	life = INSTANCE_CUSTOM.y;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 look = normalize(at - INV_VIEW_MATRIX[3].xyz);
	float a = 0.0;
	if (streak > 0.0) {
		vec3 fly = MODEL_MATRIX[1].xyz;   // (align Y to velocity)
		fly -= look * dot(fly, look);
		up = length(fly) > 0.05 * size ? normalize(fly) : up;
	} else {
		a = INSTANCE_CUSTOM.x + float(INSTANCE_ID) * 2.4;
	}
	vec3 side = normalize(cross(look, up));
	vec2 v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	VERTEX = at + (side * v.x + up * v.y * (1.0 + streak)) * size;
	NORMAL = vec3(0.0, 1.0, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float d = texture(depth_tex, SCREEN_UV).x;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float room = clamp((VERTEX.z - p.z / p.w) / soft_m, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	ALPHA = tint.a * COLOR.a * smoothstep(1.0, streak > 0.0 ? 0.3 : 0.0, r) * room * smoothstep(0.2, 1.5, -VERTEX.z);
	FOG = whited((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
}
