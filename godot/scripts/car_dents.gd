class_name CarDents
extends Node3D
## Gentle dents, a child of drive_car. A hard knock bends the zone it lands on (the 'dent' blend shapes build_car.py
## makes) until you tap it out at the inn (car_repair.gd "dent"). Design: docs/superpowers/specs/2026-12-19-car-dents-design.md.

const SPOTS := {   ## car-local box to look at when tapping a zone out
	"front": AABB(Vector3(-0.55, 0.25, -2.15), Vector3(1.1, 0.35, 0.3)),
	"rear": AABB(Vector3(-0.9, 0.25, 1.85), Vector3(1.8, 0.25, 0.35)),
	"left": AABB(Vector3(-0.95, 0.55, -2.05), Vector3(0.55, 0.45, 0.5)),
	"right": AABB(Vector3(0.4, 0.55, -2.05), Vector3(0.55, 0.45, 0.5)),
}
## Scratched paint, projected onto the crumpled surface: zone -> [car-local spot, the way the panel faces, width, tilt]
const SCRATCHES := {
	"front": [[Vector3(-0.05, 0.86, -1.78), Vector3(0, 0.5, -1), 0.55, 0.12], [Vector3(-0.56, 0.52, -1.84), Vector3(0, 0, -1), 0.34, -0.3]],
	"rear": [[Vector3(-0.62, 0.66, 1.82), Vector3(0, 0, 1), 0.42, 0.3]],
	"left": [[Vector3(-0.8, 0.66, -1.66), Vector3(-1, 0, -0.2), 0.48, 0.18]],
	"right": [[Vector3(0.8, 0.66, -1.66), Vector3(1, 0, -0.2), 0.48, -0.18]],
}
const HIT := 6.0          ## m/s lost or gained across the ground within HISTORY ticks of touching something
const HISTORY := 6        ## physics ticks (0.1 s): braking changes about 1 m/s in that
const COOLDOWN := 2.0     ## s, one crash is one dent
const YARD := 40.0        ## m from the inn (the world's origin) that counts as its yard

var car: VehicleBody3D
var _marks := {}          ## zone -> its scratch decals
var _past: Array[Vector3] = []
var _cool := 0.0


func _ready() -> void:
	car = get_parent()
	car.contact_monitor = true
	car.max_contacts_reported = 4
	for z in SPOTS:
		var u := Usable.new()
		u.radius = 3.4
		u.priority = 3
		u.label = _label.bind(z)
		u.used.connect(func(_p): repair(z))
		car.add_child.call_deferred(u)
		u.cover(car, SPOTS[z])
	var tex: Array = [_scratches(1), _scratches(2)]
	for z in SCRATCHES:
		_marks[z] = []
		for m in SCRATCHES[z]:
			var d := Decal.new()
			var out: Vector3 = m[1].normalized()   # a decal projects down its own -Y
			var across := out.cross(Vector3.UP).normalized()
			d.basis = Basis(across, out, across.cross(out)).rotated(out, m[3])
			d.position = m[0]
			d.size = Vector3(m[2], 0.5, m[2] * 0.5)   # deep enough to reach the panel before and after it folds
			d.texture_albedo = tex[_marks[z].size()]
			d.normal_fade = 0.25
			car.add_child.call_deferred(d)
			_marks[z].append(d)
	_show.call_deferred()


func dents() -> Array:
	return GameState.g.get("dents", [])


func _label(z: String) -> String:
	if z not in dents() or car.driving or car.trip.repair != null or GameState.ui_open or car.global_position.length() > YARD:
		return ""
	return "E: tap out the dent"


func repair(z: String) -> void:
	if _label(z) == "":
		return
	car.trip._open_repair("dent", func(): mend(z))


func mend(z: String) -> void:
	dents().erase(z)
	_show()
	GameState.save_game()
	get_tree().call_group("hud", "note", "Tapped out. Good as new.")


