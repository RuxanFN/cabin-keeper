shader_type spatial;
// Laid over the food and the cutting board (scripts/cut_board.gd): the dashed scores where a cut belongs, gold and whole once the knife is right
// over one, and the knife's own shadow, a dark line where its edge will land. x runs along the board, in the mesh's own space.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform float marks[5];      // where a cut belongs; 9 for none
uniform int lit = -1;        // the one the knife is over
uniform float knife = 9.0;   // where its edge is
uniform float middle = 0.03; // the height of the food's axis, which the dashes go round
uniform float shown = 1.0;
varying vec3 q;

void vertex() {
	q = VERTEX;
}

void fragment() {
	vec4 col = vec4(0.0);
	float soft = fwidth(q.x);
	for (int i = 0; i < 5; i++) {
		float d = abs(q.x - marks[i]), w = i == lit ? 0.0017 : 0.0011;
		float a = 1.0 - smoothstep(w, w + soft, d);
		float edge = (1.0 - smoothstep(w + 0.0006, w + 0.0006 + soft, d)) * 0.45;
		float dash = i == lit ? 1.0 : smoothstep(0.30, 0.36, abs(fract(atan(q.y - middle, q.z) * 3.2) - 0.5) + 0.12);
		vec3 c = i == lit ? vec3(1.0, 0.62, 0.12) : vec3(1.0, 0.95, 0.82);
		col = mix(col, vec4(0.16, 0.07, 0.05, 1.0), edge * dash * (1.0 - col.a));
		col = mix(col, vec4(c, 1.0), a * dash);
		if (i == lit) {   // a glow to both sides, which the blade does not hide
			float g = (1.0 - smoothstep(0.0, 0.0075, d)) * 0.75;
			col = vec4(mix(c, col.rgb, col.a), max(col.a, g));
		}
	}
	float k = abs(q.x - knife);
	float shade = max(0.62 * (1.0 - smoothstep(0.0008, 0.0008 + soft + 0.0006, k)), 0.34 * (1.0 - smoothstep(0.0, 0.0055, k)));
	col.rgb = mix(col.rgb, vec3(0.10, 0.04, 0.05), shade * (1.0 - 0.6 * col.a));
	col.a = max(col.a, shade);
	ALBEDO = col.rgb;
	EMISSION = lit >= 0 ? vec3(0.35, 0.17, 0.0) * step(0.9, col.r) * (1.0 - step(0.5, col.b)) : vec3(0.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
	ALPHA = col.a * shown;
}
