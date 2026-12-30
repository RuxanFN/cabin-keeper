shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
#include "res://shaders/mist.gdshaderinc"
// Smoke, steam and powder snow (fx.gd `vapor`): each particle is a round lump of storybook cloud, not a flat sprite.
// Its edge is cut by rolling billow noise that eats inward as it ages, its bumps are lit by the scene's own lights (moon, lamps,
// fire, tail lights), and it fades out where it meets a wall, the ground or your eye.

uniform vec4 tint : source_color = vec4(0.9, 0.92, 0.97, 0.6);
uniform float lumps : hint_range(0.0, 1.0) = 1.0;   // 1 chunky smoke, 0 smooth
uniform float erode = 0.9;        // how much of the lump the noise has eaten by the end
uniform vec3 fill : source_color = vec3(0.2, 0.24, 0.33);   // sky light soaked up all round, so it never turns into a black blot
uniform vec3 warm : source_color = vec3(1.0, 0.6, 0.25);
uniform float warmth = 0.0;       // the fire's glow on its underside as it leaves
uniform float soft = 0.35;        // m over which it melts into what it touches
uniform float near = 0.7;         // m from the eye by which it is gone
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D bumps : repeat_enable, filter_linear_mipmap, hint_normal;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying flat float v_age;
varying flat vec2 v_seed;
varying flat vec2 v_turn;

void vertex() {
	v_age = INSTANCE_CUSTOM.y;
	v_seed = fract(vec2(INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.z * 7.37));   // anim_offset, random per particle: INSTANCE_ID changes when they are depth sorted
	v_turn = vec2(cos(INSTANCE_CUSTOM.x), sin(INSTANCE_CUSTOM.x));
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r2 = dot(q, q);
	vec2 t = vec2(q.x * v_turn.x + q.y * v_turn.y, q.y * v_turn.x - q.x * v_turn.y);   // the noise turns, the light on it doesn't
	vec2 u1 = t * 0.17 + v_seed + vec2(0.03, -0.05) * v_age;
	vec2 u2 = t * 0.40 + v_seed.yx + vec2(-0.06, 0.04) * v_age;
	float n = texture(noise, u1).r * 0.65 + texture(noise, u2).r * 0.35;
	float d = 1.0 - r2 * 1.3 + (n - 0.5) * mix(0.7, 2.1, lumps) - v_age * v_age * erode;
	float a = smoothstep(0.0, mix(1.1, 0.3, lumps), d) * smoothstep(1.0, 0.72, r2);
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	a *= smoothstep(0.0, soft, VERTEX.z - behind.z / behind.w) * smoothstep(near * 0.25, near, -VERTEX.z);
	ALPHA = a * tint.a * COLOR.a;
	FOG = whited((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
	vec2 b = (texture(bumps, u1).xy * 2.0 - 1.0) + (texture(bumps, u2).xy * 2.0 - 1.0) * 0.5;
	b = vec2(b.x * v_turn.x - b.y * v_turn.y, b.y * v_turn.x + b.x * v_turn.y);
	vec3 nrm = normalize(vec3(q * 0.9 + b * vec2(1.0, -1.0) * lumps * 0.9, sqrt(max(0.0, 1.0 - r2)) + 0.25));
	NORMAL = nrm;
	ALBEDO = tint.rgb * COLOR.rgb * mix(1.0, 0.72 + 0.42 * n, lumps);   // the folds between lumps are a touch darker
	ROUGHNESS = 1.0;
	EMISSION = tint.rgb * COLOR.rgb * fill * (0.55 + 0.45 * nrm.y + 0.5 * (n - 0.5)) + warm * warmth * exp(-v_age * 13.0) * clamp(0.55 - nrm.y * 0.6, 0.0, 1.0);
}

void light() {   // light sinks into a cloud and comes out soft all round, most of all when the light stands behind it
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 6.0) * 1.5;
	DIFFUSE_LIGHT += (wrap * wrap * 2.4 + through) * ATTENUATION * LIGHT_COLOR / PI;
}
