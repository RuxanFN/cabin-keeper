shader_type spatial;
#include "clay_detail.gdshaderinc"
// The inside of cut food (scripts/mesh_cut.gd): UV.x is 0 in the middle of the face and 1 at the skin, UV2 the way from the middle in metres.
uniform int kind = 0;   // as in CutBoard.FOOD: 0 carrot, 1 potato, 2 onion, 3 turnip, 4 mushroom, 5 fish, 6 corn
uniform vec3 flesh : source_color = vec3(1.0, 0.62, 0.31);
uniform vec3 heart : source_color = vec3(1.0, 0.85, 0.63);
uniform vec3 skin : source_color = vec3(0.72, 0.28, 0.10);
varying vec3 cp;

void vertex() {
	cp = VERTEX;
}

float line_(float v, float w) {   // 1 on the line where v is 0
	return 1.0 - smoothstep(w * 0.4, w, abs(v));
}

void fragment() {
	float r = UV.x, a = atan(UV2.y, UV2.x);
	float wob = sin(a * 3.0 + 1.0) * 0.03 + sin(a * 7.0) * 0.02;   // pressed by hand, nothing quite round
	vec3 col = flesh;
	float rim = 0.94;
	if (kind == 0) {          // the pale core with its star, a darker ring round it
		float core = 0.44 + sin(a * 7.0) * 0.045 + wob;
		col = mix(col, heart, 1.0 - smoothstep(core - 0.03, core + 0.03, r));
		col = mix(col, skin, 0.45 * line_(r - core - 0.03, 0.05));
		col = mix(col, flesh * 0.93, 0.6 * smoothstep(0.5, 1.0, sin(a * 22.0)) * step(core, r));
	} else if (kind == 1) {   // waxy, a faint ring under the peel
		col = mix(heart, flesh, smoothstep(0.1, 0.8, r));
		col = mix(col, flesh * 0.90, 0.7 * line_(r - 0.80 - wob, 0.05));
	} else if (kind == 2) {   // rings within rings
		float k = (r + wob * 0.5) * 5.2;
		col = mix(flesh, heart, 0.35 + 0.35 * sin(k * 6.2832));
		col = mix(col, vec3(0.62, 0.42, 0.66), 0.55 * line_(fract(k) - 0.5, 0.13) * step(0.12, r));
		rim = 0.955;
	} else if (kind == 3) {   // crisp and white, one thin ring, a touch of violet under the skin
		col = mix(heart, flesh, smoothstep(0.0, 0.7, r));
		col = mix(col, vec3(0.80, 0.70, 0.78), 0.55 * line_(r - 0.82 - wob, 0.035));
		col = mix(col, vec3(0.72, 0.45, 0.66), 0.5 * smoothstep(0.84, 0.95, r));
	} else if (kind == 4) {   // pale flesh, the gills in two dark combs under the cap, the stalk's own edge pale
		float h = cp.y, cap_ = smoothstep(0.040, 0.043, h);
		float gill = cap_ * (1.0 - smoothstep(0.047, 0.050, h)) * smoothstep(0.013, 0.016, abs(cp.z));
		col = mix(col, mix(vec3(0.46, 0.29, 0.17), vec3(0.68, 0.48, 0.30), step(0.0, sin(cp.z * 2600.0))), gill * 0.85);
		col = mix(col, heart, 0.5 * (1.0 - smoothstep(0.0, 0.5, r)));
		rim = mix(0.985, 0.93, cap_);
	} else if (kind == 5) {   // salmon pink, pale seams in chevrons either side of the backbone
		float v = abs(UV2.x) * 1.0 + abs(UV2.y) * 0.55;
		col = mix(col, heart, 0.75 * line_(fract(v * 135.0) - 0.5, 0.16) * smoothstep(0.12, 0.25, r));
		col = mix(col, vec3(0.80, 0.36, 0.30), 0.5 * line_(UV2.y, 0.0022) * smoothstep(0.2, 0.9, r));
		col = mix(col, vec3(0.98, 0.94, 0.86), 1.0 - smoothstep(0.0028, 0.0036, length(UV2)));
		col = mix(col, vec3(0.66, 0.30, 0.26), line_(length(UV2) - 0.0036, 0.0012) * 0.7);
	} else {                  // a pale cob, then a row of fat kernels standing round it
		float cob = 0.50 + wob;
		float row = abs(fract(a / 6.2832 * 14.0) - 0.5);
		vec3 kern = mix(flesh, heart, 0.45 * (1.0 - smoothstep(cob, cob + 0.25, r)));
		kern = mix(kern, skin, 0.75 * smoothstep(0.36, 0.47, row));
		col = mix(vec3(0.95, 0.90, 0.74), kern, smoothstep(cob - 0.02, cob + 0.03, r));
		col = mix(col, vec3(0.80, 0.70, 0.48), 0.6 * line_(r - 0.24, 0.05));
	}
	col = mix(col, skin, smoothstep(rim - 0.015, rim + 0.015, r));
	vec3 n = normalize(NORMAL);
	vec3 own = vec3(1.0, 0.0, 0.0);
	vec3 was = own;
	clay_detail(cp, own, col, length(VERTEX), 0.9);
	vec3 round_ = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, UV2.y, UV2.x, 0.0)).xyz;   // softly rounded over toward the skin
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * (own - was), 0.0)).xyz + normalize(round_ + vec3(1e-6)) * 0.5 * smoothstep(0.90, 1.0, r));
	ALBEDO = col;
	ROUGHNESS = 0.46;   // freshly cut: a little wet
	SPECULAR = 0.45;
}
