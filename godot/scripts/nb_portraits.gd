class_name NbPortraits
extends Node
## Little pictures for the logbook and the fish pages, rendered once from the characters' and fish's own models (1.0
## logPortrait, fishPortrait): a studio SubViewport with a soft key light, a camera framed on the model, read back into an
## ImageTexture. Rendering is asynchronous: `get_tex` returns null until the picture exists, then `ready_one` fires and the
## page redraws. A headless run has no renderer, so nothing comes back and the frames stay empty.

signal ready_one

var _tex := {}
var _queue: Array = []
var _busy := false


## kind: "person" (r = roster entry), "animal" (r), "fish" and "part" (a part of the ski lift; r = {key}).
func get_tex(key: String, kind: String, r: Dictionary) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	if not _tex.has("_q" + key):
		_tex["_q" + key] = true
		_queue.append({"key": key, "kind": kind, "r": r})
		if not _busy:
			_run()
	return null


func _model(job: Dictionary) -> Node3D:
	var r: Dictionary = job.r
	match job.kind:
		"fish":
			var f := Hands.clone_item("Fish_" + r.key, true)
			return f if f != null else Hands.clone_item("Fish_trout", true)
		"part":
			var lib := (load("res://assets/models/clay_ski.glb") as PackedScene).instantiate()   # not a preload, as in ski_gear.gd
			var p := lib.find_child("Part_" + r.key, true, false) as Node3D
			p.owner = null
			p.get_parent().remove_child(p)
			lib.free()
			var on := Node3D.new()
			on.add_child(p)
			return on
		"animal":
			var pv := PorchVisitors.new()
			var a := pv.make_animal(r.animal, r.get("red", false))
			pv.free()
			return a
	var g := Guest.new()
	var look: Dictionary = r.look.duplicate()
	if not look.has("coat"):
		look["coat"] = 0x3F5E4A
	g.data = {"look": look, "key": job.key, "name": r.get("name", job.key)}
	add_child(g)
	g.build()
	g.remove_from_group("guests")
	remove_child(g)
	return g


func _run() -> void:
	_busy = true
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var img := await _shoot(job)
		if img != null and not img.is_empty():
			img.generate_mipmaps()   # the ledger shows it small
			_tex[job.key] = ImageTexture.create_from_image(img)
			ready_one.emit()
	_busy = false


func _shoot(job: Dictionary) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var part: bool = job.kind == "part"
	var fish: bool = job.kind == "fish" or part
	var animal: bool = job.kind == "animal"
	var W := 480 if part else 840 if fish else 480
	var H := 480 if part else 390 if fish else 640
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("FFF2DC").lerp(Color("5A4A3A"), 0.35)
	env.ambient_light_energy = 1.1
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 20.0 if fish else 22.0
	cam.near = 0.05 if fish else 0.1
	cam.far = 30.0
	vp.add_child(cam)
	var key := DirectionalLight3D.new()   # 1.0: key from the upper right front, a cool rim from behind
	key.light_color = Color("FFE6C0")
	key.light_energy = 1.2
	key.look_at_from_position(Vector3(1.6, 2.6, 3.0), Vector3.ZERO)
	vp.add_child(key)
	if not fish:
		var rim := DirectionalLight3D.new()
		rim.light_color = Color("BFD4FF")
		rim.light_energy = 0.5
		rim.look_at_from_position(Vector3(-2, 2, -2), Vector3.ZERO)
		vp.add_child(rim)
	var m := _model(job)
	if m == null:
		vp.queue_free()
		return null
	vp.add_child(m)
	if fish:
		m.rotation = Vector3(0.05, -0.28, 0.06)
	else:
		m.rotation.y = 0.95 if animal else 0.35
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var c := box.get_center()
	var sz := box.size
	var h := sz.y
	var tn := tan(deg_to_rad(cam.fov / 2.0))
	var asp := float(W) / H
	var pos: Vector3
	var look: Vector3
	if fish:
		var dist := maxf(sz.x * 0.56 / asp, sz.y * 0.62) / tn + sz.z / 2.0
		pos = Vector3(c.x, c.y + dist * 0.08, c.z + dist)
		look = c
	else:
		var cy: float = c.y + h * 0.04 if animal else box.end.y - h * 0.3
		var dist: float = (maxf(h * 0.55, sz.x * 0.55 / asp) / tn + sz.z / 2.0) if animal else h * 0.36 / tn   # people head to hips, like a photo
		pos = Vector3(c.x, cy + h * 0.04, c.z + dist)
		look = Vector3(c.x, cy, c.z)
	cam.look_at_from_position(pos, look)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
