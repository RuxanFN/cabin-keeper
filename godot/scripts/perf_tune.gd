class_name PerfTune
extends Node
## Cuts what the shadow pass has to draw: the sun's shadow map renders every caster in view once per cascade, and the inn has
## about 5,000 meshes (jars, pebbles, reeds, books). Anything smaller than SMALL metres in every direction stops casting a
## shadow; nobody sees the shadow of a jar from the yard. Runs once, a moment after the scene has dressed itself.

const SMALL := 0.3
const FAR := 90.0           ## m: a lamp starts to fade here and is out at twice that. 45 to 55 m was a switch as you drove up
const AFAR := 420.0         ## m: past the lookout tower and its binoculars (386 m), short of the town (437 m)
const SEEN_AFAR := 6.0      ## m: what is bigger is drawn from there all the same
const ROOM := AABB(Vector3(-3.95, -0.2, -2.95), Vector3(7.9, 4.5, 5.9))   ## inside the cabin's log walls (x +-4.1, z +-3.1), the inn's space
const FAR_LAYER := 1 << 14   ## the apron: one box round the whole map, so every lamp's shadow map drew all of it
var cut := 0
var batching := true   ## false on the title, and once it has run
var batched: StaticBatch
var _applied := false
var _t0 := 0


func _ready() -> void:
	await get_tree().create_timer(1.5).timeout
	await apply(get_parent())
	_applied = true
	if not LoadingScreen.covering:
		await batch(4000)


## Merge the inn's still pieces (StaticBatch), `budget` us a frame. The loading screen runs it once the inn is shown, behind
## its picture; a direct launch runs it from _ready.
func batch(budget: int) -> void:
	var inn := get_parent().get_node_or_null("Inn") as Node3D
	if inn == null or not batching or "--no-batch" in OS.get_cmdline_user_args():
		return
	batching = false
	while not _applied:   # merged pieces keep their parts' shadow setting
		await get_tree().process_frame
	batched = StaticBatch.new()
	add_child(batched)
	await batched.start(inn, budget)
	await _not_from_town(inn)


## From Maplewood Falls' Main Street, 580 m off behind the hills, the inn was still drawn down to its beds and jars: 1,400 draw calls.
func _not_from_town(inn: Node3D) -> void:
	_t0 = Time.get_ticks_usec()
	for n in inn.find_children("*", "MeshInstance3D", true, false):   # not the MultiMeshes: the falling snow goes where the camera goes
		await _breathe()
		if not is_instance_valid(n) or not n.is_inside_tree() or n.visibility_range_end > 0.0 or n.top_level or n.extra_cull_margin > 0.0:
			continue
		var s: Vector3 = n.get_aabb().size * n.global_basis.get_scale().abs()
		if maxf(s.x, maxf(s.y, s.z)) < SEEN_AFAR:
			n.visibility_range_end = AFAR


## Wait a frame once this one has spent 4 ms: all 5,000 meshes at once was a 100 ms frame.
func _breathe() -> void:
	if Time.get_ticks_usec() - _t0 > 4000:
		await get_tree().process_frame
		_t0 = Time.get_ticks_usec()


func apply(root: Node) -> void:
	cut = 0
	_t0 = Time.get_ticks_usec()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		await _breathe()
		if not is_instance_valid(mi) or not mi.is_inside_tree():
			continue
		var m := mi as MeshInstance3D
		if m.mesh == null or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:   # shadow-only (the keeper's head): turning it off would show it
			continue
		var s := m.mesh.get_aabb().size * m.global_basis.get_scale().abs()
		if maxf(s.x, maxf(s.y, s.z)) < SMALL:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cut += 1
	var inn := root.get_node_or_null("Inn") as Node3D
	if inn:   # inside the log walls the moon (through a window) and the porch light (through the door) do not draw these: only
		var to_inn := inn.global_transform.affine_inverse()   # the hearth does, and only what stands clear of the floor (fire.gd)
		for mi in inn.find_children("*", "MeshInstance3D", true, false):
			await _breathe()
			if not is_instance_valid(mi) or not mi.is_inside_tree():
				continue
			var m := mi as MeshInstance3D
			if m.mesh == null or m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				continue
			var box := to_inn * m.global_transform * m.get_aabb()
			if ROOM.encloses(box):
				if box.size.y > 0.15 and box.position.y < 1.2 and m.layers == 1:   # not the rug, nor what hangs on the walls
					Fire.put_on(m, Fire.FURNITURE_LAYER)
				else:
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cut += 1
	fade_lamps(root, FAR)


## Lamps past `from` m fade out over as much again: the clustered pass stops shading them.
static func fade_lamps(root: Node, from: float) -> void:
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			continue
		l.shadow_caster_mask &= ~FAR_LAYER
		if l.distance_fade_enabled:
			continue
		l.distance_fade_enabled = true
		l.distance_fade_begin = from
		l.distance_fade_shadow = from   # never before the light: the hearth's wall-box shadow must hold as long as it shines
		l.distance_fade_length = from
