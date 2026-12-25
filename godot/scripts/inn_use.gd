extends Node3D
## Makes the inn's inside usable: E at a dining chair sits you down (E again stands you up). The hearth is fire.gd's, the record player vinyl.gd's.
## Built by inn.gd; every position is in the inn's own space (the 1.0 cabin's coordinates).

const SEATS := [[Vector3(-2.75, 0, 0.95), Vector3(0, 0, 1)], [Vector3(-2.75, 0, 2.45), Vector3(0, 0, -1)]]   ## [where, facing]
const SEAT_EYE := 1.15

var _stand_at := {}                             ## player -> where they stood before sitting


func _ready() -> void:
	for s in SEATS:
		var u := _usable(s[0], 1.2)
		u.label = func(): return "E: stand up" if _sitting() else "E: sit down"
		u.used.connect(_seat.bind(s, u))


func _usable(at: Vector3, radius: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	add_child(u)
	return u


func _sitting() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	return p != null and p.seated


func _seat(p: Node3D, seat: Array, _u: Usable) -> void:
	if p.seated:
		p.stand(_stand_at.get(p, p.global_position))
		return
	_stand_at[p] = p.global_position
	var dir: Vector3 = get_parent().global_basis * seat[1]
	p.sit(get_parent().to_global(seat[0] + seat[1] * 0.05), atan2(-dir.x, -dir.z), SEAT_EYE)
