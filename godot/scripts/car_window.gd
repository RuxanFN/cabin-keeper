class_name CarWindow
extends Node3D
## The driver's window of the keeper's car, a child of drive_car: G winds it down with the crank on the door, and up again. Down, you look out of it:
## turn your head to the left and you lean out over the sill, a mitten on it, and can look along the car both ways; look back to the right and you sit
## back in. Parked, your eyes go to the crank and out by themselves. The front quarter of the pane is fixed, as its post says.
## The pane and the crank are cut from the door's own meshes (build_car.py, car_cabin.py) once, at the start. Door space is the hinge's (DoorL).

const POST := 0.496                           ## door z of the quarter window's post: the pane behind it winds down
const DROP := Vector3(-0.0835, -0.376, 0.0)   ## m it goes, along its own slope, into the door
const HUB := Vector3(0.178, 0.087, 0.28)      ## the crank's axle
const KNOB := Vector3(0.22, 0.032, 0.337)     ## and its knob, wound up
const TURNS := 3.5
const WIND := 1.9                             ## s from shut to open
const OUT := Vector3(-0.62, -0.02, -0.05)     ## m your eyes go, leaning out
const SILL := Vector3(0.115, 0.466, 0.62)     ## where the mitten rests then
const LEAN_AT := 0.9                          ## rad of looking left that takes you out
const BACK_AT := 0.05

var car: VehicleBody3D
var want := false          ## G: down
var down := 0.0            ## 0 shut .. 1 all the way
var lean := 0.0            ## 0 in the seat .. 1 out of the window
var _k := 0.0              ## the left mitten: 0 on the wheel .. 1 at the crank
var _out := false
var _shown := false        ## your eyes are led to the crank, and out (parked only)
var _pane: Node3D
var _crank: Node3D
var _turned := 0


func _ready() -> void:
	car = get_parent()
	if car._door:
		_cut_pane(car._door.find_child("SidePane", true, false))
		_cut_crank(car._door.find_child("DoorLCard", true, false))


# ---------------------------------------------------------------- the parts

func _piece(from: MeshInstance3D, mesh: Mesh, to: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.layers = from.layers
	m.cast_shadow = from.cast_shadow
	m.gi_mode = from.gi_mode
	to.add_child(m)
	return m


func _in_door(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != car._door:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf


func _cut_pane(pane: MeshInstance3D) -> void:
	if pane == null:
		return
	var arr := pane.mesh.surface_get_arrays(0)
	var xf := _in_door(pane)
	var vs: PackedVector3Array = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := (xf.basis * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)[0]).normalized()
	_pane = Node3D.new()
	_pane.name = "WindowPane"
	car._door.add_child(_pane)
	for back: bool in [true, false]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for f in range(0, ix.size(), 3):
			var poly := []
			for j in 3:
				var a := vs[ix[f + j]]
				var b := vs[ix[f + (j + 1) % 3]]
				if (a.z >= POST) == back:
					poly.append(a)
				if (a.z >= POST) != (b.z >= POST):
					poly.append(a.lerp(b, (POST - a.z) / (b.z - a.z)))
			for j in range(1, poly.size() - 1):
				for p: Vector3 in [poly[0], poly[j], poly[j + 1]]:
					st.set_normal(n)
					st.add_vertex(p)
		var m := _piece(pane, st.commit(), _pane if back else car._door)
		m.material_override = pane.get_active_material(0)
	pane.visible = false


func _cut_crank(card: MeshInstance3D) -> void:
	if card == null:
		return
	var xf := _in_door(card)
	var box := AABB(Vector3(0.17, 0.005, 0.254), Vector3(0.1, 0.108, 0.11))
	var rest := ImporterMesh.new()
	var mats := []
	_crank = Node3D.new()
	_crank.name = "WindowCrank"
	_crank.position = HUB
	car._door.add_child(_crank)
	for s in card.mesh.get_surface_count():
		var arr := card.mesh.surface_get_arrays(s)
		var mat := card.get_active_material(s)
		if card.mesh.surface_get_material(s).resource_name in ["CarTrimChrome", "CarBakelite"]:
			var vs: PackedVector3Array = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var on := PackedInt32Array()
			var off := PackedInt32Array()
			for f in range(0, ix.size(), 3):
				(on if box.has_point(vs[ix[f]]) and box.has_point(vs[ix[f + 1]]) and box.has_point(vs[ix[f + 2]]) else off).append_array([ix[f], ix[f + 1], ix[f + 2]])
			var own := ArrayMesh.new()
			own.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, TripoSkin._sub_arrays(arr, on))
			var m := _piece(card, own, _crank)
			m.transform = Transform3D(Basis(), -HUB) * xf
			m.material_override = mat
			if off.is_empty():
				continue
			arr[Mesh.ARRAY_INDEX] = off
		rest.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, card.mesh.surface_get_material(s))
		mats.append(mat)
	rest.generate_lods(60.0, 25.0, [])   # as the import made them
	card.mesh = rest.get_mesh()
	for i in mats.size():
		card.set_surface_override_material(i, mats[i])


