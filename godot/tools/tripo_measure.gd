extends SceneTree
## Dev helper: `godot_console --headless --path godot -s tools/tripo_measure.gd` prints each Tripo person's size and
## joints in the Person's space (metres): mesh top/bottom/width, shoulder (ArmL), head joint, hip (LegL), knee, elbow, hand.


func _rel(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != top:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _init() -> void:
	print("key          top   bot   wid   dep  shoulder head  hip   knee  elbow handY handX")
	for f in DirAccess.get_files_at("res://assets/models/tripo"):
		if not f.ends_with(".glb"):
			continue
		var root: Node3D = (load("res://assets/models/tripo/" + f) as PackedScene).instantiate()
		var p: Node3D = root.get_node("Person")
		var box := AABB()
		var first := true
		for m in p.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = _rel(m, p) * (m as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		var j := func(n: String) -> Vector3: return _rel(p.find_child(n, true, false), p).origin
		print("%-12s %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f" % [f.get_basename(), box.end.y, box.position.y,
			box.size.x, box.size.z, j.call("ArmL").y, j.call("Head").y, j.call("LegL").y, j.call("KneeL").y, j.call("ElbowL").y,
			j.call("HandL").y, j.call("HandL").x])
		root.free()
	var root2: Node3D = (load("res://assets/models/people.gltf") as PackedScene).instantiate()
	var p2: Node3D = root2.get_node("Person")
	var j2 := func(n: String) -> Vector3: return _rel(p2.find_child(n, true, false), p2).origin
	print("people.gltf  shoulder %.2f head %.2f hip %.2f knee %.2f elbow %.2f" % [j2.call("ArmL").y, j2.call("Head").y, j2.call("LegL").y, j2.call("KneeL").y, j2.call("ElbowL").y])
	root2.free()
	quit()
