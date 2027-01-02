class_name Shade
## A shadow for what has none: our clay draws with the see-through things, and Godot gives those no shadow, so a mesh gets a twin that is only its
## shadow. Alone in its file: the loading screen's train uses it, and that process loads whatever its scripts reach.

static var _mat: StandardMaterial3D


static func twin(mi: GeometryInstance3D) -> GeometryInstance3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t: GeometryInstance3D
	if mi is MultiMeshInstance3D:
		t = MultiMeshInstance3D.new()
		t.physics_interpolation_mode = mi.physics_interpolation_mode
		t.multimesh = mi.multimesh   # the same one: it moves with it
	else:
		t = MeshInstance3D.new()
		t.mesh = mi.mesh
	t.name = "Shade"
	t.material_override = _mat
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.add_child(t)
	return t
