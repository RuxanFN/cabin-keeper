class_name PerfTune
extends Node
## Cuts what the shadow pass has to draw: the sun's shadow map renders every caster in view once per cascade, and the inn has
## about 5,000 meshes (jars, pebbles, reeds, books). Anything smaller than SMALL metres in every direction stops casting a
## shadow; nobody sees the shadow of a jar from the yard. Runs once, a moment after the scene has dressed itself.

const SMALL := 0.3
const FAR := 45.0
var cut := 0


func _ready() -> void:
	await get_tree().create_timer(1.5).timeout
	apply(get_parent())


func apply(root: Node) -> int:
	cut = 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:   # shadow-only (the keeper's head): turning it off would show it
			continue
		var s := m.mesh.get_aabb().size * m.global_basis.get_scale().abs()
		if maxf(s.x, maxf(s.y, s.z)) < SMALL:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cut += 1
	for l in root.find_children("*", "Light3D", true, false):   # lamps past FAR m fade out: the clustered pass stops shading them
		if l is DirectionalLight3D or (l as Light3D).distance_fade_enabled:
			continue
		l.distance_fade_enabled = true
		l.distance_fade_begin = FAR
		l.distance_fade_shadow = FAR   # never before the light: the hearth's wall-box shadow must hold as long as it shines
		l.distance_fade_length = 10.0
	return cut
