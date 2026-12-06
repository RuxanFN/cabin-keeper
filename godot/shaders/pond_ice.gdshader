shader_type spatial;
render_mode cull_disabled;
// The pond ice (1.0 iceMaterial): wind-streaked powder snow in soft patches, clear black ice between them (glossy, so the
// lantern and the moon glint in it), fine white cracks, frost toward the shore, grey wet slush round the fishing hole. The
// hole itself is cut in the shader (discard), so one flat mesh does for the whole sheet.

uniform vec4 uPond = vec4(-0.3, -9.6, 3.8, 2.45);
uniform vec3 uHole = vec3(-1.05, -8.85, 1.0);
uniform vec3 base_col : source_color = vec3(0.553, 0.706, 0.796);
varying vec3 vW;

float iH(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float iN(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(iH(i), iH(i + vec2(1.0, 0.0)), f.x), mix(iH(i + vec2(0.0, 1.0)), iH(i + vec2(1.0, 1.0)), f.x), f.y);
}
float iF(vec2 p) { return iN(p) * 0.55 + iN(p * 2.1 + 3.7) * 0.3 + iN(p * 4.7 - 1.3) * 0.15; }

void vertex() {
	vW = VERTEX;   // the pond's own space = the cabin's coordinates
}
void fragment() {
	vec2 w = vW.xz;
	vec2 hv = w - uHole.xy;
	float ha = atan(hv.y, hv.x);
	if (length(hv) < uHole.z * (1.0 + sin(ha * 5.0) * 0.06)) {
		discard;
	}
	float e = length((w - uPond.xy) / uPond.zw);
	float dh = length(hv) / uHole.z;
	float powder = smoothstep(0.56, 0.74, iF(vec2(w.x * 0.5, w.y * 1.8) + 2.0)) * (0.55 + 0.45 * smoothstep(0.3, 0.9, e));
	powder *= smoothstep(1.25, 1.9, dh);
	float frost = smoothstep(0.84, 1.0, e + (iN(w * 3.0) - 0.5) * 0.1);
	float clear = (1.0 - powder) * (1.0 - frost) * smoothstep(0.15, 0.55, iF(w * 0.9 + 9.0));
	float crk = 1.0 - smoothstep(0.0, 0.035, abs(iF(w * 1.3 + 5.0) - 0.5));
	crk *= (1.0 - powder) * smoothstep(0.55, 0.8, iN(w * 0.7 + 1.0));
	float slush = smoothstep(1.45, 1.05, dh);
	vec3 ice = base_col;
	ice = mix(ice, vec3(0.09, 0.19, 0.26), clear * 0.85);
	ice = mix(ice, vec3(0.78, 0.87, 0.93), frost * 0.8);
	ice = mix(ice, vec3(0.9, 0.94, 0.98), crk * 0.55);
	ice = mix(ice, vec3(0.6, 0.66, 0.72), slush * 0.7);
	ice = mix(ice, vec3(0.9, 0.93, 0.97), powder * 0.85);
	ALBEDO = ice;
	ROUGHNESS = mix(mix(0.12, 0.05, clear), 0.95, max(max(powder, frost * 0.7), slush * 0.5));
	METALLIC = 0.2 * (1.0 - max(powder, frost * 0.6));
	EMISSION = vec3(0.00605, 0.0212, 0.0423) * 0.35;   // 1.0 emissive 0x12283A (linear) at .35
}
