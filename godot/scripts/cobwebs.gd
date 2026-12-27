class_name Cobwebs
extends Node3D
## The cobwebs in the inn's corners on the first night (wake.gd): each comes down with a swipe of the broom, and the gust at the end takes the rest,
## so nobody has to. The webs are `cobweb.glb` (`cabin-keeper/blender/build_cobweb.py`), swayed and torn by `cobweb.gdshader`.

## Where the two walls meet under the roof, which way they run from there (x, z), which of the two webs, and its size
const AT := [
	[Vector3(3.93, 2.86, -2.97), Vector2(-1, 1), 0, 1.0],
	[Vector3(-3.93, 2.86, 2.97), Vector2(1, -1), 0, 0.95],
	[Vector3(-3.93, 2.84, -2.97), Vector2(1, 1), 1, 1.1],
	[Vector3(3.93, 2.88, 2.97), Vector2(-1, -1), 1, 1.0],
	[Vector3(0.95, 2.35, -2.97), Vector2(1, 1), 1, 0.85],      # the chimney's sides
	[Vector3(-0.95, 2.5, -2.97), Vector2(-1, 1), 0, 0.75],
]
const REACH := 2.05     ## m from your eyes to a web the broom gets at

var webs: Array = []    ## [{n: MeshInstance3D, m: ShaderMaterial, mid: Vector3 (its middle, inn space), torn}]


func _ready() -> void:
	name = "Cobwebs"
	var src := (load("res://assets/models/cobweb.glb") as PackedScene).instantiate()
	for a in AT:
		var mi := MeshInstance3D.new()
		mi.mesh = (src.find_child("Web%d" % a[2], true, false) as MeshInstance3D).mesh
		var way: Vector2 = a[1]
		mi.transform = Transform3D(Basis.from_scale(Vector3(way.x, 1, way.y) * float(a[3])), a[0])   # mirrored, not turned: the walls run its own two ways
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/cobweb.gdshader")
		m.set_shader_parameter("own", webs.size() * 1.7)
		mi.material_override = m
		add_child(mi)
		webs.append({"n": mi, "m": m, "mid": mi.transform * Vector3(0.2, -0.2, 0.2), "torn": false})
	src.free()


## The web you look at and can reach, or -1. `keep`: the one you are at already, which is let go of less easily.
func looked_at(cam: Camera3D, keep := -1) -> int:
	var best := -1
	var most := 0.94
	for i in webs.size():
		if webs[i].torn:
			continue
		var d: Vector3 = (get_parent() as Node3D).to_global(webs[i].mid) - cam.global_position
		var c := d.normalized().dot(-cam.global_basis.z) + (0.04 if i == keep else 0.0)
		if d.length() < REACH and c > most:
			most = c
			best = i
	return best


## It comes away towards `to` (inn space) and is gone.
func tear(i: int, to: Vector3, secs := 0.55) -> void:
	var w: Dictionary = webs[i]
	if w.torn:
		return
	w.torn = true
	var n := w.n as MeshInstance3D
	(w.m as ShaderMaterial).set_shader_parameter("to", n.transform.affine_inverse() * to)
	var tw := create_tween()
	tw.tween_method(func(v: float): (w.m as ShaderMaterial).set_shader_parameter("torn", v), 0.0, 1.0, secs)
	tw.tween_callback(func(): n.visible = false)
	var puff := Fx.vapor(12, 0.9, 0.22, Color(0.7, 0.64, 0.56, 0.3), 1.6)
	puff.position = w.mid
	puff.one_shot = true
	puff.explosiveness = 0.8
	add_child(puff)


func left() -> int:
	return webs.filter(func(w): return not w.torn).size()


## The gust: one after another, off towards the door.
func away() -> void:
	var tw := create_tween()
	for i in webs.size():
		tw.tween_callback(func(): tear(i, (webs[i].mid as Vector3).lerp(FloorDust.DOOR + Vector3.UP, 0.35), 0.8)).set_delay(0.5 if i == 0 else 0.12)
	tw.tween_callback(queue_free).set_delay(2.5)
