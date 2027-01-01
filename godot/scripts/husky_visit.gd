class_name HuskyVisit
extends Node3D
## Aila of the husky kennel (kennel.gd) in the cabin: once she is fond of you she comes by every third night or so and sleeps on the boards
## near the fire until morning. Stroke her there too. A child of the inn: positions are the cabin's.

const SPOT := Vector3(-0.80, 0, 1.25)   ## between the table and the fire
const YAW := 2.6

var dog: Husky
var _night := {}
var _wait := 0.0
var _joy := 0.0
var _mood := 20.0
var _up := false


static func comes(night: int, bond: int) -> bool:
	return bond >= Kennel.FRIEND and night % 3 == 1


func _ready() -> void:
	name = "HuskyVisit"
	add_to_group("husky_visit")


## She is there, and the HUD says so.
func come() -> void:
	dog = Husky.new("huskygrey")
	add_child(dog)
	dog.harness.visible = false
	dog.position = SPOT
	dog.rotation.y = YAW
	var u := Usable.new()
	u.position = Vector3(0, 0.35, 0.15)
	u.radius = 1.9
	u.pick_radius = 0.36
	u.label = func(): return "" if GameState.ui_open else "E: stroke Aila"
	u.used.connect(func(_p):
		PatHand.pat(Fair.player(self), HandMove.world(dog.crown))
		_joy = 5.0
		Sfx.play("husky_bark", dog.global_position, 0.35)
		Kennel.pet_aila())
	dog.add_child(u)


func _process(dt: float) -> void:
	if not is_same(_night, GameState.n):
		_night = GameState.n
		_wait = 8.0
		if dog:
			dog.queue_free()
			dog = null
	if dog == null:
		if _wait > 0.0:
			_wait -= dt
			if _wait <= 0.0 and comes(Kennel.today(), int(Kennel.book().bond)):
				come()
				Sfx.play("husky_bark", dog.global_position, 0.5)
				get_tree().call_group("hud", "note", "Aila came over from the kennel. She's staying the night.")
		return
	var p := Fair.player(self)
	dog.visible = p != null and p.global_position.distance_to(dog.global_position) < 40.0
	if not dog.visible:
		return
	_joy = maxf(0.0, _joy - dt)
	_mood -= dt
	if _mood < 0.0:
		_up = not _up
		_mood = randf_range(15.0, 40.0)
	var close := p.global_position.distance_to(dog.global_position) < 3.0
	var awake := _joy > 0.0 or _up
	dog.rest("lie" if awake else "sleep", minf(dt, 0.1), p.global_position + Vector3.UP * 1.4 if awake and close else Vector3.INF, 1.0 if _joy > 0.0 else 0.25)
