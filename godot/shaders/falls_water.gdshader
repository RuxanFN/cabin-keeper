shader_type spatial;
// Maplewood Falls' own water and all of it that runs outside the town (mountain_road.gd: maplewood_falls.glb, village_cliffs.glb), and the town's own
// falls and their pool (town.gd): the classic water (run_water.gdshaderinc), drawn after the night fog with a light haze of its own, as vista.gdshader does.
// The falls (kind 2, clay_rock.py waterfall) are moving water, not a picture of it: the mesh itself bulges and falls, tears into strands toward the foot
// and goes white where it does. falls_spray.gd adds the drops, the mist and the roar where they land.
render_mode cull_disabled, depth_draw_always, shadows_disabled;

#include "res://shaders/run_water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
global uniform vec4 ck_alpen;   // xyz: where the sun is (sky.gd)
#include "res://shaders/mirror.gdshaderinc"
#include "low_sun.gdshaderinc"
#include "mist.gdshaderinc"
uniform vec4 deep : source_color = vec4(0.08, 0.16, 0.21, 1.0);      // town_water.gdshader's
uniform vec4 shallow : source_color = vec4(0.32, 0.46, 0.52, 1.0);
uniform int kind = 0;               // 0 still, 1 a river, 2 falls
uniform float grain = 1.0;          // falls: how big their water is (1: the village's)
uniform float speed = 1.1;          // a river's metres a second
uniform vec4 land = vec4(0.0);      // a pool the falls land in: x, z where, the half width of their foot, how far the water is churned
uniform vec2 land_way = vec2(1.0, 0.0);   // which way the foot runs
uniform vec3 win = vec3(0.0);       // a pool's simulated waves (falls_spray.gd): corner x, z, metres across; 0: none, it draws its own
uniform sampler2D sim : filter_linear, repeat_disable, hint_default_black;   // lake_sim.glsl's texel
uniform float tick = 1.0;
uniform float massif_h = 0.0;        // the height of the mountain it runs down, as vista.gdshader's; 0: down in the valley
uniform float haze_k = 0.08;
uniform float haze_max = 0.3;
varying vec3 wp;
varying vec2 at;     // falls: across in metres, and the seconds this water has been falling
varying float steep; // falls: 0 lying in its bed, 1 falling
varying float v_spec;   // SPECULAR, for light()
varying float clump; // how thick the water is just here, -0.5..0.5

vec2 fall_at(vec2 p) { return vec2(p.x / (0.62 * grain), (p.y - TIME) * 5.0 / sqrt(grain)); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 2) {
		at = vec2(UV.x * 6.0, rw_time(rw_down(UV) * 6.0));
		clump = wq_noise(fall_at(at)).x + 0.5 * wq_noise(fall_at(at) * vec2(0.45, 0.5) + 7.7).x;
		steep = smoothstep(0.08, 0.55, 1.0 - abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y));
		float lip = steep * (1.0 - smoothstep(0.12, 0.45, UV2.x));   // it goes over an uneven sill, not a ruler's edge
		VERTEX.y += lip * grain * 1.1 * (wq_noise(vec2(at.x / (1.5 * grain), 4.3)).x + 0.4 * wq_noise(vec2(at.x / (0.5 * grain), 9.1)).x);
		VERTEX += NORMAL * clump * grain * mix(0.03, 0.42, smoothstep(0.0, 0.5, UV2.x));
	}
}