# ---------------------------------------------------------------- winding it

func toggle() -> void:
	want = not want
	_shown = car.view_fp and absf(car.forward_speed()) < car.EXIT_SPEED
	if not want:
		_out = false


func _process(dt: float) -> void:
	var here: bool = car.driving and not car._blend
	if not here:
		_shown = false
	var to := 1.0 if want else 0.0
	var moving: bool = here and down != to
	_k = move_toward(_k, 1.0 if moving and (want or lean < 0.2) else 0.0, dt / 0.35)
	if moving and _k >= 1.0:
		var ang := down * TURNS * TAU
		down = move_toward(down, to, dt / WIND * (1.0 + 0.3 * sin(ang)))   # a pull and a push each time round
		var n := int(down * TURNS * 2.0)
		if n != _turned:
			_turned = n
			Sfx.play("gear_catch", car.to_global(Vector3(-0.72, 0.9, -0.15)), 0.22, randf_range(1.25, 1.4))
		if down == to:
			Sfx.play("window_rattle", car.to_global(Vector3(-0.72, 1.3, 0.3)), 0.35)
	if _pane:
		_pane.position = DROP * down
		_crank.transform.basis = Basis(Vector3.RIGHT, down * TURNS * TAU)
	var look: float = car._look.x
	if here and car.view_fp and down >= 1.0 and want:
		_out = look > (BACK_AT if _out else LEAN_AT)
	else:
		_out = false
	lean = move_toward(lean, 1.0 if _out else 0.0, dt / 0.75)


## Your eyes led to the crank while you wind, and out of the window after; the mouse takes over at once.
func lead(look: Vector2, idle: float, dt: float) -> Vector2:
	if not _shown or idle < 0.25:
		return look
	var at := Vector2(0.92, 0.5) if down != (1.0 if want else 0.0) else (Vector2(1.45, 0.04) if want else Vector2.ZERO)
	return look.lerp(at, 1.0 - exp(-5.0 * dt))


## Nothing turns your head back to the road while you look out, parked.
func holds_look() -> bool:
	return _shown and (want or down > 0.0) or lean > 0.0 and absf(car.forward_speed()) < car.EXIT_SPEED


func shift() -> Vector3:
	return OUT * _eased()


func _eased() -> float:
	return smoothstep(0.0, 1.0, lean)


## The left mitten's: {at, thumb, k} as CarClimb.hold's, {} for the wheel.
func hold() -> Dictionary:
	if _k <= 0.0 and lean <= 0.0:
		return {}
	var door: Transform3D = car.global_transform.affine_inverse() * car._door.global_transform
	if lean > 0.0 and _k <= 0.0:
		return {"at": door * SILL, "thumb": door.basis * Vector3.FORWARD, "k": _eased()}
	var knob := HUB + Basis(Vector3.RIGHT, down * TURNS * TAU) * (KNOB - HUB)
	return {"at": door * (knob + Vector3(0.012, 0, 0)), "thumb": door.basis * Vector3.FORWARD, "k": smoothstep(0.0, 1.0, _k)}
