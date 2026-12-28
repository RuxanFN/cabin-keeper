shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// What a car body mirrors besides the sky (car_shine.gd, seen by its probe alone): snow below, a dark ragged treeline round
// the horizon. The sky shows through above it. The dark line between two pale halves is what makes chrome read as chrome.
uniform vec3 snow = vec3(0.7);
uniform vec3 snow_near = vec3(0.4);   // under the car, in its shade
uniform vec3 trees = vec3(0.05);
varying vec3 dir;

float hash1(float x) { x = fract(x * 0.1031); x *= x + 33.33; return fract(x * (x + x)); }
float noise1(float x) { float i = floor(x), f = fract(x); return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 d = normalize(dir);
	float a = atan(d.x, d.z) / TAU + 0.5;
	float top = 0.07 + 0.09 * noise1(a * 12.0) + 0.05 * noise1(a * 60.0);
	if (d.y > top) discard;
	vec3 c = mix(snow, snow_near, smoothstep(0.1, 0.9, -d.y));
	ALBEDO = mix(c, trees, smoothstep(-0.05, 0.0, d.y));
}
