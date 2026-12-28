shader_type spatial;
// The hot air balloons' cloth (balloon_field.gd): clay_vista.gdshader's look, and lit from inside while the burner is on, strongest
// round the mouth. Its colours show a little by day too, or from below it is all shade against a bright sky.
render_mode cull_disabled, depth_draw_always;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float day = 0.0;
instance uniform float burn = 0.0;
varying float up;

void vertex() {
	up = clamp(VERTEX.y / 13.4, 0.0, 1.0);
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	NORMAL = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	EMISSION = col * (0.22 * day + vec3(1.0, 0.72, 0.42) * burn * mix(1.5, 0.35, smoothstep(0.0, 0.9, up)));
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float haze = ck_fog.a * ck_fog_drive.x * 0.12 * length(VERTEX);
	FOG = misted(vec4(fogc, min(1.0 - exp(-haze * haze), 0.65)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y);
}
