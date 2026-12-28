shader_type spatial;
// Maplewood Falls' own water and all of it that runs outside the town (mountain_road.gd: maplewood_falls.glb, village_cliffs.glb), and the town's own
// falls and their pool (town.gd): the classic water (run_water.gdshaderinc), drawn after the night fog with a light haze of its own, as vista.gdshader does.
// The falls (kind 2, clay_rock.py waterfall) are moving water, not a picture of it: the mesh itself bulges and falls, tears into strands toward the foot
// and goes white where it does. falls_spray.gd adds the drops, the mist and the roar where they land.
render_mode cull_disabled, depth_draw_always, shadows_disabled;

#include "res://shaders/run_water.gdshaderinc"
global uniform vec4 ck_fog;
global uniform vec2 ck_fog_drive;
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
uniform float haze_k = 0.08;
uniform float haze_max = 0.3;
varying vec3 wp;
varying vec2 at;     // falls: across in metres, and the seconds this water has been falling
varying float clump; // how thick the water is just here, -0.5..0.5

vec2 fall_at(vec2 p) { return vec2(p.x / (0.62 * grain), (p.y - TIME) * 5.0 / sqrt(grain)); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 2) {
		at = vec2(UV.x * 6.0, rw_time(rw_down(UV) * 6.0));
		clump = wq_noise(fall_at(at)).x + 0.5 * wq_noise(fall_at(at) * vec2(0.45, 0.5) + 7.7).x;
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
		NORMAL_MAP = normalize(vec3(-g.x, g.y * 0.55, 1.35)) * 0.5 + 0.5;
		col = mix(deep.rgb, shallow.rgb, clamp(0.35 + body * 0.9, 0.0, 1.0));
		col = mix(col, shallow.rgb * 1.25, 0.62 * smoothstep(0.02, 0.45, drop));   // the air in it: falling water has no dark holes
		float white = smoothstep(0.34, -0.10, 0.42 - drop * 0.42 - body * 0.55 - (1.0 - edge) * 0.20 * drop);
		col = mix(col, vec3(0.80, 0.88, 0.93), white * mix(0.12, 0.88, smoothstep(0.0, 0.4, drop)));
		ROUGHNESS = mix(0.07, 0.42, white);
		SPECULAR = mix(0.6, 0.35, white);
		BACKLIGHT = vec3(0.07, 0.11, 0.15) * smoothstep(0.0, 0.3, drop);   // light comes through it from behind
		col *= 1.0 + 0.12 * smoothstep(0.0, 0.3, drop);
		// torn at the edges, more the further it falls
		float tear = edge * 3.4 + body * 1.3 - 0.25 - smoothstep(0.03, 0.8, drop) * 0.75;
		alpha = smoothstep(0.0, max(fwidth(tear), 0.05), tear);   // solid, only its rim soft: see-through layers of it would show in the wrong order
		if (alpha < 0.03) {   // clear air has no shine on it
			discard;
		}
	} else {
		vec3 r = wq_ripples(wp.xz, TIME, 0.6, length(fwidth(wp.xz)));
		vec2 g = r.yz * (0.08 + 0.14 * wk);
		float tone = r.x + 0.5;
		if (kind == 1) {
			vec3 w = rw_river(vec2(UV.x, rw_down(UV)), TIME * speed / 6.0, TIME);
			tone = w.x;
			NORMAL_MAP = normalize(vec3(-(vec2(w.y, -w.z) + g), 1.0)) * 0.5 + 0.5;
			col = mix(deep.rgb, shallow.rgb, tone * 0.35);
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
		}
	}
	ALBEDO = col;
	ALPHA = alpha;
	vec3 fogc = mix(ck_fog.rgb, vec3(dot(ck_fog.rgb, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 0.96, 1.1), 0.35);
	float k = ck_fog.a * ck_fog_drive.x * haze_k * length(VERTEX);
	FOG = misted(vec4(fogc, min(1.0 - exp(-k * k), haze_max)), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, length(VERTEX), CAMERA_POSITION_WORLD.y);
}
