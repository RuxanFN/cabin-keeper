shader_type spatial;
// The fishing village's clay (fishing_village.gd): the baked colour and normal map lit like any other clay, but drawn after the night
// fog's quad and hazed on its own, like vista.gdshader, so the village still shows from the lookout.
render_mode cull_back, depth_draw_always;
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
#include "mist.gdshaderinc"
#include "clay_detail.gdshaderinc"
#include "clay_snow.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float rough = 0.8;
uniform float shine = 0.0;   // a shop's painted sign (blender/clay_signs.py): how much light of its own. It has no normal map and no snow, and its edges have no tangents: used, they gave a broken pixel the glow spread
uniform float haze_k = 0.18;
uniform float haze_max = 0.7;
uniform float haze_from = 0.0;   // m from the eye that stay clear
uniform vec3 lamp_color : source_color = vec3(1.0, 0.74, 0.36);
uniform float lamplight = 0.0;   // the bridge's string lights on its stone, baked in UV2.x (build_viaduct.py lit); 0 for everything else
uniform float turned = 0.0;   // the least light on a face turned from the sun or moon, thrown back by the snow all round, as vista.gdshader's rock has: without it the highway's stone, always in its own shade, was black
uniform float stone = 0.0;   // 1: the town buildings' stone laid on from the three sides, in the world's metres (the railway bridge and the highway, whose blocks are one flat colour each)
uniform float palette = 18.0;   // how many colours their palette has: build_viaduct.py PAL, and build_highway.py's 6 more
uniform sampler2D stone_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // the town's, on the highway's carriageway
const float STONE_TILE = 1.0 / 2.6;
const vec3 STONE_MEAN = vec3(0.267, 0.253, 0.23);   // the texture's own average: divided out, so a block keeps its colour
const vec3 ASPHALT_MEAN = vec3(0.184, 0.189, 0.205);
varying vec3 cp;   // the model's own space, in metres
varying vec3 cn;
varying vec3 w_at;
varying float v_snow;   // how much of this pixel is snow, for light()

void vertex() {
	cp = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cn = NORMAL;
	w_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (cp.y < LOW) {
		float dy = clay_dent(albedo_tex, UV, w_at);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, dy, 0.0);
		w_at.y += dy;
	}
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	float k = shine > 0.0 ? 0.0 : clay_snow(col);
	vec3 n = normalize(cn);
	vec3 was = n;
	clay_detail(cp, n, col, length(VERTEX), 1.0 - k);
	if (stone > 0.0) {
		float pick = floor(UV.x * palette);
		vec3 q = w_at * STONE_TILE;
		vec3 qx = dFdx(q), qy = dFdy(q);
		q += pick * vec3(0.37, 0.61, 0.83);   // each of the palette's colours its own cut of the stone: neighbours never run on into each other
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 c = textureGrad(stone_tex, q.zy, qx.zy, qy.zy).rgb * w.x + textureGrad(stone_tex, q.xz, qx.xz, qy.xz).rgb * w.y + textureGrad(stone_tex, q.xy, qx.xy, qy.xy).rgb * w.z;
		vec2 a = textureGrad(stone_n, q.zy, qx.zy, qy.zy).xy - 0.5, b = textureGrad(stone_n, q.xz, qx.xz, qy.xz).xy - 0.5, d = textureGrad(stone_n, q.xy, qx.xy, qy.xy).xy - 0.5;
		float on = stone * (1.0 - k) * step(pick, 10.5);   // the first 11 are stone, then snow, ice, iron and wood
		col *= mix(vec3(1.0), pow(c / STONE_MEAN, vec3(1.5)), on);
		n = normalize(n + (vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(d, 0.0) * w.z) * 2.5 * on);
		if (pick > 21.5) {   // the guardrail's logs (build_highway.py fence): the grain runs along the rails, colour 22, and up the posts, 23
			vec2 side = normalize(vec2(-n.z, n.x) + vec2(1e-4, 0.0));
			float lng = dot(w_at.xz, side);
			vec2 g = pick < 22.5 ? vec2(lng * 1.1, w_at.y * 34.0) : vec2(w_at.y * 1.4, lng * 34.0);
			float fine = 1.0 - smoothstep(0.1, 0.5, 34.0 * max(length(dFdx(w_at)), length(dFdy(w_at))));
			float grain = s_noise(g) * 0.6 + s_noise(g * vec2(2.3, 2.7) + 9.0) * 0.4;
			col *= mix(1.0, 0.62 + 0.72 * grain, fine * (1.0 - k)) * (0.86 + 0.28 * s_noise(g * vec2(0.5, 0.06) + 31.0));
		}
		if (pick > 17.5 && pick < 19.5) col *= mix(vec3(1.0), textureGrad(asphalt_tex, w_at.xz * 0.25, qx.xz * 0.65, qy.xz * 0.65).rgb / ASPHALT_MEAN, 1.0 - k);
	}
	vec3 t = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	vec3 add = normalize(MODEL_NORMAL_MATRIX * n) - normalize(MODEL_NORMAL_MATRIX * was);
	vec3 mapped = shine > 0.0 ? NORMAL : normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
	NORMAL = normalize(mapped + (VIEW_MATRIX * vec4(add, 0.0)).xyz);
	float r = rough;
	v_snow = k;
	if (k > 0.0) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 glow;
		clay_to_snow(k, w_at, cp.y < LOW, CAMERA_POSITION_WORLD, col, wn, r, glow);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		EMISSION = glow;
	}
	EMISSION += col * lamp_color * (UV2.x * lamplight) + col * shine;
	ALBEDO = col;
	ROUGHNESS = r;
	SPECULAR = 0.35;
	ALPHA = 1.0;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float haze = ck_fog.a * ck_fog_drive.x * haze_k * max(length(VERTEX) - haze_from, 0.0);
	FOG = vec4(fogc, min(1.0 - exp(-haze * haze), haze_max));
	if (haze_k > 0.0) FOG = misted(FOG, w_at, length(VERTEX), CAMERA_POSITION_WORLD);   // 0: the highway, clear in every weather (Kevin) but a blizzard's whiteout
	else FOG = whited(w_at, length(VERTEX), CAMERA_POSITION_WORLD);
}

void light() {
	vec3 d, f;
	float dg;
	clay_light(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, 0.0196, d, dg, f);
	d = max(d * ATTENUATION, LIGHT_IS_DIRECTIONAL ? vec3(0.76, 0.88, 1.12) * turned / PI : vec3(0.0));   // cool in the shade, like the rock
	DIFFUSE_LIGHT += mix(d * LIGHT_COLOR, snow_light(dot(NORMAL, LIGHT), ATTENUATION, LIGHT_COLOR), v_snow);
	SPECULAR_LIGHT += dg * f * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR * (1.0 - v_snow);
}
