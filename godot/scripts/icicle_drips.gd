class_name IcicleDrips
extends Node3D
## Slow drips off the icicles near warm spots (the chimney, the lit windows): a bead of meltwater forms at the tip, swells,
## lets go and falls, and where it lands the snow or boards darken a touch for a while. The tips are found in the cabin shell's
## "Ice" surface (the icicles are baked into it); the bead is `Drip_bead` from window_snow.glb (build_window_snow.py).
## Matte and wet, never a glint. Add under the Inn node (`OutsideProps` does).

const BEAD := preload("res://assets/models/window_snow.glb")
const MAX := 8               ## drippers at once
const WARM := 3.3            ## m: a tip this close (on the ground plan) to a window's rod or the chimney drips
const FORM := 6.0            ## s the bead takes to swell
const WET_FADE := 25.0       ## s a landing stays dark

var drippers: Array = []     ## {tip, floor_y, t, state, bead, wet, wet_t}
var landed := 0              ## drops that have hit the ground so far (the check)
var _bead_mesh: Mesh
var _wet_mesh: Mesh
var _wet_mat: StandardMaterial3D
var _bead_mat: StandardMaterial3D


func _ready() -> void:
	name = "IcicleDrips"
	add_to_group("icicle_drips")
	var lib := BEAD.instantiate()
	_bead_mesh = (lib.find_child("Drip_bead", true, false) as MeshInstance3D).mesh
	lib.free()
	_bead_mat = StandardMaterial3D.new()   # clear, cool water: no specular pinpoint (a smooth wide sheen would read as glitter)
	_bead_mat.albedo_color = Color(0.82, 0.9, 0.98, 0.78)
	_bead_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bead_mat.roughness = 0.5
	_bead_mat.metallic_specular = 0.2
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 0.002
	cyl.radial_segments = 14
	cyl.rings = 1
	_wet_mesh = cyl
	_wet_mat = StandardMaterial3D.new()
	_wet_mat.albedo_color = Color(0.2, 0.24, 0.32, 0.0)
	_wet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wet_mat.roughness = 0.9
	_wet_mat.metallic_specular = 0.0
	call_deferred("_find")


## The icicles have grown (Winter): find the tips again.
func again() -> void:
	for d in drippers:
		d.bead.queue_free()
		d.wet.queue_free()
	drippers.clear()
	_find()


## The icicle whose tip was here has been knocked off (Icicles).
func lose(tip: Vector3) -> void:
	for d in drippers.filter(func(q): return q.tip.distance_to(tip) < 0.12):
		d.bead.queue_free()
		d.wet.queue_free()
		drippers.erase(d)