## `local` is the side of the car that was struck, in the car's space (-Z is the nose).
static func zone_for(local: Vector3) -> String:
	if local.z < 0.0:
		if absf(local.x) > 0.35 * absf(local.z):
			return "left" if local.x < 0.0 else "right"
		return "front"
	return "rear"


func hit(z: String) -> void:
	_cool = COOLDOWN
	Sfx.play("thud", car.global_position, 1.0, 0.75)
	Sfx.play("rattle", car.global_position, 0.7, 0.9)
	var d := dents()
	if z in d:
		return
	d.append(z)
	GameState.g["dents"] = d
	_show()
	_puff()
	GameState.save_game()
	get_tree().call_group("hud", "note", "Ouch. That'll want tapping out, back at the inn.")


## Snow shaken off the roof, once.
func _puff() -> void:
	var p := ChimneySmoke.make_puffs(1.4, 14.0, 0.05, 0.45, 0.7)
	p.one_shot = true
	p.explosiveness = 0.9
	p.position = Vector3(0, 1.65, 0)
	car.add_child(p)
	p.emitting = true
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


## Fine tapered scratches, drawn smooth: bare metal with a shadowed lower lip so they read as cut into the paint, a
## couple down to the brown primer.
static func _scratches(seed_: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var img := Image.create(512, 256, false, Image.FORMAT_RGBA8)
	for i in 13:
		var from := Vector2(rng.randf_range(30, 250), 128.0 + rng.randfn(0.0, 38.0))
		var to := from + Vector2(rng.randf_range(90, 230), rng.randf_range(-14, 14))
		var bend := rng.randf_range(-9, 9)
		var wide := rng.randf_range(1.2, 4.2)
		var metal := Color("7a5236") if i % 5 == 4 else Color("e4e6e8").darkened(rng.randf() * 0.2)
		for k in 400:
			var t := k / 399.0
			var p := from.lerp(to, t) + Vector2(0, sin(t * PI) * bend)
			var r := wide * pow(sin(t * PI), 0.6)
			for y in range(int(p.y - r - 3), int(p.y + r + 4)):
				for x in range(int(p.x - 2), int(p.x + 3)):
					if x < 0 or y < 0 or x >= 512 or y >= 256:
						continue
					var off := Vector2(x, y) - p
					var core := clampf(r - absf(off.y) + 0.5, 0.0, 1.0) * clampf(1.5 - absf(off.x), 0.0, 1.0)
					var lip := clampf(r * 0.7 - absf(off.y - r - 0.6) + 0.5, 0.0, 1.0) * clampf(1.5 - absf(off.x), 0.0, 1.0) * 0.6
					var c := metal if core >= lip else Color("2b1a0e")
					var alpha := maxf(core, lip)
					if alpha > img.get_pixel(x, y).a:
						img.set_pixel(x, y, Color(c, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Every mesh a zone reaches has a blend shape of its name.
func _show() -> void:
	var model := car.get_node("Model")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for z in SPOTS:
			var k: int = mi.find_blend_shape_by_name(z)
			if k >= 0:
				mi.set_blend_shape_value(k, 1.0 if z in dents() else 0.0)
	for z in SPOTS:
		for d in _marks.get(z, []):
			d.visible = z in dents()
	for side in {"left": "L", "right": "R"}:
		var broken: bool = side in dents()
		model.find_child("Broken_" + side).visible = broken
		model.find_child("HeadLens" + ("L" if side == "left" else "R")).visible = not broken


func _physics_process(dt: float) -> void:
	_cool -= dt
	var v := car.linear_velocity
	_past.append(Vector3(v.x, 0.0, v.z))   # across the ground only: a bump in the road never dents
	if _past.size() > HISTORY:
		_past.pop_front()
	if not car.driving or _cool > 0.0 or car.get_contact_count() == 0:   # a teleport changes speed without touching anything
		return
	var dv := _past[-1] - _past[0]
	if dv.length() > HIT:
		hit(zone_for(car.global_basis.inverse() * -dv))