void fragment() {
	vec3 col;
	float alpha = 1.0;
	float wk = wq_wind_k();
	ROUGHNESS = 0.05 + 0.05 * wk;
	SPECULAR = 0.6;
	if (kind == 2) {
		float drop = UV2.x;
		float edge = 1.0 - UV2.y;
		vec2 q = fall_at(at);
		vec3 a = wq_noise(q);
		vec3 b = wq_noise(q * vec2(2.7, 3.1) + 3.1);
		vec3 c = wq_noise(q * vec2(6.1, 7.3) + 9.2);
		float fine = 1.0 - smoothstep(0.25, 0.7, length(fwidth(q)) * 3.0);
		float body = a.x + 0.55 * b.x + 0.3 * c.x * fine;
		vec2 g = a.yz * 0.32 + b.yz * 0.30 + c.yz * 0.16 * fine;
		// it lies like the river at the lip, then stands up: ripples across it catch the sky and the lamps
		NORMAL_MAP = normalize(vec3(-g.x * 1.5, g.y * 0.8, 1.0)) * 0.5 + 0.5;
		col = mix(deep.rgb, shallow.rgb, clamp(0.35 + body * 0.9, 0.0, 1.0));
		float air = max(0.85 * steep, smoothstep(0.0, 0.4, drop));   // it takes in air as it goes over, not only further down
		col = mix(col, vec3(0.080, 0.136, 0.184) * (1.0 + 0.75 * body), 0.94 * air);   // the river's own teal (Kevin, 2027-01-01: the falls were "super white" over dark water), lighter by the air in it. Not `deep`: that is black up here
		float white = smoothstep(0.34, -0.10, 0.52 - 0.10 * steep - drop * 0.30 - body * 0.62 - (1.0 - edge) * 0.20 * drop);
		col = mix(col, vec3(0.52, 0.66, 0.71), white * mix(0.10, mix(0.34, 0.72, smoothstep(0.55, 1.0, drop)), air));   // foam in streaks, white only where it lands
		ROUGHNESS = mix(0.16, 0.45, white);   // wide enough for the sun to streak down it
		SPECULAR = mix(0.6, 0.35, white);
		BACKLIGHT = vec3(0.07, 0.11, 0.15) * smoothstep(0.0, 0.3, drop);   // light comes through it from behind
		col *= 1.0 + 0.12 * smoothstep(0.0, 0.3, drop);
		// torn at the edges, more the further it falls
		float tear = edge * 3.4 + body * 1.3 - 0.25 - 0.35 * steep - smoothstep(0.03, 0.8, drop) * 0.75;
		alpha = smoothstep(0.0, max(fwidth(tear), 0.05), tear);   // solid, only its rim soft: see-through layers of it would show in the wrong order
		if (alpha < 0.03) {   // clear air has no shine on it
			discard;
		}
	} else {
		vec3 r = wq_ripples(wp.xz, TIME, 0.6, length(fwidth(wp.xz)));
		vec2 g = r.yz * (0.08 + 0.14 * wk);
		float tone = r.x + 0.5;
		float matte = 0.0;   // foam mirrors nothing
		if (kind == 1) {
			vec3 w = rw_river(vec2(UV.x, rw_down(UV)), TIME * speed / 6.0, TIME);
			tone = w.x;
			NORMAL_MAP = normalize(vec3(-(vec2(w.y, -w.z) + g), 1.0)) * 0.5 + 0.5;
			col = mix(deep.rgb, shallow.rgb, tone * 0.35);
			g += vec2(w.y, -w.z);
		} else {
			float white = 0.0;
			if (win.z > 0.0) {   // real waves
				vec2 uv = (wp.xz - win.xy) / win.z;
				vec2 px = 1.0 / vec2(textureSize(sim, 0));
				vec4 s = textureLod(sim, uv, 0.0);
				vec2 a = textureLod(sim, uv - vec2(px.x, 0.0), 0.0).rg, b = textureLod(sim, uv + vec2(px.x, 0.0), 0.0).rg;
				vec2 c = textureLod(sim, uv - vec2(0.0, px.y), 0.0).rg, d = textureLod(sim, uv + vec2(0.0, px.y), 0.0).rg;
				g += vec2(mix(b.g, b.r, tick) - mix(a.g, a.r, tick), mix(d.g, d.r, tick) - mix(c.g, c.r, tick)) / (2.0 * win.z * px.x);
				vec3 l = wq_noise(wp.xz * 6.0 + vec2(0.0, TIME * 0.7));
				white = smoothstep(0.12, 0.75, s.b + l.x * 0.35 * smoothstep(0.02, 0.3, s.b));
				tone += mix(s.g, s.r, tick) * 4.0;
			} else if (land.w > 0.0) {   // the falls come down here: it boils under them, and rings run out from it over the pool
				vec2 o = wp.xz - land.xy;
				vec2 n = vec2(-land_way.y, land_way.x);
				vec2 e = vec2(max(abs(dot(o, land_way)) - land.z, 0.0), dot(o, n));
				float d = length(e);
				vec2 away = (land_way * sign(dot(o, land_way)) * e.x + n * e.y) / max(d, 0.001);
				float near = exp(-d * 2.2 / land.w);
				vec3 k = wq_noise(o * 2.2 / grain + away * -TIME * 0.9);
				vec3 l = wq_noise(o * 5.0 / grain - away * TIME * 2.0 + 5.0);
				float ring = sin((d / grain - TIME * 1.5) * 5.2 + k.x * 2.5);
				g += away * ring * 0.09 * exp(-d / land.w) + (k.yz * 0.30 + l.yz * 0.22) * near;
				white = smoothstep(0.42, 0.72, near + k.x * 0.55 + l.x * 0.35) + 0.10 * smoothstep(0.75, 1.0, ring + l.x * 0.8) * exp(-d * 1.3 / land.w) * (1.0 - near);
			}
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.0, -g.y)), 0.0)).xyz);
			col = mix(mix(deep.rgb, shallow.rgb, tone * 0.35), vec3(0.82, 0.90, 0.94), clamp(white, 0.0, 0.92));
			ROUGHNESS = mix(ROUGHNESS, 0.5, clamp(white, 0.0, 1.0));
			matte = clamp(white, 0.0, 1.0);
		}
		EMISSION = mirror_at(wp, normalize(CAMERA_POSITION_WORLD - wp), normalize(vec3(-g.x, 1.0, -g.y))) * (1.0 - matte);
	}
	ALBEDO = col;
	v_spec = SPECULAR;
	ALPHA = alpha;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	float feet = massif_h > 0.0 ? 0.3 * (1.0 - smoothstep(26.0, 60.0, wp.y)) : 0.0;   // the haze at its mountain's feet (vista.gdshader, mountain_road.gd foot_lo, foot_hi)
	FOG = misted(vec4(fogc, max(min(1.0 - exp(-k * k), haze_max), feet)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD);
}

