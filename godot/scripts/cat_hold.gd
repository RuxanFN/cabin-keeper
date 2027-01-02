class_name CatHold
extends RefCounted
## One mitten under an animal: it comes up from below, slides under, and then the two stay exactly as they are, one on the other, on the way up, while you walk and on the way down
## (Christian, 2027-01-02: a real hold, no teleporting). The animal turns on its own feet while the hand is still coming, so nothing turns once it is held.
## Cat (in your arms) and LostCat (one in each hand) move the animal; `place` puts the hand to it.

const SCALE := 1.5
const FAR := 0.88          ## m from your eyes an animal is drawn at most: one on the floor is drawn nearer and smaller, which from your eyes is the same picture
const LIFT := 0.8          ## s up into your arms, or down out of them
const AWAY := Vector3(0.34, -0.78, 0.40)   ## the right hand before it comes, from your eyes: by your side, out of the picture however far you look down

var arm: Node3D
var joints: FpArm
var left := false


func _init(hands: Hands, host: Node3D, is_left: bool, pose := "cradle") -> void:
	left = is_left
	arm = hands._make_arm({"pose": pose, "at": Vector3.ZERO, "dir": Vector3.BACK, "scale": SCALE}, left)
	host.add_child(arm)
	arm.top_level = true
	arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	joints = FpArm.make(arm)


## s the hand takes to come: longer for an animal that has to turn round first.
static func coming(turn: float) -> float:
	return 0.38 + 0.3 * absf(turn) / PI


## Your eyes, as drawn, and the way your body faces.
static func eyes(pl: Node3D) -> Transform3D:
	var eye: Transform3D = pl.cam.get_global_transform_interpolated()
	return Transform3D(Basis(Vector3.UP, eye.basis.get_euler().y), eye.origin)


## Down to it: nobody's arms reach the floor from up there. True if you have to get up again after it.
static func kneel(pl: Node3D) -> bool:
	if pl.crouching or pl.seated:
		return false
	pl.crouching = true
	return true


static func near(eye: Vector3, xf: Transform3D) -> Transform3D:
	var k := minf(1.0, FAR / maxf(xf.origin.distance_to(eye), 0.01))
	return Transform3D(xf.basis.scaled(Vector3.ONE * k), eye + (xf.origin - eye) * k)


## From where it is to where it is held, `k` 0..1, turned as it is held all the way.
static func between(eye: Transform3D, at: Transform3D, held: Transform3D, k: float) -> Transform3D:
	var a := near(eye.origin, at)
	var e := smoothstep(0.0, 1.0, k)
	return Transform3D(held.basis.orthonormalized() * Basis.from_scale(a.basis.get_scale().lerp(held.basis.get_scale(), e)), a.origin.lerp(held.origin, e))


## The hand on an animal at `of` (its feet, turned as it is held): `h` has the middle of the palm, the way the fingers point and the way the back of the hand faces, in the animal's space.
## `r`: 0 away below the picture, 1 there.
func place(of: Transform3D, h: Dictionary, r: float, eye: Transform3D, shoulder: Vector3) -> void:
	var side := -1.0 if left else 1.0
	var turn := of.basis.orthonormalized()
	var z: Vector3 = -(h.fingers as Vector3).normalized()
	var x: Vector3 = (h.back as Vector3).cross(z).normalized()
	var at := (eye * (AWAY * Vector3(side, 1, 1))).lerp(of * (h.at as Vector3), smoothstep(0.0, 1.0, r))
	var sh := eye.origin + eye.basis * (shoulder * Vector3(side, 1, 1))
	at = sh + (at - sh).limit_length(FpArm.LONG * SCALE * 0.96)   # it is behind you: no longer arm for that
	arm.global_transform = Transform3D(turn * Basis(x * side, z.cross(x), z) * SCALE, at)
	Hands.point(arm, sh)
	joints.reach((arm.global_transform * Vector3(0, 0, FpArm.WRIST) + sh) * 0.5, sh)


func free_arm() -> void:
	if is_instance_valid(arm):
		arm.queue_free()
