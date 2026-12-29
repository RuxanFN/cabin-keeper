class_name TreatHands
extends Object
## The tool a treat is made with, in the keeper's mittens while its pad is up (treats.gd): the skillet tips as you tip it, the toasting fork
## rolls and sinks toward the fire, the mill's crank goes round. It is taken from its place in the inn and is back there afterwards.
## `Hands.extra` holds it: it is never in the hotbar.

const BESIDE := Vector3(0.27, -0.02, 0.0)   ## from where a tool is carried to the right of the pad, which covers the middle of the view
const FAR := 0.07     ## m the pan goes to either side, at the pad's most
const KNOB := Vector3(0.098, 0.038, 0)   ## the middle of the crank's knob, from its spindle (build_clay_props.py coffee_mill)

## tool -> the prop, and the part of it that is taken ("" all of it)
const FROM := {"skillet": ["Treat_skillet", "PanAt"], "toastfork": ["Treat_fork", "ForkAt"], "mill": ["Treat_mill", ""]}


static func offer() -> void:
	for k: String in FROM:
		Hands.carried[k] = {"has": func(): return false, "build": build.bind(k), "name": ""}


## Left in the static past the end of the game, their Callables crashed it on the way out.
static func withdraw() -> void:
	for k: String in FROM:
		Hands.carried.erase(k)


## The tool the pad needs, "" for none.
static func tool(p: CozyTreat) -> String:
	return "skillet" if p is CozySkillet else "toastfork" if p is CozyToast else "mill" if p is CozyCoffee and p.phase == "grind" else ""


static func build(hands: Hands, k: String) -> Node3D:
	var g := Node3D.new()
	g.name = "Held_" + k
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var work := Node3D.new()   # the tool and the hand on it, moved together
	work.name = "Work"
	work.position = BESIDE
	g.add_child(work)
	var o := Hands.clone_item(FROM[k][0])
	var part := o.find_child(FROM[k][1], true, false) as Node3D if FROM[k][1] != "" else o
	if part != o:
		part.get_parent().remove_child(part)
		o.free()
	part.name = "Tool"
	work.add_child(part)
	match k:
		"skillet":   # by the middle of its handle, which points at you
			part.position = Vector3(0, -0.0365, -0.200)
			work.add_child(hands._make_arm({"at": Vector3.ZERO, "dir": Vector3(0.75, -1.0, 0.0), "along": Vector3.BACK, "pose": "grip", "r": 0.0115}, false))
		"toastfork":   # out in front of you, the prongs a little up
			var stick := Vector3(-0.1444, 0.9895, 0)
			part.basis = Basis(Quaternion(stick, Vector3(0.10, 0.30, -1.0).normalized()))
			part.position = -(part.basis * (stick * 0.105))
			work.add_child(hands._make_arm({"at": Vector3.ZERO, "dir": Vector3(0.75, -1.0, 0.0), "along": Vector3(-0.10, -0.30, 1.0), "palm_up": true, "pose": "grip", "r": 0.0135}, false))
		"mill":   # steadied by the left hand, the right one on the knob
			part.position = Vector3(-0.08, -0.23, 0.0)
			part.rotation.y = 0.25
			work.add_child(hands._make_arm({"at": Vector3(-0.175, -0.165, 0.0), "dir": Vector3(-0.55, -0.75, 1.0), "along": Vector3.DOWN, "back": Vector3.LEFT, "pose": "cradle"}, true))
			work.add_child(hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.UP, "pose": "grip", "r": 0.0125}, false))
	return g


## Every frame while the pad is up: the tool does what the pad's does.
static func work(hands: Hands, p: CozyTreat, dt: float) -> void:
	var w := hands.held.get_node_or_null("Work") as Node3D if hands.held else null
	if w == null or hands.held_key != tool(p):
		return
	var part := w.get_node("Tool") as Node3D
	if p is CozySkillet:   # its far side up, so you see into it
		w.position = BESIDE + Vector3(0, -0.06, 0) + Vector3(p.pan.x / CozySkillet.REACH * FAR, 0.0, p.pan.y / CozySkillet.REACH * FAR * 0.5)
		w.basis = Basis.from_euler(Vector3(0.38 + clampf(-p.pan_v.y * 0.0012, -0.25, 0.25), 0.0, clampf(-p.pan_v.x * 0.0012, -0.2, 0.2)))
	elif p is CozyToast:
		w.position.y = BESIDE.y + lerpf(0.03, -0.05, p.hold_)
		w.rotation.x = lerpf(0.22, 0.02, p.hold_)
		var base: Basis = part.get_meta("base", part.basis)
		part.set_meta("base", base)
		part.basis = Basis(Vector3.BACK, p.ang) * base
		part.position = -(part.basis * (Vector3(-0.1444, 0.9895, 0) * 0.105))
	elif p is CozyCoffee:
		var crank := part.find_child("CrankAt", true, false) as Node3D
		crank.rotation.y = -p.ang
		var at := part.transform * (crank.transform * KNOB)
		hands._aim_arm(w.get_node("armR"), at, Vector3(1.0, -0.3, 0.55), Vector3.UP, false, Hands.ARM_SCALE, Vector3.RIGHT)


## Its place in the inn is empty while you have it.
static func taken(inn: Node, k: String, yes: bool) -> void:
	var o := inn.find_child(FROM[k][0], true, false) as Node3D
	var part := o.find_child(FROM[k][1], true, false) as Node3D if o and FROM[k][1] != "" else o
	if part:
		part.visible = not yes