// Lit as the rock it runs down (vista.gdshader light()): no shadow reaches this far, so in full evening sun its white went tan on a blue mountain.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float l = max(nl, 0.0);
	float shade = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		shade *= massif_h > 0.0 ? ridge_shadow(wp.y / massif_h) : mix(1.0, 0.2, low_sun());
	}
	vec3 k = vec3(l);
	if (kind == 2 && LIGHT_IS_DIRECTIONAL) {   // white water scatters light through itself: a soft terminator, cool on the shady side
		float day = smoothstep(0.1, 0.4, ck_alpen.y);
		float ramp = smoothstep(mix(-0.12, 0.1, day), mix(0.42, 0.85, day), nl);
		k = mix(0.22, 1.25, ramp) * mix(mix(vec3(0.62, 0.76, 1.16), vec3(0.68, 0.84, 1.14), day), vec3(1.0), ramp);
	}
	vec3 sun = LIGHT_COLOR;
	if (kind == 2) {   // lit (Kevin, 2027-01-02: "they have no lighting"): the sun or a lamp behind the water shines through it, teal
		float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0) + 0.25 * max(-nl, 0.0);
		k += vec3(0.60, 0.86, 1.0) * through * 0.9;
	}
	if (kind == 2 && LIGHT_IS_DIRECTIONAL) {   // white water takes half its light from the sky: never tan under a red sun, nor black where the sun has gone
		vec3 sky = vec3(dot(sun, vec3(0.3, 0.59, 0.11))) * vec3(0.84, 0.90, 1.08) * 0.55;   // dimmer than the sun: at dusk the falls stood white over a dark river
		sun = mix(sun, sky, 0.5 * low_sun());
		DIFFUSE_LIGHT += sky * ATTENUATION * 0.3 * (1.0 - shade / max(ATTENUATION, 1e-4)) / PI;
	}
	DIFFUSE_LIGHT += sun * shade * (k + BACKLIGHT * (1.0 - l)) / PI;
	// Godot's own highlight (GGX), which a light() of our own replaces
	vec3 h = normalize(VIEW + LIGHT);
	float nv = max(dot(NORMAL, VIEW), 1e-4);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS;
	float d = a / max(1.0 - nh * nh + nh * nh * a * a, 1e-7);
	float f0 = 0.16 * v_spec * v_spec;
	float f = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(LIGHT, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * shade * SPECULAR_AMOUNT * (kind == 2 ? 2.2 : 1.0) * l * d * d / PI * f * 0.5 / max(mix(2.0 * l * nv, l + nv, a), 1e-4);
}
