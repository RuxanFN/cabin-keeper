class_name WetPrints
extends Node3D
## 2.0: wet boot and paw marks on the cabin floor. Snow on boots melts into dark, shiny prints just inside the front door;
## the further from the door, the rarer (the boots are dry by then). A fixed pool of Decals (clustered, cheap in Forward+),
## each drying over DRY seconds, sooner under the broom (`wipe`). NpcPrints.print_at calls `mark` for every footfall indoors, the keeper's and the guests'.

const N := 36
const DRY := 80.0
const REACH := 5.5          ## metres from the door before boots stop dripping
const DOOR := Vector3(2.0, 0, 3.08)

var _decals: Array[Decal] = []
var _age := PackedFloat32Array()
var _idx := 0
var placed := 0             ## for the check


func _ready() -> void:
	var tex := {"boot": _sole(false), "paw": _sole(true)}
	var orm := _orm(tex.boot)
	for i in N:
		var d := Decal.new()
		d.texture_albedo = tex.boot
		d.texture_orm = orm
		d.albedo_mix = 1.0
		d.modulate = Color(0.06, 0.045, 0.035, 0.0)   # dark wet wood
		d.size = Vector3(0.22, 0.3, 0.39)
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		d.cull_mask = 1
		d.distance_fade_enabled = true
		d.distance_fade_begin = 12.0
		d.distance_fade_length = 4.0
		d.visible = false
		d.set_meta("tex", tex)
		add_child(d)
		_decals.append(d)
	_age.resize(N)
	set_process(false)


## A footfall at inn-local (x, z). Returns true when it left a mark.
func mark(kind: String, x: float, z: float, yaw: float, side := 1.0, sc := Vector2.ONE) -> bool:
	if kind == "keeper":   # the keeper's lugged boots leave the same wet mark as a boot
		kind = "boot"
	if kind != "boot" and kind != "paw":
		return false
	var dist := Vector2(x - DOOR.x, z - DOOR.z).length()
	if randf() > clampf(1.0 - dist / REACH, 0.0, 1.0) * 0.9:
		return false
	var d := _decals[_idx % N]
	_age[_idx % N] = 0.0
	_idx += 1
	var paw := kind == "paw"
	d.texture_albedo = d.get_meta("tex")["paw" if paw else "boot"]
	d.size = Vector3(0.09 * sc.x, 0.3, 0.09 * sc.y) if paw else Vector3(0.22 * sc.x, 0.3, 0.39 * sc.y)
	d.transform = Transform3D(Basis(Vector3.UP, yaw + randf_range(-0.08, 0.08)) * Basis.from_scale(Vector3(side, 1, 1)), Vector3(x, 0.06, z))
	d.modulate.a = clampf(1.2 - dist / REACH, 0.45, 0.95)
	d.set_meta("a", d.modulate.a)
	d.visible = true
	placed += 1
	set_process(true)
	return true


## The broom's head goes `far` m along `dir` over (x, z) of `p`, inn space: what is under it is rubbed out, all of it in about one push.
func wipe(p: Vector3, dir: Vector2, far: float) -> void:
	for d in _decals:
		var o := Vector2(d.position.x - p.x, d.position.z - p.z)
		if d.visible and absf(o.dot(dir)) < 0.24 and absf(o.cross(dir)) < 0.3:
			var a := float(d.get_meta("a")) - far * 2.6
			d.set_meta("a", a)
			d.visible = a > 0.03


func _process(dt: float) -> void:
	var any := false
	for i in N:
		var d := _decals[i]
		if not d.visible:
			continue
		_age[i] += dt * (1.6 if float(GameState.n.get("fire", 0)) > 50.0 else 1.0)   # a big fire dries the floor faster
		var k := _age[i] / DRY
		if k >= 1.0:
			d.visible = false
			continue
		any = true
		d.modulate.a = float(d.get_meta("a")) * (1.0 - k * k)
	if not any:
		set_process(false)


## A boot sole (toe pad and heel) or a paw (four toes and a pad), soft-edged, white on clear: the decal's modulate tints it.
static func _sole(paw: bool) -> ImageTexture:
	var w := 64
	var h := 64 if paw else 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var blobs: Array = []   # [cx, cy, rx, ry] in 0..1
	if paw:
		blobs = [[0.5, 0.66, 0.24, 0.2], [0.22, 0.36, 0.1, 0.12], [0.4, 0.24, 0.1, 0.12], [0.6, 0.24, 0.1, 0.12], [0.78, 0.36, 0.1, 0.12]]
	else:
		blobs = [[0.5, 0.29, 0.48, 0.28], [0.5, 0.53, 0.45, 0.28], [0.5, 0.74, 0.44, 0.25]]   # NpcPrints.PADS.boot
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if paw else 3
	for y in h:
		for x in w:
			var u := (x + 0.5) / w
			var v := (y + 0.5) / h
			var a := 0.0
			for b in blobs:
				var q := Vector2((u - b[0]) / b[2], (v - b[1]) / b[3])
				a = maxf(a, 1.0 - smoothstep(0.75, 1.0, q.length()))
			if not paw and a > 0.0 and int(v * 22.0) % 2 == 0:
				a *= 0.7   # tread bars
			a *= 0.85 + rng.randf() * 0.15
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Wet: low roughness where the print is, so SSR and the fire's highlight catch it.
static func _orm(shape: ImageTexture) -> ImageTexture:
	var src := shape.get_image()
	var img := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y in src.get_height():
		for x in src.get_width():
			img.set_pixel(x, y, Color(1.0, 0.12, 0.0, src.get_pixel(x, y).a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## self-check for --check: a mark at the door lands, one across the room usually does not
func check() -> String:
	var before := placed
	for i in 20:
		mark("boot", DOOR.x, DOOR.z - 0.4, 0.0)
	if placed - before < 10:
		return "wet prints: too few marks at the door (%d of 20)" % (placed - before)
	var far := placed
	for i in 20:
		mark("boot", -3.5, -2.8, 0.0)
	if placed - far > 0:
		return "wet prints: marks far from the door"
	wipe(Vector3(DOOR.x, 0.0, DOOR.z - 0.4), Vector2(0, -1), 0.4)
	if _decals.any(func(d): return d.visible):
		return "wet prints: the broom left some"
	return ""
