extends Node3D
## Makes the inn's inside usable: E at a dining chair sits you down (E again stands you up). The hearth is fire.gd's.
## Built by inn.gd; every position is in the inn's own space (the 1.0 cabin's coordinates).

const SEATS := [[Vector3(-2.75, 0, 0.95), Vector3(0, 0, 1)], [Vector3(-2.75, 0, 2.45), Vector3(0, 0, -1)]]   ## [where, facing]
const SEAT_EYE := 1.15

var _stand_at := {}                             ## player -> where they stood before sitting


func _ready() -> void:
	for s in SEATS:
		var u := _usable(s[0], 1.2)
		u.label = func(): return "E: stand up" if _sitting() else "E: sit down"
		u.used.connect(_seat.bind(s, u))
	var rec := _usable(Vector3(3.55, 0, -2.35), 1.4)   # 1.0 'record': Teodor's record player by the bed switches the music
	rec.pick_height = 1.0
	rec.pick_radius = 0.4
	rec.label = func(): return ("E: Play the next record (%s)" % Sfx.next_record_name()) if has_record() else ""
	rec.used.connect(func(_p): play_next_record())


static func has_record() -> bool:
	return bool(GameState.g.get("gifts", {}).get("record", false)) or "--all-up" in OS.get_cmdline_user_args()


## 1.0 case 'record': a wooden clunk, "Now playing", and every seated guest who wanted music has it.
func play_next_record() -> String:
	if not has_record():
		return ""
	Sfx.play("wood")
	var name := Sfx.next_record()
	get_tree().call_group("hud", "note", "Now playing: " + name)
	for g in get_tree().get_nodes_in_group("guests"):
		if g is Guest and (g.state == "sitting" or g.state == "fed"):
			g.need_done("music")
	return name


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
