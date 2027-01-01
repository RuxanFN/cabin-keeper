class_name Husky
extends Node3D
## One of the kennel's dogs (kennel.gd), in front of the sled (dog_sled.gd) or on a visit to the cabin (husky_visit.gd): tools/tripo/animals.py's
## husky, a mesh a joint. Whoever owns it says where it is, and calls `go` while it moves and `rest` while it does not.

const LEG := 0.40
const TUG := Vector3(0, 0.505, -0.38)   ## the harness's ring

var body: Node3D
var head: Node3D
var tail: Node3D
var harness: Node3D
var legs: Array = []
var ph := randf() * TAU
var wag := 0.3
var pitch := 0.0
var v := 0.0
var _t := randf() * 20.0
var _seat := 0.0


func _init(kind := "huskygrey") -> void:
	var n := Hands.clone_item("Animal_" + kind)
	add_child(n)
	var part := func(p: String) -> Node3D: return n.find_child(p, true, false) as Node3D
	body = part.call("Body")
	head = part.call("Head")
	tail = part.call("Tail")
	harness = part.call("Harness")
	legs = [part.call("LegFL"), part.call("LegFR"), part.call("LegBL"), part.call("LegBR")]


func _wag(k: float, dt: float) -> void:
	wag = lerpf(wag, k, 1.0 - exp(-dt * 5.0))
	tail.rotation = Vector3(0.0, 0.0, sin(_t * (7.0 + 8.0 * wag)) * 0.5 * minf(1.0, wag))


## Looks at a place in the world, as far as a neck goes; INF: straight ahead. `down`: the nose toward the ground.
func _look(at: Vector3, down: float, dt: float) -> void:
	var yaw := 0.0
	var up := 0.0
	if at != Vector3.INF:
		var d := to_local(at) - Vector3(0, 0.55, 0.2)
		if d.z > -0.4:
			yaw = clampf(atan2(d.x, maxf(d.z, 0.01)), -1.0, 1.0)
			up = clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.65, 0.4)
	var e := 1.0 - exp(-dt * 7.0)
	head.rotation = Vector3(lerpf(head.rotation.x, up + down - pitch * 0.85, e), lerp_angle(head.rotation.y, yaw, e), 0)


## The body tipped by `p`, the legs at `l`, its lowest paw on the ground; `belly`: how far it sinks onto it.
func _tip(p: float, l: Array, rate: float, dt: float, belly := 0.0, hop := 0.0) -> void:
	var e := 1.0 - exp(-dt * rate)
	pitch = lerpf(pitch, p, 1.0 - exp(-dt * minf(rate, 12.0)))
	body.rotation.x = pitch
	var low := INF
	for i in 4:
		var leg: Node3D = legs[i]
		leg.rotation.x = lerpf(leg.rotation.x, l[i], e)
		var foot := body.basis * (leg.position + Basis(Vector3.RIGHT, leg.rotation.x) * Vector3(0, -LEG * leg.scale.y, 0))
		low = minf(low, foot.y - 0.045 * absf(sin(leg.rotation.x + pitch)))
	_seat = lerpf(_seat, belly, 1.0 - exp(-dt * 6.0))
	body.position.y = -low - _seat + hop


## Trots at `speed` m/s, past 3.2 at a gallop. Whoever owns it has moved it.
func go(speed: float, dt: float, look := Vector3.INF) -> void:
	_t += dt
	v = speed
	var reach := clampf(0.20 + speed * 0.16, 0.0, 0.66)   # the sine of a leg's swing
	var run := speed > 3.2
	ph += dt * TAU * speed / (4.0 * LEG * reach * (1.9 if run else 1.0))   # all four off the snow for part of a gallop
	var l := []
	for i in 4:
		var w: float = ph + ([0.0, 0.5, PI, PI + 0.5] if run else [0.0, PI, PI + 0.5, 0.5])[i]
		w = atan2(sin(w), cos(w))
		var down := absf(w) <= PI / 2.0
		l.append(asin(w / (PI / 2.0) * reach) if down else asin(reach) * cos(w - signf(w) * PI / 2.0) * signf(w))
		(legs[i] as Node3D).scale.y = 1.0 if down else 1.0 - 0.20 * sin((absf(w) - PI / 2.0) * 2.0) * minf(1.0, speed)
	var hard := smoothstep(3.0, 6.0, speed)
	_tip(0.10 * sin(ph + 0.5) * hard, l, 40.0, dt, 0.0, 0.05 * absf(sin(ph)) * hard)
	_look(look, 0.10 * hard, dt)
	_wag(0.35, dt)


## Stays where it is: "stand", "sit", "lie", "sleep", "pull" (leaning into the harness, all aquiver) or "howl".
func rest(pose: String, dt: float, look := Vector3.INF, happy := 0.3) -> void:
	_t += dt
	v = 0.0
	for i in 4:   # a folded leg is a shorter one
		var fold := 0.72 if pose in ["lie", "sleep"] or (pose in ["sit", "howl"] and i > 1) else 1.0
		(legs[i] as Node3D).scale.y = lerpf((legs[i] as Node3D).scale.y, fold, 1.0 - exp(-dt * 8.0))
	var down := 0.0
	match pose:
		"sit", "howl":
			_tip(-0.75, [0.75, 0.75, -0.45, -0.45], 8.0, dt, 0.01)
			if pose == "howl":
				look = Vector3.INF
				down = -0.75 + 0.05 * sin(_t * 9.0)
		"lie", "sleep":
			_tip(0.0, [-1.46, -1.46, -1.36, -1.36], 6.0, dt, 0.02)
			down = 0.55 if pose == "sleep" else 0.0
			body.scale = Vector3.ONE * (1.0 + 0.010 * sin(_t * 1.9))
		"pull":
			var hop := maxf(0.0, sin(_t * 5.0)) * 0.05 * float(sin(_t * 0.9 + ph) > 0.1)
			_tip(0.10 - hop * 3.0, [0.20 + 0.06 * sin(_t * 11.0), 0.20 - 0.06 * sin(_t * 11.0), 0.24, 0.24], 12.0, dt, 0.0, hop)
		_:
			_tip(0.0, [0.0, 0.0, 0.0, 0.0], 9.0, dt)
	if pose not in ["lie", "sleep"]:
		body.scale = Vector3.ONE
	_look(look, down, dt)
	_wag(0.0 if pose == "sleep" else happy, dt)


## Between the ears, for a mitten.
func crown() -> Transform3D:
	return Transform3D(global_basis.orthonormalized(), head.global_transform * Vector3(0, 0.205, 0.06))
