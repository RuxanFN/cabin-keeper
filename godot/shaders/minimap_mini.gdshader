shader_type spatial;
render_mode unshaded, cull_disabled;
#include "minimap_land.gdshaderinc"
// A miniature on the car's 3D minimap (minimap_world.gd, build_minimap.py): one of the tourist map's inks a patch, lit flat by a sun that never
// moves, its dark side the same ink gone violet, as the map's are painted.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap;   // the real building's own faces
uniform vec3 sun = vec3(0.50, 0.76, -0.42);
const vec3 DUSK = vec3(0.50, 0.42, 0.88);
uniform vec3 hour : source_color = vec3(1.0);   // the hour (MinimapWorld.light)
uniform float lit = 0.0;   // 1 with the lamps on
const vec3 LAMP = vec3(1.0, 0.645, 0.095);   // the windows' ink (#FFD257): lit panes by night, cold glass by day
const vec3 GLASS = vec3(0.27, 0.42, 0.62);
varying vec3 own;

// Over 0 for the truck: it is drawn in front of any tree or roof that stands before it.
uniform float front = 0.0;

void vertex() {
	own = mat3(MODEL_MATRIX) * NORMAL;
	vec3 foot = MODEL_MATRIX[3].xyz;   // it goes down whole with the ground it stands on
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p.y += fold(foot.y, foot.xz) - foot.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, front);
}

void fragment() {
	vec3 n = texture(relief, UV).rgb * 2.0 - 1.0;
	n = length(n) < 0.4 ? normalize(own) : normalize(mat3(MODEL_MATRIX) * vec3(n.x, n.z, -n.y));   // baked with z up
	vec3 c = texture(ink, UV, -0.7).rgb;
	float pane = 1.0 - smoothstep(0.10, 0.22, distance(c, LAMP));
	vec3 lay = mix(c, GLASS, pane * (1.0 - lit)) * mix(DUSK, vec3(1.0), smoothstep(0.10, 0.26, dot(n, sun))) * hour;
	ALBEDO = mix(lay, LAMP, pane * lit);
}
