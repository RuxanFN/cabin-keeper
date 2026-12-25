shader_type spatial;
// Biscuit's whiskers: each bends by its own spring (CatRig.whisk), more towards the tip. UV: which whisker, how far along it (build_cat_rigged.py).

uniform vec3 color : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 bend[6];   // where each tip has gone from its rest, in her head's space, metres

void vertex() {
	vec3 b = bend[int(UV.x * 6.0)];
	float k = UV.y * UV.y;
	VERTEX += b * k;
	VERTEX.z -= sign(VERTEX.z) * dot(b.xy, b.xy) * 3.0 * k;   // bent, it reaches less far out
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.45;
}
