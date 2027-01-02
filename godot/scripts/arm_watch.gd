class_name ArmWatch
extends Node
## `--check`: for as long as it runs, every one of the keeper's jointed arms that is seen is no longer than a real one, and its sleeve never ends in the
## picture (FpArm.wrong). Each hold that gets it wrong is said once. A child of Hands.

const STEP := 0.05       ## m a hand goes from one frame to the next, and ...
const FAST := 6.0        ## ... m/s on top of that
const TURN := 0.3        ## rad it turns, and ...
const SPIN := 14.0       ## ... rad/s on top of that

static var close := false   ## looked at closely (check_hands.gd): nor does one jump, turn over, or come up in the middle of the picture

var _said := {}
var _was := {}           ## where each hand, and the thing it holds, was a frame ago


func _ready() -> void:
	process_priority = 2000   # after everything that poses a hand (Hands.Last)


func _process(_dt: float) -> void:
	for a in (get_parent() as Hands)._arms:
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			continue
		var why := FpArm.wrong(a)
		var at: String = String(a.get_parent().name) + "/" + a.name
		if why != "" and not _said.has(at):
			_said[at] = true
			CheckRun.fail("%s (%s, held: '%s')" % [why, a.get_path(), (get_parent() as Hands).held_key])
	if close:
		_follow(_dt)
	else:
		_was.clear()


## It, or what it hangs on, is gone by the time this frame is drawn.
func _going(n: Node) -> bool:
	while n and n != get_parent():
		if n.is_queued_for_deletion():
			return true
		n = n.get_parent()
	return false


## Everything in the hands' own view, hands and what they hold: each is near to where it (or the one it took over from) was a frame ago.
func _follow(dt: float) -> void:
	var h := get_parent() as Hands
	var now := {}
	for a: Node3D in h._arms:
		if is_instance_valid(a) and not _going(a) and a.is_visible_in_tree() and a.get_viewport() == h._cam.get_viewport():
			now["%s %d" % ["left hand" if a.global_basis.determinant() < 0.0 else "right hand", a.get_instance_id()]] = a.global_transform
	for m in get_tree().get_nodes_in_group("hand_move"):
		if m is HandMove and m.model.visible and not m.is_queued_for_deletion():
			now["thing %d" % m.model.get_instance_id()] = m.model.global_transform
	if h.held and h.held.visible and h._hand.visible and h.held.get_child_count() > 0 and h.held_key == "wood":
		now["thing %d" % h.held.get_instance_id()] = (h.held.get_child(0) as Node3D).global_transform
	for k: String in now:
		var x: Transform3D = now[k]
		if not h._cam.is_position_in_frustum(x.origin):
			continue
		var kind := k.get_slice(" ", 0)
		var near := INF
		var thing := kind == "thing"
		var turned := 0.0
		for o: String in ([k] if _was.has(k) else _was.keys().filter(func(q): return q.begins_with(kind) and not now.has(q))):
			if (_was[o] as Transform3D).origin.distance_to(x.origin) < near:
				near = _was[o].origin.distance_to(x.origin)
				turned = _was[o].basis.orthonormalized().get_rotation_quaternion().angle_to(x.basis.orthonormalized().get_rotation_quaternion()) if not thing else 0.0
		var what := ("" if thing else "came up out of nowhere") if near == INF else "jumped %.2f m" % near if near > STEP + FAST * dt else "turned %.2f rad at once" % turned if turned > TURN + SPIN * dt else ""
		if what != "" and not _was.is_empty() and not _said.has(kind + what.get_slice(" ", 0)):
			_said[kind + what.get_slice(" ", 0)] = true
			CheckRun.fail("hands: the %s %s in %.3f s, at %s (held '%s')" % [kind, what, dt, x.origin, h.held_key])
	_was = now
