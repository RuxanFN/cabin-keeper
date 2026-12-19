class_name CarDents
extends Node3D
## Gentle dents, a child of drive_car. A hard knock bends the zone it lands on (the 'dent' blend shapes build_car.py
## makes) until you tap it out at the inn (car_repair.gd "dent"). Design: docs/superpowers/specs/2026-12-19-car-dents-design.md.

const ZONES := {"front": "BumperF", "rear": "BumperR", "left": "CornerL", "right": "CornerR"}
const CRACKS := {"left": "CrackL", "right": "CrackR"}
const SPOTS := {   ## car-local box to look at when tapping a zone out
	"front": AABB(Vector3(-0.55, 0.25, -2.15), Vector3(1.1, 0.35, 0.3)),
	"rear": AABB(Vector3(-0.9, 0.25, 1.85), Vector3(1.8, 0.25, 0.35)),
	"left": AABB(Vector3(-0.95, 0.55, -2.05), Vector3(0.55, 0.45, 0.5)),
	"right": AABB(Vector3(0.4, 0.55, -2.05), Vector3(0.55, 0.45, 0.5)),
}
const HIT := 3.0          ## m/s lost or gained across the ground within HISTORY ticks of touching something
const HISTORY := 6        ## physics ticks (0.1 s): braking changes about 1 m/s in that
const COOLDOWN := 2.0     ## s, one crash is one dent
const YARD := 40.0        ## m from the inn (the world's origin) that counts as its yard

var car: VehicleBody3D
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


func _show() -> void:
	var model := car.get_node("Model")
	for z in ZONES:
		var on: bool = z in dents()
		var mi: MeshInstance3D = model.find_child(ZONES[z])
		mi.set_blend_shape_value(mi.find_blend_shape_by_name("dent"), 1.0 if on else 0.0)
		if z in CRACKS:
			model.find_child(CRACKS[z]).visible = on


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
