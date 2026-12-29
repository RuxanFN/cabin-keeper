class_name SkiGear
extends Node3D
## The ski lift's gear, frozen into the wall of Glimmer Hollow (crystal_mine.gd puts it there). Three blows of the lent pick free it (ski_hill.gd).

const BLOWS := 3
const REACH := 2.4
const OUT := 0.16    ## m it stands out from the wall: the rock leans over it

var mine: CrystalMine
var _hits := 0
var _chips: CPUParticles3D


func _init(m: CrystalMine) -> void:
	mine = m
	name = "SkiGear"
	var lib := (load("res://assets/models/clay_ski.glb") as PackedScene).instantiate()   # not a preload: class_name scripts reach every scene (road_models.gd)
	var gear := lib.find_child("Part_gear", true, false) as MeshInstance3D
	gear.owner = null
	gear.get_parent().remove_child(gear)
	lib.free()
	gear.transform = Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.103, -0.282, OUT))   # its middle on ours, tilted
	add_child(gear)
	var frost := (load("res://assets/models/clay_ski_frost.glb") as PackedScene).instantiate() as Node3D
	frost.position.z = OUT
	add_child(frost)
	_chips = CPUParticles3D.new()
	_chips.emitting = false
	_chips.one_shot = true
	_chips.amount = 18
	_chips.lifetime = 0.7
	_chips.explosiveness = 1.0
	_chips.direction = Vector3.BACK
	_chips.spread = 60.0
	_chips.initial_velocity_min = 1.0
	_chips.initial_velocity_max = 2.8
	var b := PrismMesh.new()
	b.size = Vector3(0.03, 0.05, 0.03)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.72, 0.86, 0.95)
	bm.roughness = 0.25
	b.material = bm
	_chips.mesh = b
	add_child(_chips)
	var u := Usable.new()
	u.radius = REACH
	u.pick_radius = 0.45
	u.label = prompt
	u.used.connect(func(_p): _swing())
	add_child(u)


func _ready() -> void:
	refresh()


## There until you have it; a new game puts it back.
func refresh() -> void:
	visible = not SkiHill.has("gear")
	if visible and _hits >= BLOWS:
		_hits = 0


func _process(_dt: float) -> void:
	refresh()


func prompt() -> String:
	if not visible or not mine.is_down() or mine.mining.busy() or GameState.ui_open:
		return ""
	if Mining.holding():
		return "E: chip it free"
	return "Take your pick in hand (scroll or Q)" if GameState.g.get("hasPick", false) else "An old gear, frozen in. You need a pick"


func _swing() -> void:
	if visible and Mining.holding():
		mine.mining.swing(blow)


## The pick lands on it.
func blow() -> void:
	if not visible:
		return
	_hits += 1
	_chips.restart()
	_chips.emitting = true
	Sfx.play("nail", global_position, 0.9, 0.85 + 0.1 * _hits)
	Sfx.play("thock", global_position, 0.6, 0.8)
	if _hits >= BLOWS:
		Sfx.play("crash_glass", global_position, 0.35, 1.3)
		SkiHill.give("gear")
	refresh()
