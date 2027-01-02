// The wrench (car_fix.gd): polished steel anywhere. A flat face only mirrors one patch of sky, which made it blue, so the light and dark bands a shop's
// lamps lay on chrome are drawn in: they slide along it as it turns.
shader_type spatial;

uniform float cut = -1000.0;   // nothing past here along z: it is inside a hand
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (at.z < cut) {
		discard;
	}
	vec3 r = reflect(-VIEW, NORMAL);
	float band = 0.5 + 0.5 * sin(r.y * 4.0 + r.x * 3.0 + at.z * 62.0 + at.x * 45.0);
	float glint = smoothstep(0.90, 1.0, band);
	ALBEDO = mix(vec3(0.11, 0.12, 0.13), vec3(0.84, 0.85, 0.86), smoothstep(0.12, 0.70, band)) + glint * 0.45;
	METALLIC = 0.5;
	SPECULAR = 0.9;
	ROUGHNESS = 0.16;
}
