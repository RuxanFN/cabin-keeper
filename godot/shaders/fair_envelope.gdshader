shader_type spatial;
// The hot air balloons' cloth (balloon_field.gd): clay_vista.gdshader's look, and lit from inside while the burner is on, strongest
// round the mouth. By day the sun comes through the cloth and the snow lights it from below, and the seams between its gores lie in shade.
// Its shadow is Fair.cast()'s: this draws with the see-through things, which cast none.
render_mode cull_disabled, depth_draw_always;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float day = 0.0;
instance uniform float burn = 0.0;
varying float up;
varying vec3 at;   // on the envelope, in metres
const float GORES = 16.0;   // build_balloons.py G

void vertex() {
	up = clamp(VERTEX.y / 13.4, 0.0, 1.0);
	at = VERTEX;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	NORMAL = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
	float g = abs(fract(atan(-at.z, at.x) * GORES / TAU) - 0.5) * 2.0;   // 0 on the swell of a gore, 1 in the seam
	float seam = smoothstep(0.55, 1.0, g) * smoothstep(0.03, 0.2, up) * (1.0 - smoothstep(0.93, 1.0, up));
	float ao = (1.0 - 0.42 * seam) * mix(0.62, 1.0, smoothstep(0.0, 0.22, up));
	ALBEDO = col * ao;
	BACKLIGHT = col * 0.38 * ao;   // the sun through the cloth
	float under = max(-(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	EMISSION = col * ao * ((vec3(0.05) + vec3(0.30, 0.34, 0.42) * under) * day + vec3(1.0, 0.72, 0.42) * burn * mix(1.5, 0.35, smoothstep(0.0, 0.9, up)));
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float haze = ck_fog.a * ck_fog_drive.x * 0.12 * length(VERTEX);
	FOG = misted(vec4(fogc, min(1.0 - exp(-haze * haze), 0.65)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y);
}