## Every icicle tip of the shell near a warm spot: the lowest "Ice" vertex of each 8 cm cell that holds an icicle (longer than 10 cm).
func _find() -> void:
	var inn := get_parent().get_parent() as Node3D if get_parent() else null
	if inn == null or inn.find_child("Cabin_shell", true, false) == null:
		return
	var warm: Array[Vector2] = []   ## the windows first, the chimney last
	for w in InnDress.WINDOWS:
		warm.append(Vector2(w[6].x, w[6].z))
	var ch := get_tree().get_first_node_in_group("chimney_smoke") as Node3D
	if ch:
		var q := inn.to_local(ch.global_position)
		warm.append(Vector2(q.x, q.z))
	var cells := {}   ## Vector2i -> [lowest, highest, tip]
	var roofs := InnDress.meshes(inn.find_child("Cabin_shell", true, false))   # the eaves are in the shell, the porch roof's in the porch
	roofs.append_array(InnDress.meshes(inn.find_child("Cabin_porch", true, false)))
	for w in get_tree().get_nodes_in_group("winter"):
		roofs.append_array(w.ice())
	for mi in roofs:
		for s in mi.mesh.get_surface_count():
			if InnDress.mat_name(mi, s) != "Ice":
				continue
			var vs: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var to_inn := inn.global_transform.affine_inverse() * mi.global_transform
			for v in vs:
				var p := to_inn * v
				var k := Vector2i(floori(p.x / 0.08), floori(p.z / 0.08))
				if not cells.has(k):
					cells[k] = [p.y, p.y, p]
				elif p.y < cells[k][0]:
					cells[k][0] = p.y
					cells[k][2] = p
				elif p.y > cells[k][1]:
					cells[k][1] = p.y
	var cands := []
	for k in cells:
		var c: Array = cells[k]
		var len: float = c[1] - c[0]
		if len < 0.1:
			continue
		var tip: Vector3 = c[2]
		var d := 99.0
		var src := 0
		for i in warm.size():
			var di := Vector2(tip.x, tip.z).distance_to(warm[i])
			if di < d:
				d = di
				src = i
		if d < WARM:
			cands.append([-len + d * 0.1, tip, src])   # the longer and warmer first
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var picked := []   # each warm spot gets its best two (a metre apart): the front window's are the ones seen from the yard
	var per := {}
	for c in cands:
		var mine: Array = per.get_or_add(c[2], [])
		if mine.size() < 2 and mine.all(func(o): return o.distance_to(c[1]) > 1.0):
			mine.append(c[1])
			picked.append(c)
	var space := get_world_3d().direct_space_state
	for i in mini(MAX, picked.size()):
		var tip: Vector3 = picked[i][1]
		var wtip := inn.to_global(tip)
		var q := PhysicsRayQueryParameters3D.create(wtip + Vector3.DOWN * 0.05, wtip + Vector3.DOWN * 6.0)
		var hit := space.intersect_ray(q)
		var floor_y: float = hit.position.y if not hit.is_empty() else inn.global_position.y
		var bead := MeshInstance3D.new()
		bead.mesh = _bead_mesh
		bead.material_override = _bead_mat
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bead.visible = false
		var wet := MeshInstance3D.new()
		wet.mesh = _wet_mesh
		wet.material_override = _wet_mat.duplicate()
		wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wet.visible = false
		add_child(bead)
		add_child(wet)
		drippers.append({"tip": wtip, "floor_y": floor_y, "t": 0.0, "state": 0, "bead": bead, "wet": wet, "wet_t": 99.0, "v": 0.0, "hang": randf_range(1.0, 10.0)})


func _process(dt: float) -> void:
	for d in drippers:
		var bead := d.bead as MeshInstance3D
		var wet := d.wet as MeshInstance3D
		d.t += dt
		match d.state:
			0:   # waiting for the next drop
				if d.t > 0.0 and d.t > d.hang:
					d.state = 1
					d.t = 0.0
					bead.visible = true
			1:   # swelling at the tip
				var k := clampf(d.t / FORM, 0.0, 1.0)
				bead.global_position = d.tip + Vector3(0, -0.004 - 0.006 * k, 0)
				bead.scale = Vector3.ONE * (0.25 + 0.75 * k * k) * Vector3(1, 0.7 + 0.5 * k, 1)
				if k >= 1.0:
					d.state = 2
					d.v = 0.0
			2:   # falling
				d.v += 9.8 * dt
				bead.global_position.y -= d.v * dt
				bead.scale = Vector3(0.9, 1.3, 0.9)
				if bead.global_position.y <= d.floor_y:
					bead.visible = false
					d.state = 0
					d.t = 0.0
					d.hang = randf_range(5.0, 22.0)   # a slow drip: a few seconds to a few tens between drops
					d.wet_t = 0.0
					landed += 1
					wet.global_position = Vector3(d.tip.x, d.floor_y + 0.004, d.tip.z)
					wet.visible = true
		if d.wet_t < WET_FADE:
			d.wet_t += dt
			var a := smoothstep(0.0, 0.25, d.wet_t) * (1.0 - smoothstep(0.35, 1.0, d.wet_t / WET_FADE)) * 0.3
			(wet.material_override as StandardMaterial3D).albedo_color.a = a
			wet.scale = Vector3.ONE * (0.5 + 0.5 * smoothstep(0.0, 0.5, d.wet_t))
			wet.visible = a > 0.003
